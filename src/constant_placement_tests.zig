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
        try std.testing.expect(std.mem.indexOf(u8, final, "    bne zeropage_clear_unrolled\n    rts\n    .fill 1,0\n") != null);
        try std.testing.expectEqual(16, std.mem.count(u8, final, "    stx zeropage_literal_save\n"));
        try std.testing.expectEqual(5, std.mem.count(u8, final, "    jmp zeropage_display_tail_"));
        try std.testing.expect(std.mem.indexOf(u8, final, "    ldy glyphFilled_pixel\n    iny\n    cpy #9\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, final, "    adc zeropage_ptr_tmp\n    bcc zeropage_loop_inline_") != null);
        try std.testing.expect(std.mem.indexOf(u8, final, "renderMode:\n    stx zeropage_literal_save\n    ldx #1\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, final, "    lda renderMode_mode\n    cmp #1\n    bne ") != null);
        const narrow = "    sty glyphFilled_pixel\n    lsr zeropage_loop_mask_drawCell_8_low\n";
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, final, narrow));
        try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, final, "    lsr zeropage_loop_mask_drawCell_8_high\n"));
        const placed = try rotation.apply(a, p, after, 1248) orelse return error.NoRotation;
        const display = @import("codegen/tass64/display_placement.zig");
        for ([_][2][]const u8{
            .{ "    lda #<main_game+0", "    lda #<main_game+1" },
            .{ "    lda #<main_game+0", "    lda #<drawCell_offset" },
            .{ "    jsr $ffe4", "    jsr $ffcf" },
            .{ "    sta $d020", "    sta $01ff" },
            .{ "    lda zeropage_arr_win_a,y", "    sta zeropage_arr_win_a,y" },
            .{ "    lda zeropage_arr_win_b,y", "    lda zeropage_arr_win_b+1,y" },
            .{ "    lda zeropage_arr_ai_order,y", "    lda #<renderMode_mode" },
            .{ "    .fill 2,0\n; zeropage_section_end owner=compiler:clear_unrolled", "    .fill 1,0\n; zeropage_section_end owner=compiler:clear_unrolled" },
        }) |edit| {
            const bad = try std.mem.replaceOwned(u8, a, placed, edit[0], edit[1]);
            try std.testing.expect(!std.mem.eql(u8, bad, placed));
            try std.testing.expect(try display.indirect(a, p, bad, 1248) == null);
        }
        const packed_text = try display.indirect(a, p, placed, 1248) orelse return error.NoDisplay;
        const publication = @import("codegen/tass64/rotate_publication.zig");
        const published = try publication.rewrite(a, p, packed_text, 1248, rotation) orelse return error.NoPublication;
        const calls = @import("codegen/tass64/display_calls.zig");
        const scheduled = try calls.rewrite(a, p, published, 1248, rotation.owner) orelse return error.NoForwarding;
        try std.testing.expect(std.mem.indexOf(u8, scheduled, "    sta drawBoard_i\n    tay\n    lda #0\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, scheduled, "    lda drawBoard_i\n    tay\n") == null);
        const slots = @import("codegen/tass64/display_slots.zig");
        const compact = try slots.rewrite(a, p, scheduled, 1248, rotation.owner) orelse return error.NoSlots;
        const screen = @import("codegen/tass64/screen_page.zig");
        const unpruned = try screen.rewrite(a, p, compact, 1248, rotation) orelse return error.NoScreenPage;
        const message = std.mem.indexOf(u8, unpruned, "\nrenderMessage:\n").?;
        const outcome = std.mem.indexOf(u8, unpruned, "\nrenderOutcome:\n").?;
        try std.testing.expectEqual(std.mem.endsWith(u8, path, "_idiomatic.zp64"), message < outcome);
        const prune = @import("codegen/tass64/private_placement.zig");
        try std.testing.expectEqualStrings(final, try prune.rewrite(a, p, scheduled, unpruned, 1248, rotation) orelse return error.NoPruning);
        try std.testing.expect(std.mem.indexOf(u8, final, "\nglyphFilled:\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, final, "glyphFilled_cell:\n    .byte 0\nglyphFilled_selected:\n    .byte 0\nglyphFilled_pixel:\n") != null);
        try std.testing.expect(try prune.rewrite(a, p, scheduled, final, 1248, rotation) == null);
        for ([_][2][]const u8{
            .{ "    jsr glyphColor", "    jsr glyphFilled" },
            .{ "    jsr glyphColor", "    lda #<glyphFilled" },
            .{ "    jsr glyphColor", "    lda $01ff" },
            .{ "    jsr glyphColor", "    jmp zeropage_loop_step_drawCell_pixelOffset_8_entry" },
            .{ "    jsr glyphColor", "    jmp for_8_body" },
            .{ "    jsr glyphColor", "    jmp zeropage_loop_inline_drawCell_pixelOffset_8_rotate" },
            .{ "    cmp #9\n    bcs zeropage_selector_add_", "    cmp #10\n    bcs zeropage_selector_add_" },
            .{ "    cpy #9\n    bcc zeropage_loop_inline_", "    cpy #10\n    bcc zeropage_loop_inline_" },
            .{ "    rts\n    rts\n; zeropage_section_end owner=function:pixelOffset", "    rts\n    nop\n; zeropage_section_end owner=function:pixelOffset" },
        }) |edit| {
            const bad = try std.mem.replaceOwned(u8, a, unpruned, edit[0], edit[1]);
            try std.testing.expect(!std.mem.eql(u8, bad, unpruned));
            try std.testing.expect(try prune.rewrite(a, p, scheduled, bad, 1248, rotation) == null);
        }
        // Use a real interior entry from this build. The two source
        // variants assign different statement IDs to the same predicate.
        const guard = "glyphFilled:\n    lda glyphFilled_cell\n    cmp #0\n    bne ";
        const interior = (std.mem.indexOf(u8, unpruned, guard) orelse return error.NoGuard) + guard.len;
        const target = std.mem.sliceTo(unpruned[interior..], '\n');
        const jump = try std.fmt.allocPrint(a, "    jmp {s}", .{target});
        const live = try std.mem.replaceOwned(u8, a, unpruned, "    jsr glyphColor", jump);
        try std.testing.expect(try prune.rewrite(a, p, scheduled, live, 1248, rotation) == null);
        for (p.functions) |*func| {
            if (!std.mem.eql(u8, func.name, "glyphFilled")) continue;
            func.exported = true;
            defer func.exported = false;
            try std.testing.expect(try prune.rewrite(a, p, scheduled, unpruned, 1248, rotation) == null);
        }
        try std.testing.expect(try screen.rewrite(a, p, final, 1248, rotation) == null);
        try std.testing.expect(try screen.rewrite(a, p, compact, 2048, rotation) == null);
        const prefix = "zeropage_loop_inline_drawCell_pixelOffset_8_";
        try std.testing.expect(std.mem.indexOf(u8, final, prefix ++ "screen:\n    ldy #0\n    stx zeropage_ptr_tmp+1\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, final, "    txa\n    adc #211\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, final, "    sbc #4\n    tax\n    jmp " ++ prefix ++ "exit") != null);
        for ([_][2][]const u8{
            .{ "    .byte 0,1,1,38,1,1,38,1,1", "    .byte 0,1,1,39,1,1,38,1,1" },
            .{ "    jsr $ffe4", "    jmp " ++ prefix ++ "masked" },
            .{ "    jsr $ffe4", "    jmp " ++ prefix ++ "binary" },
            .{ "    sta $d020", "    sta $090f" },
            .{ "    adc #216", "    adc #217" },
            .{ "    ldy #0\n    txa\n    bcs " ++ prefix, "    ldy #1\n    txa\n    bcs " ++ prefix },
            .{ "    adc #1\n    bcs " ++ prefix, "    adc #2\n    bcs " ++ prefix },
            .{ "    jmp " ++ prefix ++ "binary", "    jmp " ++ prefix ++ "rotate" },
        }) |edit| {
            const bad = try std.mem.replaceOwned(u8, a, compact, edit[0], edit[1]);
            try std.testing.expect(!std.mem.eql(u8, bad, compact));
            try std.testing.expect(try screen.rewrite(a, p, bad, 1248, rotation) == null);
        }
        try std.testing.expect(try slots.rewrite(a, p, final, 1248, rotation.owner) == null);
        const prior = try placement.Image.scan(a, p, scheduled, 1248) orelse return error.NoImage;
        const now = try placement.Image.scan(a, p, unpruned, 1248) orelse return error.NoImage;
        const packed_image = try placement.Image.scan(a, p, final, 1248) orelse return error.NoImage;
        const unstaged = try prune.optimize(a, p, scheduled, unpruned, 1248, rotation, false) orelse return error.NoPruning;
        const initial = try placement.Image.scan(a, p, unstaged, 1248) orelse return error.NoInitial;
        try std.testing.expectEqual(now.pc[now.lines.len] - 201, initial.pc[initial.lines.len]);
        const staged = try prune.optimize(a, p, scheduled, unpruned, 1248, rotation, true) orelse return error.NoStaging;
        const staged_image = try placement.Image.scan(a, p, staged, 1248) orelse return error.NoStagedImage;
        try std.testing.expectEqual(initial.pc[initial.lines.len] - 22, staged_image.pc[staged_image.lines.len]);
        const compacted = try prune.compact(a, p, staged, 1248, rotation) orelse return error.NoCompact;
        const compact_image = try placement.Image.scan(a, p, compacted, 1248) orelse return error.NoCompactImage;
        try std.testing.expectEqual(staged_image.pc[staged_image.lines.len] - 87, compact_image.pc[compact_image.lines.len]);
        try std.testing.expectEqual(compact_image.pc[compact_image.lines.len] - 53, packed_image.pc[packed_image.lines.len]);
        try std.testing.expectEqualStrings(final, try prune.specialize(a, p, compacted, 1248, rotation) orelse return error.NoSeed);
        try std.testing.expect(try prune.specialize(a, p, final, 1248, rotation) == null);
        try std.testing.expect(std.mem.indexOf(u8, final, "    sta drawCell_base\n    sta pixelOffset_base\n    stx drawCell_base+1\n    stx pixelOffset_base+1") != null);
        try std.testing.expect(std.mem.indexOf(u8, final, "    clc\n    lda #153\n    adc #1\n    bcs for_8_top\n    ldy #0") != null);
        try std.testing.expect(std.mem.indexOf(u8, final, "    adc #1\n" ++ prefix ++ "decimal:\n    lda #16") != null);
        for ([_][2][]const u8{
            .{ "pixelOffset:\n    ldx pixelOffset_base+1", "pixelOffset:\n    cld" },
            .{ "pixelOffset:\n    ldx pixelOffset_base+1", "pixelOffset:\n    jsr glyphColor" },
            .{ "    lda glyphColor_selected", "    lda glyphFilled_cell" },
            .{ "    lda glyphColor_selected", "    lda pixelOffset_base+1" },
            .{ "    lda glyphColor_selected", "    ldx glyphColor_selected" },
            .{ "    lda glyphColor_selected", "    sta drawCell_base" },
            .{ "    lda glyphColor_selected", "    lda (zeropage_ptr_tmp),y" },
            .{ "    lda drawCell_base+1", "    lda drawCell_base" },
            .{ "    sta glyphFilled_selected", "    sta glyphFilled_cell" },
            .{ "    jsr $ffe4", "    jmp zeropage_forward_staged" },
            .{ "    jsr $ffe4", "    jsr zeropage_forward_leaf" },
            .{ "    jsr $ffe4", "    jmp for_8_top" },
            .{ "    jsr $ffe4", "    jmp " ++ prefix ++ "seed" },
            .{ "    lda #0\n    sta drawCell_for_8_index", "    lda #1\n    sta drawCell_for_8_index" },
            .{ "    sty pixelOffset_pixel", "    sty pixelOffset_base" },
            .{ "    stx pixelOffset_offset+1\n    stx drawCell_offset+1", "    stx drawCell_offset+1\n    stx drawCell_offset+1" },
            .{ "    cpy #9\n    bcc " ++ prefix, "    cpy #10\n    bcc " ++ prefix },
            .{ "    lda #153\n    adc #1", "    lda #152\n    adc #1" },
        }) |edit| {
            const bad = try std.mem.replaceOwned(u8, a, compacted, edit[0], edit[1]);
            try std.testing.expect(!std.mem.eql(u8, bad, compacted));
            try std.testing.expect(try prune.specialize(a, p, bad, 1248, rotation) == null);
        }
        const step = "zeropage_loop_step_drawCell_pixelOffset_8_";
        try std.testing.expect(!packed_image.labels.contains(step ++ "entry"));
        try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, compacted, "lda @w " ++ step ++ "steps,y"));
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, final, "lda @w " ++ step ++ "steps,y"));
        try std.testing.expect(std.mem.indexOf(u8, final, "    jsr pixelOffset\n") != null);
        for ([_][]const u8{ "zeropage_selector_add_20_table", step ++ "steps" }, [_]u32{ 24, 77 }) |table, delta| {
            const addr = packed_image.labels.get(table) orelse return error.LostTable;
            try std.testing.expectEqual(staged_image.labels.get(table).? - delta, addr);
            try std.testing.expect((addr & 255) + 9 <= 256);
        }
        try std.testing.expect(try prune.compact(a, p, final, 1248, rotation) == null);
        for ([_][2][]const u8{
            .{ "    jsr glyphColor", "    jsr " ++ step ++ "seed" },
            .{ "    jsr glyphColor", "    jmp " ++ step ++ "steps" },
            .{ "    jsr glyphColor", "    lda #<" ++ step ++ "steps" },
            .{ "    jsr glyphColor", "    lda " ++ step ++ "steps+1,x" },
            .{ "    cmp #9\n    bcs zeropage_selector_add_", "    cmp #10\n    bcs zeropage_selector_add_" },
            .{ "    .fill 10,0\n; zeropage_section_begin owner=function:pixelOffset", "    nop\n; zeropage_section_begin owner=function:pixelOffset" },
            .{ "    .byte 0,1,1,38,1,1,38,1,1", "    .byte 0,1,1,38,1,1,38,1" },
            .{ "    rts\n    rts\n; zeropage_section_end owner=function:pixelOffset", "    rts\n    nop\n; zeropage_section_end owner=function:pixelOffset" },
        }) |edit| {
            const bad = try std.mem.replaceOwned(u8, a, staged, edit[0], edit[1]);
            try std.testing.expect(!std.mem.eql(u8, bad, staged));
            try std.testing.expect(try prune.compact(a, p, bad, 1248, rotation) == null);
        }
        const staging = @import("codegen/tass64/display_arguments.zig");
        try std.testing.expect(try staging.rewrite(a, p, packed_image, rotation) == null);
        try std.testing.expect(std.mem.indexOf(u8, final, "    stx drawCell_color+1\n    stx zeropage_call_arg_1+1\n    lda drawBoard_cursor\n    sta drawCell_cursor\n    sta zeropage_call_arg_4\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, final, "    sta drawCell_cell\n    sty zeropage_call_arg_3\n    sty drawCell_index\n    jmp zeropage_scheduled_call_") != null);
        try std.testing.expect(std.mem.indexOf(u8, final, "    lda drawCell_index\n    sta cellOffset_index\n    jsr cellOffset") != null);
        // Each edge of the private diamond, every incoming register,
        // the first-iteration proof, aliasing and split-entry guards.
        for ([_][2][]const u8{
            .{ "cmp_82_true:\n    lda #1", "cmp_82_true:\n    lda zeropage_call_arg_0" },
            .{ "cmp_82_false:\n    lda #0", "cmp_82_false:\n    lda zeropage_call_arg_2" },
            .{ "    lda drawCell_index\n    cmp drawCell_cursor", "    adc drawCell_index\n    cmp drawCell_cursor" },
            .{ "    lda drawCell_index\n    cmp drawCell_cursor", "    lda drawCell_index,x\n    cmp drawCell_cursor" },
            .{ "    lda drawCell_index\n    cmp drawCell_cursor", "    bne cmp_82_true\n    cmp drawCell_cursor" },
            .{ "    lda cellOffset_index", "    lda zeropage_call_arg_0" },
            .{ "    sta drawCell_chosen_color", "    sta zeropage_call_arg_4" },
            .{ "    sta drawCell_chosen_color", "    sta zeropage_call_arg_1+1" },
            .{ "    sta drawCell_chosen_color", "    sta drawBoard_cursor" },
            .{ "    sta drawCell_chosen_color", "    lda (zeropage_ptr_tmp),y" },
            .{ "    sta drawCell_chosen_color", "    sta (zeropage_ptr_tmp),y" },
            .{ "    lda #0\n    sta drawCell_for_8_index", "    lda #9\n    sta drawCell_for_8_index" },
            .{ "    jsr glyphColor", "    jmp for_9_body" },
            .{ "    jsr glyphColor", "    jsr $ffe4" },
            .{ "    sta drawBoard_i+1", "    sta zeropage_call_arg_4" },
        }) |edit| {
            const prefix_id = if (std.mem.endsWith(u8, path, "_idiomatic.zp64")) @as([]const u8, "cmp_84_") else "cmp_82_";
            const bad = try std.mem.replaceOwned(u8, a, unstaged, try std.mem.replaceOwned(u8, a, edit[0], "cmp_82_", prefix_id), try std.mem.replaceOwned(u8, a, edit[1], "cmp_82_", prefix_id));
            try std.testing.expect(!std.mem.eql(u8, bad, unstaged));
            const changed = try placement.Image.scan(a, p, bad, 1248) orelse continue;
            try std.testing.expect(try staging.rewrite(a, p, changed, rotation) == null);
        }
        try std.testing.expectEqual(prior.pc[prior.lines.len] - 50, now.pc[now.lines.len]);
        try std.testing.expectEqual(prior.labels.get("zeropage_forward_staged").? - 9, now.labels.get("zeropage_math_tmp").?);
        try std.testing.expectEqual(prior.labels.get("zeropage_scheduled_call_drawBoard_9").? - 29, now.labels.get("keyboardWaitPetscii").?);
        for ([_][2][]const u8{
            .{ "    stx $047f", "    stx $01ff" },
            .{ "    stx $d87a", "    stx $dc00" },
            .{ "    jmp zeropage_forward_staged", "    jsr zeropage_forward_staged" },
            .{ "zeropage_ptr_value:\n    .word 0", "zeropage_ptr_value:\n    .word 1" },
            .{ "    sta $d020", "    sta $01ff" },
            .{ "    lda #<main_game+0", "    lda #<zeropage_math_tmp" },
            .{ "    jsr $ffe4", "    jsr $ffcf" },
            .{ "    lda zeropage_arr_win_a,y", "    lda zeropage_call_arg_0,y" },
        }) |edit| {
            const bad = try std.mem.replaceOwned(u8, a, scheduled, edit[0], edit[1]);
            try std.testing.expect(!std.mem.eql(u8, bad, scheduled));
            try std.testing.expect(try slots.rewrite(a, p, bad, 1248, rotation.owner) == null);
        }
        for ([_][2][]const u8{
            .{ "    pla\n    plp", "    pla\n    pla" },
            .{ "    bne keyboardWaitPetsciiUp", "    beq keyboardWaitPetsciiUp" },
            .{ "    nop\nzeropage_scheduled_call_drawBoard_9:", "    rts\nzeropage_scheduled_call_drawBoard_9:" },
        }) |edit| {
            const bad = try std.mem.replaceOwned(u8, a, scheduled, edit[0], edit[1]);
            try std.testing.expect(!std.mem.eql(u8, bad, scheduled));
            const partial = try slots.rewrite(a, p, bad, 1248, rotation.owner) orelse return error.MissingSlotsFallback;
            const fallback_image = try placement.Image.scan(a, p, partial, 1248) orelse return error.NoImage;
            try std.testing.expectEqual(prior.pc[prior.lines.len] - 9, fallback_image.pc[fallback_image.lines.len]);
            try std.testing.expectEqual(prior.labels.get("keyboardWaitPetscii"), fallback_image.labels.get("keyboardWaitPetscii"));
        }
        try std.testing.expect(try calls.rewrite(a, p, final, 1248, rotation.owner) == null);
        for ([_][2][]const u8{
            .{ "    lda glyphColor_selected", "    sta zeropage_call_arg_1" },
            .{ "    sta glyphFilled_selected", "    sta drawCell_cell" },
            .{ "    sta drawCell_chosen_color", "    sta zeropage_call_arg_0" },
            .{ "    sta glyphColor_cell", "    sta glyphColor_selected" },
            .{ "    lda drawBoard_i\n    tay", "    lda drawBoard_i\n    tax" },
            .{ "    sta drawBoard_i+1", "    sty drawBoard_i+1" },
            .{ "    sta pixelOffset_offset\n", "    sta drawCell_cursor\n" },
            .{ "    sta drawCell_offset\n", "    sta drawCell_screen\n" },
            .{ "    sta drawCell_selected", "    sta (zeropage_ptr_tmp),y" },
            .{ "    jsr $ffe4", "    jmp for_9_body" },
            .{ "    sta drawCell_cursor", "    sta drawCell_color" },
            .{ "    lda drawBoard_cursor", "    lda drawBoard_i" },
            .{ "    sta glyphFilled_selected", "    cmp glyphFilled_selected" },
            .{ "    adc #216\n    sta zeropage_ptr_tmp+1", "    adc #25\n    sta zeropage_ptr_tmp+1" },
            .{ "    jsr $ffe4", "    jsr drawCell" },
        }) |edit| {
            const bad = try std.mem.replaceOwned(u8, a, published, edit[0], edit[1]);
            try std.testing.expect(!std.mem.eql(u8, bad, published));
            try std.testing.expect(try calls.rewrite(a, p, bad, 1248, rotation.owner) == null);
        }
        try std.testing.expect(try publication.rewrite(a, p, final, 1248, rotation) == null);
        for ([_][2][]const u8{
            .{ "    .fill 32,0", "    .fill 31,0" },
            .{ "    lda drawCell_chosen_color", "    lda drawCell_pixel" },
            .{ "    jsr $ffe4", "    jmp zeropage_loop_inline_drawCell_pixelOffset_8_high" },
            .{ "    sta $d020", "    sta $08e1" },
        }) |edit| {
            const changed_text = try std.mem.replaceOwned(u8, a, packed_text, edit[0], edit[1]);
            try std.testing.expect(!std.mem.eql(u8, packed_text, changed_text));
            try std.testing.expect(try publication.rewrite(a, p, changed_text, 1248, rotation) == null);
        }
        for ([_][2][]const u8{
            .{ "    lda #1\n    sta zeropage_loop_mask_drawCell_8_high", "    lda #3\n    sta zeropage_loop_mask_drawCell_8_high" },
            .{ "    lda #0\n    sta drawCell_for_8_index", "    lda #2\n    sta drawCell_for_8_index" },
            .{ "    jsr $ffe4", "    jmp zeropage_loop_mask_drawCell_8_ready" },
            .{ "    jsr $ffe4", "    jmp for_8_top" },
        }) |edit| {
            const changed = try std.mem.replaceOwned(u8, a, packed_text, edit[0], edit[1]);
            try std.testing.expect(!std.mem.eql(u8, changed, packed_text));
            const wide = try publication.rewrite(a, p, changed, 1248, rotation) orelse return error.MissingWideFallback;
            try std.testing.expect(std.mem.indexOf(u8, wide, narrow) == null);
        }
        const image = try placement.Image.scan(a, p, packed_text, 1248) orelse return error.NoImage;
        const seed = image.labels.get("zeropage_loop_inline_drawCell_pixelOffset_8_seed") orelse return error.NoSeed;
        const observer = try std.fmt.allocPrint(a, "    sta ${x}", .{seed + 13});
        const exposed = try std.mem.replaceOwned(u8, a, packed_text, "    sta $d020", observer);
        try std.testing.expect(try publication.rewrite(a, p, exposed, 1248, rotation) == null);
        var alias = rotation;
        alias.code = try std.mem.replaceOwned(u8, a, rotation.code, "    lda drawCell_chosen_color", "    lda drawCell_pixel");
        const aliased = try std.mem.replaceOwned(u8, a, packed_text, rotation.code, alias.code);
        try std.testing.expect(try publication.rewrite(a, p, aliased, 1248, alias) == null);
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
        const asm_text = try pipeline.emitBeforeConstantPlacementForTest(a, p);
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

const occupancy = @import("codegen/tass64/occupancy.zig");

test "occupancy bounds follow record roles across different pointer and value callers" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
        defer arena.deinit();
        const a = arena.allocator();
        var text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
        for ([_][2][]const u8{ .{ "applyMove", "insert" }, .{ "move_count", "size" }, .{ "Game", "State" }, .{ "game", "state" }, .{ "cells", "entries" } }) |edit|
            text = try std.mem.replaceOwned(u8, a, text, edit[0], edit[1]);
        const p = (try parser.parseSource(a, text)).program;
        const proof = try occupancy.prove(a, p) orelse return error.MissingBound;
        try std.testing.expectEqual(64, proof.bytes);
        try std.testing.expectEqual(9, proof.capacity);
        try std.testing.expectEqualStrings("state", proof.root);
    }
}

test "occupancy refuses unbalanced mutations, aliased owners and unchecked readers" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const src = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    for ([_][2][]const u8{
        .{ ".move_count = 0,", ".move_count = 1," },
        .{ ".turn = .x,", ".turn = .empty," },
        .{ ".empty, .empty,", ".x, .empty," },
        .{ "game.move_count = 0;", "game.move_count = 1;" },
        .{ "game.turn = Cell.x;", "game.turn = Cell.empty;" },
        .{ "for (0..9) |i| {\n        game.", "for (0..8) |i| {\n        game." },
        .{ "game.moves[i]", "game.moves[9]" },
        .{ "game.x_history[j]", "game.x_history[10]" },
        .{ "index >= 9", "index >= 10" },
        .{ "game.board.cells[index] !=", "game.board.cells[index] ==" },
        .{ "game.board.cells[index] !=", "game.board.cells[0] !=" },
        .{ "board.cells[index] = turn;", "board.cells[0] = turn;" },
        .{ "board.cells[index] = turn;", "board.cells[index] = Cell.empty;" },
        .{ "game.moves[move_count]", "game.moves[index + 1]" },
        .{ "move_count + 1;", "move_count + 2;" },
        .{ "game.o_history[move_count]", "game.o_history[move_count + 1]" },
        .{ "else => .x,", "else => .empty," },
        .{ "board.cells[i] = Cell.empty;\n            if", "board.cells[i] = mark;\n            if" },
        .{ "const won = winner(board);", "board.cells[0] = Cell.empty; const won = winner(board);" },
        .{ "fn winner(board: *Board) Cell {", "fn winner(board: *Board) Cell { board.cells[0] = .empty;" },
        .{ "game.cursor = moveCursor", "game.move_count = 13; game.cursor = moveCursor" },
        .{ "game.cursor = moveCursor", "game_move_count = 13; game.cursor = moveCursor" },
        .{ "const game_ptr: *Game", "const escape = &game.move_count; const game_ptr: *Game" },
        .{ "handleKey(game_ptr, key);", "game.move_count = 13; handleKey(game_ptr, key);" },
        .{ "fn applyMove(", "export fn applyMove(" },
        .{ "0, 3, 6, 0,", "200, 3, 6, 0," },
        .{ "board.cells[a]", "board.cells[200]" },
        .{ "sta $d020", "sta $01fe" },
    }) |edit| {
        const text = try std.mem.replaceOwned(u8, a, src, edit[0], edit[1]);
        try std.testing.expect(!std.mem.eql(u8, src, text));
        const p = (try parser.parseSource(a, text)).program;
        if (try occupancy.prove(a, p) != null) {
            std.debug.print("unexpected proof for {s}\n", .{edit[1]});
            return error.UnsafeBound;
        }
    }
}
