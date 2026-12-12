const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const placement = @import("codegen/tass64/constant_placement.zig");

test "constant placement recovers both groups in complete applications" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
        defer arena.deinit();
        const a = arena.allocator();
        const text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
        const p = (try parser.parseSource(a, text)).program;
        const before = try pipeline.emitBeforeConstantPlacementForTest(a, p);
        const after = try placement.rewrite(a, p, before) orelse return error.NoPlacement;
        try std.testing.expect(std.mem.indexOf(u8, after, "; placed immutable tables bytes=67 ") != null);
        const original = try pipeline.emitBeforeRecurrenceInlineForTest(a, p);
        const inline_text = try @import("codegen/tass64/word_recurrence_inline.zig").rewrite(a, p, original) orelse return error.NoInline;
        const rotation = try @import("codegen/tass64/rotated_loop.zig").plan(a, original, inline_text) orelse return error.NoRotation;
        const final = try placement.rewriteWithRotation(a, p, before, rotation) orelse return error.NoPlacement;
        try std.testing.expect(!std.mem.eql(u8, final, after));
        try std.testing.expectEqualStrings(final, try pipeline.emitProgram(a, p));
        try std.testing.expectEqual(8, std.mem.count(u8, final, "    sta $0400,x\n"));
        try std.testing.expect(std.mem.indexOf(u8, final, "clearScreenLoop:\n    jmp zeropage_clear_unrolled\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, final, "    bne zeropage_clear_unrolled\n    rts\n    .fill 2,0\n") != null);
        const damaged = try std.mem.replaceOwned(u8, a, before, "    lda drawCell_chosen_color\n", "    lda drawCell_cell\n");
        try std.testing.expect(!std.mem.eql(u8, damaged, before));
        const fallback = try placement.rewriteWithRotation(a, p, damaged, rotation) orelse return error.NoPlacement;
        try std.testing.expect(std.mem.indexOf(u8, fallback, "owner=compiler:rotate_") == null);
        try std.testing.expect(try placement.rewrite(a, p, after) == null);
    }
}

test "constant placement rejects escaped and writable tables, wider indices and unproved control" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    const p = (try parser.parseSource(a, text)).program;
    const before = try pipeline.emitBeforeConstantPlacementForTest(a, p);
    const load = "    lda zeropage_arr_win_a,y";
    for ([_][2][]const u8{
        .{ load, "    sta zeropage_arr_win_a,y" },
        .{ load, "    lda #<zeropage_arr_win_a" },
        .{ load, "    lda zeropage_arr_win_a" },
        .{ load, "    lda @b zeropage_arr_win_a,y" },
        .{ load, "    lda zeropage_arr_win_a+1,y" },
        .{ load, "    ldy #8\n    lda zeropage_arr_win_a,y" },
        .{ "    cmp #8\n    bcc for_3_body", "    cmp #9\n    bcc for_3_body" },
        .{ "    jsr blocksLine", "    jsr for_3_body" },
        .{ "    jsr blocksLine", "    jsr zeropage_lookup_3_ready" },
        .{ "    jsr blocksLine", "    jsr zeropage_arr_win_a" },
        .{ "    jsr blocksLine", "    jsr $1550" },
        .{ "    jsr blocksLine", "    jmp (zeropage_ptr_tmp)" },
        .{ "    lda @w zeropage_lookup_55_lo-1,y", "    lda @w zeropage_lookup_55_lo-2,y" },
        .{ "    lda @w zeropage_lookup_55_lo-1,y", "    lda @w zeropage_lookup_55_lo,y" },
        .{ "    lda #<main_game+0", "    lda #<zeropage_arr_win_a" },
        // Replacing a two-byte immediate with a three-byte load moves the
        // old table start from $251a to $251b.
        .{ "    lda #<main_game+0", "    lda $251b" },
        .{ "    lda #<main_game+0", "    lda $255d" },
        .{ "    lda #<main_game+0", "    lda #>zeropage_arr_ai_order" },
        .{ "    lda #<main_game+0", "    lda #<zeropage_lookup_3_lo" },
        .{ "    lda #<main_game+0", "    lda zeropage_lookup_3_lo-1" },
        .{ "    lda #<main_game+0", "    lda #<zeropage_lookup_3_lo-1" },
        .{ "    lda #<main_game+0", "    lda #0\n; zeropage_unknown_observer" },
        .{ "    lda #<main_game+0", "    lda $24ff,x" },
        .{ "zeropage_ptr_tmp = $fb", "zeropage_ptr_tmp = $fc" },
        .{ "    .byte 0,3,6,0,1,2,0,2", "    .byte <winner,3,6,0,1,2,0,2" },
    }) |edit| {
        const changed = try std.mem.replaceOwned(u8, a, before, edit[0], edit[1]);
        try std.testing.expect(!std.mem.eql(u8, changed, before));
        if (try placement.rewrite(a, p, changed) != null) {
            std.debug.print("unexpected table relocation for {s}\n", .{edit[1]});
            return error.UnsafeMove;
        }
    }
    // Keep every existing PC. Removing the terminal return must make the
    // first gap unavailable even though its size is unchanged.
    const open = try std.mem.replaceOwned(u8, a, before, "    rts\n\n; zeropage_section_end owner=function:moveCursor kind=code", "    nop\n\n; zeropage_section_end owner=function:moveCursor kind=code");
    try std.testing.expect(!std.mem.eql(u8, open, before));
    // The other large gap is in range of a different indexed load, so
    // the conservative full-byte check also excludes that alternative.
    try std.testing.expect(try placement.rewrite(a, p, open) == null);
    const renamed = try std.mem.replaceOwned(u8, a, text, "moveCursor", "shiftMarker");
    const renamed_program = (try parser.parseSource(a, renamed)).program;
    const renamed_input = try std.mem.replaceOwned(u8, a, before, "moveCursor", "shiftMarker");
    const shifted = try placement.rewrite(a, renamed_program, renamed_input) orelse return error.NoRenamedPlacement;
    try std.testing.expect(std.mem.indexOf(u8, shifted, "zeropage_arr_win_a:").? < std.mem.indexOf(u8, shifted, "shiftMarker_cursor:").?);
    var configured = p;
    configured.zeropage_options.zero_page.declared = true;
    try std.testing.expect(try placement.rewrite(a, configured, before) == null);
    const public = (try parser.parseSource(a, try std.mem.replaceOwned(u8, a, text, "fn winner(", "export fn winner("))).program;
    try std.testing.expect(try placement.rewrite(a, public, before) == null);
    const alias = (try parser.parseSource(a, try std.mem.replaceOwned(u8, a, text, "@ptrFromInt(0x0400)", "@ptrFromInt(0x1550)"))).program;
    try std.testing.expect(try placement.rewrite(a, alias, before) == null);
}

test "startup placement skips repeated state and moves only private call words" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
        const p = (try parser.parseSource(a, try std.mem.replaceOwned(u8, a, text, "x_history", "prior_marks"))).program;
        const after = try pipeline.emitProgram(a, p);
        const end = std.mem.indexOf(u8, after, "    ldx #>main_game+0").?;
        const startup = after[0..end];
        try std.testing.expect(std.mem.indexOf(u8, startup, "    jmp zeropage_resume_init\n") != null);
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, startup, "    sta zeropage_math_tmp\n"));
        try std.testing.expectEqual(@as(usize, 20), std.mem.count(u8, startup, "    sta main_game_prior_marks+"));
        try std.testing.expect(std.mem.indexOf(u8, startup, "zeropage_call_arg_2:\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, after[end..], "zeropage_call_arg_1:\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, after[end..], "zeropage_math_tmp:\n") != null);
    }
}

test "startup placement refuses prefix observers and indeterminate copy domains" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    const p = (try parser.parseSource(a, text)).program;
    // Put a last-slot operand inside the full 256-byte range of the
    // board copy, beyond its actual nine bytes. Losing the copy proof
    // must now prevent moving even the final argument.
    const emitted = try pipeline.emitBeforeConstantPlacementForTest(a, p);
    const before = try std.mem.replaceOwned(u8, a, emitted, "handleKey:\n    lda handleKey_key", "handleKey:\n    lda zeropage_call_arg_5");
    try std.testing.expect(!std.mem.eql(u8, emitted, before));
    const safe = try placement.rewrite(a, p, before) orelse return error.NoPlacement;
    try std.testing.expect(std.mem.indexOf(u8, safe, "zeropage_resume_init:") != null);
    for ([_][2][]const u8{
        .{ "main:\n    lda #0", "main:\n    lda #0\nextra_entry:" },
        .{ "    sta main_game_board_cells+0", "    sta $d020" },
        .{ "    sta main_game_board_cells+0", "    sta main_game_board_cells+0\n    php" },
        .{ "    sta main_game_board_cells+0", "    sta main_game_board_cells+0\n; zeropage_future_observer" },
        .{ "    ldx #>main_game+0", "    ldx #>zeropage_call_arg_5" },
        .{ "    lda main_game_cursor", "    lda $0930" },
        .{ "    lda main_game_cursor", "    lda $07ff,x" },
        .{ "    lda main_game_cursor", "    lda zeropage_call_arg_5,x" },
        .{ "    lda main_game_cursor", "    lda zeropage_call_arg_5+2" },
        .{ "    cpx #9\n    bne zeropage_copy_103_loop", "    cpx #0\n    bne zeropage_copy_103_loop" },
        .{ "    ldx #0\nzeropage_copy_103_loop:", "    ldx #1\nzeropage_copy_103_loop:" },
        .{ "    jsr handleKey", "    jmp zeropage_copy_103_loop" },
        .{ "zeropage_call_arg_5:\n    .word 0", "zeropage_call_arg_5:\n    .word 1" },
    }) |edit| {
        const changed = try std.mem.replaceOwned(u8, a, before, edit[0], edit[1]);
        try std.testing.expect(!std.mem.eql(u8, before, changed));
        if (try placement.rewrite(a, p, changed)) |result| {
            if (std.mem.indexOf(u8, result, "zeropage_resume_init:") != null) {
                std.debug.print("unexpected startup placement for {s}\n", .{edit[1]});
                return error.UnsafeMove;
            }
        }
    }
}

test "display store planning shares true return tails on both complete applications" {
    const runs = @import("codegen/tass64/display_runs.zig");
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
        defer arena.deinit();
        const a = arena.allocator();
        const text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
        const p = (try parser.parseSource(a, try std.mem.replaceOwned(u8, a, text, "renderOutcome", "paintResult"))).program;
        const asm_text = try pipeline.emitProgram(a, p);
        const first = std.mem.indexOf(u8, asm_text, "\npaintResult:\n").?;
        const last = std.mem.indexOfPos(u8, asm_text, first, "; zeropage_section_end owner=function:paintResult kind=code").?;
        var lines: std.ArrayList([]const u8) = .empty;
        var it = std.mem.splitScalar(u8, asm_text[first..last], '\n');
        while (it.next()) |line| try lines.append(a, line);
        const result = try runs.plan(a, lines.items, "tmp", "fold") orelse return error.NoPlan;
        try std.testing.expectEqual(11, result.packets);
        try std.testing.expectEqual(4, result.joins);
        try std.testing.expectEqual(7, std.mem.count(u8, result.text, "    jsr setBorderAsm\n"));
    }
}

test "direct display compaction preserves stores and rejects public, configured and observable programs" {
    const src = "const c64=@import(\"c64\"); fn draw()void { c64.screen.putsAt(0,0,\"CODING ON THE C64\"); } export fn main()void { draw(); }";
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const p = (try parser.parseSource(a, src)).program;
    const before = try pipeline.emitBeforeConstantPlacementForTest(a, p);
    const after = try pipeline.emitProgram(a, p);
    try std.testing.expect(std.mem.indexOf(u8, after, "    stx zeropage_literal_save\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, after, "    ldx zeropage_literal_save\n    lda #1\n    sta $d810\n") != null);
    try std.testing.expectEqual(34, std.mem.count(u8, after, " $d8") + std.mem.count(u8, after, " $04"));
    const display = @import("codegen/tass64/display_placement.zig");
    try std.testing.expect(try display.rewrite(a, p, after) == null);
    for ([_][]const u8{ "lda $0100", "lda $08a0", "lda $07ff,x", "lda #<draw", "tsx", "jmp $080e", "sta (zeropage_ptr_tmp),y", "lda $ffff,x", "lda $d800", "sta $0001", "jsr $ffe4", "; zeropage_unknown" }) |bad| {
        const changed = try std.mem.replaceOwned(u8, a, before, "\ndraw:\n", try std.fmt.allocPrint(a, "\ndraw:\n    {s}\n", .{bad}));
        try std.testing.expect(!std.mem.eql(u8, before, changed));
        try std.testing.expect(try display.rewrite(a, p, changed) == null);
    }
    var configured = p;
    configured.zeropage_options.zero_page.declared = true;
    try std.testing.expect(try display.rewrite(a, configured, before) == null);
    const public = (try parser.parseSource(a, try std.mem.replaceOwned(u8, a, src, "fn draw", "export fn draw"))).program;
    try std.testing.expect(try display.rewrite(a, public, before) == null);
}

test "closed display paths share their prefix and pay for a repeated clear body" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const src =
        \\const c64 = @import("c64");
        \\fn draw(ok: bool) void {
        \\    if (ok) {
        \\        c64.screen.putsAt(2, 2, "SHARED PREFIX OK");
        \\    } else {
        \\        c64.screen.putsAt(2, 2, "SHARED PREFIX NO");
        \\    }
        \\}
        \\export fn main() void {
        \\    c64.screen.clear();
        \\    draw(true);
        \\    draw(false);
        \\}
    ;
    const p = (try parser.parseSource(a, src)).program;
    const after = try pipeline.emitProgram(a, p);
    try std.testing.expectEqual(1, std.mem.count(u8, after, "    sta $0452\n"));
    try std.testing.expectEqual(2, std.mem.count(u8, after, "    sta $0400,x\n"));
    try std.testing.expectEqual(2, std.mem.count(u8, after, "    jsr draw\n"));
    try std.testing.expectEqual(2, std.mem.count(u8, after, "    ldx zeropage_literal_save\n"));
}
