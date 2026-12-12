// Within one straight-line region, turn repeated (FP),Y operations into
// page+slot,Y operations with Y holding the varying low byte of FP.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const frames = @import("frame_layout.zig");
const cfg = @import("cfg_dead_values.zig");
const setup = @import("repeated_stack_setup.zig");
const Context = setup.Context;
const Edits = setup.Edits;
const Line = layout.Line;
const Inst = machine.Instruction;
const Allocator = std.mem.Allocator;

fn same(x: []const u8, y: []const u8) bool {
    return std.mem.eql(u8, x, y);
}

fn literal(inst: Inst) ?u8 {
    if (inst.op != .ldy or inst.operand != .immediate) return null;
    const value = machine.integer(inst.operand.immediate) orelse return null;
    return std.math.cast(u8, value);
}

const Change = struct {
    raw: usize,
    text: ?[]const u8,
};

// Account for both the hardware dummy read on STA and the potential
// extra cycle on a read. No original or replacement access may wrap.
fn slotBase(ctx: Context, first: usize, raw: usize, offset: u8, size: u16) ?u16 {
    const fp = ctx.proof.frame_pointer_bounds[first];
    const access = ctx.proof.access_bounds[raw];
    if (fp != .known or access != .known or !ctx.proof.accesses[raw] or
        !std.meta.eql(fp, ctx.proof.frame_pointer_bounds[raw]) or offset >= size) return null;
    const lo = fp.known.minimum;
    const hi = fp.known.maximum;
    if (lo < ctx.domain.start or @as(u32, hi) + size > ctx.domain.end or
        lo >> 8 != (hi + offset) >> 8 or access.known.minimum != lo + offset or
        access.known.maximum != hi + offset) return null;
    return (lo & 0xff00) + offset;
}

// Try one run beginning at an immediate LDY. The only changed live
// outputs within the run are Y and NZ. No branches, labels, annotations
// or writes to FP can intervene. Keep/restore the last Y setup on exit.
fn run(a: Allocator, ctx: Context, size: u16, ns: []const Line, edits: Edits, q: *cfg.OutputQuery, credit: i32) !?struct { count: usize, saved: i32 } {
    const first = ns[0].index;
    var offset = literal(Inst.parse(ns[0].text) orelse return null) orelse return null;
    var changes: std.ArrayList(Change) = .empty;
    var bytes: i32 = 0;
    var cycles: i32 = -1; // LDY zp replaces LDY immediate.
    var accesses: usize = 0;
    var end: usize = 0;
    var flags_differ = true;
    var y_dead = false;
    for (ns, 0..) |n, i| {
        if (n.index != first + i or n.scope != ns[0].scope or n.runtime or n.zone != .code) break;
        const inst = Inst.parse(n.text) orelse break;
        const effect = inst.effects();
        if (effect.barrier or (flags_differ and effect.reads & machine.nz != 0)) break;
        if (literal(inst) != null or inst.op == .iny or inst.op == .dey) {
            if (literal(inst)) |value| {
                offset = value;
            } else {
                offset = if (inst.op == .iny) offset +% 1 else offset -% 1;
            }
            if (i == 0) {
                try changes.append(a, .{ .raw = n.index, .text = "    ldy zeropage_stack_fp" });
            } else {
                try changes.append(a, .{ .raw = n.index, .text = null });
                bytes += if (inst.op == .ldy) @as(i32, 2) else 1;
                cycles += 2;
            }
            flags_differ = true;
        } else if (inst.operand == .indirect and same(inst.operand.indirect, "(zeropage_stack_fp),y")) {
            switch (inst.op) {
                .lda, .sta, .adc, .sbc, .@"and", .ora, .eor, .cmp => {},
                else => break,
            }
            const base = slotBase(ctx, first, n.index, offset, size) orelse return null;
            // LDA hi / TAX / LDY #lo / LDA lo leaves no consumer of
            // the temporary A. LDX abs,Y also sets the same NZ as TAX.
            const high = inst.op == .lda and i + 3 < ns.len and ns[i + 3].index == n.index + 3 and
                ns[i + 3].scope == n.scope and same(ns[i + 1].text, "tax") and
                literal(Inst.parse(ns[i + 2].text) orelse return null) != null and
                same(ns[i + 3].text, "lda (zeropage_stack_fp),y");
            const op = if (high) "ldx" else @tagName(inst.op);
            try changes.append(a, .{ .raw = n.index, .text = try std.fmt.allocPrint(a, "    {s} ${x:0>4},y", .{ op, base }) });
            bytes -= 1;
            cycles += 1;
            if (high) {
                try changes.append(a, .{ .raw = n.index + 1, .text = null });
                bytes += 1;
                cycles += 2;
            }
            accesses += 1;
            if (effect.writes & machine.nz == machine.nz) flags_differ = false;
        } else {
            if (effect.reads & machine.y != 0 or effect.memory == .write or effect.memory == .read_write) break;
            if (effect.writes & machine.nz == machine.nz) flags_differ = false;
            if (effect.writes & machine.y != 0) {
                y_dead = true;
                end = i + 1;
                break;
            }
        }
        end = i + 1;
    }
    if (accesses < 2 or flags_differ) return null;
    if (!y_dead) {
        const last = &changes.items[changes.items.len - 1];
        if (last.text != null or last.raw == first) return null;
        const tail = ns[last.raw - first];
        if (same(tail.text, "iny") or same(tail.text, "dey")) {
            last.text = try std.fmt.allocPrint(a, "    ldy #${x:0>2}", .{offset});
        } else {
            if (literal(Inst.parse(tail.text) orelse return null) == null) return null;
            _ = changes.pop();
        }
        bytes -= 2;
        cycles -= 2;
    }
    if (cycles <= 0 or credit + bytes < 0) return null;
    for (changes.items) |change| {
        if (change.text) |text| edits.replace[change.raw] = text else q.markRemoved(change.raw);
    }
    return .{ .count = end, .saved = bytes };
}

pub fn collect(a: Allocator, program: ast.Program, ctx: Context, q: *cfg.OutputQuery) !?Edits {
    var edits = try Edits.init(a, q.removed.len);
    edits.indexed = true;
    var found = false;
    for (ctx.code) |f| {
        const function = program.findFunction(f.name) orelse continue;
        if (function.exported or frames.effectivePolicy(program, f.name) != .stack) continue;
        const ns = ctx.graph.nodes.items;
        var i = ctx.graph.target(f.name) orelse continue;
        if (ns[i].index != f.first) continue;
        const frame = try frames.planFunction(a, program, function, .stack);
        var end = i;
        while (end < ns.len and ns[end].index < f.end) end += 1;
        var credit: i32 = 0;
        while (i < end) {
            if (try run(a, ctx, frame.byte_size, ns[i..end], edits, q, credit)) |plan| {
                i += plan.count;
                credit += plan.saved;
                found = true;
            } else i += 1;
        }
    }
    return if (found) edits else null;
}
