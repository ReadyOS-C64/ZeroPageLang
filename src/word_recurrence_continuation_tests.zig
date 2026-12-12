const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const proof = @import("codegen/tass64/word_recurrence_continuations.zig");
test "word recurrence continuation replays complete actual producer and binds real cold edge" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
        const parsed = try parser.parseSource(a, source);
        const saved = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        const assembly = try pipeline.emitBeforeRecurrenceInlineForTest(a, parsed.program);
        const certificate = try proof.certify(a, parsed.program, assembly) orelse return error.ExpectedCompleteContinuation;
        try std.testing.expectEqualStrings("drawCell", certificate.caller);
        try std.testing.expectEqualStrings("pixelOffset", certificate.helper);
        try std.testing.expectEqual(@as(u8, 9), certificate.count);
        try std.testing.expect(certificate.cold_jump_raw > certificate.code_first and certificate.cold_jump_raw < certificate.code_end);
        try std.testing.expectEqualStrings(saved, try std.json.Stringify.valueAlloc(a, parsed.program, .{}));
    }
}
test "word recurrence continuation accepts renamed eight trip original source without narrowing" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    for ([_][2][]const u8{ .{ "drawCell", "paintTile" }, .{ "pixelOffset", "locateDot" }, .{ "for (0..9) |pixel|", "for (0..8) |pixel|" } }) |edit| source = try std.mem.replaceOwned(u8, a, source, edit[0], edit[1]);
    const parsed = try parser.parseSource(a, source);
    const saved = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
    const assembly = try pipeline.emitBeforeRecurrenceInlineForTest(a, parsed.program);
    const certificate = try proof.certify(a, parsed.program, assembly) orelse return error.ExpectedRenamedContinuation;
    try std.testing.expectEqualStrings("paintTile", certificate.caller);
    try std.testing.expectEqualStrings("locateDot", certificate.helper);
    try std.testing.expectEqual(@as(u8, 8), certificate.count);
    try std.testing.expectEqualStrings(saved, try std.json.Stringify.valueAlloc(a, parsed.program, .{}));
}
test "word recurrence continuation rejects altered entries effects guards strides source or pointer reuse" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    const parsed = try parser.parseSource(a, source);
    const assembly = try pipeline.emitBeforeRecurrenceInlineForTest(a, parsed.program);
    for ([_][2][]const u8{
        .{ "    jmp pixelOffset\n", "    jsr pixelOffset\n" },
        .{ "    jmp pixelOffset\n", "    jmp glyphFilled\n" },
        .{ "    adc #1\n    cmp #10\n", "    adc #1\n    cmp #11\n" },
        .{ "    .byte 0,1,1,38,1,1,38,1,1", "    .byte 0,1,1,37,1,1,38,1,1" },
        .{ "    lda @w zeropage_loop_step_drawCell_pixelOffset_8_steps,x", "    lda @b zeropage_loop_step_drawCell_pixelOffset_8_steps,x" },
        .{ "    sta pixelOffset_offset\n    lda pixelOffset_offset+1", "    sta pixelOffset_base\n    lda pixelOffset_offset+1" },
        .{ "for_8_next:\n    inc", "for_8_next:\n    dec" },
        .{ "    .fill 10,0", "    .fill -1,0" },
        .{ "; loop pointer reuse owner=drawCell pairs=2 bytes=14", "; loop pointer reuse owner=drawCell pairs=1 bytes=7" },
        .{ "    ldy #0\n    lda #160", "    ldy #1\n    lda #160" },
        .{ "    adc #216\n    sta zeropage_ptr_tmp+1", "    adc #215\n    sta zeropage_ptr_tmp+1" },
        .{ "    jsr zeropage_loop_step_drawCell_pixelOffset_8_entry", "    jsr zeropage_loop_step_drawCell_pixelOffset_8_entry\n    inc pixelOffset_offset" },
        .{ "glyphColor:\n", "glyphColor:\n    jsr zeropage_loop_step_drawCell_pixelOffset_8_entry\n" },
        .{ "glyphColor:\n", "glyphColor:\n    jmp zeropage_loop_step_drawCell_pixelOffset_8_seed\n" },
        .{ "glyphColor:\n", "glyphColor:\n    jsr pixelOffset\n" },
        .{ "; loop word recurrence owner=drawCell", "; missing word recurrence owner=drawCell" },
    }) |edit| {
        try std.testing.expect(std.mem.indexOf(u8, assembly, edit[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, assembly, edit[0], edit[1]);
        std.testing.expect((try proof.certify(a, parsed.program, changed)) == null) catch |err| {
            std.debug.print("unexpectedly certified mutation: {s}\n", .{edit[0]});
            return err;
        };
    }
    for ([_][2][]const u8{
        .{ "fn pixelOffset(", "export fn pixelOffset(" },
        .{ "offset = offset + 40", "offset = offset + 41" },
        .{ "for (0..9) |pixel|", "for (0..8) |pixel|" },
        .{ "export fn main() void {", "export fn main() void {const p:*volatile u8=@ptrFromInt(0x0105);_=p.*;" },
    }) |edit| {
        const changed = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, source, edit[0], edit[1]));
        try std.testing.expect((try proof.certify(a, changed.program, assembly)) == null);
    }
}
