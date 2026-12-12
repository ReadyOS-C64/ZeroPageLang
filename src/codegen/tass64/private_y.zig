// Borrow Y across a high-byte operation, or drop an unused software-frame
// restore. Both require a closed image and demand at every continuation.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const cfg = @import("cfg_dead_values.zig");
const image = @import("word_loop_layout.zig");
const Context = @import("loop_register_carry.zig").Context;
const Demand = @import("private_return_demand.zig").Demand;
const Inst = machine.Instruction;
const Text = []const u8;

fn same(a: Text, b: Text) bool {
    return std.mem.eql(u8, a, b);
}

fn spill(ctx: Context, owner: Text, i: usize) bool {
    const ns = ctx.graph.nodes.items;
    if (i + 5 >= ns.len) return false;
    const w = ns[i..][0..6];
    for (w, 0..) |n, j| {
        if (n.index != w[0].index + j or n.scope != w[0].scope or n.runtime or n.zone != .code) return false;
    }
    // TXA replaces N/Z before use. TYA restores A and N/Z exactly as
    // PLA would. Neither transfer changes carry or decimal mode.
    if (!same(w[1].text, "txa") or !same(w[3].text, "tax") or
        !same(w[4].text, "pla") or !same(w[5].text, "rts")) return false;
    const high = Inst.parse(w[2].text) orelse return false;
    if (high.op != .adc and high.op != .sbc) return false;
    const loc = ctx.owned(high) orelse return false;
    return high.operand.direct.offset == 1 and same(ctx.model.frames.items[loc.frame].owner, owner);
}

pub fn rewrite(allocator: std.mem.Allocator, p: ast.Program, text: Text) !?[]u8 {
    if (!image.privateProgram(p) or std.mem.indexOf(u8, text, "    jsr ") == null or
        (std.mem.indexOf(u8, text, "    pha\n    txa\n") == null and
            (p.zeropage_options.stack == null or std.mem.indexOf(u8, text, "    ldy #$") == null))) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try Context.buildForMode(a, p, text, true) orelse return null;
    if (!image.movable(ctx)) return null;
    const ns = ctx.graph.nodes.items;
    const lines = ctx.graph.raw.items;
    const functions = try @import("loop_invariants.zig").collectFunctions(a, lines);
    var demand = try Demand.initPrivateY(a, p, text);
    const edits = try a.alloc(?Text, lines.len);
    @memset(edits, null);
    var changed = false;
    for (functions.items) |f| {
        for (lines[f.first..f.end]) |line| {
            const note = std.mem.trim(u8, line, " \t\r");
            if (std.mem.startsWith(u8, note, ";") and !cfg.sourceNoteKnown(note)) return null;
        }
        const owner = p.findFunction(f.name) orelse return null;
        if (owner.return_type != .u16 and owner.return_type != .i16) continue;
        var i = ctx.graph.target(f.name) orelse return null;
        if (ns[i].index != f.first) return null;
        while (i < ns.len and ns[i].index < f.end) : (i += 1) {
            const n = ns[i];
            if (n.zone != .code or n.runtime) continue;
            if (same(n.text, "pha") and spill(ctx, f.name, i) and demand.deadAcrossCalls(n.index + 4, machine.y)) {
                edits[n.index] = "    tay";
                edits[n.index + 4] = "    tya";
                changed = true;
            }
            if (ctx.stack == null or !std.mem.startsWith(u8, n.text, "ldy #$")) continue;
            const load = Inst.parse(n.text) orelse continue;
            if (load.operand != .immediate or machine.integer(load.operand.immediate) == null) continue;
            if (!demand.deadAcrossCalls(n.index, machine.y | machine.nz)) continue;
            demand.markRemoved(n.index);
            edits[n.index] = "";
            changed = true;
        }
    }
    if (!changed) return null;
    const original = try a.alloc(usize, lines.len);
    var count: usize = 0;
    var out: std.Io.Writer.Allocating = .init(a);
    for (lines, 0..) |line, raw| {
        if (edits[raw]) |edit| if (edit.len == 0) continue;
        if (count != 0) try out.writer.writeByte('\n');
        try out.writer.writeAll(edits[raw] orelse line);
        original[count] = raw;
        count += 1;
    }
    if (count == lines.len) return try allocator.dupe(u8, out.written());
    const final = try image.verifyShortening(a, p, ctx, out.written(), original[0..count]) orelse return null;
    return try allocator.dupe(u8, final.text);
}
