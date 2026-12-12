const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const finite = @import("finite_loop_control.zig");
const values = @import("literal_formal_values.zig");
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn candidate(program: ast.Program) bool {
    for (program.functions) |f| if (values.potential(program, f)) return true;
    return false;
}
/// Substitute equal immediate bytes, retaining complete parameter publications,
/// all arithmetic, pointer writes, real calls and source storage. No operand
/// reassociation. Equal operands preserve opcode flags; the source/alias
/// certificate retains the existing D-clear arithmetic/addressing ABI.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (!candidate(program) or std.mem.indexOf(u8, assembly, "; literal formal reads owner=") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try regions.prepareSourceApplication(a, program, assembly) orelse return null;
    const facts = try values.collect(a, ctx);
    if (facts.len == 0) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    var copied: usize = 0;
    var cursor: usize = 0;
    var changed = false;
    while (cursor < ctx.lines.len) : (cursor += 1) {
        const owner = storage.sectionOwner(trim(ctx.lines[cursor]), "code") orelse continue;
        var end = cursor + 1;
        while (end < ctx.lines.len and !std.mem.startsWith(u8, trim(ctx.lines[end]), "; zeropage_section_end ")) : (end += 1) {}
        if (end == ctx.lines.len) return null;
        const graph = try layout.parseForSize(a, try std.mem.join(a, "\n", ctx.lines[cursor .. end + 1]));
        if (!ctx.admits(owner, cursor, end, graph) or !finite.branchesFit(graph)) continue;
        const replacements = try a.alloc(?[]const u8, graph.raw.items.len);
        @memset(replacements, null);
        var reads: usize = 0;
        for (graph.nodes.items) |n| {
            const op = machine.Instruction.parse(n.text) orelse continue;
            switch (op.op) {
                .lda, .ldx, .ldy, .adc, .sbc, .cmp, .cpx, .cpy, .@"and", .ora, .eor => {},
                else => continue,
            }
            if (op.operand != .direct or !finite.direct(n, op.op, op.operand.direct.name, op.operand.direct.offset)) continue;
            const value = values.byte(facts, ctx, owner, op.operand.direct) orelse continue;
            replacements[n.index] = try std.fmt.allocPrint(a, "    {s} #{d}", .{ @tagName(op.op), value });
            reads += 1;
        }
        if (reads == 0) continue;
        var body: std.Io.Writer.Allocating = .init(a);
        for (graph.raw.items, 0..) |raw, i| try body.writer.print("{s}\n", .{replacements[i] orelse raw});
        const verified = try layout.parseForSize(a, body.written());
        if (!ctx.admits(owner, cursor, end, verified) or !finite.branchesFit(verified) or
            graph.maxBytes(0, graph.nodes.items.len).? != verified.maxBytes(0, verified.nodes.items.len).? + reads) continue;
        for (ctx.lines[copied..cursor]) |line| try out.writer.print("{s}\n", .{line});
        try out.writer.print("{s}\n; literal formal reads owner={s} reads={d} bytes={d}\n    .fill {d},0\n", .{ body.written(), owner, reads, reads, reads });
        copied = end + 1;
        cursor = end;
        changed = true;
    }
    if (!changed) return null;
    for (ctx.lines[copied..]) |line| try out.writer.print("{s}\n", .{line});
    if (try regions.prepareSourceApplication(a, program, out.written()) == null) return null;
    return try allocator.dupe(u8, out.written());
}
