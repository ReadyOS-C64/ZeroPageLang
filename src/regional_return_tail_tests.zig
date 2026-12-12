const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/regional_return_tails.zig");
const a = std.testing.allocator;
fn read(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
test "regional return tails retain complete original AST real calls and source labels" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const saved = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(saved);
        const before = try pipeline.emitBeforeReturnTailsForTest(a, parsed.program);
        defer a.free(before);
        const after = try pass.rewrite(a, parsed.program, before) orelse return error.ExpectedReturnTails;
        defer a.free(after);
        try std.testing.expect(std.mem.indexOf(u8, after, "; regional return tails owner=glyphFilled ") != null);
        for (parsed.program.functions) |f| {
            const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{f.name});
            defer a.free(call);
            try std.testing.expectEqual(std.mem.count(u8, before, call), std.mem.count(u8, after, call));
        }
        var labels = std.mem.splitScalar(u8, before, '\n');
        while (labels.next()) |line| {
            if (!std.mem.endsWith(u8, line, ":")) continue;
            const anchor = try std.fmt.allocPrint(a, "\n{s}\n", .{line});
            defer a.free(anchor);
            try std.testing.expect(std.mem.indexOf(u8, after, anchor) != null);
        }
        const current = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(current);
        try std.testing.expectEqualStrings(saved, current);
        const again = try pass.rewrite(a, parsed.program, after);
        defer if (again) |s| a.free(s);
        try std.testing.expect(again == null);
    }
}
test "regional return tails preserve public observer opaque and configured fallbacks" {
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
        try std.testing.expect(!std.mem.eql(u8, source, changed));
        const parsed = try parser.parseSource(a, changed);
        defer parsed.deinit(a);
        const before = try pipeline.emitBeforeReturnTailsForTest(a, parsed.program);
        defer a.free(before);
        const result = try pass.rewrite(a, parsed.program, before);
        defer if (result) |s| a.free(s);
        try std.testing.expect(result == null);
    }
}
