const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");

fn source(a: std.mem.Allocator, path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}

test "loop call scheduling retains the indexed read before all formal writes in both applications" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const parsed = try parser.parseSource(a, try source(a, path));
        const after = try pipeline.emitBeforeConstantPlacementForTest(a, parsed.program);
        const initial = try pipeline.emitBeforeWordRecurrenceForTest(a, parsed.program);
        const plan = try scheduler.plan(a, parsed.program, initial) orelse return error.MissingPlan;
        const prior = try pipeline.emitBeforeLoopCallsForTest(a, parsed.program);
        try std.testing.expectEqualStrings(after, (try plan.apply(a, prior)).?);
        const body = after[std.mem.indexOf(u8, after, "for_9_body:").?..std.mem.indexOf(u8, after, "for_9_next:").?];
        try std.testing.expect(std.mem.indexOf(u8, body, "; loop call scheduling owner=drawBoard callee=drawCell ") != null);
        try std.testing.expect(std.mem.indexOf(u8, body, "lda zeropage_call_arg_") == null);
        try std.testing.expect(std.mem.indexOf(u8, body, "    jsr drawCell\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, body, "    sty drawCell_index\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, body, "    ldx #4\n    sta zeropage_call_arg_0\n") != null);
        const read = std.mem.indexOf(u8, body, "lda drawBoard_board_cells,y") orelse std.mem.indexOf(u8, body, "lda (zeropage_ptr_tmp),y").?;
        try std.testing.expect(std.mem.indexOf(u8, body[0..read], "drawCell_") == null);
        try std.testing.expect(std.mem.indexOf(u8, after, "; word recurrence inline owner=drawCell callee=pixelOffset") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "; exact flag flow owner=drawCell definitions=2") != null);
    }
}

const scheduler = @import("codegen/tass64/loop_call_scheduling.zig");

test "loop call scheduling rejects aliases stale literals calls foreign entries and changed caller" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = try source(a, "sampleapps/tictactoe/tictactoe_idiomatic.zp64");
    const parsed = try parser.parseSource(a, text);
    const p = parsed.program;
    const input = try pipeline.emitBeforeWordRecurrenceForTest(a, p);
    const plan = try scheduler.plan(a, p, input) orelse return error.MissingPlan;
    for ([_][2][]const u8{
        .{ "drawBoard:\n    ldx #4", "drawBoard:\n    ldx #5" },
        .{ "    lda drawBoard_cursor\n    sta zeropage_call_arg_4", "    lda drawCell_cell\n    sta zeropage_call_arg_4" },
        .{ "    lda drawBoard_cursor\n    sta zeropage_call_arg_4", "    lda (zeropage_ptr_tmp),y\n    sta zeropage_call_arg_4" },
        .{ "    sta drawCell_screen+1\n", "    sta drawCell_screen\n" },
        .{ "    sta drawCell_index\n", "    sta @b drawCell_index\n" },
        .{ "    sta zeropage_call_arg_3\n    lda drawBoard_cursor", "    sta zeropage_call_arg_3\n    jsr drawCell\n    lda drawBoard_cursor" },
        .{ "    sta zeropage_call_arg_3\n    lda drawBoard_cursor", "    sta zeropage_call_arg_3\n    bne alt\nalt:\n    lda drawBoard_cursor" },
        .{ "    sta zeropage_call_arg_2\n    lda drawBoard_i", "    sta zeropage_call_arg_2\n    inc zeropage_call_arg_0\n    lda drawBoard_i" },
        .{ "    sta zeropage_call_arg_2\n    lda drawBoard_i", "    sta zeropage_call_arg_2\n; zeropage_future_observer register=a\n    lda drawBoard_i" },
        .{ "    lda (zeropage_ptr_tmp),y\n    sta zeropage_call_arg_2\n    lda drawBoard_i", "    lda (zeropage_ptr_tmp),y\n    inx\n    sta zeropage_call_arg_2\n    lda drawBoard_i" },
    }) |change| {
        const altered = try std.mem.replaceOwned(u8, a, input, change[0], change[1]);
        try std.testing.expect(!std.mem.eql(u8, input, altered));
        try std.testing.expect((try scheduler.plan(a, p, altered)) == null);
        try std.testing.expect((try plan.apply(a, altered)) == null);
    }
    const collision = try std.mem.concat(a, u8, &.{ input, plan.label, ":\n" });
    try std.testing.expect((try plan.apply(a, collision)) == null);
    const public = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, text, "fn drawCell(", "export fn drawCell("));
    try std.testing.expect((try scheduler.plan(a, public.program, input)) == null);
    var configured = p;
    configured.zeropage_options.zero_page.declared = true;
    try std.testing.expect((try scheduler.plan(a, configured, input)) == null);
}

test "loop call scheduling binds renamed eight trip loop, distinct low bytes and live Y" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var text = try source(a, "sampleapps/tictactoe/tictactoe.zp64");
    for ([_][2][]const u8{ .{ "drawBoard", "paintBoard" }, .{ "drawCell", "paintTile" }, .{ "for (0..9) |i| {\n        paintTile", "for (0..8) |i| {\n        paintTile" }, .{ "@ptrFromInt(0x0400)", "@ptrFromInt(0x0401)" } }) |change| {
        try std.testing.expect(std.mem.indexOf(u8, text, change[0]) != null);
        text = try std.mem.replaceOwned(u8, a, text, change[0], change[1]);
    }
    const parsed = try parser.parseSource(a, text);
    const input = try pipeline.emitBeforeWordRecurrenceForTest(a, parsed.program);
    const plan = try scheduler.plan(a, parsed.program, input) orelse return error.MissingRenamedPlan;
    try std.testing.expect(std.mem.indexOf(u8, plan.replacement, "    lda #1\n    sta zeropage_call_arg_0") != null);
    try std.testing.expect(std.mem.indexOf(u8, plan.replacement, "    sty paintTile_index") != null);
    const other = try std.mem.replaceOwned(u8, a, input, "    lda paintBoard_i\n    tay", "    lda paintBoard_cursor\n    tay");
    const changed = try scheduler.plan(a, parsed.program, other) orelse return error.MissingFallback;
    try std.testing.expect(std.mem.indexOf(u8, changed.replacement, "    lda paintBoard_i\n    sta zeropage_call_arg_3\n    sta paintTile_index") != null);
}
