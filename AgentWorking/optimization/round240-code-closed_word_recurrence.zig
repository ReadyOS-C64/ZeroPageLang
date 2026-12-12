const std = @import("std");
const ast = @import("../../ast.zig");
const recurrence = @import("loop_recurrence.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const machine = @import("instruction.zig");
const image = @import("unreachable_code.zig");
const frames = @import("frame_layout.zig");
const pruning = @import("private_function_pruning.zig");
const closed = @import("readonly_parameter_alias.zig");
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn direct(text: []const u8, op: machine.Op, name: []const u8, offset: i64) bool {
    const i = machine.Instruction.parse(text) orelse return false;
    return i.op == op and i.operand == .direct and i.operand.direct.offset == offset and same(i.operand.direct.name, name);
}
fn returnLowInY(graph: layout.Analysis, program: ast.Program, text: []const u8) bool {
    if (same(text, "tya")) return true;
    const call = machine.Instruction.parse(text) orelse return false;
    if (call.op != .jsr or call.operand != .direct or call.operand.direct.offset != 0) return false;
    const f = program.findFunction(call.operand.direct.name) orelse return false;
    if (f.return_type != .u16 or @import("reachability.zig").rootReason(program, f) != null) return false;
    const entry = graph.target(f.name) orelse return false;
    const scope = graph.nodes.items[entry].scope;
    var returns: usize = 0;
    var exit: ?usize = null;
    for (graph.nodes.items[entry + 1 ..], entry + 1..) |n, i| {
        if (n.scope != scope) break;
        if (same(n.text, "rts")) {
            returns += 1;
            exit = i;
        }
    }
    const last = exit orelse return false;
    return returns == 1 and last > entry + 1 and same(graph.nodes.items[last - 1].text, "tya") and (last + 1 == graph.nodes.items.len or graph.nodes.items[last + 1].scope != scope);
}

fn inClosure(shape: recurrence.Shape, owner: []const u8, root: []const u8) bool {
    if (same(owner, root)) return true;
    for (shape.helpers[0..shape.helper_count]) |name| if (same(name.?, owner)) return true;
    return false;
}

fn balancedSpills(a: std.mem.Allocator, graph: layout.Analysis, first: usize, end: usize) !bool {
    const levels = try a.alloc(u8, end - first + 1);
    defer a.free(levels);
    levels[0] = 0;
    for (graph.nodes.items[first..end], 0..) |node, j| {
        var depth = levels[j];
        if (machine.Instruction.parse(node.text)) |inst| {
            if (inst.op == .pha) {
                if (depth == 16) return false;
                depth += 1;
            }
            if (inst.op == .pla) {
                if (depth == 0) return false;
                depth -= 1;
            }
        }
        levels[j + 1] = depth;
    }
    if (levels[end - first] != 0) return false;
    for (graph.nodes.items[first..end], first..) |node, i| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (!layout.conditional(inst.op) and inst.op != .jmp) continue;
        if (inst.operand != .direct or inst.operand.direct.offset != 0) return false;
        const target = graph.target(inst.operand.direct.name) orelse return false;
        if (target < first or target >= end or levels[target - first] != levels[i - first + 1]) return false;
    }
    return true;
}
fn ordinaryWindow(a: std.mem.Allocator, graph: layout.Analysis, model: storage.Model, shape: recurrence.Shape, root: []const u8, first: usize, end: usize, depth: usize, steps: *usize, y_preserved: *bool) anyerror!bool {
    if (depth >= 32 or first >= end or !try balancedSpills(a, graph, first, end)) return false;
    const nodes = graph.nodes.items;
    const scope = nodes[first].scope;
    for (nodes[first..end]) |n| {
        steps.* += 1;
        if (steps.* > 16384) return false;
        if (n.zone != .code or n.scope != scope) return false;
        if (layout.label(n.text) != null) continue;
        const inst = machine.Instruction.parse(n.text) orelse return false;
        if (inst.op == .jsr) {
            if (inst.operand != .direct or inst.operand.direct.offset != 0 or !inClosure(shape, inst.operand.direct.name, root) or same(inst.operand.direct.name, root)) return false;
            const entry = graph.target(inst.operand.direct.name) orelse return false;
            const child_scope = nodes[entry].scope;
            var stop = entry + 1;
            while (stop < nodes.len and nodes[stop].scope == child_scope and !same(nodes[stop].text, "rts")) : (stop += 1) {}
            if (stop == nodes.len or nodes[stop].scope != child_scope or (stop + 1 < nodes.len and nodes[stop + 1].scope == child_scope) or !try ordinaryWindow(a, graph, model, shape, root, entry + 1, stop, depth + 1, steps, y_preserved)) return false;
            continue;
        }
        if (layout.conditional(inst.op) or inst.op == .jmp) {
            if (inst.operand != .direct or inst.operand.direct.offset != 0) return false;
            const target = graph.target(inst.operand.direct.name) orelse return false;
            if (target < first or target >= end) return false;
            continue;
        }
        const effect = inst.effects();
        if (effect.writes & machine.y != 0) y_preserved.* = false;
        if (inst.op == .pha or inst.op == .pla) {
            if (inst.operand != .none) return false;
            continue;
        }
        if (effect.barrier or effect.memory == .stack or (effect.reads | effect.writes) & machine.sp != 0) return false;
        switch (inst.operand) {
            .none => {},
            .immediate => |value| {
                if ((machine.integer(value) orelse return false) > 255) return false;
            },
            .direct => |ref| {
                const pos = model.resolve(ref, 1) orelse return false;
                const frame = model.frames.items[pos.frame];
                if (!frame.valid or !frame.ordinary_ram or frame.lower < 0x200 or frame.upper > 0xa000 or !inClosure(shape, frame.owner, root)) return false;
            },
            else => return false,
        }
    }
    return true;
}

fn internalAlias(text: []const u8, program: ast.Program, shape: recurrence.Shape, root: []const u8, actual: []const u8) ?[]const u8 {
    const word = std.mem.startsWith(u8, text, "; zeropage_readonly_parameter_word_alias ");
    if (!word and !std.mem.startsWith(u8, text, "; zeropage_readonly_parameter_alias ")) return null;
    var tokens = std.mem.tokenizeAny(u8, text, " \t");
    _ = tokens.next();
    _ = tokens.next();
    const names = [_][]const u8{ "caller", "owner", "binding", "label", "actual", "width", "read_mask" };
    var fields: [7]?[]const u8 = @splat(null);
    while (tokens.next()) |token| {
        const eq = std.mem.indexOfScalar(u8, token, '=') orelse return null;
        var known = false;
        for (names, 0..) |name, i| if (same(token[0..eq], name)) {
            if (fields[i] != null or eq + 1 == token.len) return null;
            fields[i] = token[eq + 1 ..];
            known = true;
            break;
        };
        if (!known) return null;
    }
    for (fields[0..6]) |value| if (value == null) return null;
    const c = fields[0].?;
    const o = fields[1].?;
    const b = fields[2].?;
    const l = fields[3].?;
    if (!same(fields[4].?, actual) or !same(fields[5].?, "2") or (word != (fields[6] != null))) return null;
    if (fields[6]) |mask| if (!same(mask, "1") and !same(mask, "2") and !same(mask, "3")) return null;
    if (!inClosure(shape, c, root) or !inClosure(shape, o, root) or same(o, root) or l.len != o.len + 1 + b.len or !std.mem.startsWith(u8, l, o) or l[o.len] != '_' or !same(l[o.len + 1 ..], b)) return null;
    const f = program.findFunction(o) orelse return null;
    for (f.params) |param| if (same(param.name, b) and param.ty == .u16) return l;
    return null;
}
fn privateReferences(a: std.mem.Allocator, program: ast.Program, graph: layout.Analysis, model: storage.Model, shape: recurrence.Shape, root: []const u8, begin: usize, end: usize) !bool {
    const allowed = try a.alloc(bool, graph.raw.items.len);
    defer a.free(allowed);
    @memset(allowed, false);
    @memset(allowed[begin..end], true);
    var active = false;
    for (graph.raw.items, 0..) |rawline, i| {
        const text = std.mem.trim(u8, rawline, " \t\r");
        if (storage.sectionOwner(text, "code")) |owner| active = inClosure(shape, owner, root) and !same(owner, root) else if (std.mem.startsWith(u8, text, "; zeropage_section_end ")) active = false;
        if (active) allowed[i] = true;
    }
    // Private helper code, including interior labels, cannot be an entry or
    // address observed by a retained caller outside this closed computation.
    for (graph.nodes.items) |node| {
        const label = layout.label(node.text) orelse continue;
        if (!allowed[node.index]) continue;
        for (graph.raw.items, 0..) |rawline, at| {
            if (allowed[at]) continue;
            const text = std.mem.trim(u8, rawline, " \t\r");
            if (text.len != 0 and text[0] != ';' and layout.tokenPresent(text, label)) return false;
        }
    }
    var labels = model.labels.iterator();
    while (labels.next()) |label| {
        const frame = model.frames.items[label.value_ptr.frame];
        if (same(frame.owner, root) or !inClosure(shape, frame.owner, root)) continue;
        for (graph.raw.items, 0..) |rawline, i| {
            if (allowed[i]) continue;
            const text = std.mem.trim(u8, rawline, " \t\r");
            if (text.len == 0 or !layout.tokenPresent(text, label.key_ptr.*)) continue;
            if (layout.label(text)) |defined| {
                if (same(defined, label.key_ptr.*)) continue;
            }

            if (internalAlias(text, program, shape, root, label.key_ptr.*)) |formal| {
                // A definition is not a value snapshot. Its formal must have
                // no retained physical or metadata consumer outside the closed computation.
                var private = true;
                for (graph.raw.items, 0..) |other, j| {
                    if (allowed[j] or j == i) continue;
                    const use = std.mem.trim(u8, other, " \t\r");
                    if (use.len == 0 or !layout.tokenPresent(use, formal)) continue;
                    if (use[0] != ';' or std.mem.startsWith(u8, use, "; zeropage_private_") or std.mem.startsWith(u8, use, "; zeropage_readonly_parameter_")) private = false;
                }
                if (private) continue;
            }

            if (text[0] != ';' or std.mem.startsWith(u8, text, "; zeropage_private_") or std.mem.startsWith(u8, text, "; zeropage_readonly_parameter_")) return false;
        }
    }
    return true;
}

fn reclaimHelperFrames(a: std.mem.Allocator, program: ast.Program, assembly: []const u8, shape: recurrence.Shape) !?[]u8 {
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    const drop = try a.alloc(bool, graph.raw.items.len);
    defer a.free(drop);
    @memset(drop, false);
    var changed = false;
    for (shape.helpers[0..shape.helper_count]) |maybe_name| {
        const name = maybe_name.?;
        if (graph.target(name) != null) continue;
        const f = program.findFunction(name) orelse return null;
        if (@import("reachability.zig").rootReason(program, f) != null) return null;
        var plan = try frames.planFunction(a, program, f, .static);
        defer plan.deinit(a);
        var first: ?usize = null;
        var last: ?usize = null;
        for (graph.raw.items, 0..) |rawline, i| {
            const text = std.mem.trim(u8, rawline, " \t\r");
            if (storage.sectionOwner(text, "static_frame")) |owner| {
                if (same(owner, name)) {
                    if (first != null) return null;
                    first = i;
                }
            } else if (first != null and last == null and std.mem.startsWith(u8, text, "; zeropage_section_end ")) last = i + 1;
        }
        if (first == null or last == null) continue;
        for (graph.raw.items[first.?..last.?]) |rawline| if (layout.label(std.mem.trim(u8, rawline, " \t\r"))) |label| {
            var found = false;
            for (plan.slots) |slot| {
                const owned = try std.fmt.allocPrint(a, "{s}_{s}", .{ name, slot.name });
                defer a.free(owned);
                if (same(owned, label) and (slot.kind == .param or slot.kind == .local or slot.kind == .compiler_scratch) and slot.size > 0 and slot.size <= 2) {
                    found = true;
                    break;
                }
            }
            if (!found) return null;
        };
        @memset(drop[first.?..last.?], true);
        changed = true;
    }
    if (!changed) return null;
    // Remove a frame only as a closed group. No retained address, real value
    // publication or alias root may still name any physical label it contains.
    for (graph.raw.items, 0..) |rawline, i| {
        if (!drop[i]) continue;
        const label = layout.label(std.mem.trim(u8, rawline, " \t\r")) orelse continue;
        for (graph.raw.items, 0..) |other, j| {
            if (drop[j]) continue;
            const text = std.mem.trim(u8, other, " \t\r");
            if (text.len == 0 or !layout.tokenPresent(text, label)) continue;
            if (text[0] != ';' or std.mem.startsWith(u8, text, "; zeropage_private_") or std.mem.startsWith(u8, text, "; zeropage_readonly_parameter_")) return null;
        }
    }
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    for (graph.raw.items, 0..) |line, i| {
        if (drop[i]) {
            if (storage.sectionOwner(std.mem.trim(u8, line, " \t\r"), "static_frame")) |owner| try out.writer.print("; zeropage_recurrence_frame_elided owner={s} reason=orphan_private_helper\n", .{owner});
            continue;
        }
        try out.writer.print("{s}\n", .{line});
    }
    return try out.toOwnedSlice();
}
fn raw(w: *std.Io.Writer, graph: layout.Analysis, first: usize, last: usize) !void {
    for (graph.raw.items[first..last]) |line| try w.print("{s}\n", .{line});
}
fn body(w: *std.Io.Writer, owner: []const u8, state: []const u8, index: []const u8, count: []const u8, shift: u4, k: u16, preserve_y: bool) !void {
    const prefix = "zeropage_recurrence_";
    const factor = (@as(u16, 1) << shift) + 1;
    try w.print("; zeropage_recurrence_summary owner={s} counter={s} state={s} count={s} multiplier=2 index_factor={d} addend={d} shift_bias={d}\n", .{ owner, index, state, count, factor, k -% factor, k });
    try w.print("; zeropage_recurrence_values_unavailable owner={s} state={s} counter={s} reason=private_closed_recurrence\n", .{ owner, state, index });
    // s[n] = 2^n*(seed+a+b) - a*n - (a+b), modulo 65536.
    if (preserve_y) try w.print("    sty {s}+1\n", .{index});
    try w.print("    clc\n    lda {s}\n    adc #{d}\n    sta {s}\n    lda {s}+1\n    adc #{d}\n    sta {s}+1\n", .{ state, k & 255, state, state, k >> 8, state });
    try w.print("    lda {s}\n    cmp #16\n    bcs " ++ prefix ++ "zero_{s}\n    tay\n" ++ prefix ++ "shift_{s}:\n    asl {s}\n    rol {s}+1\n    dey\n    bne " ++ prefix ++ "shift_{s}\n    jmp " ++ prefix ++ "scaled_{s}\n" ++ prefix ++ "zero_{s}:\n    stx {s}\n    stx {s}+1\n" ++ prefix ++ "scaled_{s}:\n", .{ count, index, index, state, state, index, index, index, state, state, index });
    // The initial zero-X counter definition dominates both paths. Memory
    // shifts keep A=count, and zeroing via X keeps that same actual A value.
    // Preserve count in free Y while deriving the product high byte in X.
    try w.writeAll("    tay\n");
    // a=2^shift+1. Form a*n+k with two independently carried byte adds.
    for (0..8 - shift) |_| try w.writeAll("    lsr\n");
    try w.print("    clc\n    adc #{d}\n    tax\n    tya\n", .{k >> 8});
    for (0..shift) |_| try w.writeAll("    asl\n");
    try w.print("    clc\n    adc {s}\n    bcc " ++ prefix ++ "low_{s}\n    inx\n" ++ prefix ++ "low_{s}:\n    clc\n    adc #{d}\n    bcc " ++ prefix ++ "bias_{s}\n    inx\n" ++ prefix ++ "bias_{s}:\n    sta {s}\n", .{ count, index, index, k & 255, index, index, index });
    // Keep the product high byte in X; the original index high stays zero.
    try w.print("    txa\n    eor #255\n    tax\n    sec\n    lda {s}\n    eor #255\n    adc {s}\n    tay\n    txa\n    adc {s}+1\n    tax\n    tya\n    sta {s}\n    stx {s}+1\n", .{ index, state, state, state, state });
    if (preserve_y) try w.print("    ldy {s}+1\n    lda #0\n    sta {s}+1\n", .{ index, index });
    // Restore original final induction storage and exact normal-loop flags/Y.
    try w.print("    lda {s}\n    sta {s}\n    clv\n    sec\n", .{ count, index });
    try w.print("; zeropage_recurrence_values_available owner={s} state={s} counter={s} width=2 source=actual_ram\n", .{ owner, state, index });
}
// For s'=s+i+b, factor the integer triangular term BEFORE reducing
// modulo65536: odd n gives n*(b+n/2); even n gives(n/2)*(2*b+n-1).
// One8-bit by16-bit product accumulates into the original seed/state. No
// modular division or truncated17-bit numerator is involved. Original state/
// counter intermediates are explicitly unavailable, as for doubling recurrences.
fn linearBody(w: *std.Io.Writer, owner: []const u8, state: []const u8, index: []const u8, count: []const u8, bias: u16, preserve_y: bool) !void {
    const even_bias = bias *% 2 -% 1;
    const prefix = "zeropage_linear_recurrence_";
    try w.print("; zeropage_recurrence_summary owner={s} counter={s} state={s} count={s} multiplier=1 index_factor=1 addend={d}\n", .{ owner, index, state, count, bias });
    try w.print("; zeropage_recurrence_values_unavailable owner={s} state={s} counter={s} reason=private_closed_recurrence\n", .{ owner, state, index });
    if (!preserve_y) {
        // Y is already proved to end as state.low. Use it for the chosen
        // constant high byte so both parity paths share the carry publication.
        try w.print("    lda {s}\n    lsr\n    tax\n    bcc " ++ prefix ++ "even_{s}\n    ldx {s}\n    clc\n    adc #{d}\n    ldy #{d}\n    jmp " ++ prefix ++ "factor_{s}\n", .{ count, index, count, bias & 255, bias >> 8, index });
        try w.print(prefix ++ "even_{s}:\n    lda {s}\n    clc\n    adc #{d}\n    ldy #{d}\n" ++ prefix ++ "factor_{s}:\n    sta {s}\n    tya\n    adc #0\n    sta {s}+1\n", .{ index, count, even_bias & 255, even_bias >> 8, index, index, index });
    } else {
        try w.print("    lda {s}\n    lsr\n    tax\n    bcc " ++ prefix ++ "even_{s}\n    ldx {s}\n    clc\n    adc #{d}\n    sta {s}\n    lda #{d}\n    adc #0\n    sta {s}+1\n    jmp " ++ prefix ++ "product_{s}\n", .{ count, index, count, bias & 255, index, bias >> 8, index, index });
        try w.print(prefix ++ "even_{s}:\n    lda {s}\n    clc\n    adc #{d}\n    sta {s}\n    lda #{d}\n    adc #0\n    sta {s}+1\n", .{ index, count, even_bias & 255, index, even_bias >> 8, index });
    }
    try w.print(prefix ++ "product_{s}:\n    txa\n    lsr\n    tax\n    bcc " ++ prefix ++ "skip_{s}\n    lda {s}\n    clc\n    adc {s}\n    sta {s}\n    lda {s}+1\n    adc {s}+1\n    sta {s}+1\n", .{ index, index, state, index, state, state, index, state });
    try w.print(prefix ++ "skip_{s}:\n    txa\n    beq " ++ prefix ++ "done_{s}\n    asl {s}\n    rol {s}+1\n    jmp " ++ prefix ++ "product_{s}\n" ++ prefix ++ "done_{s}:\n    stx {s}+1\n", .{ index, index, index, index, index, index, index });
    if (!preserve_y) try w.print("    ldy {s}\n", .{state});
    // Last iteration ends with A=count, X=state.high, Z/C=1,N/V=0.
    // Restore that actual loop-exit state before the original word-return
    // loads, and restore both original counter bytes (X is zero here).
    try w.print("    ldx {s}+1\n    lda {s}\n    sta {s}\n    clv\n    cmp {s}\n", .{ state, count, index, count });
    try w.print("; zeropage_recurrence_values_available owner={s} state={s} counter={s} width=2 source=actual_ram\n", .{ owner, state, index });
}

/// Emit the existing proved closed recipe into consumer-owned ordinary words.
/// The caller proves nonzero count, zero initial X/index, full storage/source
/// identities, binary mode, aliases and the required continuation state.
/// No new interface pruning or frame reclamation occurs through this API.
pub fn writeProvedSummary(w: *std.Io.Writer, owner: []const u8, state: []const u8, index: []const u8, count: []const u8, update: recurrence.Form, preserve_y: bool) !bool {
    if (update.state == 1 and update.index == 1) {
        try linearBody(w, owner, state, index, count, update.constant, preserve_y);
    } else if (update.state == 2 and update.index >= 3 and update.index <= 129 and std.math.isPowerOfTwo(update.index - 1)) {
        const shift: u4 = @intCast(@ctz(update.index - 1));
        try body(w, owner, state, index, count, shift, update.index +% update.constant, preserve_y);
    } else return false;
    return true;
}

pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.stack != null or options.memory.placements.len != 0 or options.abi.default_frame != .static or std.mem.indexOf(u8, assembly, "; inline asm") != null or std.mem.indexOf(u8, assembly, "zeropage_recurrence_summary") != null) return null;
    for (program.functions) |f| if (frames.effectivePolicy(program, f.name) != .static or (f.exported and !same(f.name, "main"))) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete or !try image.permitsPrivateStackRewrite(a, graph, program)) {
        return null;
    }
    for (graph.nodes.items) |n| if (same(n.text, "sed")) return null;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    for (program.functions) |f| {
        const s = (try recurrence.analyze(a, program, f)) orelse continue;
        const linear = s.update.state == 1 and s.update.index == 1;
        if (!linear and (s.update.state != 2 or s.update.index < 3 or s.update.index > 129 or !std.math.isPowerOfTwo(s.update.index - 1))) continue;
        const shift: u4 = if (linear) 0 else @intCast(@ctz(s.update.index - 1));
        const state = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, s.state });
        defer a.free(state);
        const index = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, s.index });
        defer a.free(index);
        const count = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, s.count });
        defer a.free(count);
        var locations: [3]storage.Location = undefined;
        var okay = true;
        for ([_][]const u8{ state, index, count }, [_]u2{ 2, 2, 1 }, 0..) |name, width, j| {
            const p = model.resolveObject(.{ .name = name }, width) orelse {
                okay = false;
                break;
            };
            const frame = model.frames.items[p.frame];
            if (!same(frame.owner, f.name) or !frame.ordinary_ram or frame.lower < 0x200 or frame.upper > 0xa000 or closed.allocation(graph, model, name, p, width) == null) {
                okay = false;
                break;
            }
            for (locations[0..j], ([_]u2{ 2, 2, 1 })[0..j]) |other, w| {
                if (!model.disjoint(p, width, other, w)) okay = false;
            }
            locations[j] = p;
        }
        if (!okay) {
            continue;
        }
        const ns = graph.nodes.items;
        for (ns, 0..) |n, i| {
            const top = layout.label(n.text) orelse continue;
            if (!std.mem.startsWith(u8, top, "while_") or !std.mem.endsWith(u8, top, "_top") or i < 4 or i + 7 >= ns.len) continue;
            if (!same(ns[i - 4].text, "ldx #0") or !same(ns[i - 3].text, "txa") or !direct(ns[i - 2].text, .sta, index, 0) or !direct(ns[i - 1].text, .stx, index, 1)) continue;
            if (!direct(ns[i + 1].text, .lda, index, 0) or !direct(ns[i + 2].text, .cmp, count, 0) or layout.label(ns[i + 3].text) == null) continue;
            const branch = machine.Instruction.parse(ns[i + 4].text) orelse continue;
            if (branch.op != .bcs or branch.operand != .direct or branch.operand.direct.offset != 0) continue;
            const done = graph.target(branch.operand.direct.name) orelse continue;
            if (done <= i + 11 or done + 2 >= ns.len or ns[done].scope != n.scope or layout.label(ns[i + 5].text) == null) continue;
            if (!direct(ns[done - 1].text, .jmp, top, 0) or !same(ns[done - 2].text, "clv") or !direct(ns[done - 3].text, .inc, index, 0) or !direct(ns[done - 4].text, .stx, state, 1) or !direct(ns[done - 5].text, .sta, state, 0) or !direct(ns[done + 1].text, .ldx, state, 1) or !direct(ns[done + 2].text, .lda, state, 0)) continue;
            var audit_steps: usize = 0;
            var y_preserved = true;
            if (!try ordinaryWindow(a, graph, model, s, f.name, i + 6, done - 3, 0, &audit_steps, &y_preserved)) continue;
            if (!y_preserved and !returnLowInY(graph, program, ns[done - 6].text)) continue;
            const begin = ns[i + 5].index + 1;
            const end = ns[done].index;
            if (!try privateReferences(a, program, graph, model, s, f.name, begin, end)) continue;
            // No foreign entry/address may refer to a discarded internal label.
            var sealed = true;
            const body_label = layout.label(ns[i + 5].text).?;
            for (graph.raw.items, 0..) |line, at| {
                const text = std.mem.trim(u8, line, " \t\r");
                if (at >= n.index and at < end) continue;
                if (text.len != 0 and text[0] != ';' and (layout.tokenPresent(text, top) or layout.tokenPresent(text, body_label))) sealed = false;
            }

            for (ns[i + 6 .. done]) |inside| if (layout.label(inside.text)) |label| {
                for (graph.raw.items, 0..) |line, at| {
                    if ((at < begin or at >= end) and line.len != 0 and line[0] != ';' and layout.tokenPresent(line, label)) sealed = false;
                }
            };
            if (!sealed) {
                continue;
            }
            var fragment: std.Io.Writer.Allocating = .init(a);
            defer fragment.deinit();
            if (linear) try linearBody(&fragment.writer, f.name, state, index, count, s.update.constant, y_preserved) else try body(&fragment.writer, f.name, state, index, count, shift, s.update.index +% s.update.constant, y_preserved);
            // Bound code growth explicitly; the actual linked size is measured too.
            var out: std.Io.Writer.Allocating = .init(a);
            defer out.deinit();
            try raw(&out.writer, graph, 0, begin);
            try out.writer.writeAll(fragment.written());
            try raw(&out.writer, graph, end, graph.raw.items.len);
            var candidate = try out.toOwnedSlice();
            errdefer a.free(candidate);
            if (try pruning.rewrite(a, program, candidate)) |pruned| {
                a.free(candidate);
                candidate = pruned;
            }
            if (try reclaimHelperFrames(a, program, candidate, s)) |reclaimed| {
                a.free(candidate);
                candidate = reclaimed;
            }
            var final = try layout.parseForSize(a, candidate);
            defer final.deinit(a);
            const before_upper = (try image.residentLayoutUpperBound(a, assembly)) orelse {
                a.free(candidate);
                continue;
            };
            const upper = (try image.residentLayoutUpperBound(a, candidate)) orelse {
                a.free(candidate);
                continue;
            };
            if (upper > before_upper + @as(u32, if (linear) 64 else 32)) {
                a.free(candidate);
                continue;
            }
            if (!final.complete or upper > options.image.address_limit or !try image.permitsPrivateStackRewrite(a, final, program)) {
                a.free(candidate);
                continue;
            }
            return candidate;
        }
    }
    return null;
}

// Frozen R211 native inputs isolate machine guards from later pipeline choices.
const parser = @import("../../parser.zig");
const before = struct {
    fn emitProgram(a: std.mem.Allocator, program: ast.Program) ![]u8 {
        const policy = @import("reachability.zig").rootReason(program, program.findFunction("benchmark").?);
        return a.dupe(u8, if (policy != null) @embedFile("testdata/closed_word_recurrence_primary.asm") else @embedFile("testdata/closed_word_recurrence_default.asm"));
    }
};
const pass = struct {
    const rewrite = @import("closed_word_recurrence.zig").rewrite;
};
const ta = std.testing.allocator;
fn input() ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/calls/nested_static.zp64", ta, .limited(1024 * 1024));
}
fn emitted(src: []const u8, want: bool, private_body: bool) !void {
    const p = try parser.parseSource(ta, src);
    defer p.deinit(ta);
    const assembly = try before.emitProgram(ta, p.program);
    defer ta.free(assembly);
    const result = try pass.rewrite(ta, p.program, assembly);
    defer if (result) |s| ta.free(s);
    try std.testing.expectEqual(want, result != null);
    if (result) |s| {
        try std.testing.expect(std.mem.indexOf(u8, s, "zeropage_recurrence_summary") != null);
        try std.testing.expect(std.mem.indexOf(u8, s, "while_0_top:\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, s, "while_0_done:\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, s, "workload_run_state:\n    .word 0\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, s, "workload_run_i:\n    .word 0\n") != null);
        if (private_body) try std.testing.expect(std.mem.indexOf(u8, s, "\nworkload_update:\n") == null);
        const original = p.program.findFunction("workload_update").?;
        try std.testing.expect(original.params[0].ty == .u16);
        try std.testing.expect(original.body[0].var_decl.mutable);
        try std.testing.expectEqual(@as(usize, 2), p.program.zeropage_options.memory.regions.len);
    }
}
test "r212 source guarded recurrence keeps original regions types mutability and stable loop labels" {
    const src = try input();
    defer ta.free(src);
    try emitted(src, true, false);
    const default = try std.mem.replaceOwned(u8, ta, src, "fn benchmark() callconv(.static)", "fn benchmark()");
    defer ta.free(default);
    try emitted(default, true, true);
}
test "r212 recurrence retains public static stack and source image or hardware observers" {
    const source_text = try input();
    defer ta.free(source_text);
    for ([_][2][]const u8{
        .{ "fn workload_run(seed: u16, count: u8) u16", "fn workload_run(seed: u16, count: u8) callconv(.static) u16" },
        .{ "fn workload_mix(word: u16, salt: u16)  u16", "fn workload_mix(word: u16, salt: u16) callconv(.static) u16" },
        .{ "fn workload_mix", "export fn workload_mix" },
        .{ "export fn main() void { benchmark(); }", "export fn main() void { const p:*volatile u8=@ptrFromInt(0x0805);_=p.*;benchmark(); }" },
        .{ "export fn main() void { benchmark(); }", "export fn main() void { const p:*volatile u8=@ptrFromInt(0x0105);_=p.*;benchmark(); }" },
    }) |edit| {
        const src = try std.mem.replaceOwned(u8, ta, source_text, edit[0], edit[1]);
        defer ta.free(src);
        try emitted(src, false, false);
    }
}
test "r212 recurrence retains a legal first class software stack declaration" {
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/calls/nested_stack.zp64", ta, .limited(1024 * 1024));
    defer ta.free(source);
    try emitted(source, false, false);
}
test "r212 recurrence rejects native alternate entries and nonzero initial counters" {
    const src = try input();
    defer ta.free(src);
    const p = try parser.parseSource(ta, src);
    defer p.deinit(ta);
    const asmtext = try before.emitProgram(ta, p.program);
    defer ta.free(asmtext);
    for ([_][2][]const u8{
        .{ "main:\n", "main:\n    jsr while_0_body\n" },
        .{ "main:\n", "main:\n    jsr while_0_top\n" },
        .{ "main:\n", "main:\n    lda workload_update_left\n" },
        .{ "main:\n", "main:\n; zeropage_private_parameter_store caller=main owner=other binding=x label=other_x byte=0 memory=workload_update_left\n" },
        .{ "main:\n", "main:\n; zeropage_private_parameter_store caller=main owner=other binding=x label=other_x byte=0 memory=workload_mix_word\n" },
        .{ "actual=workload_update_left width=2", "actual=workload_update_left width=1" },
        .{ "actual=workload_update_left width=2", "actual=workload_update_left width=2 memory=workload_update_left" },
        .{ "    ldx #0\n    txa\n    sta workload_run_i\n", "    ldx #1\n    txa\n    sta workload_run_i\n" },
    }) |edit| {
        const changed = try std.mem.replaceOwned(u8, ta, asmtext, edit[0], edit[1]);
        defer ta.free(changed);
        const out = try pass.rewrite(ta, p.program, changed);
        defer if (out) |s| ta.free(s);
        try std.testing.expect(out == null);
    }
}

test "r212 recurrence rejects unbalanced spills foreign effects and native private entries" {
    const src = try input();
    defer ta.free(src);
    const p = try parser.parseSource(ta, src);
    defer p.deinit(ta);
    const assembly = try before.emitProgram(ta, p.program);
    defer ta.free(assembly);
    for ([_][]const u8{
        "    pla\n",       "    pha\n",       "    php\n",                      "    sed\n",
        "    lda $d012\n", "    sta $0400\n", "    lda (zeropage_ptr_tmp),y\n", "    pha\n    bcc r212_spill_skip\n    pla\nr212_spill_skip:\n",
    }) |injection| {
        const body_text = try std.mem.concat(ta, u8, &.{ "while_0_body:\n", injection });
        defer ta.free(body_text);
        const changed = try std.mem.replaceOwned(u8, ta, assembly, "while_0_body:\n", body_text);
        defer ta.free(changed);
        const result = try pass.rewrite(ta, p.program, changed);
        defer if (result) |text| ta.free(text);
        try std.testing.expect(result == null);
    }
    // Default-entry policy leaves a real private helper body_text to audit.
    const source = try std.mem.replaceOwned(u8, ta, src, "fn benchmark() callconv(.static)", "fn benchmark()");
    defer ta.free(source);
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const native = try before.emitProgram(ta, parsed.program);
    defer ta.free(native);
    const changed = try std.mem.replaceOwned(u8, ta, native, "main:\n", "main:\n    jsr workload_update\n");
    defer ta.free(changed);
    const result = try pass.rewrite(ta, parsed.program, changed);
    defer if (result) |text| ta.free(text);
    try std.testing.expect(result == null);
}

fn linearFixture(source_path: []const u8, assembly: []const u8) !void {
    const a = std.testing.allocator;
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, source_path, a, .limited(1024 * 1024));
    defer a.free(source);
    const parsed = try @import("../../parser.zig").parseSource(a, source);
    defer parsed.deinit(a);
    const result = (try rewrite(a, parsed.program, assembly)) orelse return error.ExpectedLinearRecurrence;
    defer a.free(result);
    try std.testing.expect(std.mem.indexOf(u8, result, "multiplier=1 index_factor=1 addend=33027") != null);
    try std.testing.expect(std.mem.indexOf(u8, result, "zeropage_recurrence_values_unavailable owner=workload_run") != null);
    try std.testing.expect(std.mem.indexOf(u8, result, "zeropage_recurrence_values_available owner=workload_run") != null);
    try std.testing.expect(std.mem.indexOf(u8, result, "\nwhile_0_top:\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, result, "\nwhile_0_done:\n") != null);
    const run = parsed.program.findFunction("workload_run").?;
    try std.testing.expect(run.params[0].ty == .u16 and run.params[1].ty == .u8 and run.return_type == .u16);
    try std.testing.expect(run.body[0].var_decl.mutable and run.body[0].var_decl.ty.? == .u16);
    try std.testing.expect(run.body[1].var_decl.mutable and run.body[1].var_decl.ty.? == .u16);
    try std.testing.expect((try rewrite(a, parsed.program, result)) == null);
}
test "linear recurrence closes already summarized wrapping word helper families" {
    try linearFixture("examples/benchmarks/calls/leaf_static.zp64", @embedFile("testdata/linear_recurrence_primary.asm"));
    try linearFixture("examples/benchmarks/calls/expression_static.zp64", @embedFile("testdata/linear_recurrence_expression.asm"));
}
test "linear recurrence parity factoring is valid before modular multiplication" {
    for ([_]u16{ 0, 1, 2, 255, 256, 257, 32767, 32768, 33027, 65534, 65535 }) |bias| {
        for (0..256) |raw_count| {
            const count: u16 = @intCast(raw_count);
            const multiplier = if (count & 1 != 0) count else count / 2;
            const factor = if (count & 1 != 0) bias +% (count / 2) else bias *% 2 +% count -% 1;
            const product = multiplier *% factor;
            var expected: u16 = 0;
            for (0..raw_count) |i| expected +%= @as(u16, @intCast(i)) +% bias;
            try std.testing.expectEqual(expected, product);
        }
    }
}

test "linear recurrence keeps original interfaces widths zero trip and effects" {
    const source_text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/calls/leaf_static.zp64", ta, .limited(1024 * 1024));
    defer ta.free(source_text);
    for ([_][2][]const u8{
        .{ "fn workload_run(seed: u16, count: u8) u16", "fn workload_run(seed: u16, count: u8) callconv(.static) u16" },
        .{ "fn workload_step(state: u16, input: u16)  u16", "fn workload_step(state: u16, input: u16) callconv(.static) u16" },
        .{ "fn workload_step", "export fn workload_step" },
        .{ "count: u8) u16", "count: u16) u16" },
        .{ "return state;", "return state + 1;" },
        .{ "return state + adjusted;", "return state * adjusted;" },
        .{ "export fn main() void { benchmark(); }", "export fn main() void { const p:*volatile u8=@ptrFromInt(0x0805);_=p.*;benchmark(); }" },
        .{ "export fn main() void { benchmark(); }", "export fn main() void { const p:*volatile u8=@ptrFromInt(0x0105);_=p.*;benchmark(); }" },
    }) |edit| {
        try std.testing.expect(std.mem.indexOf(u8, source_text, edit[0]) != null);
        const source = try std.mem.replaceOwned(u8, ta, source_text, edit[0], edit[1]);
        defer ta.free(source);
        const parsed = try parser.parseSource(ta, source);
        defer parsed.deinit(ta);
        const result = try rewrite(ta, parsed.program, @embedFile("testdata/linear_recurrence_primary.asm"));
        defer if (result) |s| ta.free(s);
        try std.testing.expect(result == null);
    }
    const stack = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/calls/leaf_stack.zp64", ta, .limited(1024 * 1024));
    defer ta.free(stack);
    const parsed = try parser.parseSource(ta, stack);
    defer parsed.deinit(ta);
    const result = try rewrite(ta, parsed.program, @embedFile("testdata/linear_recurrence_primary.asm"));
    defer if (result) |s| ta.free(s);
    try std.testing.expect(result == null);
}
test "linear recurrence rejects alternate entries native IO spills and Y observers" {
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/calls/leaf_static.zp64", ta, .limited(1024 * 1024));
    defer ta.free(source);
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const assembly = @embedFile("testdata/linear_recurrence_primary.asm");
    for ([_][2][]const u8{
        .{ "main:\n", "main:\n    jsr while_0_body\n" },
        .{ "main:\n", "main:\n    jsr while_0_top\n" },
        .{ "    ldx #0\n    txa\n    sta workload_run_i\n", "    ldx #1\n    txa\n    sta workload_run_i\n" },
        .{ "while_0_body:\n", "while_0_body:\n    lda $d012\n" },
        .{ "while_0_body:\n", "while_0_body:\n    sta $0400\n" },
        .{ "while_0_body:\n", "while_0_body:\n    lda (zeropage_ptr_tmp),y\n" },
        .{ "while_0_body:\n", "while_0_body:\n    sed\n" },
        .{ "while_0_body:\n", "while_0_body:\n    pha\n" },
        .{ "while_0_body:\n", "while_0_body:\n    php\n" },
        .{ "    tya\n; zeropage_inline_end function=workload_step", "    nop\n; zeropage_inline_end function=workload_step" },
    }) |edit| {
        try std.testing.expect(std.mem.indexOf(u8, assembly, edit[0]) != null);
        const changed = try std.mem.replaceOwned(u8, ta, assembly, edit[0], edit[1]);
        defer ta.free(changed);
        const result = try rewrite(ta, parsed.program, changed);
        defer if (result) |s| ta.free(s);
        try std.testing.expect(result == null);
    }
}
