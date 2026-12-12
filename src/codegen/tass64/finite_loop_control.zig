const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const formals = @import("loop_formal_invariants.zig");
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
pub fn direct(n: layout.Line, op: machine.Op, name: []const u8, offset: i32) bool {
    const i = machine.Instruction.parse(n.text) orelse return false;
    if (i.op != op or i.operand != .direct or !same(i.operand.direct.name, name) or i.operand.direct.offset != offset) return false;
    const split = std.mem.indexOfAny(u8, n.text, " \t") orelse return false;
    const actual = trim(n.text[split..]);
    return if (offset == 0) same(actual, name) else offset == 1 and std.mem.startsWith(u8, actual, name) and same(actual[name.len..], "+1");
}
pub fn immediate(n: layout.Line, op: machine.Op, value: u32) bool {
    const i = machine.Instruction.parse(n.text) orelse return false;
    const split = std.mem.indexOfAny(u8, n.text, " \t") orelse return false;
    const actual = trim(n.text[split..]);
    return i.op == op and i.operand == .immediate and actual.len > 1 and actual[0] == '#' and machine.integer(actual[1..]) == value;
}
/// Fixed-extent consumers must exclude assembler-expanded long branches:
/// shrinking such a displacement can otherwise remove extra encoded bytes.
pub fn branchesFit(graph: layout.Analysis) bool {
    if (!graph.complete) return false;
    for (graph.nodes.items, 0..) |node, i| {
        const op = machine.Instruction.parse(node.text) orelse continue;
        if (!layout.conditional(op.op)) continue;
        if (op.operand != .direct) return false;
        const to = graph.target(op.operand.direct.name) orelse return false;
        const width = graph.maxBytes(if (to > i) i + 1 else to, if (to > i) to else i + 1) orelse return false;
        if (width > (if (to > i) @as(usize, 127) else 128)) return false;
    }
    return true;
}
pub const Plan = struct {
    top: usize,
    body: usize,
    next: usize,
    done: usize,
    zero_start: usize,
    zero_end: usize,
    counter: []const u8,
    capture: []const u8,
    counter_loc: storage.Location,
    capture_loc: storage.Location,
    count: u8,
};
/// Shared source-bound positive counted-loop control certificate. The sole
/// backedge is the exact INC/JMP latch; initialization dominates all entries,
/// body control stays forward and cannot escape/bypass the trip guard. Memory
/// effects, counter/capture preservation, mandatory work and aliases remain
/// consumer obligations. Allocate names in the consumer's short-lived arena.
pub fn match(a: std.mem.Allocator, ctx: regions.Context, graph: layout.Analysis, owner: []const u8, loop: ast.ForStmt) !?Plan {
    if (!graph.complete or loop.source != .range or loop.source.range != .int or loop.source.range.int == 0 or loop.source.range.int > 255 or loop.item_name == null) return null;
    const ns = graph.nodes.items;
    const top_name = try std.fmt.allocPrint(a, "for_{d}_top", .{loop.id});
    const body_name = try std.fmt.allocPrint(a, "for_{d}_body", .{loop.id});
    const next_name = try std.fmt.allocPrint(a, "for_{d}_next", .{loop.id});
    const done_name = try std.fmt.allocPrint(a, "for_{d}_done", .{loop.id});
    const top = graph.target(top_name) orelse return null;
    const body = graph.target(body_name) orelse return null;
    const next = graph.target(next_name) orelse return null;
    const done = graph.target(done_name) orelse return null;
    if (top < 3 or body <= top or next <= body or done != next + 3) return null;
    const count: u8 = @intCast(loop.source.range.int);
    const counter_op = machine.Instruction.parse(ns[top + 1].text) orelse return null;
    if (counter_op.op != .lda or counter_op.operand != .direct or counter_op.operand.direct.offset != 0) return null;
    const counter = counter_op.operand.direct.name;
    const counter_loc = ctx.model.resolveObject(.{ .name = counter }, 2) orelse return null;
    const capture = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, loop.item_name.? });
    const capture_loc = ctx.model.resolveObject(.{ .name = capture }, 2) orelse return null;
    if (!ctx.model.disjoint(counter_loc, 2, capture_loc, 2)) return null;
    if (!direct(ns[top + 1], .lda, counter, 0) or !immediate(ns[top + 2], .cmp, count) or !direct(ns[body + 1], .sta, capture, 0) or !direct(ns[next + 1], .inc, counter, 0) or !direct(ns[next + 2], .jmp, top_name, 0) or !same(ctx.model.frames.items[counter_loc.frame].owner, owner) or !same(ctx.model.frames.items[capture_loc.frame].owner, owner) or !formals.protectedOrigins(ctx, counter_loc) or !formals.protectedOrigins(ctx, capture_loc)) return null;
    if (!((body == top + 4 and direct(ns[top + 3], .bcs, done_name, 0)) or (body == top + 5 and direct(ns[top + 3], .bcc, body_name, 0) and direct(ns[top + 4], .jmp, done_name, 0)))) return null;
    var zero: ?usize = null;
    var zero_end: usize = 0;
    var z = top;
    while (z > 0 and top - z < 256) {
        z -= 1;
        if (!immediate(ns[z], .lda, 0)) continue;
        var at = z + 1;
        var low = false;
        var high = false;
        while (at < top) {
            const op = machine.Instruction.parse(ns[at].text) orelse break;
            if (op.op != .sta or op.operand != .direct) break;
            if (direct(ns[at], .sta, counter, 0)) low = true;
            if (direct(ns[at], .sta, counter, 1)) high = true;
            at += 1;
        }
        if (low and high) {
            zero = z;
            zero_end = at;
            break;
        }
    }
    const zero_start = zero orelse return null;
    for (ns, 0..) |node, from| {
        const op = machine.Instruction.parse(node.text) orelse continue;
        if (from >= zero_end and from < top and (op.op == .jsr or op.op == .rts)) return null;
        if (from > body and from < next and op.op == .rts) return null;
        if (op.op != .jmp and op.op != .jsr and !layout.conditional(op.op)) continue;
        if (op.operand != .direct or op.operand.direct.offset != 0) return null;
        if (op.op == .jsr) continue;
        const to = graph.target(op.operand.direct.name) orelse return null;
        if ((to > zero_start and to < zero_end) or (to >= zero_end and to <= top and (from < zero_start or from >= top) and !(from == next + 2 and to == top)) or (to >= body and to < done and (from < top or from >= done)) or (to <= from and !(from == next + 2 and to == top)) or (from > body and from < next and to >= done) or (from >= zero_end and from < top and (to < zero_end or to > top))) return null;
    }
    return .{ .top = top, .body = body, .next = next, .done = done, .zero_start = zero_start, .zero_end = zero_end, .counter = counter, .capture = capture, .counter_loc = counter_loc, .capture_loc = capture_loc, .count = count };
}
