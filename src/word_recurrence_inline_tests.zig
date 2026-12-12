const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/word_recurrence_inline.zig");
const proof = @import("codegen/tass64/word_recurrence_continuations.zig");
fn source(a: std.mem.Allocator, path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
test "word recurrence inline retains real normal and private entries and complete original applications" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const parsed = try parser.parseSource(a, try source(a, path));
        const saved = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        const before = try pipeline.emitBeforeRecurrenceInlineForTest(a, parsed.program);
        const cert = try proof.certify(a, parsed.program, before) orelse return error.ExpectedActualContinuation;
        const after = try pass.rewrite(a, parsed.program, before) orelse return error.ExpectedActualInline;
        try std.testing.expectEqualStrings(after, try pipeline.emitBeforeLoopCallsForTest(a, parsed.program));
        try std.testing.expectEqualStrings(saved, try std.json.Stringify.valueAlloc(a, parsed.program, .{}));
        try std.testing.expect(std.mem.indexOf(u8, after, "; word recurrence inline owner=drawCell callee=pixelOffset growth=54 retained_entries=1") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "    jsr zeropage_loop_step_drawCell_pixelOffset_8_entry\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, after, "zeropage_loop_inline_drawCell_pixelOffset_8_slow:\n    jsr pixelOffset\nzeropage_loop_inline_drawCell_pixelOffset_8_done:\n") != null);
        try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, after, "    jmp zeropage_loop_inline_drawCell_pixelOffset_8_ready\n"));
        const original_start = std.mem.indexOf(u8, before, "; zeropage_section_begin owner=compiler:loop_step_pixelOffset kind=code").?;
        const original_end = std.mem.indexOfPos(u8, before, original_start, "; fixed-extent loop word recurrence bytes=").?;
        try std.testing.expect(std.mem.indexOf(u8, after, before[original_start..original_end]) != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "\npixelOffset:\n") != null);
        try std.testing.expectEqual(@as(u8, 9), cert.count);
        // The consumed physical JSR is never represented as a callable native
        // after entry or granted the original producer's call certificate.
        try std.testing.expect((try proof.certify(a, parsed.program, after)) == null);
        try std.testing.expect((try pass.rewrite(a, parsed.program, after)) == null);
    }
}
test "word recurrence inline handles renamed full word eight trip source" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var text = try source(a, "sampleapps/tictactoe/tictactoe.zp64");
    for ([_][2][]const u8{ .{ "drawCell", "paintTile" }, .{ "pixelOffset", "locateDot" }, .{ "for (0..9) |pixel|", "for (0..8) |pixel|" } }) |edit| text = try std.mem.replaceOwned(u8, a, text, edit[0], edit[1]);
    const parsed = try parser.parseSource(a, text);
    const saved = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
    const before = try pipeline.emitBeforeRecurrenceInlineForTest(a, parsed.program);
    const after = try pass.rewrite(a, parsed.program, before) orelse return error.ExpectedRenamedInline;
    try std.testing.expect(std.mem.indexOf(u8, after, "; word recurrence inline owner=paintTile callee=locateDot growth=54") != null);
    try std.testing.expectEqualStrings(saved, try std.json.Stringify.valueAlloc(a, parsed.program, .{}));
}
test "word recurrence inline rejects modified control storage guards strides and insufficient capacity" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const parsed = try parser.parseSource(a, try source(a, "sampleapps/tictactoe/tictactoe.zp64"));
    const before = try pipeline.emitBeforeRecurrenceInlineForTest(a, parsed.program);
    for ([_][2][]const u8{
        .{ "    jmp pixelOffset\n", "    jsr pixelOffset\n" },
        .{ "    adc #1\n    cmp #10\n", "    adc #1\n    cmp #11\n" },
        .{ "    .byte 0,1,1,38,1,1,38,1,1", "    .byte 0,1,1,37,1,1,38,1,1" },
        .{ "    jsr zeropage_loop_step_drawCell_pixelOffset_8_entry", "    jsr zeropage_loop_step_drawCell_pixelOffset_8_entry\n    jsr glyphColor" },
        .{ "glyphColor:\n", "glyphColor:\n    jmp zeropage_loop_step_drawCell_pixelOffset_8_seed\n" },
        .{ "drawCell:\n", "drawCell:\n    lda $0105\n" },
        .{ "drawCell:\n", "raw_hw = $0105\ndrawCell:\n    lda raw_hw\n" },
        .{ "drawCell:\n", "drawCell:\n    tsx\n" },
        .{ "drawCell:\n", "drawCell:\n    lda $1800\n" },
        .{ "drawCell:\n", "code_byte = $1800\ndrawCell:\n    lda code_byte\n" },
        .{ "    .fill 17,0", "    .fill 15,0" },
        .{ "if_39_then:\n", "if_39_then:\n" ++ ("    nop\n" ** 130) },
    }) |edit| {
        try std.testing.expect(std.mem.indexOf(u8, before, edit[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, edit[0], edit[1]);
        std.testing.expect((try pass.rewrite(a, parsed.program, changed)) == null) catch |err| {
            std.debug.print("inline accepted fault: {s}\n", .{edit[0]});
            return err;
        };
    }
}
test "word recurrence inline preserves public ABI source code and hardware observers" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = try source(a, "sampleapps/tictactoe/tictactoe.zp64");
    const parsed = try parser.parseSource(a, text);
    const before = try pipeline.emitBeforeRecurrenceInlineForTest(a, parsed.program);
    for ([_][2][]const u8{
        .{ "fn drawCell(", "export fn drawCell(" },
        .{ "fn pixelOffset(", "export fn pixelOffset(" },
        .{ "for (0..9) |pixel|", "for (0..0) |pixel|" },
        .{ "export fn main() void {", "export fn main() void {const p:*volatile u8=@ptrFromInt(0x0105);_=p.*;" },
        .{ "export fn main() void {", "export fn main() void {const p:*volatile u8=@ptrFromInt(0x081c);_=p.*;" },
    }) |edit| {
        const changed = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, text, edit[0], edit[1]));
        try std.testing.expect((try pass.rewrite(a, changed.program, before)) == null);
        const actual = try pipeline.emitProgram(a, changed.program);
        try std.testing.expect(std.mem.indexOf(u8, actual, "; word recurrence inline ") == null);
    }
}

test "inline binary stride keeps the low result in A and publishes every high byte" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = try source(a, "sampleapps/tictactoe/tictactoe.zp64");
    for ([_][]const u8{ text, try std.mem.replaceOwned(u8, a, text, "pixelOffset", "computePosition") }) |input| {
        const parsed = try parser.parseSource(a, input);
        const before = try pipeline.emitBeforeRecurrenceInlineForTest(a, parsed.program);
        const after = try pass.rewrite(a, parsed.program, before) orelse return error.NoInline;
        const name = if (input.ptr == text.ptr) "pixelOffset" else "computePosition";
        const expected = try std.fmt.allocPrint(a,
            \\    sta {0s}_offset
            \\    ldx {0s}_offset+1
            \\    bcc zeropage_loop_inline_drawCell_{0s}_8_publish
            \\    inx
            \\zeropage_loop_inline_drawCell_{0s}_8_publish:
            \\    stx {0s}_offset+1
            \\    jmp zeropage_loop_inline_drawCell_{0s}_8_ready
        , .{name});
        try std.testing.expect(std.mem.indexOf(u8, after, expected) != null);
        const collision = try std.fmt.allocPrint(a, "zeropage_loop_inline_drawCell_{s}_8_publish", .{name});
        try std.testing.expect(try pass.rewrite(a, parsed.program, try std.mem.concat(a, u8, &.{ before, "\n", collision, ":\n" })) == null);
    }
}

test "recurrence forwards only the adjacent private capture and preserves its stores" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = try source(a, "sampleapps/tictactoe/tictactoe.zp64");
    const parsed = try parser.parseSource(a, text);
    const before = try pipeline.emitBeforeRecurrenceInlineForTest(a, parsed.program);
    const after = try pass.rewrite(a, parsed.program, before) orelse return error.NoInline;
    const start = std.mem.indexOf(u8, after, "; zeropage_loop_capture source=drawCell_pixel\n    sta drawCell_pixel\n").?;
    const end = std.mem.indexOfPos(u8, after, start, "    sta pixelOffset_pixel\n").?;
    try std.testing.expect(std.mem.indexOf(u8, after[start..end], "    lda drawCell_pixel\n") == null);
    try std.testing.expect(std.mem.indexOf(u8, after[end..], "    ldy drawCell_pixel\nzeropage_loop_inline_drawCell_pixelOffset_8_ready:\n    sta drawCell_offset\n    stx drawCell_offset+1\n    sty zeropage_call_arg_2\n") != null);
    try std.testing.expectEqual(std.mem.count(u8, before, "    sta drawCell_pixel\n"), std.mem.count(u8, after, "    sta drawCell_pixel\n"));
    try std.testing.expectEqual(std.mem.count(u8, before, "    sta pixelOffset_pixel\n"), std.mem.count(u8, after, "    sta pixelOffset_pixel\n"));
    for ([_][]const u8{ "    lda #0", "    tax", "    sta drawCell_chosen_color", "entry_before_reload:", "; zeropage_future_observer", "    beq for_8_done" }) |edit| {
        const changed = try std.mem.replaceOwned(u8, a, before, "    sta drawCell_pixel\n", try std.fmt.allocPrint(a, "    sta drawCell_pixel\n{s}\n", .{edit}));
        try std.testing.expect(!std.mem.eql(u8, changed, before));
        if (try pass.rewrite(a, parsed.program, changed)) |result| {
            const stop = std.mem.indexOf(u8, result, "    sta pixelOffset_pixel\n").?;
            try std.testing.expect(std.mem.indexOf(u8, result[0..stop], "    lda drawCell_pixel\n") != null);
        }
    }
}

test "inline carry guard restores decimal entry and feeds binary ADC without CLC" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = try source(a, "sampleapps/tictactoe/tictactoe.zp64");
    const renamed = try std.mem.replaceOwned(u8, a, text, "pixelOffset", "pointAt");
    const parsed = try parser.parseSource(a, renamed);
    const before = try pipeline.emitBeforeRecurrenceInlineForTest(a, parsed.program);
    const after = try pass.rewrite(a, parsed.program, before) orelse return error.NoInline;
    const prefix = "zeropage_loop_inline_drawCell_pointAt_8_";
    try std.testing.expect(std.mem.indexOf(u8, after, prefix ++ "entry:\n    lda #153\n    adc #1\n    bcs " ++ prefix ++ "decimal\n    ldy pointAt_pixel\n    beq " ++ prefix ++ "seed\n    lda @w zeropage_loop_step_drawCell_pointAt_8_steps,y\n    adc pointAt_offset\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, after, prefix ++ "decimal:\n    lda #16\n" ++ prefix ++ "slow:\n    jsr pointAt\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, after, "zeropage_loop_step_drawCell_pointAt_8_entry:\n    lda #9\n    clc\n    adc #1\n    cmp #10\n") != null);
    for ([_][2][]const u8{
        .{ "    lda #9\n    clc\n    adc #1", "    lda #9\n    sec\n    adc #1" },
        .{ "    clc\n    adc pointAt_offset", "    sec\n    adc pointAt_offset" },
        .{ "    jmp pointAt\n", "    jmp pointAt\n" ++ prefix ++ "decimal:\n" },
    }) |edit| {
        const changed = try std.mem.replaceOwned(u8, a, before, edit[0], edit[1]);
        try std.testing.expect(!std.mem.eql(u8, before, changed));
        try std.testing.expect(try pass.rewrite(a, parsed.program, changed) == null);
    }
}

test "recurrence selector uses Y only across a closed predicate and two killing arms" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = try source(a, "sampleapps/tictactoe/tictactoe.zp64");
    const input = try std.mem.replaceOwned(u8, a, text, "drawCell", "paintTile");
    const parsed = try parser.parseSource(a, input);
    const before = try pipeline.emitBeforeRecurrenceInlineForTest(a, parsed.program);
    const after = try pass.rewrite(a, parsed.program, before) orelse return error.NoInline;
    const selected = "    ldy paintTile_pixel\nzeropage_loop_inline_paintTile_pixelOffset_8_ready:\n    sta paintTile_offset\n    stx paintTile_offset+1\n    sty zeropage_call_arg_2\n    sty glyphFilled_pixel\n";
    try std.testing.expect(std.mem.indexOf(u8, after, selected) != null);
    try std.testing.expect(std.mem.indexOf(u8, after, "if_39_then:\n    clc\n    adc #0\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, after, "if_39_else:\n    adc #0\n") != null);
    try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, after, "    lda paintTile_offset\n"));
    for ([_][2][]const u8{
        .{ "    sta glyphFilled_pixel\n", "    sta paintTile_offset\n" },
        .{ "    sta glyphFilled_pixel\n", "    sta glyphFilled_pixel\n    tya\n" },
        .{ "    sta glyphFilled_pixel\n", "    sta glyphFilled_pixel\n    sty paintTile_selected\n" },
        .{ "    sta glyphFilled_pixel\n", "    sta glyphFilled_pixel\n; zeropage_future_observer\n" },
        .{ "    bcc if_39_else\n", "    bcc if_39_done\n" },
        .{ "    ror zeropage_loop_mask_paintTile_8_low\n", "    ror paintTile_offset\n" },
        .{ "    lda paintTile_offset\n", "    lda paintTile_offset+1\n" },
        .{ "paintTile:\n", "paintTile:\n    bne if_39_then\n" },
    }) |edit| {
        const changed = try std.mem.replaceOwned(u8, a, before, edit[0], edit[1]);
        try std.testing.expect(!std.mem.eql(u8, before, changed));
        if (try pass.rewrite(a, parsed.program, changed)) |result|
            try std.testing.expect(std.mem.indexOf(u8, result, "    ldy paintTile_pixel\n") == null);
    }
}

test "stride index survives both binary exits and is reloaded only after the decimal call" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = try source(a, "sampleapps/tictactoe/tictactoe.zp64");
    const parsed = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, text, "pixelOffset", "locate"));
    const before = try pipeline.emitBeforeRecurrenceInlineForTest(a, parsed.program);
    const after = try pass.rewrite(a, parsed.program, before) orelse return error.NoInline;
    const prefix = "zeropage_loop_inline_drawCell_locate_8_";
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, after, "    jmp " ++ prefix ++ "ready\n"));
    try std.testing.expect(std.mem.indexOf(u8, after, "    jsr locate\n" ++ prefix ++ "done:\n    ldy drawCell_pixel\n" ++ prefix ++ "ready:\n    sta drawCell_offset\n    stx drawCell_offset+1\n    sty zeropage_call_arg_2\n    sty glyphFilled_pixel\n") != null);
    // A different source at the second call must retain its own load.
    for ([_][]const u8{ "drawCell_offset", "drawCell_chosen_color" }) |other| {
        const old = "    lda drawCell_pixel\n    sta zeropage_call_arg_2\n";
        const changed = try std.mem.replaceOwned(u8, a, before, old, try std.fmt.allocPrint(a, "    lda {s}\n    sta zeropage_call_arg_2\n", .{other}));
        try std.testing.expect(!std.mem.eql(u8, changed, before));
        if (try pass.rewrite(a, parsed.program, changed)) |result| {
            try std.testing.expect(std.mem.indexOf(u8, result, prefix ++ "ready:") == null);
            try std.testing.expect(std.mem.indexOf(u8, result, "    ldx locate_pixel\n") != null);
        }
    }
}

test "rotated binary loop consumes a proven startup gap and leaves the decimal loop intact" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = try source(a, "sampleapps/tictactoe/tictactoe.zp64");
    const renamed = try std.mem.replaceOwned(u8, a, text, "drawCell", "paintTile");
    const moved = try std.mem.replaceOwned(u8, a, renamed, "0x0400", "0xc000");
    const parsed = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, moved, "0xd800", "0x9000"));
    const after = try pipeline.emitProgram(a, parsed.program);
    const prefix = "zeropage_loop_inline_paintTile_pixelOffset_8_";
    const stop = std.mem.indexOf(u8, after, "zeropage_resume_init:") orelse return error.NoStartup;
    try std.testing.expect(std.mem.indexOf(u8, after[0..stop], prefix ++ "set:\n    adc #191\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, after[0..stop], "    adc #192\n") != null);
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, after[0..stop], "    adc #144\n"));
    try std.testing.expect(std.mem.indexOf(u8, after, prefix ++ "rotate:\n    sta paintTile_pixel\n    sta pixelOffset_pixel\n    tay\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, after, prefix ++ "binary:\n    sta paintTile_offset\n    stx paintTile_offset+1\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, after, "    cmp #9\n    bcc " ++ prefix ++ "rotate\n    jmp for_8_done\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, after, "    jmp " ++ prefix ++ "binary\n" ++ prefix ++ "decimal:\n    lda #16\n" ++ prefix ++ "slow:\n    jsr pixelOffset\n") != null);
}
