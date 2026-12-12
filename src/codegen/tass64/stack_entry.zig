// Meet the argument value and its NZ flags over all incoming calls to a
// private stack function. The physical ABI and all formal stores stay intact.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const frames = @import("frame_layout.zig");
const links = @import("saved_frame_links.zig");
const cfg = @import("cfg_dead_values.zig");
const Context = @import("repeated_stack_setup.zig").Context;
const Function = @import("loop_invariants.zig").Function;

fn zeroX(line: layout.Line) bool {
    const inst = machine.Instruction.parse(line.text) orelse return false;
    return inst.op == .ldx and inst.operand == .immediate and machine.integer(inst.operand.immediate) == 0;
}

fn address(line: layout.Line, op: machine.Op) ?u16 {
    const inst = machine.Instruction.parse(line.text) orelse return null;
    if (inst.op != op or inst.operand != .address) return null;
    return std.math.cast(u16, inst.operand.address);
}

const Input = struct {
    fp: u16,
    top: u16,
    slot: u16,
    word: bool,

    fn matches(self: Input, ctx: Context, raw: usize) bool {
        return links.singleton(ctx.proof.frame_pointer_bounds[raw]) == self.fp and
            links.singleton(ctx.proof.stack_pointer_bounds[raw]) == self.top;
    }

    fn supplied(self: Input, p: ast.Program, ctx: Context, i: usize, name: []const u8) bool {
        const ns = ctx.graph.nodes.items;
        const call = ns[i];
        const width: usize = if (self.word) 4 else 2;
        if (i < width or call.zone != .code or call.runtime or !self.matches(ctx, call.index)) return false;
        const jsr = machine.Instruction.parse(call.text) orelse return false;
        if (jsr.op != .jsr or jsr.operand != .direct or jsr.operand.direct.offset != 0 or
            !std.mem.eql(u8, jsr.operand.direct.name, name)) return false;
        // LDA establishes both A and NZ. STA, STX and JSR preserve them.
        // Require one contiguous packet, including the optional high byte.
        const packet = ns[i - width .. i];
        if (packet[0].index + width != call.index or packet[0].scope != call.scope) return false;
        if (self.word and (!zeroX(packet[0]) or address(packet[3], .stx) != self.slot + 1)) return false;
        const low: usize = @intFromBool(self.word);
        const load = machine.Instruction.parse(packet[low].text) orelse return false;
        if (load.op != .lda or address(packet[low + 1], .sta) != self.slot) return false;
        for (ctx.code) |owner| {
            if (packet[0].index < owner.first or call.index >= owner.end) continue;
            const caller = p.findFunction(owner.name) orelse return false;
            return links.calls(p, caller.body, name);
        }
        return false;
    }
};

pub fn mark(a: std.mem.Allocator, p: ast.Program, ctx: Context, q: *cfg.OutputQuery, f: Function) !bool {
    const func = p.findFunction(f.name) orelse return false;
    if (func.exported or std.mem.eql(u8, f.name, "main") or frames.effectivePolicy(p, f.name) != .stack) return false;
    const ns = ctx.graph.nodes.items;
    const entry = ctx.graph.target(f.name) orelse return false;
    if (entry == 0 or entry + 2 >= ns.len or ns[entry].index != f.first or
        !std.mem.eql(u8, ns[entry - 1].text, "rts")) return false;
    const word = zeroX(ns[entry + 1]);
    const load = entry + 1 + @as(usize, @intFromBool(word));
    const slot = address(ns[load], .lda) orelse return false;
    if (ns[load].index >= f.end or ns[load].index != f.first + (load - entry)) return false;
    const fp = links.singleton(ctx.proof.frame_pointer_bounds[ns[load].index]) orelse return false;
    const frame = try frames.planFunction(a, p, func, .stack);
    const top = @as(u32, fp) + frame.byte_size;
    if (fp < ctx.domain.start or top > ctx.domain.end) return false;
    for (frame.slots) |s| {
        if (s.kind == .param and s.size == @as(u16, if (word) 2 else 1) and fp + s.offset == slot) break;
    } else return false;
    const input = Input{ .fp = fp, .top = @intCast(top), .slot = slot, .word = word };
    for (ns[entry + 1 .. load + 1]) |line| {
        if (line.zone != .code or line.runtime or !input.matches(ctx, line.index) or q.analysis.nodes.items[line.index].boundary) return false;
    }
    var found = false;
    for (ns, 0..) |line, i| {
        if (i == entry or !layout.tokenPresent(line.text, f.name)) continue;
        if (!input.supplied(p, ctx, i, f.name)) return false;
        found = true;
    }
    if (!found) return false;
    for (ns[entry + 1 .. load + 1]) |line| q.markRemoved(line.index);
    return true;
}
