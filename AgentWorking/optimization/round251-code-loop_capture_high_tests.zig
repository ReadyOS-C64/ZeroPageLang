const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/loop_capture_high.zig");
const a = std.testing.allocator;
fn read(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
test "capture high hoist keeps original complete source calls and full words" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const original = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(original);
        const before = try pipeline.emitBeforeCaptureHighForTest(a, parsed.program);
        defer a.free(before);
        // Verify this call-preserving pass before the separately tested private inliner.
        const after = try pipeline.emitBeforeRegionalInlineForTest(a, parsed.program);
        defer a.free(after);
        try std.testing.expect(std.mem.indexOf(u8, after, "; invariant loop capture high owner=drawCell source=drawCell_pixel counter=drawCell_for_8_index count=9 width=2 high=1 dead_zero=1 padding=2") != null);
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, after, "    sta drawCell_pixel+1\n"));
        try std.testing.expect(std.mem.indexOf(u8, after, "drawCell_pixel:\n    .word 0") != null);
        for (parsed.program.functions) |f| {
            const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{f.name});
            defer a.free(call);
            try std.testing.expectEqual(std.mem.count(u8, before, call), std.mem.count(u8, after, call));
        }
        const final = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(final);
        try std.testing.expectEqualStrings(original, final);
        const again = try pass.rewrite(a, parsed.program, after);
        defer if (again) |s| a.free(s);
        try std.testing.expect(again == null);
    }
}
test "capture high hoist rejects clobbers bad counter packet entries and origins" {
    const source = try read("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeCaptureHighForTest(a, parsed.program);
    defer a.free(before);
    for ([_][2][]const u8{
        .{ "glyphFilled:\n", "glyphFilled:\n    sta drawCell_pixel+1\n" },
        .{ "glyphFilled:\n", "glyphFilled:\n    sta drawCell_for_8_index\n" },
        .{ "glyphFilled:\n", "glyphFilled:\n    sta drawCell_screen\n" },
        .{ "glyphFilled:\n", "glyphFilled:\n    lda $df00\n" },
        .{ "    sta drawCell_pixel+1\n", "    stx drawCell_pixel+1\n" },
        .{ "    sta drawCell_pixel+1\n", "    sta drawCell_pixel+1\n    sta drawCell_pixel+1\n" },
        .{ "    lda #0\n    sta drawCell_pixel+1", "    lda #1\n    sta drawCell_pixel+1" },
        .{ "    sta drawCell_for_8_index+1\n", "    sta drawCell_pixel+1\n" },
        .{ "    adc drawCell_screen+1\n", "    adc drawCell_pixel+1\n" },
        .{ "    jsr drawCell\n", "    jsr for_8_top\n" },
        .{ "drawCell:\n", "drawCell:\n    jmp for_8_top\n" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        defer a.free(changed);
        const result = try pass.rewrite(a, parsed.program, changed);
        defer if (result) |s| a.free(s);
        try std.testing.expect(result == null);
    }
}
test "capture high hoist retains zero producer when accumulator is observed" {
    const source = try read("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeCaptureHighForTest(a, parsed.program);
    defer a.free(before);
    const changed = try std.mem.replaceOwned(u8, a, before, "    sta drawCell_pixel+1\n", "    sta drawCell_pixel+1\n    sta drawCell_chosen_color\n");
    defer a.free(changed);
    const result = try pass.rewrite(a, parsed.program, changed) orelse return error.ExpectedHoist;
    defer a.free(result);
    try std.testing.expect(std.mem.indexOf(u8, result, "count=9 width=2 high=1 dead_zero=0 padding=0") != null);
    try std.testing.expect(std.mem.indexOf(u8, result, "    sta drawCell_pixel\n    lda #0\n    sta drawCell_chosen_color\n") != null);
}
test "capture high hoist revalidates and transforms multiple private loops" {
    const source = try read("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(source);
    const first = std.mem.indexOf(u8, source, "fn drawCell(").?;
    const end = std.mem.indexOf(u8, source, "fn drawBoard(").?;
    const clone = try std.mem.replaceOwned(u8, a, source[first..end], "fn drawCell(", "fn drawCellMirror(");
    defer a.free(clone);
    const combined = try std.mem.concat(a, u8, &.{ source[0..end], clone, source[end..] });
    defer a.free(combined);
    const original_call = "        drawCell(screen, color, board.cells[i], i, cursor);";
    const changed = try std.mem.replaceOwned(u8, a, combined, original_call, original_call ++ "\n        drawCellMirror(screen, color, board.cells[i], i, cursor);");
    defer a.free(changed);
    const parsed = try parser.parseSource(a, changed);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeCaptureHighForTest(a, parsed.program);
    defer a.free(before);
    const result = try pass.rewrite(a, parsed.program, before) orelse return error.ExpectedHoist;
    defer a.free(result);
    for ([_][]const u8{ "drawCell", "drawCellMirror" }) |name| {
        const marker = try std.fmt.allocPrint(a, "; invariant loop capture high owner={s} source={s}_pixel", .{ name, name });
        defer a.free(marker);
        try std.testing.expect(std.mem.indexOf(u8, result, marker) != null);
        const store = try std.fmt.allocPrint(a, "    sta {s}_pixel+1\n", .{name});
        defer a.free(store);
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, result, store));
    }
}
test "capture high hoist retains public zero-trip wide-trip and observer source fallbacks" {
    const source = try read("sampleapps/tictactoe/tictactoe_idiomatic.zp64");
    defer a.free(source);
    for ([_][2][]const u8{
        .{ "fn drawCell(", "export fn drawCell(" },
        .{ "for (0..9) |pixel|", "for (0..0) |pixel|" },
        .{ "for (0..9) |pixel|", "for (0..256) |pixel|" },
        .{ "    lda @color", "    lda $0100" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x081c);_=watch.*;" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, source, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        defer a.free(changed);
        if (std.mem.indexOf(u8, pair[1], "0..256") != null) {
            try std.testing.expectError(error.UnsupportedForRange, parser.parseSource(a, changed));
            continue;
        }
        const parsed = try parser.parseSource(a, changed);
        defer parsed.deinit(a);
        const before = try pipeline.emitBeforeCaptureHighForTest(a, parsed.program);
        defer a.free(before);
        const result = try pass.rewrite(a, parsed.program, before);
        defer if (result) |s| a.free(s);
        try std.testing.expect(result == null);
    }
}
