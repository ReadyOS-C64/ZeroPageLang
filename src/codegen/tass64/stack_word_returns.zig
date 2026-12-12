// Keep the A/X result of a real JSR while publishing the first word of
// the next stack frame. Neither the local stores nor the formal stores move.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const frames = @import("frame_layout.zig");
const links = @import("saved_frame_links.zig");
const cfg = @import("cfg_dead_values.zig");
const Context = @import("repeated_stack_setup.zig").Context;
const address = @import("stack_argument_forward.zig").address;
const unused = @import("stack_argument_forward.zig").unused;
const Allocator = std.mem.Allocator;
const Text = []const u8;
const Line = layout.Line;
const Inst = machine.Instruction;

pub const Edits = struct {
    replace: []?Text,
    restore_y: []?Text,

    pub fn init(a: Allocator, len: usize) !Edits {
        const edits = Edits{ .replace = try a.alloc(?Text, len), .restore_y = try a.alloc(?Text, len) };
        @memset(edits.replace, null);
        @memset(edits.restore_y, null);
        return edits;
    }
};

fn same(x: Text, y: Text) bool {
    return std.mem.eql(u8, x, y);
}

fn word(ty: ast.Type) bool {
    return ty == .u16 or ty == .i16;
}

fn callee(p: ast.Program, ctx: Context, caller: ast.Function, line: Line) ?ast.Function {
    const inst = Inst.parse(line.text) orelse return null;
    if (inst.op != .jsr or inst.operand != .direct or inst.operand.direct.offset != 0) return null;
    const name = inst.operand.direct.name;
    const target = p.findFunction(name) orelse return null;
    if (target.exported or frames.effectivePolicy(p, name) != .stack or !links.calls(p, caller.body, name)) return null;
    const entry = ctx.graph.nodes.items[ctx.graph.target(name) orelse return null].index;
    for (ctx.code) |f| if (entry == f.first and same(f.name, name)) return target;
    return null;
}

fn matchesFrame(a: Allocator, p: ast.Program, ctx: Context, f: ast.Function, raw: usize, base: u16) !bool {
    const frame = try frames.planFunction(a, p, f, .stack);
    const top = @as(u32, base) + frame.byte_size;
    return base >= ctx.domain.start and top <= ctx.domain.end and
        links.singleton(ctx.proof.frame_pointer_bounds[raw]) == base and
        links.singleton(ctx.proof.stack_pointer_bounds[raw]) == @as(u16, @intCast(top));
}

// A branch in the remaining argument calculation can skip a carry
// adjustment. It may not leave this call packet or introduce another entry.
fn nextCall(ctx: Context, first: usize, end: usize) ?usize {
    const ns = ctx.graph.nodes.items;
    var limit = first;
    for (ns[first..], first..) |n, i| {
        if (n.index >= end) return null;
        if (layout.label(n.text)) |name| {
            for (ns, 0..) |ref, k| {
                if (k != i and (k < first or k > i) and layout.tokenPresent(ref.text, name)) return null;
            }
            continue;
        }
        const inst = Inst.parse(n.text) orelse return null;
        if (inst.op == .jsr) return if (limit <= i) i else null;
        if (layout.conditional(inst.op)) {
            const to = ctx.graph.target(inst.operand.direct.name) orelse return null;
            if (to <= i) return null;
            limit = @max(limit, to);
        } else if (inst.effects().barrier) return null;
    }
    return null;
}

// The caller's static local must be a full owned RAM word, disjoint from
// both the software arena and its zero-page pointers.
fn storedWord(ctx: Context, owner: Text, part: []const Line) bool {
    if (!ctx.model.ordinaryWordLoad(ctx.graph.raw.items, part[6].text, part[7].text, false)) return false;
    const low = Inst.parse(part[2].text) orelse return false;
    const high = Inst.parse(part[3].text) orelse return false;
    const src = Inst.parse(part[7].text).?.operand.direct;
    if (low.op != .sta or high.op != .stx or low.operand != .direct or high.operand != .direct or
        low.operand.direct.offset != 0 or high.operand.direct.offset != 1 or
        !same(low.operand.direct.name, src.name) or !same(high.operand.direct.name, src.name)) return false;
    const cell = ctx.model.resolveObject(src, 2) orelse return false;
    const frame = ctx.model.frames.items[cell.frame];
    return same(frame.owner, owner) and frame.lower >= 0x200 and frame.upper <= 0xa000;
}

fn mark(a: Allocator, p: ast.Program, ctx: Context, q: *cfg.OutputQuery, edits: Edits, i: usize) !bool {
    const ns = ctx.graph.nodes.items;
    if (i + 10 >= ns.len or ns[i].runtime or ns[i].zone != .code) return false;
    const part = ns[i..][0..10];
    const first = part[0].index;
    if (part[9].index != first + 9 or part[9].scope != part[0].scope) return false;
    const owner = for (ctx.code) |f| {
        if (first > f.first and part[9].index < f.end) break f;
    } else return false;
    const caller = p.findFunction(owner.name) orelse return false;
    const producer = callee(p, ctx, caller, part[0]) orelse return false;
    if (!word(producer.return_type)) return false;
    const base = links.singleton(ctx.proof.frame_pointer_bounds[first]) orelse return false;
    if (!try matchesFrame(a, p, ctx, producer, first, base)) return false;

    const child = links.guard(part[4].text);
    const low = if (child) part[6] else part[8];
    const high = if (child) part[8] else part[9];
    if (address(low, .sta) != base or address(high, if (child) .sta else .stx) != base + 1) return false;
    const next = nextCall(ctx, if (child) i + 9 else i + 10, owner.end) orelse return false;
    const consumer = callee(p, ctx, caller, ns[next]) orelse return false;
    if (consumer.params.len == 0 or !std.meta.eql(consumer.params[0].ty, producer.return_type) or
        !try matchesFrame(a, p, ctx, consumer, ns[next].index, base) or
        !try matchesFrame(a, p, ctx, consumer, low.index, base)) return false;
    for (q.analysis.nodes.items[first..ns[next].index]) |node| if (node.boundary) return false;
    if (child) {
        // A/X were saved before the unused guard labels. The old TXA
        // changed A and NZ, so both must die after the high-byte store.
        if (frames.effectivePolicy(p, caller.name) != .stack or !unused(ctx.graph, i + 3) or !unused(ctx.graph, i + 4)) return false;
        const local = address(part[1], .sta) orelse return false;
        if (local < ctx.domain.start or @as(u32, local) + 4 > base or address(part[2], .stx) != local + 1 or
            address(part[5], .lda) != local or !same(part[7].text, "txa")) return false;
        const frame = try frames.planFunction(a, p, caller, .stack);
        if (base < ctx.domain.start + frame.byte_size + 2) return false;
        const parent = base - frame.byte_size - 2;
        for (frame.slots) |slot| {
            if (slot.kind == .local and slot.size == 2 and parent + slot.offset == local and
                std.meta.eql(slot.ty, producer.return_type)) break;
        } else return false;
        if (!try q.deadAfterLine(high.index, machine.a | machine.nz)) return false;
        q.markRemoved(part[5].index);
        q.markRemoved(part[7].index);
        edits.replace[high.index] = try std.fmt.allocPrint(a, "    stx ${x:0>4}", .{base + 1});
    } else {
        // Use Y to publish SP. Its original literal can be restored after
        // both formal stores. Only NZ then differs from the old reload.
        if (frames.effectivePolicy(p, caller.name) != .static or !storedWord(ctx, owner.name, part)) return false;
        const y = Inst.parse(part[1].text) orelse return false;
        if (y.op != .ldy or y.operand != .immediate or (machine.integer(y.operand.immediate) orelse return false) > 255 or
            !same(part[5].text, "sta zeropage_stack_sp") or !try q.deadAfterLine(high.index, machine.nz)) return false;
        const sp = links.immediate(part[4]) orelse return false;
        q.markRemoved(part[1].index);
        q.markRemoved(part[6].index);
        q.markRemoved(part[7].index);
        edits.replace[part[4].index] = try std.fmt.allocPrint(a, "    ldy #${x:0>2}", .{sp});
        edits.replace[part[5].index] = "    sty zeropage_stack_sp";
        edits.restore_y[high.index] = ctx.graph.raw.items[part[1].index];
    }
    return true;
}

pub fn collect(a: Allocator, p: ast.Program, ctx: Context, q: *cfg.OutputQuery) !?Edits {
    const edits = try Edits.init(a, q.removed.len);
    var found = false;
    for (ctx.graph.nodes.items, 0..) |n, i| {
        if (!std.mem.startsWith(u8, n.text, "jsr ")) continue;
        if (try mark(a, p, ctx, q, edits, i)) found = true;
    }
    return if (found) edits else null;
}
