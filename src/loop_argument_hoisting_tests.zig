const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/loop_argument_hoisting.zig");
test "loop argument hoisting binds complete original applications without changing their source" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
        const parsed = try parser.parseSource(a, source);
        const saved = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        const before = try pipeline.emitBeforeLiteralFormalReadsForTest(a, parsed.program);
        const after = try pass.rewrite(a, parsed.program, before) orelse return error.ExpectedHoisting;
        try std.testing.expect(std.mem.indexOf(u8, after, "; loop argument hoisting owner=drawCell count=9 pairs=2 bytes=0") != null);
        try std.testing.expectEqualStrings(saved, try std.json.Stringify.valueAlloc(a, parsed.program, .{}));
        try std.testing.expect((try pass.rewrite(a, parsed.program, after)) == null);
        const final = try pipeline.emitProgram(a, parsed.program);
        try std.testing.expect(std.mem.indexOf(u8, final, "; loop argument hoisting owner=drawCell count=9 pairs=2 bytes=0") != null);
        try std.testing.expect(std.mem.indexOf(u8, final, "; loop word recurrence owner=drawCell callee=pixelOffset count=9") != null);
    }
}
test "loop argument hoisting admits renamed eight trip sources and retains full original parameter types" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    for ([_][2][]const u8{ .{ "drawCell", "paintTile" }, .{ "glyphFilled", "isFilled" }, .{ "pixelOffset", "locateDot" }, .{ "for (0..9) |pixel|", "for (0..8) |pixel|" } }) |pair| source = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
    const parsed = try parser.parseSource(a, source);
    const saved = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
    const before = try pipeline.emitBeforeLiteralFormalReadsForTest(a, parsed.program);
    const after = try pass.rewrite(a, parsed.program, before) orelse return error.ExpectedRenamedHoisting;
    try std.testing.expect(std.mem.indexOf(u8, after, "; loop argument hoisting owner=paintTile count=8 pairs=2 bytes=0") != null);
    try std.testing.expectEqualStrings(saved, try std.json.Stringify.valueAlloc(a, parsed.program, .{}));
}
test "loop argument hoisting rejects public configured code observers and empty source domains" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    for ([_][2][]const u8{
        .{ "fn drawCell(", "export fn drawCell(" },
        .{ "for (0..9) |pixel|", "for (0..0) |pixel|" },
        .{ "for (0..9) |pixel|", "for (0..1) |pixel|" },
        .{ "export fn main() void {", "export fn main() void {const observer:*volatile u8=@ptrFromInt(0x081c);_=observer.*;" },
    }) |pair| {
        const parsed = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]));
        const before = try pipeline.emitBeforeLiteralFormalReadsForTest(a, parsed.program);
        try std.testing.expect((try pass.rewrite(a, parsed.program, before)) == null);
    }
    const parsed = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeLiteralFormalReadsForTest(a, parsed.program);
    var configured = parsed.program;
    configured.zeropage_options.zero_page.declared = true;
    try std.testing.expect((try pass.rewrite(a, configured, before)) == null);
    configured = parsed.program;
    configured.zeropage_options.abi.default_frame = .stack;
    try std.testing.expect((try pass.rewrite(a, configured, before)) == null);
}
test "loop argument hoisting keeps readers mutations incomplete loops and published scratch on fallback" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    const parsed = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeLiteralFormalReadsForTest(a, parsed.program);
    for ([_][2][]const u8{
        .{ "for_8_top:\n", "for_8_top:\n    lda zeropage_call_arg_0\n    lda zeropage_call_arg_1\n" },
        .{ "    jsr pixelOffset\n", "    jsr pixelOffset\n    inc drawCell_cell\n    inc drawCell_selected\n" },
        .{ "for_8_body:\n", "for_8_body:\n    jmp for_8_next\n" },
        .{ "for_8_next:\n    inc", "for_8_next:\n    dec" },
        .{ "    sta drawCell_for_8_index+1\n", "" },
        .{ "pixelOffset:\n", "pixelOffset:\n    lda zeropage_call_arg_0\n    lda zeropage_call_arg_1\n" },
        .{ "drawCell:\n", "drawCell:\n    jmp for_8_body\n" },
        .{ "drawCell:\n", "alias0=zeropage_call_arg_0\nalias1=zeropage_call_arg_1\ndrawCell:\n" },
        .{ "drawCell:\n", "drawCell:\n; zeropage_future_consumer register=a\n" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        try std.testing.expect((try pass.rewrite(a, parsed.program, changed)) == null);
    }
}
