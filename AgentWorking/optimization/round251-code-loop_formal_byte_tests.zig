const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/loop_formal_bytes.zig");
const a = std.testing.allocator;
fn read(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
test "loop byte formals cross actual guarded prefix call without changing full source types or calls" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const original = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(original);
        const before = try pipeline.emitBeforeLoopBytesForTest(a, parsed.program);
        defer a.free(before);
        // Verify this call-preserving pass before the separately tested private inliner.
        const after = try pipeline.emitBeforeRegionalInlineForTest(a, parsed.program);
        defer a.free(after);
        try std.testing.expect(std.mem.indexOf(u8, after, "; loop invariant byte formals owner=drawCell callee=glyphFilled") != null);
        for ([_][]const u8{ "glyphFilled_cell", "glyphFilled_selected" }) |target| {
            const store = try std.fmt.allocPrint(a, "    sta {s}\n", .{target});
            defer a.free(store);
            try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, after, store));
        }
        for (parsed.program.functions) |f| {
            const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{f.name});
            defer a.free(call);
            try std.testing.expectEqual(std.mem.count(u8, before, call), std.mem.count(u8, after, call));
        }
        const final = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(final);
        try std.testing.expectEqualStrings(original, final);
        const again = try pass.rewrite(a, parsed.program, after);
        defer if (again) |s| a.free(s);
        try std.testing.expect(again == null);
    }
}
test "loop byte formals reject early reads writes recursion unknown indexed origins and changed guards" {
    const source = try read("sampleapps/tictactoe/tictactoe_idiomatic.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeLoopBytesForTest(a, parsed.program);
    defer a.free(before);
    for ([_][2][]const u8{
        .{ "pixelOffset:\n", "pixelOffset:\n    lda glyphFilled_cell\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    sta glyphFilled_selected\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    inc glyphFilled_cell\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    jsr pixelOffset\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    lda glyphFilled_cell,x\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    lda $df00\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    lda (zeropage_ptr_tmp),y\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    sta drawCell_selected\n" },
        .{ "glyphFilled:\n", "glyphFilled:\n    sta glyphFilled_cell\n" },
        .{ "    cmp #9\n    bcs zeropage_selector_add_20_done", "    cmp #10\n    bcs zeropage_selector_add_20_done" },
        .{ "    lda zeropage_call_arg_0\n    sta glyphFilled_cell", "    lda zeropage_call_arg_1\n    sta glyphFilled_cell" },
        .{ "    sta glyphFilled_selected\n", "; zeropage_future_observer\n    sta glyphFilled_selected\n" },
        .{ "    jsr drawCell\n", "    jsr for_8_top\n" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        defer a.free(changed);
        const result = try pass.rewrite(a, parsed.program, changed);
        defer if (result) |s| a.free(s);
        try std.testing.expect(result == null);
    }
}
test "loop byte formals decline earlier target frames potentially covered by indexed dummy reads" {
    const source = try read("sampleapps/tictactoe/tictactoe_idiomatic.zp64");
    defer a.free(source);
    const pixel = std.mem.indexOf(u8, source, "fn pixelOffset(").?;
    const glyph = std.mem.indexOf(u8, source, "fn glyphFilled(").?;
    const color = std.mem.indexOf(u8, source, "fn glyphColor(").?;
    const changed = try std.mem.concat(a, u8, &.{ source[0..pixel], source[glyph..color], source[pixel..glyph], source[color..] });
    defer a.free(changed);
    const parsed = try parser.parseSource(a, changed);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeLoopBytesForTest(a, parsed.program);
    defer a.free(before);
    // The original source/native bounded table still exists; its target
    // formals now precede it, so this particular dummy-read proof declines.
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const context = try @import("codegen/tass64/regional_control.zig").prepare(arena.allocator(), parsed.program, before) orelse return error.ExpectedContext;
    try std.testing.expectEqual(@as(usize, 1), context.lookups.len);
    const target = context.model.resolveObject(.{ .name = "glyphFilled_cell" }, 1) orelse return error.ExpectedFormal;
    try std.testing.expect(target.frame < context.lookups[0].frame);
    const result = try pass.rewrite(a, parsed.program, before);
    defer if (result) |s| a.free(s);
    try std.testing.expect(result == null);
}
test "loop byte formals retain public zero-trip varying and observer source fallbacks" {
    const source = try read("sampleapps/tictactoe/tictactoe_idiomatic.zp64");
    defer a.free(source);
    for ([_][2][]const u8{
        .{ "fn glyphFilled(", "export fn glyphFilled(" },
        .{ "for (0..9) |pixel|", "for (0..0) |pixel|" },
        .{ "glyphFilled(cell, selected, pixel)", "glyphFilled(cell, pixel == 1, pixel)" },
        .{ "    lda @color", "    lda $0100" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x081c);_=watch.*;" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, source, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        defer a.free(changed);
        const parsed = try parser.parseSource(a, changed);
        defer parsed.deinit(a);
        const before = try pipeline.emitBeforeLoopBytesForTest(a, parsed.program);
        defer a.free(before);
        const result = try pass.rewrite(a, parsed.program, before);
        defer if (result) |s| a.free(s);
        try std.testing.expect(result == null);
    }
}
