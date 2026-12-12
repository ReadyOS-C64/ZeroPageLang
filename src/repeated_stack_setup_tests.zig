const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/repeated_stack_setup.zig");

fn read(a: std.mem.Allocator, path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}

test "repeated stack setup preserves multi-context calls and avoids slower exit branches" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "word_sum", "word_expression" }, [_]usize{ 0, 26 }) |name, fill| {
        const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/{s}_stack.zp64", .{name});
        const parsed = try parser.parseSource(a, try read(a, path));
        const before = try pipeline.emitBeforeRepeatedStackSetupForTest(a, parsed.program);
        const after = try pipeline.emitProgram(a, parsed.program);
        for ([_][]const u8{ "sta $c808\n", "sta $c809\n", "lda #$0a\n    sta zeropage_stack_fp\n" }) |store| {
            try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, before, store));
            try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, after, store));
        }
        try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, after, "jsr workload_mix\n"));
        try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, after, "sta $c80c\n"));
        try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, after, "stx $c80d\n"));
        const second = after[std.mem.indexOf(u8, after, "zeropage_stack_guard_1_ok:").?..];
        const last_argument = "stx $c80d\n";
        const start = std.mem.indexOf(u8, second, last_argument).? + last_argument.len;
        const call = std.mem.indexOf(u8, second, "    jsr workload_mix\n").?;
        var lines = std.mem.splitScalar(u8, second[start..call], '\n');
        while (lines.next()) |line| try std.testing.expect(line.len == 0 or std.mem.startsWith(u8, line, "; call input dead value "));
        if (fill == 0) try std.testing.expect(std.mem.indexOf(u8, after, ".fill ") == null) else try std.testing.expect(std.mem.indexOf(u8, after, ".fill 26,0") != null);
        try std.testing.expect((try pass.rewrite(a, parsed.program, after)) == null);
    }
}

test "repeated stack setup rejects stale link bytes alias paths live inputs and observers" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try read(a, "examples/benchmarks/calls/word_sum_stack.zp64");
    const parsed = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeRepeatedStackSetupForTest(a, parsed.program);
    const needle = "    stx $c805\n";
    for ([_][2][]const u8{
        .{ needle, needle ++ "    inc $c808\n" },
        .{ needle, needle ++ "    bcc unchanged\n    inc $c809\nunchanged:\n" },
        .{ needle, needle ++ "    inc zeropage_stack_sp\n" },
        .{ needle, needle ++ "    lda $0101\n" },
        .{ "workload_mix:\n", "workload_mix:\n    inc $c808\n" },
        .{ "workload_mix:\n", "workload_mix:\n    tax\n" },
        .{ "workload_mix:\n", "workload_mix:\n    php\n    pla\n" },
        .{ "    sta $c809\n", "    sta $c807\n" },
        .{ "    sta $c809\n", "    sta $c809\n    ; zeropage_future_observer register=a\n" },
        .{ "    lda #$0f\n", "    lda #$0e\n" },
        .{ "    lda #$0a\n", "    lda #$0b\n" },
        .{ "    sta $c80c\n", "    sta $c80c\n    bne skip\nskip:\n" },
    }) |mutation| {
        const changed = try std.mem.replaceOwned(u8, a, before, mutation[0], mutation[1]);
        try std.testing.expect(!std.mem.eql(u8, before, changed));
        try std.testing.expect((try pass.rewrite(a, parsed.program, changed)) == null);
    }
    for ([_][]const u8{ "const p:*volatile u8=@ptrFromInt(0xc808);_=p.*;", "const p:*volatile u8=@ptrFromInt(0x0100);_=p.*;", "const p:*volatile u8=@ptrFromInt(0x0830);_=p.*;" }) |extra| {
        const changed = try std.mem.replaceOwned(u8, a, source, "benchmark();", try std.mem.concat(a, u8, &.{ extra, "benchmark();" }));
        const observer = try parser.parseSource(a, changed);
        try std.testing.expect((try pass.rewrite(a, observer.program, before)) == null);
    }
    const public = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, source, "fn workload_mix(", "export fn workload_mix("));
    try std.testing.expect((try pass.rewrite(a, public.program, before)) == null);
}

test "repeated stack setup costs the next PC for shifted loop entries" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const parsed = try parser.parseSource(a, try read(a, "examples/benchmarks/calls/word_expression_stack.zp64"));
    const before = try pipeline.emitBeforeRepeatedStackSetupForTest(a, parsed.program);
    // Shift the exit by inserting bytes after the leaf RTS. The cheapest
    // safe padding decreases by one for each byte of this alternate layout.
    const boundary = "; zeropage_section_end owner=function:workload_mix kind=code\n";
    for ([_]usize{ 1, 5, 25, 26, 27 }) |extra| {
        const adjusted = try std.mem.replaceOwned(u8, a, before, boundary, try std.fmt.allocPrint(a, boundary ++ "    .fill {d},0\n", .{extra}));
        const after = try pass.rewrite(a, parsed.program, adjusted) orelse return error.MissingRewrite;
        if (extra < 26) {
            const pad = try std.fmt.allocPrint(a, "; stack setup branch padding bytes={d}\n    .fill {d},0\n", .{ 26 - extra, 26 - extra });
            try std.testing.expect(std.mem.indexOf(u8, after, pad) != null);
        } else try std.testing.expect(std.mem.indexOf(u8, after, "stack setup branch padding") == null);
    }
}

test "nested argument forwarding keeps real calls and reads the unchanged child word" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try read(a, "examples/benchmarks/calls/real_calls/nested_stack.zp64");
    const parsed = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeRepeatedStackSetupForTest(a, parsed.program);
    const after = try pass.rewrite(a, parsed.program, before) orelse return error.NoForward;
    try std.testing.expectEqualStrings(after, try pipeline.emitProgram(a, parsed.program));
    for ([_][]const u8{ "$c806", "$c807", "    .fill 7,0" }) |s| try std.testing.expect(std.mem.indexOf(u8, after, s) == null);
    for ([_][]const u8{ "adc $c80c", "adc $c80d" }) |s| try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, after, s));
    try std.testing.expect(std.mem.indexOf(u8, after, "sta $c80c\n    stx $c80d\n") != null);
    for ([_][]const u8{ "jsr ", "sta zeropage_stack_", "sty zeropage_stack_" }) |s| try std.testing.expectEqual(std.mem.count(u8, before, s), std.mem.count(u8, after, s));
    try std.testing.expect(try pass.rewrite(a, parsed.program, after) == null);
}

test "nested argument forwarding rejects clobbers observers aliases and alternate entries" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try read(a, "examples/benchmarks/calls/real_calls/nested_stack.zp64");
    const parsed = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeRepeatedStackSetupForTest(a, parsed.program);
    for ([_][2][]const u8{
        .{ "workload_mix:\n", "workload_mix:\n    inc $c80d\n" },
        .{ "workload_mix:\n", "workload_mix:\n    lda $c806\n" },
        .{ "workload_mix:\n", "workload_mix:\n    sta $c807\n" },
        .{ "    sta $c806\n", "    bne zeropage_stack_guard_0_ok\n    sta $c806\n" },
        .{ "    sta $c80d\n", "    sta $c80d\n    tay\n" },
        .{ "    sta $c80d\n", "    sta $c80d\n    php\n    pla\n" },
        .{ "    sta $c80d\n", "    sta $c80d\n    ; zeropage_future_observer register=a\n" },
        .{ "    adc $c806\n", "    sta $c80c\n    adc $c806\n" },
        .{ "    adc $c807\n", "    adc $c806\n" },
        .{ "    sta $c80c\n", "    sta $c80e\n" },
    }) |change| {
        const text = try std.mem.replaceOwned(u8, a, before, change[0], change[1]);
        try std.testing.expect(!std.mem.eql(u8, text, before));
        try std.testing.expect(try pass.rewrite(a, parsed.program, text) == null);
    }
    for ([_][]const u8{ "0xc806", "0x0100", "0x0855" }) |address| {
        const extra = try std.fmt.allocPrint(a, "const p:*volatile u8=@ptrFromInt({s});_=p.*;benchmark();", .{address});
        const observer = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, source, "benchmark();", extra));
        try std.testing.expect(try pass.rewrite(a, observer.program, before) == null);
    }
    const public = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, source, "fn workload_mix(", "export fn workload_mix("));
    try std.testing.expect(try pass.rewrite(a, public.program, before) == null);
}
