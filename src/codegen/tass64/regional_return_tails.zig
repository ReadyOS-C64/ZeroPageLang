const std = @import("std");
const ast = @import("../../ast.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const tails = @import("return_tail.zig");
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}

/// Reuse the complete original source/native application certificate. Literal
/// return suffixes replace only local JMPs, in place, at identical byte width.
/// Source/interface/data/call/return-address allocations are unchanged.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; fixed-width return tail ") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const context = try regions.prepareSourceApplication(a, program, assembly) orelse return null;
    var out: std.Io.Writer.Allocating = .init(a);
    var copied: usize = 0;
    var changed = false;
    var cursor: usize = 0;
    while (cursor < context.lines.len) : (cursor += 1) {
        const owner = storage.sectionOwner(trim(context.lines[cursor]), "code") orelse continue;
        var end = cursor + 1;
        while (end < context.lines.len and !std.mem.startsWith(u8, trim(context.lines[end]), "; zeropage_section_end ")) : (end += 1) {}
        if (end == context.lines.len) return null;
        const part = try std.mem.join(a, "\n", context.lines[cursor .. end + 1]);
        const graph = try layout.parseForSize(a, part);
        if (!context.admits(owner, cursor, end, graph)) {
            cursor = end;
            continue;
        }
        const result = try tails.rewriteProvedRegion(a, graph);
        if (result.folds == 0) {
            cursor = end;
            continue;
        }
        const after = try layout.parseForSize(a, result.assembly);
        if (!context.admits(owner, cursor, end, after)) continue;
        for (context.lines[copied..cursor]) |line| try out.writer.print("{s}\n", .{line});
        try out.writer.writeAll(result.assembly);
        try out.writer.print("\n; regional return tails owner={s} folds={d} bypassed_jumps={d} extent=fixed\n", .{ owner, result.folds, result.bypassed_jumps });
        copied = end + 1;
        changed = true;
        cursor = end;
    }
    if (!changed) return null;
    for (context.lines[copied..]) |line| try out.writer.print("{s}\n", .{line});
    if (try regions.prepareSourceApplication(a, program, out.written()) == null) return null;
    return try allocator.dupe(u8, out.written());
}
