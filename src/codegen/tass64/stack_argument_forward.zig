// Forward a caller's local word through its duplicate outgoing argument.
// Keep both frames, the real call, all formal writes and the source markers.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const frames = @import("frame_layout.zig");
const links = @import("saved_frame_links.zig");
const cfg = @import("cfg_dead_values.zig");
const pointers = @import("stack_pointer_proof.zig");
const Context = @import("repeated_stack_setup.zig").Context;
const Text = []const u8;
const Allocator = std.mem.Allocator;

pub const Forward = struct {
    local: [2]usize,
    transfer: usize,
    high: usize,
    reads: [2]usize,
    argument: u16,
    markers: [2]Text,

    pub fn replacement(self: Forward, a: Allocator, raw: usize) !?Text {
        if (raw == self.high) return try std.fmt.allocPrint(a, "    stx ${x:0>4}", .{self.argument + 1});
        for (self.reads, 0..) |read, k| if (raw == read) return try std.fmt.allocPrint(a, "    adc ${x:0>4}", .{self.argument + k});
        return null;
    }
    pub fn access(self: Forward, raw: usize) ?u16 {
        for (self.reads, 0..) |read, k| if (raw == read) return self.argument + @as(u16, @intCast(k));
        return null;
    }
};

pub fn address(n: layout.Line, op: machine.Op) ?u16 {
    const inst = machine.Instruction.parse(n.text) orelse return null;
    if (inst.op != op or inst.operand != .address or inst.operand.address >= 65535) return null;
    return @intCast(inst.operand.address);
}

pub fn unused(graph: layout.Analysis, at: usize) bool {
    const label = layout.label(graph.nodes.items[at].text) orelse return false;
    for (graph.nodes.items, 0..) |node, i| if (i != at and layout.tokenPresent(node.text, label)) return false;
    return true;
}

// Exclude every other use of the old word and every other definition of
// the child argument, including indirect accesses in other frame lifetimes.
fn isolated(ctx: Context, plan: Forward, local: u16, low: usize) bool {
    for (ctx.graph.nodes.items) |node| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        const mem = inst.effects().memory;
        if (mem == .none or mem == .stack or inst.operand == .none or inst.operand == .immediate) continue;
        if (inst.operand == .direct) {
            if (ctx.model.resolve(inst.operand.direct, 1)) |loc| {
                const obj = ctx.model.frames.items[loc.frame];
                if (obj.valid and obj.ordinary_ram and obj.lower >= 0x200 and obj.upper <= 0xa000) continue;
            }
        }
        const bound = if (inst.operand == .address) pointers.PointerBounds{ .known = .{ .minimum = inst.operand.address, .maximum = inst.operand.address } } else ctx.proof.access_bounds[node.index];
        if (bound != .known) return false;
        const b = bound.known;
        if (b.minimum <= local + 1 and b.maximum >= local and node.index != plan.local[0] and node.index != plan.local[1] and plan.access(node.index) == null) return false;
        if (mem != .read and b.minimum <= plan.argument + 1 and b.maximum >= plan.argument and node.index != low and node.index != plan.high) return false;
    }
    return true;
}

pub fn find(a: Allocator, p: ast.Program, ctx: Context, query: *cfg.OutputQuery, at: usize) !?Forward {
    const ns = ctx.graph.nodes.items;
    if (at < 3 or at + 4 >= ns.len or !links.guard(ns[at].text)) return null;
    const local = address(ns[at - 3], .sta) orelse return null;
    const arg = address(ns[at + 1], .sta) orelse return null;
    if (local < ctx.domain.start or arg < ctx.domain.start or @as(u32, arg) + 2 > ctx.domain.end or
        address(ns[at - 2], .stx) != local + 1 or !std.mem.eql(u8, ns[at + 2].text, "txa") or address(ns[at + 3], .sta) != arg + 1) return null;
    if (!unused(ctx.graph, at - 1) or !unused(ctx.graph, at)) return null;
    const first = ns[at - 3].index;
    const high = ns[at + 3].index;
    if (high != first + 6 or !try query.deadAfterLine(high, machine.a | machine.nz)) return null;
    const owner = for (ctx.code) |f| {
        if (first > f.first and high < f.end) break f;
    } else return null;
    const caller = p.findFunction(owner.name) orelse return null;
    if (caller.exported or frames.effectivePolicy(p, caller.name) != .stack) return null;
    const fp = links.singleton(ctx.proof.frame_pointer_bounds[first]) orelse return null;
    const sp = links.singleton(ctx.proof.stack_pointer_bounds[first]) orelse return null;
    const frame = try frames.planFunction(a, p, caller, .stack);
    if (fp < ctx.domain.start or @as(u32, fp) + frame.byte_size != sp or @as(u32, sp) + 2 != arg) return null;
    const slot = for (frame.slots) |s| {
        if (s.kind == .local and s.size == 2 and (s.ty == .u16 or s.ty == .i16) and @as(u32, fp) + s.offset == local and @as(u32, local) + 2 <= sp) break s;
    } else return null;
    var plan = Forward{ .local = .{ first, first + 1 }, .transfer = high - 1, .high = high, .reads = undefined, .argument = arg, .markers = undefined };
    for (0..2) |k| plan.markers[k] = try std.fmt.allocPrint(a, "    ; zeropage_private_arena_store owner={s} binding={s} offset={d} width=2 fp={d} byte={d} register={c}", .{ owner.name, slot.name, slot.offset, fp, k, @as(u8, if (k == 0) 'a' else 'x') });

    // A single straight-line region must dominate both new reads. The
    // callee may branch, but cannot change either word or enter the region.
    var called = false;
    var reads: u16 = 0;
    for (ns[at + 4 ..]) |node| {
        if (node.index >= owner.end or node.scope != ns[at].scope) return null;
        const inst = machine.Instruction.parse(node.text) orelse return null;
        if (inst.op == .jsr) {
            if (called or inst.operand != .direct or inst.operand.direct.offset != 0) return null;
            const name = inst.operand.direct.name;
            const child = p.findFunction(name) orelse return null;
            if (child.exported or frames.effectivePolicy(p, name) != .stack or !links.calls(p, caller.body, name)) return null;
            const child_frame = try frames.planFunction(a, p, child, .stack);
            if (child_frame.slots.len == 0) return null;
            const param = child_frame.slots[0];
            if (param.offset != 0 or param.size != 2 or param.kind != .param or !std.meta.eql(param.ty, slot.ty)) return null;
            const top = @as(u32, arg) + child_frame.byte_size;
            if (top > ctx.domain.end or links.singleton(ctx.proof.frame_pointer_bounds[node.index]) != arg or
                (links.singleton(ctx.proof.stack_pointer_bounds[node.index]) orelse return null) != top) return null;
            called = true;
        } else if (inst.effects().barrier or layout.conditional(inst.op) or inst.op == .jmp or inst.op == .rts) return null;
        if (called and address(node, .adc) == local + reads) {
            if (links.singleton(ctx.proof.frame_pointer_bounds[node.index]) != fp or links.singleton(ctx.proof.stack_pointer_bounds[node.index]) != sp) return null;
            plan.reads[reads] = node.index;
            reads += 1;
            if (reads == 2) break;
        }
    }
    if (reads != 2) return null;
    for (query.analysis.nodes.items[first .. plan.reads[1] + 1]) |n| if (n.boundary) return null;
    if (!isolated(ctx, plan, local, ns[at + 1].index)) return null;
    return plan;
}
