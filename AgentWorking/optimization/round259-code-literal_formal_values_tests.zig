const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const regions = @import("codegen/tass64/regional_control.zig");
const values = @import("codegen/tass64/literal_formal_values.zig");
test "literal formal values bind both complete application pointer words without source changes" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
        const p = try parser.parseSource(a, source);
        const inventory = try std.json.Stringify.valueAlloc(a, p.program, .{});
        const before = try pipeline.emitBeforeLiteralFormalReadsForTest(a, p.program);
        const ctx = try regions.prepareSourceApplication(a, p.program, before) orelse return error.ExpectedContext;
        const facts = try values.collect(a, ctx);
        try std.testing.expectEqual(@as(usize, 2), facts.len);
        try std.testing.expectEqual(@as(u8, 4), values.byte(facts, ctx, "drawCell", .{ .name = "drawCell_screen", .offset = 1 }).?);
        try std.testing.expectEqual(@as(u8, 216), values.byte(facts, ctx, "drawCell", .{ .name = "drawCell_color", .offset = 1 }).?);
        try std.testing.expectEqual(@as(u8, 0), values.byte(facts, ctx, "drawCell", .{ .name = "drawCell_screen" }).?);
        try std.testing.expect(values.byte(facts, ctx, "drawBoard", .{ .name = "drawCell_screen" }) == null);
        try std.testing.expectEqualStrings(inventory, try std.json.Stringify.valueAlloc(a, p.program, .{}));
    }
}
test "literal formal values reject changed native initializer carrier publication and later writes" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    const p = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeLiteralFormalReadsForTest(a, p.program);
    for ([_][2][]const u8{
        .{ "drawBoard:\n    ldx #4", "drawBoard:\n    ldx #5" },
        .{ "    stx zeropage_call_arg_0+1\n    ldx drawBoard_color+1", "    sta zeropage_call_arg_0+1\n    ldx drawBoard_color+1" },
        .{ "    sta drawCell_screen+1", "    sta drawCell_screen" },
        .{ "drawCell:\n", "drawCell:\n    inc drawCell_screen\n" },
        .{ "drawCell:\n", "drawCell:\n    inc drawBoard_screen\n" },
        .{ "drawCell:\n", "drawCell:\n    sta @b drawCell_screen\n" },
        .{ "drawBoard:\n", "drawBoard:\n    jsr drawCell\n" },
        .{ "    sta drawBoard_board,x\n    inx\n    cpx #9", "    sta drawBoard_board,x\n    inx\n    cpx #19" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        const ctx = try regions.prepareSourceApplication(a, p.program, changed) orelse continue;
        const facts = try values.collect(a, ctx);
        try std.testing.expect(values.byte(facts, ctx, "drawCell", .{ .name = "drawCell_screen" }) == null);
    }
}
test "literal formal reads substitute equal native operands and retain full source calls writes and widths" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
        const p = try parser.parseSource(a, source);
        const before = try pipeline.emitBeforeLiteralFormalReadsForTest(a, p.program);
        const after = (try @import("codegen/tass64/literal_formal_reads.zig").rewrite(a, p.program, before)) orelse return error.ExpectedLiteralFormalReads;
        try std.testing.expect(std.mem.indexOf(u8, after, "; literal formal reads owner=drawCell reads=8 bytes=8") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "    adc drawCell_screen\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, after, "    adc #216\n") != null);
        for ([_][]const u8{ "    jsr ", "    sta drawCell_screen\n", "    sta drawCell_screen+1\n", "    sta drawCell_color\n", "    sta drawCell_color+1\n", "    sta (zeropage_ptr_tmp),y\n" }) |event|
            try std.testing.expectEqual(std.mem.count(u8, before, event), std.mem.count(u8, after, event));
        const recurrent = (try @import("codegen/tass64/loop_word_recurrence.zig").rewrite(a, p.program, after)) orelse return error.LostWordRecurrence;
        try std.testing.expect(std.mem.indexOf(u8, recurrent, "; loop word recurrence owner=drawCell callee=pixelOffset count=9") != null);
        const wrong = try std.mem.replaceOwned(u8, a, after, "    adc #216\n", "    adc #217\n");
        try std.testing.expect((try @import("codegen/tass64/loop_word_recurrence.zig").rewrite(a, p.program, wrong)) == null);
    }
}
test "literal formal reads retain complete source caller domains public roots and configured ABI fallbacks" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const original = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    const pass = @import("codegen/tass64/literal_formal_reads.zig");
    for ([_][2][]const u8{
        .{ "export fn main() void {", "export fn main() void {const other:[*]volatile u8=@ptrFromInt(0x0401);const colours:[*]volatile u8=@ptrFromInt(0xd800);drawCell(other,colours,Cell.empty,0,0);" },
        .{ "fn drawCell(", "export fn drawCell(" },
        .{ "const screen: [*]volatile u8", "var screen: [*]volatile u8" },
    }) |pair| {
        const source = try std.mem.replaceOwned(u8, a, original, pair[0], pair[1]);
        const p = try parser.parseSource(a, source);
        const before = try pipeline.emitBeforeLiteralFormalReadsForTest(a, p.program);
        const optimized = try pass.rewrite(a, p.program, before);
        if (std.mem.indexOf(u8, source, "var screen:") != null) {
            // Independent immutable arguments may still improve. The mutable
            // screen word itself must retain its real ordinary reads.
            if (optimized) |after| {
                try std.testing.expect(std.mem.indexOf(u8, after, "    adc drawCell_screen\n") != null);
                try std.testing.expect(std.mem.indexOf(u8, after, "; literal formal reads owner=drawCell reads=4 bytes=4") != null);
            }
        } else try std.testing.expect(optimized == null);
        const helper = p.program.findFunction("drawCell").?;
        try std.testing.expectEqual(@as(usize, 5), helper.params.len);
        for (helper.params[0..2]) |param| {
            try std.testing.expect(param.ty == .pointer and param.ty.pointer.is_many and param.ty.pointer.is_volatile);
            try std.testing.expect(param.ty.pointer.child == .scalar and param.ty.pointer.child.scalar == .u8);
        }
        try std.testing.expect(std.mem.indexOf(u8, before, "drawCell_screen:\n    .word 0") != null);
        try std.testing.expect(std.mem.indexOf(u8, before, "drawCell_color:\n    .word 0") != null);
        if (std.mem.indexOf(u8, source, "0x0401") != null) {
            try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, before, "    jsr drawCell\n"));
            const ctx = try regions.prepareSourceApplication(a, p.program, before) orelse return error.SecondCallerMustExerciseNativeCensus;
            try std.testing.expectEqual(@as(usize, 0), (try values.collect(a, ctx)).len);
        }
    }
    const p = try parser.parseSource(a, original);
    const before = try pipeline.emitBeforeLiteralFormalReadsForTest(a, p.program);
    var configured = p.program;
    configured.zeropage_options.zero_page.declared = true;
    try std.testing.expect((try pass.rewrite(a, configured, before)) == null);
    configured = p.program;
    configured.zeropage_options.abi.default_frame = .stack;
    try std.testing.expect((try pass.rewrite(a, configured, before)) == null);
}
