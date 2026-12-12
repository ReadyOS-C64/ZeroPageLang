const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/loop_formal_invariants.zig");
const a = std.testing.allocator;
fn read(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
test "loop formal invariant keeps actual complete application types calls and source AST" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const ast_before = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(ast_before);
        const before = try pipeline.emitBeforeLoopFormalsForTest(a, parsed.program);
        defer a.free(before);
        // Verify this call-preserving pass before the separately tested private inliner.
        const after = try pipeline.emitBeforeRegionalInlineForTest(a, parsed.program);
        defer a.free(after);
        try std.testing.expect(std.mem.indexOf(u8, after, "; loop invariant formal owner=drawCell callee=pixelOffset source=drawCell_base target=pixelOffset_base width=2 count=9") != null);
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, after, "    sta pixelOffset_base\n"));
        for (parsed.program.functions) |f| {
            const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{f.name});
            defer a.free(call);
            try std.testing.expectEqual(std.mem.count(u8, before, call), std.mem.count(u8, after, call));
        }
        const ast_after = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(ast_after);
        try std.testing.expectEqualStrings(ast_before, ast_after);
        const again = try pass.rewrite(a, parsed.program, after);
        defer if (again) |s| a.free(s);
        try std.testing.expect(again == null);
    }
}
test "loop formal invariant rejects native clobbers changed packets aliases and entries" {
    const source = try read("sampleapps/tictactoe/tictactoe_idiomatic.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeLoopFormalsForTest(a, parsed.program);
    defer a.free(before);
    for ([_][2][]const u8{
        .{ "pixelOffset:\n", "pixelOffset:\n    sta pixelOffset_base\n" },
        .{ "glyphFilled:\n", "glyphFilled:\n    sta drawCell_base\n" },
        .{ "glyphFilled:\n", "glyphFilled:\n    sta drawCell_for_8_index\n" },
        .{ "glyphFilled:\n", "glyphFilled:\n    sta drawCell_screen\n" },
        .{ "glyphFilled:\n", "glyphFilled:\n    lda $df00\n" },
        .{ "    txa\n    sta pixelOffset_base+1", "    tya\n    sta pixelOffset_base+1" },
        .{ "    lda drawCell_pixel\n    sta zeropage_call_arg_1", "    lda drawCell_cell\n; zeropage_future_observer\n    sta zeropage_call_arg_1" },
        .{ "    adc drawCell_screen+1\n", "    adc drawCell_base+1\n" },
        .{ "glyphFilled:\n", "glyphFilled:\n    lda #<drawCell_base\n" },
        .{ "    lda drawCell_pixel\n    sta zeropage_call_arg_1", "    lda pixelOffset_base\n    sta zeropage_call_arg_1" },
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
test "loop formal invariant rejects indexed writes into protected earlier storage" {
    const source = try read("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeLoopFormalsForTest(a, parsed.program);
    defer a.free(before);
    try std.testing.expect(std.mem.indexOf(u8, before, "    sta drawBoard_board,x\n") != null);
    const changed = try std.mem.replaceOwned(u8, a, before, "    sta drawBoard_board,x\n", "    sta pixelOffset_base,x\n");
    defer a.free(changed);
    const result = try pass.rewrite(a, parsed.program, changed);
    defer if (result) |s| a.free(s);
    try std.testing.expect(result == null);
}
test "loop formal invariant keeps public zero-trip escaped and varying source arguments on fallback" {
    const source = try read("sampleapps/tictactoe/tictactoe_idiomatic.zp64");
    defer a.free(source);
    for ([_][2][]const u8{
        .{ "fn pixelOffset(", "export fn pixelOffset(" },
        .{ "for (0..9) |pixel|", "for (0..0) |pixel|" },
        .{ "pixelOffset(base, pixel)", "pixelOffset(base + pixel, pixel)" },
        .{ "screen[offset]", "screen[offset + 1]" },
        .{ "    lda @color", "    lda $0100" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x081c);_=watch.*;" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, source, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        defer a.free(changed);
        const parsed = try parser.parseSource(a, changed);
        defer parsed.deinit(a);
        const before = try pipeline.emitBeforeLoopFormalsForTest(a, parsed.program);
        defer a.free(before);
        const result = try pass.rewrite(a, parsed.program, before);
        defer if (result) |s| a.free(s);
        try std.testing.expect(result == null);
    }
}
