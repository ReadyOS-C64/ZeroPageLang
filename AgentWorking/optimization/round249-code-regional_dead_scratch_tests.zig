const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/regional_dead_scratch.zig");
const a = std.testing.allocator;
fn read(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
test "regional dead scratch keeps complete original source interfaces calls and final publications" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const original = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(original);
        const before = try pipeline.emitBeforeDeadScratchForTest(a, parsed.program);
        defer a.free(before);
        const after = try pass.rewrite(a, parsed.program, before) orelse return error.ExpectedDeadScratch;
        defer a.free(after);
        try std.testing.expect(std.mem.indexOf(u8, after, "; fixed-extent regional dead scratch owner=drawCell ") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "; dead compiler argument scratch owner=drawCell target=zeropage_call_arg_0 offset=0 bytes=3") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "; dead ordinary argument load owner=drawCell source=drawCell_base bytes=3") != null);
        for (parsed.program.functions) |f| {
            const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{f.name});
            defer a.free(call);
            try std.testing.expectEqual(std.mem.count(u8, before, call), std.mem.count(u8, after, call));
        }
        for ([_][]const u8{ "    sta glyphFilled_cell\n", "    sta glyphFilled_selected\n", "    sta glyphFilled_pixel\n", "    sta pixelOffset_pixel\n", "    sta zeropage_call_arg_2\n", "    stx zeropage_call_arg_0+1\n" }) |text| try std.testing.expectEqual(std.mem.count(u8, before, text), std.mem.count(u8, after, text));
        const final = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(final);
        try std.testing.expectEqualStrings(original, final);
        const again = try pass.rewrite(a, parsed.program, after);
        defer if (again) |s| a.free(s);
        try std.testing.expect(again == null);
    }
}
test "regional dead scratch retains reads callbacks final exits aliases and removed witnesses" {
    const source = try read("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeDeadScratchForTest(a, parsed.program);
    defer a.free(before);
    const packet = "    ldx drawCell_base+1\n    lda drawCell_base\n    sta zeropage_call_arg_0\n    stx zeropage_call_arg_0+1\n";
    try std.testing.expect(std.mem.indexOf(u8, before, packet) != null);
    for ([_][2][]const u8{
        .{ "pixelOffset:\n", "pixelOffset:\n    lda zeropage_call_arg_0\n" },
        .{ "pixelOffset:\n", "pixelOffset:\nscratch_alias = zeropage_call_arg_0\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    lda zeropage_call_arg_0,x\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    jsr setBorderAsm\n" },
    }) |pair| {
        const changed = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        defer a.free(changed);
        const result = try pass.rewrite(a, parsed.program, changed);
        defer if (result) |s| a.free(s);
        if (result) |s| try std.testing.expect(std.mem.indexOf(u8, s, packet) != null);
    }
    const exit = try std.mem.replaceOwned(u8, a, before, packet, "    ldx drawCell_base+1\n    lda drawCell_base\n    sta zeropage_call_arg_0\n    bne scratch_exit\n    stx zeropage_call_arg_0+1\n");
    defer a.free(exit);
    const defined = try std.mem.replaceOwned(u8, a, exit, "; zeropage_section_end owner=function:drawCell kind=code", "scratch_exit:\n    rts\n; zeropage_section_end owner=function:drawCell kind=code");
    defer a.free(defined);
    const result = try pass.rewrite(a, parsed.program, defined);
    defer if (result) |s| a.free(s);
    if (result) |s| try std.testing.expect(std.mem.indexOf(u8, s, "    sta zeropage_call_arg_0\n    bne scratch_exit\n") != null);
    const last = try std.mem.replaceOwned(u8, a, before, "; zeropage_loop_end id=8\n    rts", "; zeropage_loop_end id=8\n    lda #7\n    sta zeropage_call_arg_0\n    lda #9\n    sta zeropage_call_arg_0\n    rts");
    defer a.free(last);
    const final_store = try pass.rewrite(a, parsed.program, last) orelse return error.ExpectedFirstStoreRemoval;
    defer a.free(final_store);
    try std.testing.expect(std.mem.indexOf(u8, final_store, "    lda #7\n    sta zeropage_call_arg_0\n") == null);
    try std.testing.expect(std.mem.indexOf(u8, final_store, "    lda #9\n    sta zeropage_call_arg_0\n    rts") != null);
    const forced = try std.mem.replaceOwned(u8, a, before, "    sta zeropage_call_arg_0\n", "    sta @b zeropage_call_arg_0\n");
    defer a.free(forced);
    const kept = try pass.rewrite(a, parsed.program, forced);
    defer if (kept) |text| a.free(text);
    if (kept) |text| try std.testing.expectEqual(std.mem.count(u8, forced, "    sta @b zeropage_call_arg_0\n"), std.mem.count(u8, text, "    sta @b zeropage_call_arg_0\n"));
}
test "regional dead scratch preserves public physical observer opaque and byte-width fallbacks" {
    const source = try read("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(source);
    for ([_][2][]const u8{
        .{ "fn drawCell(", "export fn drawCell(" },
        .{ "    lda @color", "    lda $0100" },
        .{ "    lda @color", "    nop" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x081c);_=watch.*;" },
    }) |pair| {
        const changed = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        defer a.free(changed);
        const parsed = try parser.parseSource(a, changed);
        defer parsed.deinit(a);
        const before = try pipeline.emitBeforeDeadScratchForTest(a, parsed.program);
        defer a.free(before);
        const result = try pass.rewrite(a, parsed.program, before);
        defer if (result) |s| a.free(s);
        try std.testing.expect(result == null);
    }
}

test "regional dead scratch orphan read requires original ordinary identifier argument" {
    const source = try read("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(source);
    const changed = try std.mem.replaceOwned(u8, a, source, "pixelOffset(base, pixel)", "pixelOffset(@as(u16, base), pixel)");
    defer a.free(changed);
    try std.testing.expect(!std.mem.eql(u8, source, changed));
    const parsed = try parser.parseSource(a, changed);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeDeadScratchForTest(a, parsed.program);
    defer a.free(before);
    const result = try pass.rewrite(a, parsed.program, before);
    defer if (result) |text| a.free(text);
    const after = result orelse before;
    try std.testing.expect(std.mem.indexOf(u8, after, "; dead ordinary argument load owner=drawCell ") == null);
    try std.testing.expectEqual(std.mem.count(u8, before, "    lda drawCell_base\n"), std.mem.count(u8, after, "    lda drawCell_base\n"));
}
