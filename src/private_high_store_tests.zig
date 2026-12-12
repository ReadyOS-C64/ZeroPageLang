const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/private_high_stores.zig");
const a = std.testing.allocator;
fn read(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
test "private high store merge keeps source words ABI calls and final store" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const original = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(original);
        const before = try pipeline.emitBeforePrivateHighForTest(a, parsed.program);
        defer a.free(before);
        const after = try pass.rewrite(a, parsed.program, before) orelse return error.ExpectedMerge;
        defer a.free(after);
        try std.testing.expect(std.mem.indexOf(u8, after, "; coalesced private high owner=pixelOffset source=pixelOffset_offset width=2 high=1 stores=3 padding=6\n    stx pixelOffset_offset+1\n    ; zeropage_selector_word_add ") != null);
        try std.testing.expectEqual(@as(usize, 4), std.mem.count(u8, before, "    stx pixelOffset_offset+1\n"));
        try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, after, "    stx pixelOffset_offset+1\n"));
        try std.testing.expect(std.mem.indexOf(u8, after, "pixelOffset_offset:\n    .word 0") != null);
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
test "private high store merge rejects native observations clobbers entries and width changes" {
    const source = try read("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforePrivateHighForTest(a, parsed.program);
    defer a.free(before);
    for ([_][2][]const u8{
        .{ "    stx pixelOffset_offset+1\n", "    stx pixelOffset_offset+1\n    lda pixelOffset_offset+1\n" },
        .{ "    stx pixelOffset_offset+1\n", "    stx pixelOffset_offset+1\n    jsr glyphColor\n" },
        .{ "    stx pixelOffset_offset+1\n", "    stx pixelOffset_offset+1\n    ldx pixelOffset_pixel\n" },
        .{ "    stx pixelOffset_offset+1\n", "    stx @b pixelOffset_offset+1\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    jmp if_30_else\n" },
        .{ "    bcs zeropage_selector_add_20_done\n", "    bcs if_31_done\n" },
        .{ "    jsr pixelOffset\n", "    jsr if_31_done\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    lda $df00\n" },
        .{ "glyphColor:\n", "glyphColor:\n    lda pixelOffset_offset+1\n" },
        .{ "glyphColor:\n", "glyphColor:\n    lda #<pixelOffset_offset\n" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        defer a.free(changed);
        const result = try pass.rewrite(a, parsed.program, changed);
        defer if (result) |s| a.free(s);
        try std.testing.expect(result == null);
    }
}
test "private high store merge retains public hardware and code observer fallbacks" {
    const source = try read("sampleapps/tictactoe/tictactoe_idiomatic.zp64");
    defer a.free(source);
    for ([_][2][]const u8{
        .{ "fn pixelOffset(", "export fn pixelOffset(" },
        .{ "    lda @color", "    lda $0100" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x081c);_=watch.*;" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, source, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        defer a.free(changed);
        const parsed = try parser.parseSource(a, changed);
        defer parsed.deinit(a);
        const before = try pipeline.emitBeforePrivateHighForTest(a, parsed.program);
        defer a.free(before);
        const result = try pass.rewrite(a, parsed.program, before);
        defer if (result) |s| a.free(s);
        try std.testing.expect(result == null);
    }
}
