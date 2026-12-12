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
        const after = try pass.rewrite(a, parsed.program, before) orelse return error.NoSetup;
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
    const entry = try pass.forwardEntries(a, parsed.program, after) orelse return error.NoEntry;
    try std.testing.expectEqualStrings(entry, try pipeline.emitProgram(a, parsed.program));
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

test "stack entry carries the last byte or widened word across a real JSR" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "branch", "nested" }, [_][]const u8{ "workload_charge:", "workload_update:" }, [_][]const u8{ "", "    ldx #$00\n" }) |case, label, high| {
        const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/real_calls/{s}_stack.zp64", .{case});
        const parsed = try parser.parseSource(a, try read(a, path));
        const initial = try pipeline.emitBeforeRepeatedStackSetupForTest(a, parsed.program);
        const before = try pass.rewrite(a, parsed.program, initial) orelse initial;
        const after = try pass.forwardEntries(a, parsed.program, before) orelse return error.NoEntry;
        const kept = try std.mem.concat(a, u8, &.{ label, "\n" });
        const old = try std.mem.concat(a, u8, &.{ kept, high, "    lda $c802\n" });
        try std.testing.expect(std.mem.indexOf(u8, before, old) != null);
        try std.testing.expectEqualStrings(try std.mem.replaceOwned(u8, a, before, old, kept), after);
        try std.testing.expectEqualStrings(after, try pipeline.emitBeforeLoopCarryForTest(a, parsed.program));
        try std.testing.expect(try pass.forwardEntries(a, parsed.program, after) == null);
    }
}

test "stack entry requires unanimous private callers including flags and high byte" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try read(a, "examples/benchmarks/calls/real_calls/branch_stack.zp64");
    const parsed = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeRepeatedStackSetupForTest(a, parsed.program);
    const call = "    jsr workload_charge\n";
    const label = "workload_charge:\n";
    const packet = "    lda workload_run_sample\n    sta $c802\n" ++ call;
    const twice = try std.mem.replaceOwned(u8, a, before, packet, packet ++ packet);
    try std.testing.expect(try pass.forwardEntries(a, parsed.program, twice) != null);
    for ([_][2][]const u8{
        .{ call, "    cmp #0\n" ++ call },
        .{ call, "    tax\n" ++ call },
        .{ call, "    inc $c802\n" ++ call },
        .{ call, "    sta $c801\n" ++ call },
        .{ call, "    ; zeropage_future_observer register=a\n" ++ call },
        .{ call, call ++ call },
        .{ call, call ++ "    jmp workload_charge\n" },
        .{ call, call ++ "    lda #<workload_charge\n" },
        .{ call, call ++ "    .word workload_charge\n" },
        .{ call, call ++ "    lda $0101\n" },
        .{ label, "alternate:\n" ++ label },
        .{ label, label ++ "    nop\n" },
        .{ "    lda $c802\n", "    lda $c801\n" },
    }) |mutation| {
        const changed = try std.mem.replaceOwned(u8, a, before, mutation[0], mutation[1]);
        try std.testing.expect(!std.mem.eql(u8, before, changed));
        try std.testing.expect(try pass.forwardEntries(a, parsed.program, changed) == null);
    }
    for ([_][2][]const u8{
        .{ "fn workload_charge(", "export fn workload_charge(" },
        .{ "benchmark();", "const ptr:*volatile u8=@ptrFromInt(0xc802);_=ptr.*;benchmark();" },
        .{ "benchmark();", "const ptr:*volatile u8=@ptrFromInt(0x0101);_=ptr.*;benchmark();" },
    }) |mutation| {
        const observer = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, source, mutation[0], mutation[1]));
        try std.testing.expect(try pass.forwardEntries(a, observer.program, before) == null);
    }
    const nested = try parser.parseSource(a, try read(a, "examples/benchmarks/calls/real_calls/nested_stack.zp64"));
    const initial = try pipeline.emitBeforeRepeatedStackSetupForTest(a, nested.program);
    const word = try pass.rewrite(a, nested.program, initial) orelse return error.NoForward;
    for ([_][2][]const u8{
        .{ "    ldx #0\n", "    ldx #1\n" },
        .{ "    stx $c803\n", "    stx $c804\n" },
        .{ "    stx $c803\n", "    stx $c803\n    inx\n" },
        .{ "workload_update:\n    ldx #$00", "workload_update:\n    ldx #$01" },
    }) |mutation| {
        const changed = try std.mem.replaceOwned(u8, a, word, mutation[0], mutation[1]);
        try std.testing.expect(!std.mem.eql(u8, word, changed));
        try std.testing.expect(try pass.forwardEntries(a, nested.program, changed) == null);
    }
}

const carry = @import("codegen/tass64/loop_register_carry.zig");

test "loop register carry meets counter and state on static and stack calls" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "static", "stack" }, [_][]const u8{ "while_2_top:\n", "while_0_top:\n" }, 0..) |abi, label, initial| {
        const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/real_calls/branch_{s}.zp64", .{abi});
        const parsed = try parser.parseSource(a, try read(a, path));
        const before = try pipeline.emitBeforeLoopCarryForTest(a, parsed.program);
        const after = try carry.rewrite(a, parsed.program, before) orelse return error.MissingCarry;
        const high = try std.mem.replaceOwned(u8, a, before, "    ldx workload_run_total+1\n", "");
        const load = "    lda workload_run_i\n";
        const original = try std.mem.concat(a, u8, &.{ label, load });
        const header = if (initial == 1) try std.mem.concat(a, u8, &.{ load, label }) else label;
        try std.testing.expectEqualStrings(try std.mem.replaceOwned(u8, a, high, original, header), after);
        try std.testing.expectEqualStrings(after, try pipeline.emitBeforePrivateYForTest(a, parsed.program));
        var final = after;
        if (initial == 1) {
            final = try std.mem.replaceOwned(u8, a, after, "    ldy #$02\n    cmp #$a0\n", "    cmp #$a0\n");
            final = try std.mem.replaceOwned(u8, a, final, "    jsr workload_charge\n    ldy #$c8\n", "    jsr workload_charge\n");
        }
        try std.testing.expectEqualStrings(final, try pipeline.emitProgram(a, parsed.program));
        try std.testing.expect(try carry.rewrite(a, parsed.program, after) == null);
    }
}

test "loop register carry rejects changed backedges observers and live flags" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try read(a, "examples/benchmarks/calls/real_calls/branch_static.zp64");
    const parsed = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeLoopCarryForTest(a, parsed.program);
    const back = "    jmp while_2_top\n";
    const body = "while_2_body:\n    ldx workload_run_total+1\n";
    const exit = "while_2_done:\n    ldx workload_run_total+1\n";
    for ([_][2][]const u8{
        .{ back, "    lda #0\n" ++ back },
        .{ back, "    jsr workload_charge\n" ++ back },
        .{ back, "    inc workload_run_i\n" ++ back },
        .{ back, "    sta $0100\n" ++ back },
        .{ back, "    sta (zeropage_ptr_tmp),y\n" ++ back },
        .{ back, "    ; zeropage_future_observer register=a\n" ++ back },
        .{ back, "    bcs while_2_top\n" ++ back },
        .{ back, "    bcc again\nagain:\n" ++ back },
        .{ back, "    lda #<while_2_top\n" ++ back },
        .{ body, body ++ "    bmi negative\nnegative:\n" },
        .{ exit, exit ++ "    beq zero\nzero:\n" },
    }) |mutation| {
        const changed = try std.mem.replaceOwned(u8, a, before, mutation[0], mutation[1]);
        try std.testing.expect(!std.mem.eql(u8, before, changed));
        try std.testing.expect(try carry.rewrite(a, parsed.program, changed) == null);
    }
    for ([_][2][]const u8{
        .{ "fn workload_run(", "export fn workload_run(" },
        .{ "benchmark();", "const q:*volatile u8=@ptrFromInt(0x0810);_=q.*;benchmark();" },
        .{ "benchmark();", "const q:*volatile u8=@ptrFromInt(0x01fe);_=q.*;benchmark();" },
    }) |mutation| {
        const changed = try std.mem.replaceOwned(u8, a, source, mutation[0], mutation[1]);
        try std.testing.expect(!std.mem.eql(u8, source, changed));
        const observer = try parser.parseSource(a, changed);
        try std.testing.expect(try carry.rewrite(a, observer.program, before) == null);
    }
}

test "loop register carry proves each entry and exit byte independently" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const parsed = try parser.parseSource(a, try read(a, "examples/benchmarks/calls/real_calls/branch_static.zp64"));
    const before = try pipeline.emitBeforeLoopCarryForTest(a, parsed.program);
    const high = "    ldx workload_run_total+1\n";
    const head = "while_2_top:\n";
    const back = "    jmp while_2_top\n";
    const save = "    stx workload_run_total+1\n";
    for ([_][2][]const u8{
        .{ head, "    inx\n" ++ head },
        .{ back, "    inx\n" ++ back },
        .{ save, save ++ "    inc workload_run_total+1\n" },
        .{ save, "    stx workload_run_total\n" },
        .{ head, "    bcs while_2_body\n" ++ head },
    }) |mutation| {
        const changed = try std.mem.replaceOwned(u8, a, before, mutation[0], mutation[1]);
        const after = try carry.rewrite(a, parsed.program, changed) orelse return error.NoCounter;
        try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, after, high));
        try std.testing.expect(std.mem.indexOf(u8, after, head ++ "    lda workload_run_i\n") == null);
    }
    const alt = try std.mem.replaceOwned(u8, a, before, back, "    bcs while_2_done\n" ++ back);
    try std.testing.expect(try carry.rewrite(a, parsed.program, alt) == null);
    const exit = "while_2_done:\n";
    const changed = try std.mem.replaceOwned(u8, a, before, exit, exit ++ "    inx\n");
    const after = try carry.rewrite(a, parsed.program, changed) orelse return error.NoBody;
    try std.testing.expect(std.mem.indexOf(u8, after, exit ++ "    inx\n" ++ high) != null);
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, after, high));
}

test "loop register carry prices the PC after the conditional operand" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const parsed = try parser.parseSource(a, try read(a, "examples/benchmarks/calls/real_calls/branch_static.zp64"));
    const before = try pipeline.emitBeforeLoopCarryForTest(a, parsed.program);
    const start = "; zeropage_section_begin owner=function:workload_run kind=code lifetime=static address=near\n";
    // R298's original exit tests from $086a. Shift that PC to $0900
    // through $0903. Shortening by three would add a taken page cycle
    // in the first three layouts. The fourth still lands on page nine.
    for (0..4) |offset| {
        const padding = try std.fmt.allocPrint(a, "    .fill {d},0\n" ++ start, .{0x96 + offset});
        const changed = try std.mem.replaceOwned(u8, a, before, start, padding);
        const result = try carry.rewrite(a, parsed.program, changed);
        try std.testing.expectEqual(offset == 3, result != null);
    }
}

test "stack word returns forward into two contexts without removing any store" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "word_sum", "word_expression" }, 0..) |name, index| {
        const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/{s}_stack.zp64", .{name});
        const parsed = try parser.parseSource(a, try read(a, path));
        const initial = try pipeline.emitBeforeRepeatedStackSetupForTest(a, parsed.program);
        const before = try pass.rewrite(a, parsed.program, initial) orelse return error.NoSetup;
        const after = try pass.forwardReturns(a, parsed.program, before) orelse return error.NoReturns;
        try std.testing.expect(std.mem.indexOf(u8, after, "    sta $c804\n    stx $c805\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "zeropage_stack_guard_1_ok:\n    sta $c80a\n    stx $c80b\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "    jsr workload_mix\n    sta workload_run_state\n    stx workload_run_state+1\n    ldy #$08\n    sty zeropage_stack_sp\n    sta $c800\n    stx $c801\n    ldy #$c8\n    lda workload_run_i\n") != null);
        for ([_][]const u8{ "jsr ", "    st", " zeropage_stack_sp\n", " zeropage_stack_fp\n" }) |s| try std.testing.expectEqual(std.mem.count(u8, before, s), std.mem.count(u8, after, s));
        if (index == 1) try std.testing.expect(std.mem.indexOf(u8, after, ".fill 30,0") != null);
        try std.testing.expectEqualStrings(after, try pipeline.emitBeforeLoopCallsForTest(a, parsed.program));
        try std.testing.expect(try pass.forwardReturns(a, parsed.program, after) == null);
    }
}

test "stack word returns reject guard entries mismatched stores and live AX or flags independently" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try read(a, "examples/benchmarks/calls/word_sum_stack.zp64");
    const parsed = try parser.parseSource(a, source);
    const initial = try pipeline.emitBeforeRepeatedStackSetupForTest(a, parsed.program);
    const before = try pass.rewrite(a, parsed.program, initial) orelse return error.NoSetup;
    const guard = "zeropage_stack_guard_1_ok:\n";
    const reload = "    lda $c804\n";
    const high = "    sta $c80b\n    ldx $c801\n";
    const outer = "    lda #$08\n    sta zeropage_stack_sp\n";
    const use = "    stx $c801\n    lda workload_run_i\n";
    const inner_edit = guard ++ "    sta $c80a\n    stx $c80b\n";
    const outer_edit = "    ldy #$08\n    sty zeropage_stack_sp\n    sta $c800\n";
    for ([_][2][]const u8{
        .{ guard, guard ++ "    inx\n" },
        .{ guard, guard ++ "    ; zeropage_future_observer register=a\n" },
        .{ guard, guard ++ "    bcc zeropage_stack_guard_1_ok\n" },
        .{ reload, "    lda $c805\n" },
        .{ reload, "    inc $c804\n" ++ reload },
        .{ high, "    sta $c80b\n    tay\n    ldx $c801\n" },
        .{ high, "    sta $c80b\n    bmi used\nused:\n    ldx $c801\n" },
        .{ high, "    sta $c80c\n    ldx $c801\n" },
        .{ "    stx $c805\n", "    stx $c804\n" },
        .{ "    stx $c805\n", "    stx $c805\n    bcs zeropage_stack_guard_1_overflow\n" },
    }) |mutation| {
        const changed = try std.mem.replaceOwned(u8, a, before, mutation[0], mutation[1]);
        try std.testing.expect(!std.mem.eql(u8, changed, before));
        const result = try pass.forwardReturns(a, parsed.program, changed) orelse changed;
        try std.testing.expect(std.mem.indexOf(u8, result, inner_edit) == null);
        try std.testing.expect(std.mem.indexOf(u8, result, "    stx $c80b\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, result, "    txa\n    sta $c80") != null);
    }
    for ([_][2][]const u8{
        .{ outer, "    lda #$07\n    sta zeropage_stack_sp\n" },
        .{ outer, outer ++ "    inc workload_run_state\n" },
        .{ outer, outer ++ "    ; zeropage_future_observer register=y\n" },
        .{ outer, outer ++ "    bcc skipped\nskipped:\n" },
        .{ outer, outer ++ "    jsr workload_mix\n" },
        .{ "    ldx workload_run_state+1\n", "    ldx workload_run_seed+1\n" },
        .{ "    stx workload_run_state+1\n", "    stx workload_run_state\n" },
        .{ use, "    stx $c801\n    beq used\nused:\n    lda workload_run_i\n" },
        .{ use, "    stx $c802\n    lda workload_run_i\n" },
        .{ "    jsr workload_adjust\n", "    jsr workload_mix\n" },
    }) |mutation| {
        const changed = try std.mem.replaceOwned(u8, a, before, mutation[0], mutation[1]);
        try std.testing.expect(!std.mem.eql(u8, changed, before));
        const result = try pass.forwardReturns(a, parsed.program, changed) orelse changed;
        try std.testing.expect(std.mem.indexOf(u8, result, outer_edit) == null);
    }
    const inside = try std.mem.replaceOwned(u8, a, before, reload, "    lda $c805\n");
    const outside = try std.mem.replaceOwned(u8, a, before, outer, outer ++ "    nop\n");
    try std.testing.expect(std.mem.indexOf(u8, (try pass.forwardReturns(a, parsed.program, inside)).?, outer_edit) != null);
    try std.testing.expect(std.mem.indexOf(u8, (try pass.forwardReturns(a, parsed.program, outside)).?, inner_edit) != null);
}

test "stack word returns keep external roots and memory observers unchanged" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try read(a, "examples/benchmarks/calls/word_expression_stack.zp64");
    const parsed = try parser.parseSource(a, source);
    const initial = try pipeline.emitBeforeRepeatedStackSetupForTest(a, parsed.program);
    const before = try pass.rewrite(a, parsed.program, initial) orelse return error.NoSetup;
    for ([_][2][]const u8{
        .{ "fn workload_adjust(", "export fn workload_adjust(" },
        .{ "fn workload_mix(", "export fn workload_mix(" },
        .{ "benchmark();", "const ptr:*volatile u8=@ptrFromInt(0xc804);_=ptr.*;benchmark();" },
        .{ "benchmark();", "const ptr:*volatile u8=@ptrFromInt(0x01fd);_=ptr.*;benchmark();" },
        .{ "benchmark();", "const ptr:*volatile u8=@ptrFromInt(0x0820);_=ptr.*;benchmark();" },
    }) |mutation| {
        const changed = try std.mem.replaceOwned(u8, a, source, mutation[0], mutation[1]);
        try std.testing.expect(!std.mem.eql(u8, changed, source));
        const observer = try parser.parseSource(a, changed);
        try std.testing.expect(try pass.forwardReturns(a, observer.program, before) == null);
    }
    const incompatible = try std.mem.replaceOwned(u8, a, before, ".fill 26,0", ".fill 25,0");
    try std.testing.expect(try pass.forwardReturns(a, parsed.program, incompatible) == null);
}

test "indexed stack frames reuse FP low across typed loads, recover after TAY and preserve final Y" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "word_sum", "word_expression" }, 0..) |name, index| {
        const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/{s}_stack.zp64", .{name});
        const parsed = try parser.parseSource(a, try read(a, path));
        const before = try pipeline.emitBeforeLoopCallsForTest(a, parsed.program);
        const after = try pass.indexFrames(a, parsed.program, before) orelse return error.NoIndex;
        try std.testing.expect(std.mem.indexOf(u8, after, "    ldy zeropage_stack_fp\n    ldx $c801,y\n    lda $c800,y\n    clc\n    adc $c802,y\n    pha\n    txa\n    adc $c803,y\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "    tax\n    ldy #$04\n    pla\n    rts\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "(zeropage_stack_fp),y") == null);
        for ([_][]const u8{ "    pha\n", "    pla\n", "    jsr ", "    rts\n" }) |text| try std.testing.expectEqual(std.mem.count(u8, before, text), std.mem.count(u8, after, text));
        if (index == 1) {
            try std.testing.expect(std.mem.indexOf(u8, after, "    ldx $c803,y\n    lda $c802,y\n") != null);
            try std.testing.expect(std.mem.indexOf(u8, after, "    tya\n    ldy zeropage_stack_fp\n    sta $c804,y\n    txa\n    sta $c805,y\n") != null);
            try std.testing.expect(std.mem.indexOf(u8, after, ".fill 35,0") != null);
        }
        try std.testing.expectEqualStrings(after, try pipeline.emitBeforeLoopCarryForTest(a, parsed.program));
        try std.testing.expect(try pass.indexFrames(a, parsed.program, after) == null);
    }
}

test "indexed stack frames prove relocated shared pages and refuse split frames and wrap" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try read(a, "examples/benchmarks/calls/word_sum_stack.zp64");
    for ([_][]const u8{ "0xca31", "0xc8f2", "0xc8f3", "0xc8f6" }, 0..) |base, i| {
        const moved = try std.mem.replaceOwned(u8, a, source, "0xc800", base);
        const parsed = try parser.parseSource(a, moved);
        const before = try pipeline.emitBeforeLoopCallsForTest(a, parsed.program);
        const after = try pass.indexFrames(a, parsed.program, before);
        if (i < 2) {
            const expected = if (i == 0) "    ldx $ca01,y\n" else "    ldx $c801,y\n";
            try std.testing.expect(std.mem.indexOf(u8, after orelse return error.NoRelocation, expected) != null);
        } else try std.testing.expect(after == null);
    }
}

test "indexed stack frames decline live Y, flag consumers, split entries and observers" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try read(a, "examples/benchmarks/calls/word_sum_stack.zp64");
    const parsed = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeLoopCallsForTest(a, parsed.program);
    const high = "    ldy #$01\n";
    const add = "    ldy #$02\n";
    const tail = "    ldy #$04\n    pla\n";
    for ([_][2][]const u8{
        .{ high, high ++ "    tya\n" },
        .{ high, high ++ "    php\n    pla\n" },
        .{ high, high ++ "    ; zeropage_future_observer register=y\n" },
        .{ high, high ++ "    bne skip\nskip:\n" },
        .{ add, "    sty zeropage_stack_fp\n" ++ add },
        .{ tail, "    tya\n" ++ tail },
        .{ tail, "    pla\n" },
        .{ "    sta zeropage_stack_fp+1\n", "    sta zeropage_stack_fp+1\n    clc\n    adc #0\n    sta zeropage_stack_fp+1\n" },
    }) |mutation| {
        const changed = try std.mem.replaceOwned(u8, a, before, mutation[0], mutation[1]);
        try std.testing.expect(!std.mem.eql(u8, changed, before));
        const after = try pass.indexFrames(a, parsed.program, changed) orelse changed;
        try std.testing.expect(std.mem.indexOf(u8, after, "    ldx $c801,y\n") == null);
    }
    for ([_][2][]const u8{
        .{ "fn workload_mix(", "export fn workload_mix(" },
        .{ "benchmark();", "const ptr:*volatile u8=@ptrFromInt(0xc801);_=ptr.*;benchmark();" },
        .{ "benchmark();", "const ptr:*volatile u8=@ptrFromInt(0x01fd);_=ptr.*;benchmark();" },
        .{ "benchmark();", "const ptr:*volatile u8=@ptrFromInt(0x0820);_=ptr.*;benchmark();" },
    }) |mutation| {
        const changed = try std.mem.replaceOwned(u8, a, source, mutation[0], mutation[1]);
        const observer = try parser.parseSource(a, changed);
        try std.testing.expect(try pass.indexFrames(a, observer.program, before) == null);
    }
}

const word_loop = @import("codegen/tass64/word_loop_layout.zig");

test "word loop carries X across RAM increment and places caller before helpers" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "word_sum", "word_expression" }) |name| {
        for ([_][]const u8{ "static", "stack" }) |abi| {
            const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/{s}_{s}.zp64", .{ name, abi });
            const parsed = try parser.parseSource(a, try read(a, path));
            const before = try pipeline.emitBeforeLoopCarryForTest(a, parsed.program);
            const after = try word_loop.rewrite(a, parsed.program, before) orelse return error.MissingWordLoop;
            try std.testing.expect(std.mem.indexOf(u8, after, "    lda #0\n    sta workload_run_i\n    sta workload_run_i+1\n") != null);
            try std.testing.expect(std.mem.indexOf(u8, after, "    ldx workload_run_state+1\n") == null);
            try std.testing.expect(std.mem.indexOf(u8, after, "    .fill ") == null);
            try std.testing.expect(std.mem.indexOf(u8, after, "workload_run:").? < std.mem.indexOf(u8, after, "workload_mix:").?);
            try std.testing.expectEqualStrings(after, try pipeline.emitBeforeExpressionStackForTest(a, parsed.program));
            try std.testing.expect(try word_loop.rewrite(a, parsed.program, after) == null);
        }
    }
}

test "word loop rejects other entries, clobbered X, live flags and observers" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try read(a, "examples/benchmarks/calls/word_sum_static.zp64");
    const parsed = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeLoopCarryForTest(a, parsed.program);
    const entry = "    ldx #0\n    txa\n    sta workload_run_i\n";
    const latch = "    inc workload_run_i\n";
    const body = "while_0_body:\n    ldx workload_run_state+1\n";
    const exit = "while_0_done:\n    ldx workload_run_state+1\n";
    for ([_][2][]const u8{
        .{ entry, "    inx\n" ++ entry },
        .{ entry, "    ldx #1\n    txa\n    sta workload_run_i\n" },
        .{ entry, entry ++ "    ; zeropage_private_local_store owner=workload_run binding=state label=workload_run_state byte=1 register=x\n" },
        .{ entry, entry ++ "    ; zeropage_future_observer register=x\n" },
        .{ latch, "    tax\n" ++ latch },
        .{ latch, "    sta workload_run_state+1\n" ++ latch },
        .{ latch, "    jsr workload_mix\n" ++ latch },
        .{ latch, "    bcc cmp_word_1_done\n" ++ latch },
        .{ latch, "    bcc while_0_top\n" ++ latch },
        .{ latch, "    bcc while_0_body\n" ++ latch },
        .{ latch, "    bcc while_0_done\n" ++ latch },
        .{ body, body ++ "    bmi used\nused:\n" },
        .{ exit, exit ++ "    beq used\nused:\n" },
        .{ "    stx workload_run_i+1\n", "    stx workload_run_state+1\n" },
        .{ latch, "    lda #<workload_run_state\n" ++ latch },
        .{ latch, "    lda $0810\n" ++ latch },
        .{ latch, "    lda $01fc\n" ++ latch },
    }) |mutation| {
        const changed = try std.mem.replaceOwned(u8, a, before, mutation[0], mutation[1]);
        try std.testing.expect(!std.mem.eql(u8, before, changed));
        try std.testing.expect(try word_loop.rewrite(a, parsed.program, changed) == null);
    }
    for ([_][2][]const u8{
        .{ "fn workload_mix(", "export fn workload_mix(" },
        .{ "benchmark();", "const ptr:*volatile u8=@ptrFromInt(0x01fd);_=ptr.*;benchmark();" },
        .{ "benchmark();", "const ptr:*volatile u8=@ptrFromInt(0x0820);_=ptr.*;benchmark();" },
    }) |mutation| {
        const changed = try std.mem.replaceOwned(u8, a, source, mutation[0], mutation[1]);
        const observer = try parser.parseSource(a, changed);
        try std.testing.expect(try word_loop.rewrite(a, observer.program, before) == null);
    }
}

test "word loop preserves unknown padding and refuses to move an open function" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const parsed = try parser.parseSource(a, try read(a, "examples/benchmarks/calls/word_sum_static.zp64"));
    const before = try pipeline.emitBeforeLoopCarryForTest(a, parsed.program);
    for ([_][2][]const u8{
        .{ "; call input loop layout padding bytes=2", "; future layout" },
        .{ "; call input loop layout padding bytes=2", "; call input loop layout padding bytes=3" },
        .{ "    rts\n\n; zeropage_section_end owner=function:workload_mix", "    nop\n\n; zeropage_section_end owner=function:workload_mix" },
    }) |mutation| {
        const changed = try std.mem.replaceOwned(u8, a, before, mutation[0], mutation[1]);
        try std.testing.expect(!std.mem.eql(u8, before, changed));
        const result = try word_loop.rewrite(a, parsed.program, changed) orelse changed;
        try std.testing.expect(std.mem.indexOf(u8, result, "    .fill 2,0") != null);
        try std.testing.expect(std.mem.indexOf(u8, result, "workload_mix:").? < std.mem.indexOf(u8, result, "workload_run:").?);
    }
    const stack = try parser.parseSource(a, try read(a, "examples/benchmarks/calls/word_expression_stack.zp64"));
    const stack_before = try pipeline.emitBeforeLoopCarryForTest(a, stack.program);
    // At this boundary an in-place one-byte shortening adds a taken
    // page crossing. The malformed padding also excludes reordering.
    const unsafe = try std.mem.replaceOwned(u8, a, stack_before, "padding bytes=35", "padding bytes=34");
    try std.testing.expect(!std.mem.eql(u8, unsafe, stack_before));
    try std.testing.expect(try word_loop.rewrite(a, stack.program, unsafe) == null);
}

const expression = @import("codegen/tass64/expression_stack.zig");

test "expression stack keeps the low byte pushed and publishes each private result directly" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "static", "stack" }, [_][]const u8{
        "    sbc #1\n    sta zeropage_math_tmp\n    txa\n    sbc #1\n    sta zeropage_math_tmp+1\n",
        "    sbc #$01\n    sta $c804,y\n    txa\n    sbc #$01\n    sta $c805,y\n",
    }) |abi, stores| {
        const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/word_expression_{s}.zp64", .{abi});
        const parsed = try parser.parseSource(a, try read(a, path));
        const before = try pipeline.emitBeforeExpressionStackForTest(a, parsed.program);
        const after = try expression.rewrite(a, parsed.program, before) orelse return error.MissingExpression;
        try std.testing.expect(std.mem.indexOf(u8, after, "    tax\n    pla\n    pha\n    txa\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, after, stores) != null);
        try std.testing.expectEqualStrings(after, try pipeline.emitBeforePrivateWritesForTest(a, parsed.program));
        try std.testing.expect(try expression.rewrite(a, parsed.program, after) == null);
    }
}

test "expression stack skips alternate entries, live X, nonliteral high operands and stack observers" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try read(a, "examples/benchmarks/calls/word_expression_static.zp64");
    const parsed = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeExpressionStackForTest(a, parsed.program);
    const save = "    tax\n    pla\n    pha\n    txa\n    pha\n";
    const low = "    sbc #1\n    pha\n";
    const high = "    txa\n    sbc #1\n";
    for ([_][2][]const u8{
        .{ save, "    tax\nentry:\n    pla\n    pha\n    txa\n    pha\n" },
        .{ save, save ++ "    stx workload_mix_input\n" },
        .{ save, "    tax\n    ; zeropage_future_consumer\n    pla\n    pha\n    txa\n    pha\n" },
        .{ "    pha\n    txa\n    adc workload_mix_input+1\n", "    php\n    txa\n    adc workload_mix_input+1\n" },
    }) |change| {
        const text = try std.mem.replaceOwned(u8, a, before, change[0], change[1]);
        try std.testing.expect(!std.mem.eql(u8, text, before));
        const after = try expression.rewrite(a, parsed.program, text) orelse text;
        try std.testing.expect(std.mem.indexOf(u8, after, change[1]) != null);
    }
    for ([_][2][]const u8{
        .{ high, "    txa\n    sbc zeropage_math_tmp\n" },
        .{ high, "    txa\n    adc #1\n" },
        .{ high, "    txa\nentry:\n    sbc #1\n" },
        .{ "    stx zeropage_math_tmp+1\n", "    stx zeropage_math_tmp\n" },
        .{ "    pla\n    tax\n    pla\n", "    pla\n    sta workload_mix_input\n    tax\n    pla\n" },
    }) |change| {
        const text = try std.mem.replaceOwned(u8, a, before, change[0], change[1]);
        try std.testing.expect(!std.mem.eql(u8, text, before));
        const after = try expression.rewrite(a, parsed.program, text) orelse text;
        try std.testing.expect(std.mem.indexOf(u8, after, low) != null);
    }
    for ([_][2][]const u8{
        .{ "fn workload_mix(", "export fn workload_mix(" },
        .{ "benchmark();", "const ptr:*volatile u8=@ptrFromInt(0x01fa);_=ptr.*;benchmark();" },
        .{ "benchmark();", "const ptr:*volatile u8=@ptrFromInt(0x0810);_=ptr.*;benchmark();" },
    }) |change| {
        const text = try std.mem.replaceOwned(u8, a, source, change[0], change[1]);
        const observer = try parser.parseSource(a, text);
        try std.testing.expect(try expression.rewrite(a, observer.program, before) == null);
    }
}

test "expression stack refuses unknown Y, FP changes, slot aliases and displaced high stores" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const parsed = try parser.parseSource(a, try read(a, "examples/benchmarks/calls/word_expression_stack.zp64"));
    const before = try pipeline.emitBeforeExpressionStackForTest(a, parsed.program);
    const low = "    sbc #$01\n    tay\n";
    for ([_][2][]const u8{
        .{ low, "    iny\n" ++ low },
        .{ low, "    sta zeropage_stack_fp\n" ++ low },
        .{ low, "    ldy #0\n" ++ low },
        .{ "    sta $c804,y\n", "    sta $c803,y\n" },
        .{ "    sta $c805,y\n", "    sta $c806,y\n" },
        .{ "    sta $c805,y\n", "    sta $c805,x\n" },
        .{ "    sta $c805,y\n", "    sta $c905,y\n" },
    }) |change| {
        const text = try std.mem.replaceOwned(u8, a, before, change[0], change[1]);
        try std.testing.expect(!std.mem.eql(u8, text, before));
        const after = try expression.rewrite(a, parsed.program, text) orelse text;
        try std.testing.expect(std.mem.indexOf(u8, after, low) != null);
    }
}

const private_writes = @import("codegen/tass64/private_word_writes.zig");

test "private word writes keep real parameters and final state across static and stack calls" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "word_sum", "word_expression" }) |name| {
        for ([_][]const u8{ "static", "stack" }) |abi| {
            const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/{s}_{s}.zp64", .{ name, abi });
            const parsed = try parser.parseSource(a, try read(a, path));
            const before = try pipeline.emitBeforePrivateWritesForTest(a, parsed.program);
            const after = try private_writes.rewrite(a, parsed.program, before) orelse return error.MissingPrivateWrites;
            const call = "    jsr workload_mix\n";
            const state = "    sta workload_run_state\n    stx workload_run_state+1\n";
            var expected = try std.mem.replaceOwned(u8, a, before, call ++ state, call);
            if (std.mem.eql(u8, abi, "stack")) {
                expected = try std.mem.replaceOwned(u8, a, expected, "    sta $c804\n    stx $c805\n", "");
                expected = try std.mem.replaceOwned(u8, a, expected, "    sta $c806\n    stx $c807\n", "");
            }
            try std.testing.expectEqualStrings(expected, after);
            try std.testing.expectEqualStrings(after, try pipeline.emitBeforePrivateYForTest(a, parsed.program));
            try std.testing.expect(try private_writes.rewrite(a, parsed.program, after) == null);
        }
    }
}

test "private word writes require both bytes dead through branches and nested calls" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const src = try read(a, "examples/benchmarks/calls/word_sum_static.zp64");
    const parsed = try parser.parseSource(a, src);
    const before = try pipeline.emitBeforePrivateWritesForTest(a, parsed.program);
    const second = "    jsr workload_adjust\n";
    const child = "workload_adjust:\n";
    const state = "    sta workload_run_state\n    stx workload_run_state+1\n";
    for ([_][2][]const u8{
        .{ second, "    lda workload_run_state\n" ++ second },
        .{ child, child ++ "    ldx workload_run_state+1\n" },
        .{ child, child ++ "    inc workload_run_state\n" },
        .{ child, child ++ "    jsr workload_adjust\n" },
        .{ child, child ++ "    ; zeropage_future_consumer\n" },
        .{ second, second ++ "    bcc while_0_done\n" },
        .{ second, second ++ "    bcs while_0_top\n" },
        .{ second, second ++ "    bne normal_return\n    rts\nnormal_return:\n" },
        .{ second ++ state, second ++ "    sta workload_run_state\n" },
        .{ second, "    lda $0820\n" ++ second },
    }) |change| {
        const text = try std.mem.replaceOwned(u8, a, before, change[0], change[1]);
        try std.testing.expect(!std.mem.eql(u8, text, before));
        try std.testing.expect(try private_writes.rewrite(a, parsed.program, text) == null);
    }
    const exported = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, src, "fn workload_mix(", "export fn workload_mix("));
    try std.testing.expect(try private_writes.rewrite(a, exported.program, before) == null);
}

test "private word writes track physical aliases after return and across stack frame reuse" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const src = try read(a, "examples/benchmarks/calls/word_expression_stack.zp64");
    const parsed = try parser.parseSource(a, src);
    const before = try pipeline.emitBeforePrivateWritesForTest(a, parsed.program);
    const left = "    sta $c804\n    stx $c805\n";
    const right = "    sta $c806\n    stx $c807\n";
    const call = "    jsr workload_adjust\n";
    const scratch = "    sta $c804,y\n";
    for ([_][2][]const u8{
        .{ call, call ++ "    lda $c805\n" },
        .{ call, call ++ "    ldy #4\n    lda (zeropage_stack_fp),y\n" },
        .{ scratch, "    lda $c804,y\n" ++ scratch },
        .{ call, call ++ "    ldy #5\n    lda $c800,y\n" },
        .{ left, left ++ "    inc $c804\n" },
    }) |change| {
        const text = try std.mem.replaceOwned(u8, a, before, change[0], change[1]);
        try std.testing.expect(!std.mem.eql(u8, before, text));
        const after = try private_writes.rewrite(a, parsed.program, text) orelse return error.MissedIndependentWrite;
        try std.testing.expect(std.mem.indexOf(u8, after, left) != null);
        try std.testing.expect(std.mem.indexOf(u8, after, right) == null);
    }
    const reader = try std.mem.replaceOwned(u8, a, before, call, call ++ "    lda $c807\n");
    const after = try private_writes.rewrite(a, parsed.program, reader) orelse return error.MissedIndependentWrite;
    try std.testing.expect(std.mem.indexOf(u8, after, left) == null);
    try std.testing.expect(std.mem.indexOf(u8, after, right) != null);
    const external = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, src, "benchmark();", "const ptr:*volatile u8=@ptrFromInt(0xc804);_=ptr.*;benchmark();"));
    try std.testing.expect(try private_writes.rewrite(a, external.program, before) == null);
}

const private_y = @import("codegen/tass64/private_y.zig");

test "private Y optimizes all four word profiles and retains the frame ABI" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "word_sum", "word_expression" }) |name| {
        for ([_][]const u8{ "static", "stack" }) |abi| {
            const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/{s}_{s}.zp64", .{ name, abi });
            const parsed = try parser.parseSource(a, try read(a, path));
            const before = try pipeline.emitBeforePrivateYForTest(a, parsed.program);
            const after = try private_y.rewrite(a, parsed.program, before) orelse return error.MissingPrivateY;
            var expected = before;
            if (std.mem.eql(u8, abi, "stack")) {
                expected = try std.mem.replaceOwned(u8, a, expected, "    ldy #$c8\n", "");
                expected = try std.mem.replaceOwned(u8, a, expected, "    ldy #$04\n", "");
            } else {
                inline for (.{ "mix", "adjust" }) |callee| {
                    const core = "    txa\n    adc workload_" ++ callee ++ "_input+1\n    tax\n";
                    expected = try std.mem.replaceOwned(u8, a, expected, "    pha\n" ++ core ++ "    pla\n    rts", "    tay\n" ++ core ++ "    tya\n    rts");
                }
            }
            try std.testing.expectEqualStrings(expected, after);
            try std.testing.expectEqualStrings(after, try pipeline.emitBeforeConstantPlacementForTest(a, parsed.program));
            try std.testing.expect(try private_y.rewrite(a, parsed.program, after) == null);
        }
    }
}

test "private Y retains spills for a single observing continuation and unknown entry" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try read(a, "examples/benchmarks/calls/word_sum_static.zp64");
    const parsed = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforePrivateYForTest(a, parsed.program);
    const call = "    jsr workload_mix\n    sta workload_adjust_state\n";
    const core = "    pha\n    txa\n    adc workload_mix_input+1\n";
    for ([_][]const u8{ "    tya\n", "    cpy #1\n", "    lda workload_run_state,y\n", "    beq keep\n    ldy #0\nkeep:\n    tya\n", "    lda $01ff\n", "; zeropage_unknown_observer\n" }) |observer| {
        const changed = try std.mem.replaceOwned(u8, a, before, call, try std.mem.concat(a, u8, &.{ call, observer }));
        try std.testing.expect(!std.mem.eql(u8, before, changed));
        const result = try private_y.rewrite(a, parsed.program, changed) orelse changed;
        try std.testing.expect(std.mem.indexOf(u8, result, core) != null);
    }
    const entry = try std.mem.replaceOwned(u8, a, before, core, "    pha\nother_entry:\n    txa\n    adc workload_mix_input+1\n");
    const result = try private_y.rewrite(a, parsed.program, entry) orelse entry;
    try std.testing.expect(std.mem.indexOf(u8, result, "    pha\nother_entry:") != null);
    const public = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, source, "fn workload_mix", "export fn workload_mix"));
    try std.testing.expect(try private_y.rewrite(a, public.program, before) == null);
}

test "private Y retains stack restores when flags or Y survive on one edge" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const parsed = try parser.parseSource(a, try read(a, "examples/benchmarks/calls/word_sum_stack.zp64"));
    const before = try pipeline.emitBeforePrivateYForTest(a, parsed.program);
    const restore = "    ldy #$04\n";
    for ([_][]const u8{ "    bne keep\nkeep:\n", "    bmi keep\nkeep:\n", "    tya\n" }) |observer| {
        const changed = try std.mem.replaceOwned(u8, a, before, restore, try std.mem.concat(a, u8, &.{ restore, observer }));
        const result = try private_y.rewrite(a, parsed.program, changed) orelse changed;
        try std.testing.expect(std.mem.indexOf(u8, result, restore) != null);
    }
}

test "shared stack links preserve child frames but skip an unread saved pair" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const links = @import("codegen/tass64/saved_frame_links.zig");
    const packet = "    lda #$00\n    sta $c808\n    lda #$c8\n    sta $c809\n";
    for ([_][]const u8{ "word_sum", "word_expression" }) |name| {
        const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/{s}_stack.zp64", .{name});
        const source = try read(a, path);
        const p = (try parser.parseSource(a, source)).program;
        const before = try pipeline.emitBeforeConstantPlacementForTest(a, p);
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, before, packet));
        const after = try links.shared(a, p, before) orelse return error.ExpectedSharedLink;
        try std.testing.expectEqualStrings(try std.mem.replaceOwned(u8, a, before, packet, ""), after);
        try std.testing.expectEqualStrings(after, try pipeline.emitBeforeArgumentCopyForTest(a, p));
        try std.testing.expect(try links.shared(a, p, after) == null);
        for ([_][2][]const u8{
            .{ "    ldy zeropage_stack_fp\n", "    ldy zeropage_stack_fp\n    lda $c808,y\n" },
            .{ "    ldy zeropage_stack_fp\n", "    ldy zeropage_stack_fp\n    lda $c7ff,y\n" },
            .{ "workload_mix:\n", "workload_mix:\n    inc $c809\n" },
            .{ "workload_mix:\n", "workload_mix:\n    lda $c808\n" },
            .{ "workload_mix:\n", "workload_mix:\n    lda ($fa),y\n" },
            .{ "    sta $c808\n", "    sta $c807\n" },
            .{ "    sta $c809\n", "    sta $c809\n    tax\n" },
            .{ "    sta $c809\n", "    sta $c809\n    ; zeropage_future_observer register=a\n" },
            .{ "    lda #$0a\n", "    lda #$0b\n" },
            .{ "    lda #$c8\n    sta $c809", "    lda #$c9\n    sta $c809" },
            .{ "    jsr workload_mix\n", "    lda #1\n    sta zeropage_stack_sp\n    jsr workload_mix\n" },
        }) |edit| {
            const changed = try std.mem.replaceOwned(u8, a, before, edit[0], edit[1]);
            try std.testing.expect(!std.mem.eql(u8, before, changed));
            try std.testing.expect(try links.shared(a, p, changed) == null);
        }
        for ([_][2][]const u8{
            .{ "fn workload_mix(", "export fn workload_mix(" },
            .{ "at 0xc800 size 256", "at 0xc800 size 14" },
            .{ "void { benchmark();", "void { const p:*volatile u8=@ptrFromInt(0xc808);_=p.*; benchmark();" },
        }) |edit| {
            const variant = try std.mem.replaceOwned(u8, a, source, edit[0], edit[1]);
            try std.testing.expect(!std.mem.eql(u8, source, variant));
            const q = (try parser.parseSource(a, variant)).program;
            try std.testing.expect(try links.shared(a, q, before) == null);
        }
    }
}

test "argument copy reuses incoming registers for both private word conventions" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const copy = @import("codegen/tass64/argument_copy.zig");
    for ([_][]const u8{ "word_sum", "word_expression" }) |name| {
        for ([_][]const u8{ "static", "stack" }) |abi| {
            const stack = std.mem.eql(u8, abi, "stack");
            const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/{s}_{s}.zp64", .{ name, abi });
            const src = try read(a, path);
            const p = (try parser.parseSource(a, src)).program;
            const before = try pipeline.emitBeforeArgumentCopyForTest(a, p);
            const after = try copy.rewrite(a, p, before) orelse return error.ExpectedArgumentCopy;
            const old = if (stack) "    lda $c800\n    sta $c80a\n    lda $c801\n    sta $c80b\n    ldx $c803\n    lda $c802\n" else "    ldx workload_adjust_state+1\n    lda workload_adjust_state\n    sta workload_mix_state\n    stx workload_mix_state+1\n    ldx workload_adjust_input+1\n    lda workload_adjust_input\n";
            const new = if (stack) "    ldy $c800\n    sty $c80a\n    ldy $c801\n    sty $c80b\n    ldy #$08\n" else "    lda workload_adjust_state\n    sta workload_mix_state\n    lda workload_adjust_state+1\n    sta workload_mix_state+1\n    tya\n";
            try std.testing.expectEqualStrings(try std.mem.replaceOwned(u8, a, before, old, new), after);
            try std.testing.expectEqualStrings(after, try pipeline.emitBeforeEntryAddForTest(a, p));
            try std.testing.expect(try copy.rewrite(a, p, after) == null);
            for ([_][2][]const u8{
                .{ "    jsr workload_adjust", "    inx\n    jsr workload_adjust" },
                .{ "    jsr workload_adjust", "    jsr workload_adjust\n    jsr workload_adjust" },
                .{ "workload_adjust:\n", "workload_adjust:\n    iny\n" },
                .{ "    jsr benchmark", "    bcc zeropage_stack_bias_carry_0\n    jsr benchmark" },
                .{ "    jsr benchmark", "    jmp workload_adjust\n    jsr benchmark" },
                .{ "    jsr benchmark", "    lda $0101\n    jsr benchmark" },
                .{ if (stack) "    ldy #$08\n    sty zeropage_stack_sp" else "    tay\n    ldx #1", if (stack) "    ldy #$09\n    sty zeropage_stack_sp" else "    tax\n    ldx #1" },
                .{ if (stack) "    sta $c80b" else "    sta workload_mix_state\n", if (stack) "    sta $c803" else "    sta workload_adjust_input\n" },
            }) |edit| {
                const changed = try std.mem.replaceOwned(u8, a, before, edit[0], edit[1]);
                try std.testing.expect(!std.mem.eql(u8, before, changed));
                if (try copy.rewrite(a, p, changed) != null) return error.UnsafeArgumentCopy;
            }
            const exported = (try parser.parseSource(a, try std.mem.replaceOwned(u8, a, src, "fn workload_adjust(", "export fn workload_adjust("))).program;
            try std.testing.expect(try copy.rewrite(a, exported, before) == null);
        }
    }
}

test "incoming word addition reuses registers across every private call" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const entry = @import("codegen/tass64/argument_copy.zig");
    for ([_][]const u8{ "word_sum", "word_expression" }) |name| {
        for ([_][]const u8{ "static", "stack" }) |abi| {
            const stack = std.mem.eql(u8, abi, "stack");
            const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/{s}_{s}.zp64", .{ name, abi });
            const src = try read(a, path);
            const p = (try parser.parseSource(a, src)).program;
            const before = try pipeline.emitBeforeEntryAddForTest(a, p);
            const after = try entry.addition(a, p, before) orelse return error.ExpectedEntryAddition;
            const prefix = if (stack) "    ldx $c801,y\n" else "    ldx workload_mix_state+1\n    lda workload_mix_state\n";
            const first = try std.mem.replaceOwned(u8, a, before, prefix, "");
            const second = if (stack) first else try std.mem.replaceOwned(u8, a, first, "adc workload_mix_input\n", "adc workload_mix_state\n");
            const commuted = try std.mem.replaceOwned(u8, a, second, if (stack) "adc $c803,y" else "adc workload_mix_input+1", if (stack) "adc $c801,y" else "adc workload_mix_state+1");
            const reload = if (stack) "    ldx $c803,y\n" else "    ldx workload_mix_input+1\n";
            const expected = try std.mem.replaceOwned(u8, a, commuted, reload, "");
            try std.testing.expectEqualStrings(expected, after);
            try std.testing.expectEqualStrings(after, try pipeline.emitProgram(a, p));
            try std.testing.expect(try entry.addition(a, p, after) == null);
            const exported = (try parser.parseSource(a, try std.mem.replaceOwned(u8, a, src, "fn workload_mix(", "export fn workload_mix("))).program;
            try std.testing.expect(try entry.addition(a, exported, before) == null);
            for ([_][2][]const u8{
                .{ "    jsr workload_mix", "    inx\n    jsr workload_mix" },
                .{ "    jsr benchmark", "    jsr workload_mix\n    jsr benchmark" },
                .{ "    jsr benchmark", "    jmp workload_mix\n    jsr benchmark" },
                .{ "    jsr benchmark", "    lda $0100\n    jsr benchmark" },
                .{ "    clc\n    adc ", "    sec\n    adc " },
                .{ if (stack) "adc $c803,y" else "adc workload_mix_input+1", if (stack) "adc $c802,y" else "adc workload_mix_input" },
                .{ if (stack) "    stx $c80d" else "    stx workload_mix_input+1", if (stack) "    stx $c80c" else "    sta workload_mix_input+1" },
                .{ if (stack) "    sta zeropage_stack_fp\n" else "    sta workload_mix_input\n", if (stack) "    sta zeropage_stack_fp\n    ldx #0\n" else "    sta workload_mix_input\n    lda #0\n" },
                .{ if (stack) "    ldy zeropage_stack_fp" else "    ldx workload_mix_state+1", if (stack) "    ldy zeropage_stack_sp" else "    ldx workload_mix_input+1" },
                .{ if (stack) "    adc $c803,y\n" else "    adc workload_mix_input+1\n", if (stack) "    adc $c803,y\n    txa\n" else "    adc workload_mix_input+1\n    txa\n" },
            }) |change| {
                const altered = try std.mem.replaceOwned(u8, a, before, change[0], change[1]);
                try std.testing.expect(!std.mem.eql(u8, before, altered));
                if (try entry.addition(a, p, altered) != null) return error.UnsafeEntryAddition;
            }
        }
    }
}

test "incoming word addition retains the high reload across a flag consumer" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const entry = @import("codegen/tass64/argument_copy.zig");
    for ([_][]const u8{ "stack", "static" }) |abi| {
        const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/word_expression_{s}.zp64", .{abi});
        const p = (try parser.parseSource(a, try read(a, path))).program;
        const before = try pipeline.emitBeforeEntryAddForTest(a, p);
        const reload = if (std.mem.eql(u8, abi, "stack")) "    ldx $c803,y\n" else "    ldx workload_mix_input+1\n";
        const result = try entry.addition(a, p, before) orelse return error.ExpectedEntryAddition;
        try std.testing.expect(std.mem.indexOf(u8, result, reload) == null);
        for ([_][]const u8{ "    php\n    plp\n", "    nop\n", "; another boundary\n" }) |barrier| {
            const kept = try std.mem.concat(a, u8, &.{ reload, barrier });
            const altered = try std.mem.replaceOwned(u8, a, before, reload, kept);
            if (try entry.addition(a, p, altered)) |changed| {
                try std.testing.expect(std.mem.indexOf(u8, changed, kept) != null);
            }
        }
    }
}
