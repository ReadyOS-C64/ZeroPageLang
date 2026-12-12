const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/regional_control.zig");
const a = std.testing.allocator;
fn read(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
test "regional control simplifies actual application leaves loops and real calling functions" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const ast_before = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(ast_before);
        const before = try pipeline.emitBeforeRegionalControlForTest(a, parsed.program);
        defer a.free(before);
        // Verify this call-preserving pass before the separately tested private inliner.
        const after = try pipeline.emitBeforeRegionalInlineForTest(a, parsed.program);
        defer a.free(after);
        for ([_][]const u8{ "pixelOffset", "glyphFilled", "drawBoard" }) |owner| {
            const marker = try std.fmt.allocPrint(a, "; fixed-extent regional control owner={s} ", .{owner});
            defer a.free(marker);
            try std.testing.expect(std.mem.indexOf(u8, after, marker) != null);
        }
        for (parsed.program.functions) |f| {
            const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{f.name});
            defer a.free(call);
            try std.testing.expectEqual(std.mem.count(u8, before, call), std.mem.count(u8, after, call));
        }
        const ast_after = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(ast_after);
        try std.testing.expectEqualStrings(ast_before, ast_after);
    }
}
test "regional control retains lookup guards global controls and unknown source observations" {
    const source = try read("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeRegionalControlForTest(a, parsed.program);
    defer a.free(before);
    for ([_][2][]const u8{
        .{ "    cmp #9\n    bcs zeropage_selector_add_20_done", "    cmp #8\n    bcs zeropage_selector_add_20_done" },
        .{ "    bcs zeropage_selector_add_20_done", "    bcc zeropage_selector_add_20_done" },
        .{ "    .byte 0,1,2,0,1,2,0,1,2", "    .byte 1,1,2,0,1,2,0,1,2" },
        .{ "    tax\n    lda @w zeropage_selector_add_20_table,x", "unsafe_entry:\n    tax\n    lda @w zeropage_selector_add_20_table,x" },
        .{ "    jsr pixelOffset", "    jsr pixelOffset+3" },
        .{ "    jsr pixelOffset", "    jsr $2000" },
        .{ "pixelOffset:\n", "pixelOffset:\n; zeropage_future_physical_observer\n" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const altered = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        defer a.free(altered);
        const result = try pass.rewrite(a, parsed.program, altered);
        defer if (result) |text| a.free(text);
        try std.testing.expect(result == null);
    }
}
test "regional control preserves complete source observer and public interface fallbacks" {
    const source = try read("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(source);
    for ([_][2][]const u8{
        .{ "fn glyphColor(", "export fn glyphColor(" },
        .{ "    lda @color", "    lda $0100" },
        .{ "    lda @color", "    nop" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x081c);_=watch.*;" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x00fb);_=watch.*;" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, source, pair[0]) != null);
        const altered = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        defer a.free(altered);
        const parsed = try parser.parseSource(a, altered);
        defer parsed.deinit(a);
        const final = try pipeline.emitProgram(a, parsed.program);
        defer a.free(final);
        try std.testing.expect(std.mem.indexOf(u8, final, "; fixed-extent regional control ") == null);
    }
}
