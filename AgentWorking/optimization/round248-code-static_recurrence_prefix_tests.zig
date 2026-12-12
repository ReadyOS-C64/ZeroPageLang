const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/static_recurrence_prefix.zig");
const a = std.testing.allocator;
fn read(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
test "static prefix retains original configured full helpers source frames and balanced spills" {
    for ([_][]const u8{ "examples/benchmarks/calls/real_calls/leaf_static.zp64", "examples/benchmarks/calls/real_calls/nested_static.zp64" }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const old = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(old);
        const before = try pipeline.emitBeforeStaticPrefixForTest(a, parsed.program);
        defer a.free(before);
        const after = try pass.rewrite(a, parsed.program, before) orelse return error.MissingStaticPrefix;
        defer a.free(after);
        try std.testing.expect(std.mem.indexOf(u8, after, "; static recurrence prefix owner=workload_run callee=") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "    php\n    pla\n    and #8\n    bne zeropage_static_prefix_") != null);
        try std.testing.expectEqual(std.mem.count(u8, before, "    jsr "), std.mem.count(u8, after, "    jsr "));
        const new = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(new);
        try std.testing.expectEqualStrings(old, new);
        for (parsed.program.functions) |f| {
            if (!std.mem.startsWith(u8, f.name, "workload_") or std.mem.eql(u8, f.name, "workload_run")) continue;
            const entry = try std.fmt.allocPrint(a, "{s}:\n", .{f.name});
            defer a.free(entry);
            const end = try std.fmt.allocPrint(a, "; zeropage_section_end owner=function:{s} kind=code", .{f.name});
            defer a.free(end);
            const i = std.mem.indexOf(u8, before, entry).?;
            const j = std.mem.indexOf(u8, after, entry).?;
            try std.testing.expectEqualStrings(before[i .. i + std.mem.indexOf(u8, before[i..], end).?], after[j .. j + std.mem.indexOf(u8, after[j..], end).?]);
        }
        const again = try pass.rewrite(a, parsed.program, after);
        defer if (again) |s| a.free(s);
        try std.testing.expect(again == null);
    }
}
test "static prefix rejects stale formals partial final locals stack imbalance callbacks and entries" {
    const source = try read("examples/benchmarks/calls/real_calls/nested_static.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeStaticPrefixForTest(a, parsed.program);
    defer a.free(before);
    for ([_][2][]const u8{
        .{ "    sta workload_mix_word+1\n", "    nop\n" },
        .{ "    lda workload_mix_salt\n", "    lda workload_update_right\n" },
        .{ "    sta workload_update_left\n", "    bne missing_left\n    sta workload_update_left\nmissing_left:\n" },
        .{ "workload_mix:\n", "workload_mix:\n    pha\n" },
        .{ "workload_mix:\n", "workload_mix:\n    pha\n    bne unbalanced\n    pla\nunbalanced:\n" },
        .{ "    jsr workload_mix\n", "    jsr benchmark\n" },
        .{ "    jsr workload_update\n", "    bne skipped_top\n    jsr workload_update\nskipped_top:\n" },
        .{ "    jsr workload_run\n", "    jsr zeropage_stack_bias_carry_0\n" },
        .{ "workload_mix:\n", "workload_mix:\n    lda $0100\n" },
        .{ "workload_mix:\n", "workload_mix:\n    tay\n" },
        .{ "workload_mix:\n", "workload_mix:\n; zeropage_future_register_consumer\n" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        defer a.free(changed);
        const result = try pass.rewrite(a, parsed.program, changed);
        defer if (result) |s| a.free(s);
        try std.testing.expect(result == null);
    }
}
test "static prefix retains public observer opaque and unsupported source fallbacks" {
    const source = try read("examples/benchmarks/calls/real_calls/nested_static.zp64");
    defer a.free(source);
    for ([_][2][]const u8{
        .{ "fn workload_mix(", "export fn workload_mix(" },
        .{ "export fn main() void {", "export fn observer() void {}\nexport fn main() void {" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x01ff);_=watch.*;" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x081c);_=watch.*;" },
        .{ "export fn main() void {", "export fn main() void {asm {\n nop\n}\n" },
        .{ "count: u8", "count: u16" },
    }) |pair| {
        const changed = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        defer a.free(changed);
        const parsed = try parser.parseSource(a, changed);
        defer parsed.deinit(a);
        const before = try pipeline.emitBeforeStaticPrefixForTest(a, parsed.program);
        defer a.free(before);
        const result = try pass.rewrite(a, parsed.program, before);
        defer if (result) |s| a.free(s);
        try std.testing.expect(result == null);
    }
}
