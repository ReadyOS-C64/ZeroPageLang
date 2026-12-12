const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const frames = @import("frame_layout.zig");
const states = @import("stack_states.zig");
const private = @import("private_stack_memory.zig");
const pointers = @import("stack_pointer_proof.zig");
const functions = @import("loop_invariants.zig");
const image = @import("unreachable_code.zig");
const cfg = @import("cfg_dead_values.zig");

const Plan = struct { first: usize, last: usize, base: u16, top: u16, before_reg: u8, after_reg: u8, owner: []const u8, stem: []const u8, stores: []usize };
const register_masks = [_]u16{ machine.a, machine.x, machine.y };
const register_names = [_][]const u8{ "a", "x", "y" };
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn singleton(bound: pointers.PointerBounds) ?u16 {
    return if (bound == .known and bound.known.minimum == bound.known.maximum) bound.known.minimum else null;
}
fn functionIndex(program: ast.Program, name: []const u8) ?usize {
    for (program.functions, 0..) |f, i| if (same(f.name, name)) return i;
    return null;
}
fn sourceCall(program: ast.Program, value: anytype, target: []const u8, inside_loop: bool) bool {
    const T = @TypeOf(value);
    if (T == ast.Type or T == ast.Value) return false;
    if (T == ast.CallExpr and inside_loop) {
        if (@import("reachability.zig").findFunctionForCall(program, value.target)) |f| if (same(f.name, target)) return true;
    }
    if (T == ast.WhileStmt) return sourceCall(program, value.condition, target, true) or sourceCall(program, value.body, target, true);
    if (T == ast.ForStmt) return sourceCall(program, value.body, target, true);
    switch (@typeInfo(T)) {
        .@"struct" => |info| inline for (info.fields) |field| {
            if (sourceCall(program, @field(value, field.name), target, inside_loop)) return true;
        },
        .@"union" => |info| if (info.tag_type) |Tag| inline for (info.fields) |field| {
            if (std.meta.activeTag(value) == @field(Tag, field.name) and sourceCall(program, @field(value, field.name), target, inside_loop)) return true;
        },
        .pointer => |info| switch (info.size) {
            .one => if (info.child != u8) {
                return sourceCall(program, value.*, target, inside_loop);
            },
            .slice => if (info.child != u8) {
                for (value) |item| if (sourceCall(program, item, target, inside_loop)) return true;
            },
            else => {},
        },
        .optional => if (value) |item| return sourceCall(program, item, target, inside_loop),
        else => {},
    }
    return false;
}
fn stemOf(text: []const u8) ?[]const u8 {
    const name = layout.label(text) orelse return null;
    const first: usize = if (std.mem.startsWith(u8, name, "while_")) 6 else if (std.mem.startsWith(u8, name, "for_")) 4 else return null;
    const suffix: usize = if (std.mem.endsWith(u8, name, "_top")) 4 else if (std.mem.endsWith(u8, name, "_start")) 6 else return null;
    if (name.len <= first + suffix) return null;
    for (name[first .. name.len - suffix]) |c| if (!std.ascii.isDigit(c)) return null;
    return name[0 .. name.len - suffix];
}
fn spByte(inst: machine.Instruction) ?usize {
    if (inst.operand != .direct or !same(inst.operand.direct.name, "zeropage_stack_sp") or inst.operand.direct.offset < 0 or inst.operand.direct.offset > 1) return null;
    return @intCast(inst.operand.direct.offset);
}
fn ordinary(low: u16, high: u16) bool {
    return low <= high and low >= 2 and (high < 0x100 or (low >= 0x200 and high < 0xa000) or (low >= 0xc000 and high < 0xd000));
}
// Every old address remains independent of the parked SP. An effective-address
// enclosure alone is insufficient for (SP),Y: computing it reads SP itself.
fn independent(inst: machine.Instruction, raw: usize, model: storage.Model, proof: pointers.Certificate, sp: u16, lines: []const []const u8) bool {
    if (inst.operand == .indirect) {
        const text = inst.operand.indirect;
        if (!std.mem.startsWith(u8, text, "(") or !std.mem.endsWith(u8, text, "),y")) return false;
        const name = text[1 .. text.len - 3];
        var pointer: ?u32 = null;
        for (lines) |line| {
            const equal = std.mem.indexOfScalar(u8, line, '=') orelse continue;
            if (!same(std.mem.trim(u8, line[0..equal], " \t"), name)) continue;
            if (pointer != null) return false;
            var value = std.mem.trim(u8, line[equal + 1 ..], " \t\r");
            if (std.mem.startsWith(u8, value, "address(") and std.mem.endsWith(u8, value, ")")) value = value[8 .. value.len - 1];
            pointer = machine.integer(value) orelse return false;
        }
        const address = pointer orelse return false;
        if (address < 2 or address >= 255 or (address <= @as(u32, sp) + 1 and sp <= address + 1)) return false;
    }
    const effect = inst.effects();
    if (effect.memory == .none or effect.memory == .stack) return true;
    if (inst.operand == .immediate or inst.operand == .none) return true;
    if (inst.operand == .direct) {
        if (model.resolve(inst.operand.direct, 1)) |loc| {
            const frame = model.frames.items[loc.frame];
            if (frame.valid and frame.ordinary_ram and frame.lower >= 0x200 and frame.upper <= 0xa000) return true;
        }
    }
    const bound = proof.access_bounds[raw];
    return bound == .known and ordinary(bound.known.minimum, bound.known.maximum) and
        (bound.known.maximum < sp or bound.known.minimum > @as(u32, sp) + 1);
}
fn deadRegister(query: *cfg.OutputQuery, raw: usize) !?u8 {
    for (register_masks, 0..) |mask, i| if (try query.deadAfterLine(raw, mask | machine.nz)) return @intCast(i);
    return null;
}
fn writePointer(writer: anytype, base: u16, value: u16, register: u8) !void {
    const name = register_names[register];
    for (0..2) |byte| {
        const shift: u4 = @intCast(byte * 8);
        if ((base >> shift) & 255 == (value >> shift) & 255) continue;
        try writer.print("    ld{s} #${x:0>2}\n    st{s} zeropage_stack_sp{s}\n", .{ name, (value >> shift) & 255, name, if (byte == 0) "" else "+1" });
    }
}
// No new branch is introduced. Retained branches either have a no-larger
// conservative span, or independently fit their signed displacement now.
pub fn branchesFit(old: layout.Analysis, new: layout.Analysis) bool {
    var next: usize = 0;
    for (old.nodes.items, 0..) |node, i| {
        const branch = machine.Instruction.parse(node.text) orelse continue;
        if (!layout.conditional(branch.op)) continue;
        while (next < new.nodes.items.len) : (next += 1) {
            const inst = machine.Instruction.parse(new.nodes.items[next].text) orelse continue;
            if (layout.conditional(inst.op)) break;
        }
        if (next == new.nodes.items.len or !same(node.text, new.nodes.items[next].text) or branch.operand != .direct) return false;
        const before = old.target(branch.operand.direct.name) orelse return false;
        const after = new.target(branch.operand.direct.name) orelse return false;
        if ((before > i) != (after > next)) return false;
        const was = old.maxBytes(if (before > i) i + 1 else before, if (before > i) before else i + 1) orelse return false;
        const now = new.maxBytes(if (after > next) next + 1 else after, if (after > next) after else next + 1) orelse return false;
        if (now > was and now > (if (after > next) @as(usize, 127) else 128)) return false;
        next += 1;
    }
    return true;
}

/// Keep one already-proved fixed software frame reserved through a loop.
/// Actual callees/parameters/frames/capacity/traps and call/return FP/SP remain;
/// only unobserved caller SP transitions move. Neither source types nor loop
/// bounds are changed. Native and original-source contexts must both agree.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (program.zeropage_options.stack == null or std.mem.indexOf(u8, assembly, "; loop stack reservation ") != null) return null;
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const t = arena.allocator();
    var graph = try layout.parseForSize(t, assembly);
    if (!graph.complete or !try image.permitsPrivateStackRewriteWithOverflowTrap(t, graph, program)) return null;
    const domain = try private.prove(t, program, graph.raw.items) orelse return null;
    var model = storage.Model.init(t);
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    const code = try functions.collectFunctions(t, graph.raw.items);
    const proof = try pointers.proveWithStoredValues(t, graph, &model, domain, code.items) orelse return null;
    const offsets = try states.knownFrameOffsets(t, program);
    const bases = try states.knownBaseFunctions(t, program);
    var demand = try cfg.OutputQuery.initWithSourceConsumers(t, assembly);
    var plans: std.ArrayList(Plan) = .empty;
    var cursor = graph.nodes.items.len;
    while (cursor != 0) {
        cursor -= 1;
        const node = graph.nodes.items[cursor];
        const stem = stemOf(node.text) orelse continue;
        const done_name = try std.fmt.allocPrint(t, "{s}_{s}", .{ stem, if (std.mem.endsWith(u8, node.text, "_start:")) "end" else "done" });
        const done = graph.target(done_name) orelse continue;
        if (done <= cursor or graph.nodes.items[done].scope != node.scope) continue;
        var overlap = false;
        for (plans.items) |p| if (p.first <= graph.nodes.items[done].index and node.index <= p.last) {
            overlap = true;
        };
        if (overlap) continue;
        const owner = for (code.items) |f| {
            if (node.index >= f.first and graph.nodes.items[done].index < f.end) break f.name;
        } else continue;
        const caller_index = functionIndex(program, owner) orelse continue;
        const caller = program.functions[caller_index];
        const stacked = frames.effectivePolicy(program, owner) == .stack;
        const caller_offset = if (stacked) offsets[caller_index] orelse continue else if (bases[caller_index]) 0 else continue;
        const caller_plan = try frames.planFunction(t, program, caller, if (stacked) .stack else .static);
        const source_base = domain.start + caller_offset + (if (stacked) @as(u32, caller_plan.byte_size) else 0);
        if (source_base > domain.end or source_base > 65535) continue;
        const base: u16 = @intCast(source_base);
        const raw_done = graph.nodes.items[done].index;
        if (singleton(proof.stack_pointer_bounds[node.index]) != base or singleton(proof.stack_pointer_bounds[raw_done]) != base) continue;
        const before_reg = try deadRegister(&demand, node.index) orelse continue;
        const after_reg = try deadRegister(&demand, raw_done) orelse continue;
        var top: ?u16 = null;
        var callee_fp: ?u16 = null;
        var valid = true;
        var calls: usize = 0;
        // No exterior entry into this reservation lifetime, no nonlocal exit.
        for (graph.nodes.items, 0..) |line, index| {
            const inst = machine.Instruction.parse(line.text) orelse continue;
            if (inst.op != .jmp and inst.op != .jsr and !layout.conditional(inst.op)) continue;
            const target = if (inst.operand == .direct and inst.operand.direct.offset == 0) graph.target(inst.operand.direct.name) else null;
            if (target == null) {
                valid = false;
                break;
            }
            const inside = index >= cursor and index < done;
            const enters = target.? >= cursor and target.? <= done;
            if ((!inside and enters) or (inside and inst.op != .jsr and !enters)) {
                valid = false;
                break;
            }
            if (!inside or inst.op != .jsr) continue;
            if (index + 1 >= done) {
                valid = false;
                break;
            }
            const ci = functionIndex(program, inst.operand.direct.name) orelse {
                valid = false;
                break;
            };
            const callee = program.functions[ci];
            if (frames.effectivePolicy(program, callee.name) != .stack or !sourceCall(program, caller.body, callee.name, false)) {
                valid = false;
                break;
            }
            const expected_fp = source_base + (if (stacked) @as(u32, 2) else 0);
            const callee_plan = try frames.planFunction(t, program, callee, .stack);
            const reserved = expected_fp + callee_plan.byte_size;
            if (offsets[ci] == null or domain.start + offsets[ci].? != expected_fp or reserved > domain.end or reserved > 65535 or reserved <= source_base) {
                valid = false;
                break;
            }
            if (top != null and top.? != reserved) {
                valid = false;
                break;
            }
            top = @intCast(reserved);
            callee_fp = @intCast(expected_fp);
            for ([_]usize{ line.index, graph.nodes.items[index + 1].index, graph.nodes.items[target.?].index }) |raw| {
                if (singleton(proof.stack_pointer_bounds[raw]) != top.? or singleton(proof.frame_pointer_bounds[raw]) != callee_fp.?) valid = false;
            }
            calls += 1;
        }
        if (!valid or calls == 0 or top == null) continue;
        var stores: std.ArrayList(usize) = .empty;
        var changed_bytes: u2 = 0;
        for (0..2) |byte| {
            const shift: u4 = @intCast(byte * 8);
            if ((base >> shift) & 255 != (top.? >> shift) & 255) changed_bytes |= @as(u2, 1) << @as(u1, @intCast(byte));
        }
        for (graph.nodes.items[cursor + 1 .. done]) |line| {
            if (line.zone != .code or line.scope != node.scope or line.runtime) {
                valid = false;
                break;
            }
            if (layout.label(line.text) != null) continue;
            const inst = machine.Instruction.parse(line.text) orelse {
                valid = false;
                break;
            };
            if (inst.op == .rts or inst.op == .rti or inst.op == .brk) {
                valid = false;
                break;
            }
            if (inst.op == .jsr or inst.op == .jmp or layout.conditional(inst.op)) continue;
            if (spByte(inst)) |byte| {
                if (inst.op != .sta and inst.op != .stx and inst.op != .sty) {
                    valid = false;
                    break;
                }
                const value = proof.stored_values[line.index].value;
                const shift: u4 = @intCast(byte * 8);
                if (value != .known or (value.known != (base >> shift) & 255 and value.known != (top.? >> shift) & 255 and value.known != (callee_fp.? >> shift) & 255)) {
                    valid = false;
                    break;
                }
                try stores.append(t, line.index);
            } else if (!independent(inst, line.index, model, proof, program.zeropage_options.stack.?.zp.sp, graph.raw.items)) {
                valid = false;
                break;
            }
        }
        if (!valid or stores.items.len < 2 or changed_bytes == 0) continue;
        // Unknown source notes are barriers even when they emit no opcode.
        for (node.index + 1..raw_done) |raw| if (demand.analysis.nodes.items[raw].boundary) {
            valid = false;
            break;
        };
        if (!valid) continue;
        try plans.append(t, .{ .first = node.index, .last = raw_done, .base = base, .top = top.?, .before_reg = before_reg, .after_reg = after_reg, .owner = owner, .stem = stem, .stores = stores.items });
    }
    if (plans.items.len == 0) return null;
    var output: std.Io.Writer.Allocating = .init(t);
    for (graph.raw.items, 0..) |line, raw| {
        for (plans.items) |plan| if (raw == plan.first) {
            try output.writer.print("; loop stack reservation owner={s} loop={s} base={d} top={d}\n", .{ plan.owner, plan.stem, plan.base, plan.top });
            try writePointer(&output.writer, plan.base, plan.top, plan.before_reg);
        };
        var remove = false;
        for (plans.items) |plan| for (plan.stores) |store| if (store == raw) {
            remove = true;
        };
        if (!remove) try output.writer.print("{s}\n", .{line});
        for (plans.items) |plan| if (raw == plan.last) {
            try output.writer.print("; loop stack restoration owner={s} loop={s} base={d} top={d}\n", .{ plan.owner, plan.stem, plan.base, plan.top });
            try writePointer(&output.writer, plan.top, plan.base, plan.after_reg);
        };
    }
    const cleaned = try cfg.rewriteUnreadCycles(t, program, output.written());
    const proposed = cleaned orelse output.written();
    var final = try layout.parseForSize(t, proposed);
    if (!final.complete or !branchesFit(graph, final) or !try image.permitsPrivateStackRewriteWithOverflowTrap(t, final, program)) return null;
    const upper = try image.residentLayoutUpperBound(t, proposed) orelse return null;
    if (upper > program.zeropage_options.image.address_limit or !(upper <= domain.start or program.zeropage_options.image.load_addr >= domain.end)) return null;
    var final_model = storage.Model.init(t);
    try final_model.collectWithPromotedParameters(proposed, final.raw.items);
    const final_functions = try functions.collectFunctions(t, final.raw.items);
    const verified = try pointers.prove(t, final, &final_model, domain, final_functions.items) orelse return null;
    // Every real source function entry retains the complete physical software
    // pointers. Caller SP is parked only BETWEEN these ABI boundaries.
    for (code.items) |f| {
        const old_entry = graph.target(f.name) orelse return null;
        const new_entry = final.target(f.name) orelse return null;
        const old_raw = graph.nodes.items[old_entry].index;
        const new_raw = final.nodes.items[new_entry].index;
        if (!std.meta.eql(proof.stack_pointer_bounds[old_raw], verified.stack_pointer_bounds[new_raw]) or
            !std.meta.eql(proof.frame_pointer_bounds[old_raw], verified.frame_pointer_bounds[new_raw])) return null;
    }
    var next: usize = 0;
    for (graph.nodes.items) |line| {
        if (!same(line.text, "rts")) continue;
        while (next < final.nodes.items.len and !same(final.nodes.items[next].text, "rts")) : (next += 1) {}
        if (next == final.nodes.items.len) return null;
        const raw = final.nodes.items[next].index;
        if (!std.meta.eql(proof.stack_pointer_bounds[line.index], verified.stack_pointer_bounds[raw]) or
            !std.meta.eql(proof.frame_pointer_bounds[line.index], verified.frame_pointer_bounds[raw])) return null;
        next += 1;
    }
    return try a.dupe(u8, proposed);
}
