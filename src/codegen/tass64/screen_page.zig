// Bias the high byte of a private display recurrence in X. Run only
// after rotation, narrow mask publication and closed display scheduling.
// The unchanged Y=0 stores preserve even the NMOS pre-write read address.
const std = @import("std");
const ast = @import("../../ast.zig");
const placement = @import("constant_placement.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const Plan = @import("rotated_loop.zig").Plan;
const Text = []const u8;
const Allocator = std.mem.Allocator;
const fmt = std.fmt.allocPrint;
fn same(x: Text, y: Text) bool {
    return std.mem.eql(u8, x, y);
}

// The placement domain encloses every source subscript in units of
// two bytes. Rebind the actual immutable step table to the monotone
// source recurrence and independently bound the seed over all inputs.
fn bounded(a: Allocator, p: ast.Program, text: Text, plan: Plan, index: u32) !bool {
    if (index > 2 * 1023) return false;
    const owner = p.findFunction(plan.owner) orelse return false;
    const ranges = @import("source_integer_ranges.zig");
    for (owner.body, 0..) |stmt, i| {
        if (stmt != .for_stmt) continue;
        const loop = stmt.for_stmt;
        if (loop.source != .range or loop.source.range != .int or loop.body.len != 2 or
            loop.body[0] != .var_decl or loop.body[0].var_decl.init != .call) continue;
        const count = loop.source.range.int;
        const call = loop.body[0].var_decl.init.call;
        const suffix = try fmt(a, "{s}_{s}_{d}_", .{ owner.name, call.target, loop.id });
        if (!same(plan.prefix, try fmt(a, "zeropage_loop_inline_{s}", .{suffix}))) continue;
        if (count < 4 or count > 9 or call.args.len != 2 or call.args[0] != .value or call.args[0].value != .ident) return false;
        const helper = p.findFunction(call.target) orelse return false;
        const recurrence = @import("selector_word_add.zig").recurrenceProjection(helper, @intCast(count)) orelse return false;
        const seed = for (owner.body[0..i]) |s| {
            if (s == .var_decl and same(s.var_decl.name, call.args[0].value.ident)) break s.var_decl;
        } else return false;
        if (seed.mutable or seed.init != .call or seed.init.call.args.len != 1) return false;
        const f = p.findFunction(seed.init.call.target) orelse return false;
        if (f.params.len != 1 or f.params[0].ty != .u8 or f.return_type != .u16) return false;
        const span = try ranges.analyze(a, p, f.name, &.{.{ .minimum = 0, .maximum = 255 }}) orelse return false;
        const last = @as(u32, span.result.maximum) + recurrence.offsets[count - 1];
        if (last * 2 > index) return false;
        var table: std.Io.Writer.Allocating = .init(a);
        try table.writer.print("zeropage_loop_step_{s}steps:\n    .byte 0", .{suffix});
        for (recurrence.steps[0 .. count - 1]) |step| try table.writer.print(",{d}", .{step});
        try table.writer.writeByte('\n');
        return std.mem.count(u8, text, table.written()) == 1;
    }
    return false;
}

pub fn rewrite(a: Allocator, p: ast.Program, text: Text, index: u32, plan: Plan) !?Text {
    if (!try bounded(a, p, text, plan, index) or std.mem.count(u8, text, plan.replacement) != 1) return null;
    const prefix = plan.prefix;
    const screen = try fmt(a, "{s}screen", .{prefix});
    if (std.ascii.indexOfIgnoreCase(text, screen) != null) return null;
    const im = try placement.Image.scan(a, p, text, index) orelse return null;
    const rotate = try fmt(a, "{s}rotate", .{prefix});
    const pc = im.labels.get(rotate) orelse return null;
    const end = pc + plan.width;
    if (pc & 255 != 0 or plan.width > 127 or !placement.unobserved(im, pc, end)) return null;
    const binary = try fmt(a, "{s}binary", .{prefix});
    const jump = try fmt(a, "    jmp {s}", .{binary});
    if (std.mem.count(u8, plan.replacement, jump) != 2) return null;
    var entries: usize = 0;
    for (im.lines, 0..) |line, i| {
        if (im.pc[i] >= pc and im.pc[i] < end) continue;
        const ins = machine.Instruction.parse(line) orelse continue;
        if (ins.op != .jmp and ins.op != .jsr and !layout.conditional(ins.op)) continue;
        if (ins.operand != .direct) continue;
        const dst = im.labels.get(ins.operand.direct.name) orelse return null;
        if (dst < pc or dst >= end) continue;
        if (!same(line, jump) or !placement.unobserved(im, im.pc[i] + 1, im.pc[i + 1])) return null;
        entries += 1;
    }
    if (entries != 2) return null;

    const publication = @import("rotate_publication.zig");
    const original = try publication.emitBody(a, plan, .narrow) orelse return null;
    if (std.mem.count(u8, text, original) != 1) return null;
    const biased = try publication.emitBody(a, plan, .screen) orelse return null;
    const edited = try std.mem.replaceOwned(u8, a, text, original, biased);
    const final = try placement.Image.scan(a, p, edited, index) orelse return null;
    if (final.labels.count() != im.labels.count() + 1 or final.pc[final.lines.len] != im.pc[im.lines.len] or final.labels.get(rotate) != pc) return null;
    var labels = im.labels.iterator();
    while (labels.next()) |item| {
        const addr = item.value_ptr.*;
        if (addr >= pc and addr < end) continue;
        if (final.labels.get(item.key_ptr.*) != addr) return null;
    }
    return edited;
}
