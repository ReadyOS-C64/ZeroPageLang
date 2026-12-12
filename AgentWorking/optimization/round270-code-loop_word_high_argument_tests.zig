const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/loop_word_recurrence.zig");
const proof = @import("codegen/tass64/word_recurrence_continuations.zig");
test "word high argument hoisting retains complete original applications and actual continuation" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
        const parsed = try parser.parseSource(a, text);
        const original = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        const before = try pipeline.emitBeforeWordRecurrenceForTest(a, parsed.program);
        const after = try pass.rewrite(a, parsed.program, before) orelse return error.ExpectedWordRecurrence;
        try std.testing.expect(std.mem.indexOf(u8, after, "; loop word high argument owner=drawCell source=drawCell_base+1 target=zeropage_call_arg_0+1 count=9 bytes=0") != null);
        try std.testing.expect((try proof.certify(a, parsed.program, after)) != null);
        try std.testing.expectEqualStrings(original, try std.json.Stringify.valueAlloc(a, parsed.program, .{}));
        try std.testing.expectEqual(std.mem.count(u8, before, "    ldx drawCell_base+1\n"), std.mem.count(u8, after, "    ldx drawCell_base+1\n"));
        try std.testing.expectEqual(std.mem.count(u8, before, "    stx zeropage_call_arg_0+1\n"), std.mem.count(u8, after, "    stx zeropage_call_arg_0+1\n"));
    }
}
test "word high argument hoisting accepts renamed eight trip full width source" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    for ([_][2][]const u8{ .{ "drawCell", "paintTile" }, .{ "pixelOffset", "locateDot" }, .{ "for (0..9) |pixel|", "for (0..8) |pixel|" } }) |edit| text = try std.mem.replaceOwned(u8, a, text, edit[0], edit[1]);
    const parsed = try parser.parseSource(a, text);
    const original = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
    const before = try pipeline.emitBeforeWordRecurrenceForTest(a, parsed.program);
    const after = try pass.rewrite(a, parsed.program, before) orelse return error.ExpectedRenamedWordHigh;
    try std.testing.expect(std.mem.indexOf(u8, after, "; loop word high argument owner=paintTile source=paintTile_base+1 target=zeropage_call_arg_0+1 count=8 bytes=0") != null);
    try std.testing.expect((try proof.certify(a, parsed.program, after)) != null);
    try std.testing.expectEqualStrings(original, try std.json.Stringify.valueAlloc(a, parsed.program, .{}));
}
test "word high argument hoisting retains early readers writes native carriers and scratch aliases" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    const parsed = try parser.parseSource(a, text);
    const before = try pipeline.emitBeforeWordRecurrenceForTest(a, parsed.program);
    for ([_][2][]const u8{
        .{ "for_8_top:\n", "for_8_top:\n    lda zeropage_call_arg_0+1\n" },
        .{ "    sta drawCell_pixel\n", "    sta drawCell_pixel\n    stx drawCell_chosen_color\n" },
        .{ "    stx zeropage_call_arg_0+1\n", "    stx zeropage_call_arg_0+1\n    php\n    plp\n" },
        .{ "    jsr pixelOffset\n", "    jsr pixelOffset\n    inc drawCell_base+1\n" },
        .{ "    jsr pixelOffset\n", "    jsr pixelOffset\n    inc zeropage_call_arg_0+1\n" },
        .{ "drawCell:\n", "high_alias = zeropage_call_arg_0+1\ndrawCell:\n" },
        .{ "    stx zeropage_call_arg_0+1\n", "    stx zeropage_call_arg_0+1\n    ; zeropage_private_local_store owner=drawCell binding=base label=drawCell_base byte=1 register=x\n" },
        .{ "for_8_body:\n", "for_8_body:\n    ; zeropage_future_observer register=x\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    stx pixelOffset_offset+1\n" },
        .{ "if_39_then:\n", "if_39_then:\n" ++ ("    nop\n" ** 130) },
    }) |edit| {
        try std.testing.expect(std.mem.indexOf(u8, before, edit[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, edit[0], edit[1]);
        const after = try pass.rewrite(a, parsed.program, changed);
        try std.testing.expect(after == null or std.mem.indexOf(u8, after.?, "; loop word high argument owner=") == null);
    }
}
test "word high argument hoisting retains public image hardware and empty loop fallbacks" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    for ([_][2][]const u8{
        .{ "fn drawCell(", "export fn drawCell(" },
        .{ "fn pixelOffset(", "export fn pixelOffset(" },
        .{ "for (0..9) |pixel|", "for (0..0) |pixel|" },
        .{ "for (0..9) |pixel|", "for (0..1) |pixel|" },
        .{ "export fn main() void {", "export fn main() void {const p:*volatile u8=@ptrFromInt(0x0105);_=p.*;" },
        .{ "export fn main() void {", "export fn main() void {const p:*volatile u8=@ptrFromInt(0x081c);_=p.*;" },
    }) |edit| {
        const parsed = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, text, edit[0], edit[1]));
        const before = try pipeline.emitBeforeWordRecurrenceForTest(a, parsed.program);
        const after = try pass.rewrite(a, parsed.program, before);
        try std.testing.expect(after == null or std.mem.indexOf(u8, after.?, "; loop word high argument owner=") == null);
    }
}
