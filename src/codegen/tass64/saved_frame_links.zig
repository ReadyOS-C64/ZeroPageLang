const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const frames = @import("frame_layout.zig");
const states = @import("stack_states.zig");
const storage = @import("storage_model.zig");
const loops = @import("loop_invariants.zig");
const private = @import("private_stack_memory.zig");
const pointers = @import("stack_pointer_proof.zig");
const image = @import("unreachable_code.zig");
const reachability = @import("reachability.zig");

pub fn singleton(bound: pointers.PointerBounds) ?u16 {
    return if (bound == .known and bound.known.minimum == bound.known.maximum) bound.known.minimum else null;
}

pub fn functionIndex(program: ast.Program, name: []const u8) ?usize {
    for (program.functions, 0..) |f, i| if (std.mem.eql(u8, f.name, name)) return i;
    return null;
}

pub fn calls(program: ast.Program, value: anytype, target: []const u8) bool {
    const T = @TypeOf(value);
    if (T == ast.Type or T == ast.Value) return false;
    if (T == ast.CallExpr) {
        if (reachability.findFunctionForCall(program, value.target)) |f| if (std.mem.eql(u8, f.name, target)) return true;
    }
    switch (@typeInfo(T)) {
        .@"struct" => |info| inline for (info.fields) |field| {
            if (calls(program, @field(value, field.name), target)) return true;
        },
        .@"union" => |info| if (info.tag_type) |Tag| {
            inline for (info.fields) |field| if (std.meta.activeTag(value) == @field(Tag, field.name)) {
                if (calls(program, @field(value, field.name), target)) return true;
            };
        },
        .pointer => |info| switch (info.size) {
            .one => if (info.child != u8) {
                return calls(program, value.*, target);
            },
            .slice => if (info.child != u8) {
                for (value) |v| if (calls(program, v, target)) return true;
            },
            else => {},
        },
        .optional => if (value) |v| return calls(program, v, target),
        .array => for (value) |v| {
            if (calls(program, v, target)) return true;
        },
        else => {},
    }
    return false;
}

pub fn immediate(line: layout.Line) ?u8 {
    const inst = machine.Instruction.parse(line.text) orelse return null;
    if (inst.op != .lda or inst.operand != .immediate) return null;
    const n = machine.integer(inst.operand.immediate) orelse return null;
    return if (n <= 255) @intCast(n) else null;
}

fn destination(line: layout.Line) ?u16 {
    const inst = machine.Instruction.parse(line.text) orelse return null;
    return if (inst.op == .sta and inst.operand == .address) inst.operand.address else null;
}

pub fn guard(text: []const u8) bool {
    const name = layout.label(text) orelse return false;
    const prefix = "zeropage_stack_guard_";
    if (!std.mem.startsWith(u8, name, prefix) or !std.mem.endsWith(u8, name, "_ok") or name.len <= prefix.len + 3) return false;
    for (name[prefix.len .. name.len - 3]) |c| if (!std.ascii.isDigit(c)) return false;
    return true;
}

// A global physical read exclusion also protects links aliased by another
// frame lifetime or context. Unknown/unvisited indirect reads cannot be waived.
fn unread(graph: layout.Analysis, model: storage.Model, proof: pointers.Certificate, address: u16, precise: bool) bool {
    for (graph.nodes.items) |node| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        const effect = inst.effects();
        if (effect.memory != .read and effect.memory != .read_write) continue;
        if (inst.operand == .immediate or inst.operand == .none) continue;
        if (inst.operand == .direct) {
            if (model.resolve(inst.operand.direct, 1)) |location| {
                const owner = model.frames.items[location.frame];
                if (owner.valid and owner.ordinary_ram and owner.lower >= 0x200 and owner.upper <= 0xa000) continue;
            }
        }
        // Literal reads still pin their bytes on currently unreached paths.
        const bound = if (inst.operand == .address)
            pointers.PointerBounds{ .known = .{ .minimum = inst.operand.address, .maximum = inst.operand.address } }
        else
            proof.access_bounds[node.index];
        if (precise and bound.excludes(address, address + 1)) continue;
        if (bound != .known or (bound.known.minimum <= @as(u32, address) + 1 and bound.known.maximum >= address)) return false;
    }
    return true;
}

const Link = struct { low: u8, high: u8, address: u16, first_store: usize, last_store: usize };
// A later bridge can still use (SP),Y because its live Y result made early
// absolute selection unprofitable. Bind BOTH actual byte addresses through
// the original native pointer certificate, not through a frame-size guess.
pub fn link(graph: layout.Analysis, at: usize, proof: pointers.Certificate, indirect: bool) ?Link {
    const ns = graph.nodes.items;
    if (at + 4 < ns.len) {
        const p = ns[at + 1 ..][0..4];
        if (immediate(p[0])) |low| if (immediate(p[2])) |high| if (destination(p[1])) |address| {
            if (address < 65535 and destination(p[3]) == address + 1)
                return .{ .low = low, .high = high, .address = address, .first_store = at + 2, .last_store = at + 4 };
        };
    }
    if (!indirect or at + 6 >= ns.len) return null;
    const p = ns[at + 1 ..][0..6];
    if (!std.mem.eql(u8, p[0].text, "ldy #$00") and !std.mem.eql(u8, p[0].text, "ldy #0")) return null;
    if (!std.mem.eql(u8, p[2].text, "sta (zeropage_stack_sp),y") or !std.mem.eql(u8, p[3].text, "iny") or !std.mem.eql(u8, p[5].text, "sta (zeropage_stack_sp),y")) return null;
    const low = immediate(p[1]) orelse return null;
    const high = immediate(p[4]) orelse return null;
    if (!proof.accesses[p[2].index] or !proof.accesses[p[5].index]) return null;
    const address = singleton(proof.access_bounds[p[2].index]) orelse return null;
    if (address == 65535 or singleton(proof.access_bounds[p[5].index]) != address + 1) return null;
    return .{ .low = low, .high = high, .address = address, .first_store = at + 3, .last_store = at + 6 };
}

/// Remove only the complete two-byte saved-FP link of an actual source stack
/// call. Exact source frame identity and native FP/SP are independent gates;
/// neither a numeric arena address nor a compiler-looking label is a proof.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteInternal(a, program, assembly, false);
}

/// A static callee reached from a stack caller still has an anonymous saved-FP
/// pair in its bridge. Preserve that pair's reservation, actual FP/SP at every
/// source entry, full parameters and all registers; remove only globally
/// unread link writes. Run after late pointer selection, before literal guards
/// introduce their deliberately opaque code fill.
pub fn rewriteStaticBridges(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteInternal(a, program, assembly, true);
}

fn rewriteInternal(a: std.mem.Allocator, program: ast.Program, assembly: []const u8, static_bridges: bool) !?[]u8 {
    if (program.zeropage_options.stack == null or std.mem.indexOf(u8, assembly, "zeropage_stack_guard_") == null) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    var possible = false;
    for (graph.nodes.items, 0..) |node, index| {
        if (!guard(node.text) or index + 4 >= graph.nodes.items.len) continue;
        const part = graph.nodes.items[index + 1 ..][0..4];
        const direct = if (destination(part[1])) |address| immediate(part[0]) != null and immediate(part[2]) != null and address < 65535 and destination(part[3]) == address + 1 else false;
        const relative = static_bridges and index + 6 < graph.nodes.items.len and
            std.mem.eql(u8, graph.nodes.items[index + 3].text, "sta (zeropage_stack_sp),y");
        if (direct or relative) {
            possible = true;
            break;
        }
    }
    if (!possible) return null;
    const domain = (try private.prove(a, program, graph.raw.items)) orelse return null;
    if (!try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    const offsets = try states.knownFrameOffsets(a, program);
    defer a.free(offsets);
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    var functions = try loops.collectFunctions(a, graph.raw.items);
    defer functions.deinit(a);
    const proof = (try pointers.prove(a, graph, &model, domain, functions.items)) orelse return null;
    defer proof.deinit(a);
    const removed = try a.alloc(bool, graph.raw.items.len);
    defer a.free(removed);
    @memset(removed, false);
    var changed = false;
    for (graph.nodes.items, 0..) |node, index| {
        if (!guard(node.text) or index + 4 >= graph.nodes.items.len or node.zone != .code or node.runtime) continue;
        const packet = link(graph, index, proof, static_bridges) orelse continue;
        const low = packet.low;
        const high = packet.high;
        const address = packet.address;
        const first_store = graph.nodes.items[packet.first_store];
        const last_store = graph.nodes.items[packet.last_store];
        if (address < domain.start or @as(u32, address) + 2 > domain.end) continue;
        const code = for (functions.items) |f| {
            if (node.index >= f.first and last_store.index < f.end) break f;
        } else continue;
        const caller_index = functionIndex(program, code.name) orelse continue;
        const caller = program.functions[caller_index];
        if (frames.effectivePolicy(program, caller.name) != .stack) continue;
        const offset = offsets[caller_index] orelse continue;
        const fp = std.math.cast(u16, domain.start + offset) orelse continue;
        var plan = try frames.planFunction(a, program, caller, .stack);
        defer plan.deinit(a);
        if (@as(u32, fp) + plan.byte_size != address or @as(u32, low) + (@as(u32, high) << 8) != fp) continue;
        // The next native call must be an actual outgoing source call,
        // with no intervening branch/label/context boundary in this packet.
        const callee_name = scan: {
            for (graph.nodes.items[packet.last_store + 1 ..]) |next| {
                if (next.scope != node.scope or next.zone != .code or next.runtime or layout.label(next.text) != null) break;
                const inst = machine.Instruction.parse(next.text) orelse break;
                if (inst.op == .jsr and inst.operand == .direct and inst.operand.direct.offset == 0) break :scan inst.operand.direct.name;
                if (inst.effects().barrier) break;
            }
            break :scan null;
        } orelse continue;
        const callee_index = functionIndex(program, callee_name) orelse continue;
        const callee = program.functions[callee_index];
        if ((frames.effectivePolicy(program, callee.name) == .static) != static_bridges or !calls(program, caller.body, callee.name)) continue;
        // knownFrameOffsets intentionally returns source offsets only for
        // stack functions. A static callee has no software frame: its bridge
        // must instead retain this source caller's FP and reserved SP at EVERY
        // actual native entry, independently checked immediately below.
        if (!static_bridges and (offsets[callee_index] == null or domain.start + offsets[callee_index].? != @as(u32, address) + 2)) continue;
        var callee_plan = try frames.planFunction(a, program, callee, if (static_bridges) .static else .stack);
        defer callee_plan.deinit(a);
        const callee_entry = graph.target(callee.name) orelse continue;
        const callee_raw = graph.nodes.items[callee_entry].index;
        const callee_sp = std.math.cast(u16, @as(u32, address) + 2 + (if (static_bridges) @as(u16, 0) else callee_plan.byte_size)) orelse continue;
        if (callee_sp > domain.end or singleton(proof.frame_pointer_bounds[callee_raw]) != (if (static_bridges) fp else address + 2) or singleton(proof.stack_pointer_bounds[callee_raw]) != callee_sp) continue;
        var same_scope = true;
        for (graph.nodes.items[index + 1 .. packet.last_store + 1]) |part| if (part.scope != node.scope or part.zone != .code or part.runtime) {
            same_scope = false;
        };
        if (!same_scope) continue;
        if (singleton(proof.frame_pointer_bounds[first_store.index]) != fp or singleton(proof.frame_pointer_bounds[last_store.index]) != fp or
            singleton(proof.stack_pointer_bounds[first_store.index]) != address or singleton(proof.stack_pointer_bounds[last_store.index]) != address) continue;
        if (!unread(graph, model, proof, address, false)) continue;
        removed[first_store.index] = true;
        removed[last_store.index] = true;
        changed = true;
    }
    if (!changed) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (graph.raw.items, 0..) |line, raw| {
        if (removed[raw]) continue;
        try out.writer.writeAll(line);
        if (raw + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    const result = try out.toOwnedSlice();
    errdefer a.free(result);
    if (static_bridges) {
        var checked = try layout.parseForSize(a, result);
        defer checked.deinit(a);
        if (!checked.complete or !try image.permitsPrivateStackRewriteWithOverflowTrap(a, checked, program)) {
            a.free(result);
            return null;
        }
        var after_model = storage.Model.init(a);
        defer after_model.deinit();
        try after_model.collectWithPromotedParameters(result, checked.raw.items);
        var after_functions = try loops.collectFunctions(a, checked.raw.items);
        defer after_functions.deinit(a);
        const after = (try pointers.prove(a, checked, &after_model, domain, after_functions.items)) orelse {
            a.free(result);
            return null;
        };
        defer after.deinit(a);
        for (functions.items) |f| {
            const before_entry = graph.target(f.name) orelse return error.MissingOriginalEntry;
            const after_entry = checked.target(f.name) orelse return error.MissingRewrittenEntry;
            const before_raw = graph.nodes.items[before_entry].index;
            const after_raw = checked.nodes.items[after_entry].index;
            if (!std.meta.eql(proof.frame_pointer_bounds[before_raw], after.frame_pointer_bounds[after_raw]) or
                !std.meta.eql(proof.stack_pointer_bounds[before_raw], after.stack_pointer_bounds[after_raw]))
            {
                a.free(result);
                return null;
            }
        }
    }
    return result;
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const baseline = @embedFile("testdata/saved_frame_links_nested.asm");
fn source() ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/calls/nested_stack.zp64", ta, .limited(1024 * 1024));
}

test "saved frame links remove only complete source backed unread links" {
    const text = try source();
    defer ta.free(text);
    const parsed = try parser.parseSource(ta, text);
    defer parsed.deinit(ta);
    const result = (try rewrite(ta, parsed.program, baseline)) orelse return error.MissingSavedLinkOptimization;
    defer ta.free(result);
    try std.testing.expect(std.mem.indexOf(u8, result, "    sta $c80a\n") == null);
    try std.testing.expect(std.mem.indexOf(u8, result, "    sta $c80b\n") == null);
    // Parameter objects, frame reservation and actual call remain complete.
    for ([_][]const u8{ "    sta $c80c\n", "    sta $c80d\n", "    sta $c80e\n", "    stx $c80f\n", "    jsr workload_mix\n", "    lda #$12\n    sta zeropage_stack_sp\n" }) |keep|
        try std.testing.expect(std.mem.indexOf(u8, result, keep) != null);
    try std.testing.expect((try rewrite(ta, parsed.program, result)) == null);
}

test "saved frame links reject real readers changed payload frame and native context" {
    const text = try source();
    defer ta.free(text);
    const parsed = try parser.parseSource(ta, text);
    defer parsed.deinit(ta);
    for ([_][2][]const u8{
        .{ "    sta $c80b\n", "    sta $c80b\n    lda $c80a\n" },
        .{ "    sta $c80b\n", "    sta $c80b\n    ldx $c80b\n" },
        .{ "    sta $c80b\n", "    sta $c80b\n    inc $c80a\n" },
        .{ "    sta $c80b\n", "    sta $c80b\n    ldy #$0a\n    lda (zeropage_stack_fp),y\n" },
        .{ "    sta $c80b\n", "    sta $c80b\n    ldx #0\n    lda $c80a,x\n" },
        .{ "    sta $c80b\n", "    sta $c80b\n    lda saved_link_alias\n" },
        .{ "    sta $c80a\n", "    sta $c809\n" },
        .{ "    sta $c80b\n", "    sta $c80c\n" },
        .{ "    lda #$00\n    sta $c80a\n", "    lda #$01\n    sta $c80a\n" },
        .{ "    lda #$c8\n    sta $c80b\n", "    lda #$c7\n    sta $c80b\n" },
        .{ "    jsr workload_mix\n", "    jsr workload_update\n" },
        .{ "    lda #$0c\n    sta zeropage_stack_fp\n", "    lda #$0d\n    sta zeropage_stack_fp\n" },
        .{ "    lda #$12\n    sta zeropage_stack_sp\n", "    lda #$13\n    sta zeropage_stack_sp\n" },
    }) |edit| {
        try std.testing.expect(std.mem.indexOf(u8, baseline, edit[0]) != null);
        const with_alias = "saved_link_alias = $c80a\n" ++ baseline;
        const changed = try std.mem.replaceOwned(u8, ta, with_alias, edit[0], edit[1]);
        defer ta.free(changed);
        const result = try rewrite(ta, parsed.program, changed);
        defer if (result) |s| ta.free(s);
        if (result != null) std.debug.print("unexpected saved link admission for {s} -> {s}\n", .{ edit[0], edit[1] });
        try std.testing.expect(result == null);
    }
}

test "saved frame links preserve public typed source observers and declared arenas" {
    const text = try source();
    defer ta.free(text);
    for ([_][2][]const u8{
        .{ "fn workload_mix", "export fn workload_mix" },
        .{ "workload_update(state: u16, input: u16)", "workload_update(state: u16, input: u8)" },
        .{ "export fn main() void { benchmark(); }", "export fn main() void { const p:*volatile u8=@ptrFromInt(0xc80b);_=p.*;benchmark(); }" },
        .{ "export fn main() void { benchmark(); }", "export fn main() void { const p:*volatile u8=@ptrFromInt(0x0805);_=p.*;benchmark(); }" },
        .{ "export fn main() void { benchmark(); }", "export fn main() void { const p:*volatile u8=@ptrFromInt(0x0105);_=p.*;benchmark(); }" },
        .{ "region frames: c64 at 0xc800 size 256", "region frames: c64 at 0xc800 size 12" },
        .{ "region frames: c64 at 0xc800 size 256", "region frames: c64 at 0xc900 size 256" },
    }) |edit| {
        try std.testing.expect(std.mem.indexOf(u8, text, edit[0]) != null);
        const changed = try std.mem.replaceOwned(u8, ta, text, edit[0], edit[1]);
        defer ta.free(changed);
        const parsed = try parser.parseSource(ta, changed);
        defer parsed.deinit(ta);
        const result = try rewrite(ta, parsed.program, baseline);
        defer if (result) |s| ta.free(s);
        try std.testing.expect(result == null);
    }
}

// After repeated setup and frame indexing, a shared leaf can have two
// distinct incoming frames. Bind the exact outgoing call, then exclude
// readers in *both* contexts before deleting any link traffic.
pub fn shared(allocator: std.mem.Allocator, p: ast.Program, text: []const u8) !?[]u8 {
    const placement = @import("word_loop_layout.zig");
    const Context = @import("loop_register_carry.zig").Context;
    if (p.zeropage_options.stack == null or !placement.privateProgram(p) or
        std.mem.indexOf(u8, text, "zeropage_stack_guard_") == null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try Context.buildForMode(a, p, text, true) orelse return null;
    if (!placement.movable(ctx)) return null;
    const stack = ctx.stack orelse return null;
    const proof = stack.proof;
    const ns = ctx.graph.nodes.items;
    const lines = ctx.graph.raw.items;
    const offsets = try states.knownFrameOffsets(a, p);
    const remove = try a.alloc(bool, lines.len);
    @memset(remove, false);
    var changed = false;
    for (ns, 0..) |node, i| {
        if (node.zone != .code or node.runtime or !guard(node.text)) continue;
        const pair = link(ctx.graph, i, proof, false) orelse continue;
        const owner = for (stack.code) |f| {
            if (node.index >= f.first and node.index < f.end) break f;
        } else continue;
        const index = functionIndex(p, owner.name) orelse continue;
        const caller = p.functions[index];
        const fp = stack.domain.start + (offsets[index] orelse continue);
        const frame = try frames.planFunction(a, p, caller, .stack);
        const addr = pair.address;
        if (fp != @as(u32, pair.low) + 256 * @as(u32, pair.high) or
            fp + frame.byte_size != addr or @as(u32, addr) + 2 > stack.domain.end) continue;
        const child = addr + 2;
        // The next instruction must overwrite A and N/Z without reading
        // them. No intervening label, register observer or entry is allowed.
        if (i + 5 >= ns.len) continue;
        const kill = machine.Instruction.parse(ns[i + 5].text) orelse continue;
        if (kill.op != .lda or (kill.operand != .address and kill.operand != .immediate and kill.operand != .direct)) continue;
        for (ns[i + 1 .. i + 6], 1..) |n, k| {
            if (n.index != node.index + k or n.scope != node.scope or n.zone != .code or n.runtime or
                (@as(u32, singleton(proof.frame_pointer_bounds[n.index]) orelse break)) != fp or singleton(proof.stack_pointer_bounds[n.index]) != addr) break;
        } else {
            const call = for (ns[i + 5 ..]) |n| {
                if (n.scope != node.scope or n.index >= owner.end or n.zone != .code or n.runtime) break null;
                const inst = machine.Instruction.parse(n.text) orelse break null;
                if (inst.op == .jsr and inst.operand == .direct and inst.operand.direct.offset == 0) break n;
                if (inst.effects().barrier) break null;
            } else null;
            const site = call orelse continue;
            const name = machine.Instruction.parse(site.text).?.operand.direct.name;
            const callee = p.findFunction(name) orelse continue;
            if (callee.exported or frames.effectivePolicy(p, name) != .stack or !calls(p, caller.body, name)) continue;
            const entry = ns[ctx.graph.target(name) orelse continue].index;
            const incoming = proof.frame_pointer_bounds[entry];
            if (incoming != .known or !incoming.known.endpoints_only or incoming.known.minimum == incoming.known.maximum or
                (incoming.known.minimum != child and incoming.known.maximum != child)) continue;
            const params = try frames.planFunction(a, p, callee, .stack);
            const sp = @as(u32, child) + params.byte_size;
            if (sp > stack.domain.end or singleton(proof.frame_pointer_bounds[site.index]) != child or
                (@as(u32, singleton(proof.stack_pointer_bounds[site.index]) orelse continue)) != sp) continue;
            if (!unread(ctx.graph, ctx.model, proof, addr, true)) continue;
            @memset(remove[node.index + 1 .. node.index + 5], true);
            changed = true;
        }
    }
    if (!changed) return null;
    const original = try a.alloc(usize, lines.len);
    var count: usize = 0;
    var out: std.Io.Writer.Allocating = .init(a);
    for (lines, 0..) |line, raw| {
        if (remove[raw]) continue;
        if (count != 0) try out.writer.writeByte('\n');
        try out.writer.writeAll(line);
        original[count] = raw;
        count += 1;
    }
    const result = try placement.verifyShortening(a, p, ctx, out.written(), original[0..count]) orelse return null;
    return try allocator.dupe(u8, result.text);
}
