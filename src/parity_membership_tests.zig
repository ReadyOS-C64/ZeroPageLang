const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/parity_membership.zig");
const a = std.testing.allocator;
fn read(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
test "parity membership keeps full applications source types calls and ordered original labels" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const original = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(original);
        const before = try pipeline.emitBeforeMembershipForTest(a, parsed.program);
        defer a.free(before);
        // Verify this call-preserving pass before the separately tested private inliner.
        const after = try pipeline.emitBeforeRegionalInlineForTest(a, parsed.program);
        defer a.free(after);
        try std.testing.expect(std.mem.indexOf(u8, after, "; bounded parity membership owner=glyphFilled source=glyphFilled_pixel last=8") != null);
        for (parsed.program.functions) |f| {
            const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{f.name});
            defer a.free(call);
            try std.testing.expectEqual(std.mem.count(u8, before, call), std.mem.count(u8, after, call));
        }
        var old = std.mem.splitScalar(u8, before, '\n');
        var new = std.mem.splitScalar(u8, after, '\n');
        while (old.next()) |line| if (std.mem.endsWith(u8, line, ":")) {
            const next = while (new.next()) |other| {
                if (std.mem.endsWith(u8, other, ":")) break other;
            } else return error.MissingLabel;
            try std.testing.expectEqualStrings(line, next);
        };
        const final = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(final);
        try std.testing.expectEqualStrings(original, final);
        const again = try pass.rewrite(a, parsed.program, after);
        defer if (again) |s| a.free(s);
        try std.testing.expect(again == null);
    }
}
test "parity membership rejects changed truth carry external entry and memory effects" {
    const source = try read("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeMembershipForTest(a, parsed.program);
    defer a.free(before);
    for ([_][2][]const u8{
        .{ "    cmp #8\n    beq cmp_78_true", "    cmp #9\n    beq cmp_78_true" },
        .{ "cmp_78_false:\n    sec", "cmp_78_false:\n    clc" },
        .{ "cmp_74_false:\n", "cmp_74_false:\n    sta glyphFilled_pixel\n" },
        .{ "cmp_74_false:\n", "cmp_74_false:\n    lda $df00\n" },
        .{ "cmp_74_false:\n", "cmp_74_false:\n    lda glyphFilled_pixel,x\n" },
        .{ "cmp_74_false:\n", "cmp_74_false:\n    jsr glyphFilled\n" },
        .{ "cmp_74_false:\n", "cmp_74_false:\n; zeropage_future_observer\n" },
        .{ "glyphFilled:\n", "glyphFilled:\n    jmp bool_or_73_rhs\n" },
        .{ "    jsr glyphFilled\n", "    jsr bool_or_73_rhs\n" },
        .{ "cmp_74_false:\n", "cmp_74_false:\n    jmp cmp_74_false\n" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        defer a.free(changed);
        const result = try pass.rewrite(a, parsed.program, changed);
        defer if (result) |s| a.free(s);
        try std.testing.expect(result == null);
    }
}
test "parity membership retains public source domain mismatches and physical observer fallbacks" {
    const source = try read("sampleapps/tictactoe/tictactoe_idiomatic.zp64");
    defer a.free(source);
    for ([_][2][]const u8{
        .{ "fn glyphFilled(", "export fn glyphFilled(" },
        .{ "pixel == 6 or pixel == 8", "pixel == 6 or pixel == 9" },
        .{ "pixel == 0 or pixel == 2", "pixel == 1 or pixel == 2" },
        .{ "pixel == 6 or pixel == 8", "pixel == 6 or selected" },
        .{ "    lda @color", "    lda $0100" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x081c);_=watch.*;" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, source, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        defer a.free(changed);
        const parsed = try parser.parseSource(a, changed);
        defer parsed.deinit(a);
        const before = try pipeline.emitBeforeMembershipForTest(a, parsed.program);
        defer a.free(before);
        const result = try pass.rewrite(a, parsed.program, before);
        defer if (result) |s| a.free(s);
        try std.testing.expect(result == null);
    }
}
