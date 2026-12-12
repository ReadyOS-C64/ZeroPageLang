const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/regional_leaf_inline.zig");
const a = std.testing.allocator;
fn read(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
fn section(text: []const u8, name: []const u8) ![]const u8 {
    const begin = try std.fmt.allocPrint(a, "; zeropage_section_begin owner=function:{s} kind=code", .{name});
    defer a.free(begin);
    const end = try std.fmt.allocPrint(a, "; zeropage_section_end owner=function:{s} kind=code", .{name});
    defer a.free(end);
    const at = std.mem.indexOf(u8, text, begin) orelse return error.MissingSection;
    const finish = std.mem.indexOfPos(u8, text, at, end) orelse return error.MissingSection;
    return text[at..finish];
}
test "regional leaf inline copies complete original pure body into existing slack and keeps callable interface" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const saved = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(saved);
        const before = try pipeline.emitBeforeRegionalInlineForTest(a, parsed.program);
        defer a.free(before);
        const after = try pass.rewrite(a, parsed.program, before) orelse return error.ExpectedRegionalInline;
        defer a.free(after);
        const final = try pipeline.emitBeforeNativeSpillsForTest(a, parsed.program);
        defer a.free(final);
        try std.testing.expectEqualStrings(after, final);
        try std.testing.expect(std.mem.indexOf(u8, after, "; regional leaf inline owner=drawCell callee=glyphFilled") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "zeropage_regional_inline_drawCell_glyphFilled_entry:\n    lda glyphFilled_cell") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "zeropage_regional_inline_drawCell_glyphFilled_done:\n    cmp #0") != null);
        try std.testing.expectEqualStrings(try section(before, "glyphFilled"), try section(after, "glyphFilled"));
        for (parsed.program.functions) |f| {
            const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{f.name});
            defer a.free(call);
            try std.testing.expectEqual(std.mem.count(u8, before, call) - @intFromBool(std.mem.eql(u8, f.name, "glyphFilled")), std.mem.count(u8, after, call));
        }
        const current = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(current);
        try std.testing.expectEqualStrings(saved, current);
        const again = try pass.rewrite(a, parsed.program, after);
        defer if (again) |text| a.free(text);
        try std.testing.expect(again == null);
    }
}
test "regional leaf inline rejects stack memory writes indexed reads notes external entries later calls and collisions" {
    const source = try read("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeRegionalInlineForTest(a, parsed.program);
    defer a.free(before);
    for ([_][2][]const u8{
        .{ "glyphFilled:\n", "glyphFilled:\n    pha\n    pla\n" },
        .{ "glyphFilled:\n", "glyphFilled:\n    tsx\n" },
        .{ "glyphFilled:\n", "glyphFilled:\n    sta glyphFilled_cell\n" },
        .{ "glyphFilled:\n", "glyphFilled:\n    lda glyphFilled_cell,x\n" },
        .{ "glyphFilled:\n", "glyphFilled:\n    lda @b glyphFilled_cell\n" },
        .{ "glyphFilled:\n", "glyphFilled:\n; zeropage_future_consumer register=a\n" },
        .{ "cellOffset:\n", "cellOffset:\n    jsr if_34_else\n" },
        .{ "    jsr glyphFilled\n", "    jsr glyphFilled\n    jsr glyphColor\n" },
        .{ "glyphFilled:\n", "glyphFilled:\nzeropage_regional_inline_drawCell_glyphFilled_entry:\n    nop\n" },
    }) |pair| {
        const changed = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        defer a.free(changed);
        try std.testing.expect(!std.mem.eql(u8, before, changed));
        const result = try pass.rewrite(a, parsed.program, changed);
        defer if (result) |text| a.free(text);
        try std.testing.expect(result == null);
    }
    var text: std.Io.Writer.Allocating = .init(a);
    defer text.deinit();
    var lines = std.mem.splitScalar(u8, before, '\n');
    while (lines.next()) |line| {
        if (std.mem.startsWith(u8, std.mem.trim(u8, line, " \t"), ".fill ") and std.mem.endsWith(u8, line, ",0")) try text.writer.writeAll("    .fill 0,0\n") else try text.writer.print("{s}\n", .{line});
    }
    const unavailable = try pass.rewrite(a, parsed.program, text.written());
    defer if (unavailable) |r| a.free(r);
    try std.testing.expect(unavailable == null);
}

test "regional leaf inline shares the exact original one-call census" {
    const calls = @import("codegen/tass64/single_call_leaf.zig");
    try std.testing.expectEqual(@as(?usize, 1), calls.singleDirectCallLine(&.{ "label:", "    jsr worker", "    rts" }, "worker"));
    for ([_][]const u8{ "    jsr worker", "    jmp worker", "    beq worker", "    jsr worker+1", "    jsr @w worker" }) |other| {
        try std.testing.expect(calls.singleDirectCallLine(&.{ "    jsr worker", other }, "worker") == null);
    }
}
test "regional leaf inline keeps complete source public hardware code opaque and configured fallbacks" {
    const source = try read("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(source);
    for ([_][2][]const u8{
        .{ "fn glyphFilled(", "export fn glyphFilled(" },
        .{ "    lda @color", "    lda $0100" },
        .{ "    lda @color", "    nop" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x081c);_=watch.*;" },
    }) |pair| {
        const changed = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        defer a.free(changed);
        const parsed = try parser.parseSource(a, changed);
        defer parsed.deinit(a);
        const before = try pipeline.emitBeforeRegionalInlineForTest(a, parsed.program);
        defer a.free(before);
        const result = try pass.rewrite(a, parsed.program, before);
        defer if (result) |text| a.free(text);
        try std.testing.expect(result == null);
    }
}
