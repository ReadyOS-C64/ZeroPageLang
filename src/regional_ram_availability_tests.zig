const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/regional_ram_availability.zig");
const a = std.testing.allocator;
fn source(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
fn countOffsets(text: []const u8) usize {
    return std.mem.count(u8, text, "    ldx drawCell_offset+1\n");
}
test "regional RAM availability carries actual X across a private call without narrowing source ABI" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const text = try source(path);
        defer a.free(text);
        const parsed = try parser.parseSource(a, text);
        defer parsed.deinit(a);
        const original = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(original);
        const before = try pipeline.emitBeforeRegionalRamForTest(a, parsed.program);
        defer a.free(before);
        // Verify this call-preserving pass before the separately tested private inliner.
        const after = try pipeline.emitBeforeRegionalInlineForTest(a, parsed.program);
        defer a.free(after);
        try std.testing.expectEqual(@as(usize, 4), countOffsets(before));
        try std.testing.expectEqual(@as(usize, 2), countOffsets(after));
        try std.testing.expect(std.mem.indexOf(u8, after, "; fixed-extent regional RAM availability owner=drawCell bytes=") != null);
        for (parsed.program.functions) |f| {
            const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{f.name});
            defer a.free(call);
            try std.testing.expectEqual(std.mem.count(u8, before, call), std.mem.count(u8, after, call));
        }
        const final = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(final);
        try std.testing.expectEqualStrings(original, final);
        const again = try pass.rewrite(a, parsed.program, after);
        defer if (again) |r| a.free(r);
        try std.testing.expect(again == null);
    }
}
test "regional RAM call effects kill X writes target aliases recursion unknown and hardware effects" {
    const text = try source("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(text);
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeRegionalRamForTest(a, parsed.program);
    defer a.free(before);
    for ([_][]const u8{
        "    ldx #7\n",    "    sta drawCell_offset+1\n",    "    jsr glyphFilled\n",
        "    jsr $ffe4\n", "    lda (zeropage_ptr_tmp),y\n", "    tsx\n",
        "    plp\n",
    }) |effect| {
        const injected = try std.mem.concat(a, u8, &.{ "glyphFilled:\n", effect });
        defer a.free(injected);
        const changed = try std.mem.replaceOwned(u8, a, before, "glyphFilled:\n", injected);
        defer a.free(changed);
        const after = try pass.rewrite(a, parsed.program, changed);
        defer if (after) |r| a.free(r);
        try std.testing.expectEqual(@as(usize, 4), countOffsets(after orelse changed));
    }
    // A proved nested native callee preserving X can participate; neither a
    // source signature nor an unproved ABI-clobber assumption supplies this.
    const nested = try std.mem.replaceOwned(u8, a, before, "glyphFilled:\n", "glyphFilled:\n    jsr glyphColor\n");
    defer a.free(nested);
    const after = try pass.rewrite(a, parsed.program, nested);
    defer if (after) |r| a.free(r);
    try std.testing.expect(after != null);
    try std.testing.expectEqual(@as(usize, 2), countOffsets(after.?));
}
test "regional RAM retains public and code hardware zero-page opaque observers" {
    const text = try source("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(text);
    for ([_][2][]const u8{
        .{ "fn glyphFilled(", "export fn glyphFilled(" },
        .{ "    lda @color", "    lda $0100" },
        .{ "    lda @color", "    nop" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x081c);_=watch.*;" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x00fb);_=watch.*;" },
    }) |pair| {
        const changed = try std.mem.replaceOwned(u8, a, text, pair[0], pair[1]);
        defer a.free(changed);
        const parsed = try parser.parseSource(a, changed);
        defer parsed.deinit(a);
        const after = try pipeline.emitProgram(a, parsed.program);
        defer a.free(after);
        try std.testing.expect(std.mem.indexOf(u8, after, "; fixed-extent regional RAM availability ") == null);
    }
}
