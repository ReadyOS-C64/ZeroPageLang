const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/loop_scratch_sinking.zig");
test "loop scratch sinking shares the complete application pipeline and preserves source and recurrence" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
        const p = try parser.parseSource(a, source);
        const original = try std.json.Stringify.valueAlloc(a, p.program, .{});
        const before = try pipeline.emitBeforeScratchSinkingForTest(a, p.program);
        const after = try pass.rewrite(a, p.program, before) orelse return error.ExpectedScratchSinking;
        try std.testing.expectEqualStrings(after, try pipeline.emitBeforeLiteralFormalReadsForTest(a, p.program));
        try std.testing.expect(std.mem.indexOf(u8, after, "; loop scratch sinking owner=drawCell source=drawCell_offset count=9 pairs=4 bytes=8") != null);
        const final = try pipeline.emitProgram(a, p.program);
        try std.testing.expect(std.mem.indexOf(u8, final, "; loop word recurrence owner=drawCell callee=pixelOffset count=9") != null);
        try std.testing.expectEqualStrings(original, try std.json.Stringify.valueAlloc(a, p.program, .{}));
        try std.testing.expect((try pass.rewrite(a, p.program, after)) == null);
    }
}
test "loop scratch sinking rejects readers clobbers unknown effects escapes and partial paths" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    const p = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeScratchSinkingForTest(a, p.program);
    for ([_][2][]const u8{
        .{ "    jsr pixelOffset\n", "    jsr pixelOffset\n    lda zeropage_ptr_value\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    lda zeropage_ptr_value\n" },
        .{ "    stx drawCell_offset+1\n", "    stx drawCell_offset+1\n    inx\n" },
        .{ "    stx drawCell_offset+1\n", "    stx drawCell_offset+1\n    lda zeropage_ptr_value,x\n" },
        .{ "    stx drawCell_offset+1\n", "    stx drawCell_offset+1\n    lda (zeropage_ptr_value),y\n" },
        .{ "    lda drawCell_offset\n", "    lda drawCell_offset\n    sta drawCell_offset+1\n" },
        .{ "for_8_next:\n    inc", "for_8_next:\n    dec" },
        .{ "    sta drawCell_for_8_index+1\n", "" },
        .{ "for_8_body:\n", "for_8_body:\n    jmp for_8_next\n" },
        .{ "if_39_then:\n", "if_39_then:\n    jmp for_8_next\n" },
        .{ "    cmp #9\n    bcc for_8_body", "    cmp #0\n    bcc for_8_body" },
        .{ "drawCell:\n", "drawCell:\n    jmp for_8_done\n" },
        .{ "drawCell:\n", "drawCell:\n    lda @B\tdrawCell_screen,y\n" },
        .{ "drawCell:\n", "drawCell:\n; zeropage_future_consumer register=a\n" },
        .{ "    sta zeropage_ptr_value\n", "    sta @b zeropage_ptr_value\n" },
        .{ "    adc drawCell_screen\n", "    adc drawCell_color\n" },
        .{ "    sta zeropage_ptr_tmp+1\n", "    sta drawCell_offset+1\n" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        try std.testing.expect((try pass.rewrite(a, p.program, changed)) == null);
    }
    var wide: std.Io.Writer.Allocating = .init(a);
    try wide.writer.writeAll("if_39_then:\n");
    for (0..150) |_| try wide.writer.writeAll("    nop\n");
    const long_branch = try std.mem.replaceOwned(u8, a, before, "if_39_then:\n", wide.written());
    try std.testing.expect((try pass.rewrite(a, p.program, long_branch)) == null);
}
test "loop scratch sinking retains public configured and source physical observer fallbacks" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    for ([_][2][]const u8{
        .{ "fn drawCell(", "export fn drawCell(" },
        .{ "    lda @color", "    lda $0100" },
        .{ "for (0..9) |pixel|", "for (0..0) |pixel|" },
        .{ "for (0..9) |pixel|", "for (0..1) |pixel|" },
        .{ "export fn main() void {", "export fn main() void {const observer:*volatile u8=@ptrFromInt(0x081c);_=observer.*;" },
    }) |pair| {
        const p = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]));
        const before = try pipeline.emitBeforeScratchSinkingForTest(a, p.program);
        try std.testing.expect((try pass.rewrite(a, p.program, before)) == null);
    }
    const p = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeScratchSinkingForTest(a, p.program);
    var configured = p.program;
    configured.zeropage_options.zero_page.declared = true;
    try std.testing.expect((try pass.rewrite(a, configured, before)) == null);
    configured = p.program;
    configured.zeropage_options.abi.default_frame = .stack;
    try std.testing.expect((try pass.rewrite(a, configured, before)) == null);
}
test "loop scratch sinking admits renamed eight and twelve trip source families without parameter narrowing" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const original = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    for ([_]u8{ 8, 12 }) |count| {
        const range = try std.fmt.allocPrint(a, "for (0..{d}) |pixel|", .{count});
        var source = try std.mem.replaceOwned(u8, a, original, "for (0..9) |pixel|", range);
        if (count == 12) {
            const start = std.mem.indexOf(u8, source, "fn pixelOffset(").?;
            const end = std.mem.indexOf(u8, source, "fn glyphFilled(").?;
            const helper = "fn pixelOffset(base:u16,pixel:u8)u16{var offset=base;if(pixel>=4){offset=offset+40;}if(pixel>=8){offset=offset+40;}if(pixel==1 or pixel==5 or pixel==9){offset=offset+1;}else if(pixel==2 or pixel==6 or pixel==10){offset=offset+2;}else if(pixel==3 or pixel==7 or pixel==11){offset=offset+3;}return offset;}\n\n";
            source = try std.mem.concat(a, u8, &.{ source[0..start], helper, source[end..] });
        }
        for ([_][2][]const u8{ .{ "drawCell", "paintTile" }, .{ "pixelOffset", "locateDot" }, .{ "pixel", "dot" }, .{ "offset", "distance" } }) |pair| source = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        const p = try parser.parseSource(a, source);
        const saved = try std.json.Stringify.valueAlloc(a, p.program, .{});
        const before = try pipeline.emitBeforeScratchSinkingForTest(a, p.program);
        const after = try pass.rewrite(a, p.program, before) orelse return error.ExpectedRenamedSinking;
        try std.testing.expectEqualStrings(after, try pipeline.emitBeforeLiteralFormalReadsForTest(a, p.program));
        try std.testing.expect(std.mem.indexOf(u8, after, "; loop scratch sinking owner=paintTile source=paintTile_distance") != null);
        const final = try pipeline.emitProgram(a, p.program);
        try std.testing.expect(std.mem.indexOf(u8, final, "; loop word recurrence owner=paintTile callee=locateDot") != null);
        try std.testing.expectEqualStrings(saved, try std.json.Stringify.valueAlloc(a, p.program, .{}));
    }
}
