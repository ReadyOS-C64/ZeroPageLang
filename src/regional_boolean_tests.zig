const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const regional = @import("codegen/tass64/regional_control.zig");
const a = std.testing.allocator;
fn read(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
fn glyph(text: []const u8) []const u8 {
    const start = std.mem.indexOf(u8, text, "glyphFilled:\n").?;
    return text[start .. start + std.mem.indexOf(u8, text[start..], "; zeropage_section_end").?];
}
test "regional boolean retests use unchanged original application functions and interfaces" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const ast_before = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(ast_before);
        const before = try pipeline.emitWithoutRegionalBooleanForTest(a, parsed.program);
        defer a.free(before);
        // Verify this call-preserving pass before the separately tested private inliner.
        const after = try pipeline.emitBeforeRegionalInlineForTest(a, parsed.program);
        defer a.free(after);
        try std.testing.expect(std.mem.indexOf(u8, after, "; fixed-extent regional boolean retests owner=glyphFilled ") != null);
        try std.testing.expect(std.mem.indexOf(u8, before, "; fixed-extent regional boolean retests ") == null);
        try std.testing.expect(std.mem.count(u8, glyph(after), "    cmp #0\n") < std.mem.count(u8, glyph(before), "    cmp #0\n"));
        try std.testing.expect(std.mem.indexOf(u8, glyph(after), "    sec\n") != null);
        for (parsed.program.functions) |f| {
            const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{f.name});
            defer a.free(call);
            try std.testing.expectEqual(std.mem.count(u8, before, call), std.mem.count(u8, after, call));
        }
        const ast_after = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(ast_after);
        try std.testing.expectEqualStrings(ast_before, ast_after);
    }
}
test "regional boolean folds reject external interior entries and address observations" {
    const source = try read("sampleapps/tictactoe/tictactoe_idiomatic.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeRegionalControlForTest(a, parsed.program);
    defer a.free(before);
    for ([_][]const u8{ "    jsr cmp_76_done\n", "    lda #<cmp_76_done\n" }) |change| {
        const altered = try std.mem.replaceOwned(u8, a, before, "    jsr glyphFilled\n", change);
        defer a.free(altered);
        const result = try regional.rewrite(a, parsed.program, altered);
        defer if (result) |text| a.free(text);
        if (result) |text| try std.testing.expectEqualStrings(glyph(altered), glyph(text));
    }
}
