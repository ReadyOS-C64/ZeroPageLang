const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/literal_stack_guards.zig");
const layout = @import("codegen/tass64/branch_layout.zig");

test "literal stack guard selects real full-width callers while preserving call sites and policies" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "xor_stack", "byte_nested_stack" }) |name| {
        const path = try std.fmt.allocPrint(a, "examples/benchmarks/calls/{s}.zp64", .{name});
        const text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
        const p = try parser.parseSource(a, text);
        const before = try pipeline.emitBeforeLiteralStackGuardsForTest(a, p.program);
        const after = try pass.rewrite(a, p.program, before) orelse return error.ExpectedLiteralGuard;
        try std.testing.expect(std.mem.indexOf(u8, after, "; constant stack guard owner=workload_step") != null);
        try std.testing.expectEqual(std.mem.count(u8, before, "    jsr "), std.mem.count(u8, after, "    jsr "));
        try std.testing.expectEqualStrings(after, try pipeline.emitBeforeRecurrenceInlineForTest(a, p.program));
        try std.testing.expect((try pass.rewrite(a, p.program, after)) == null);
        const f = p.program.findFunction("workload_step").?;
        try std.testing.expect(f.params[0].ty == (if (std.mem.eql(u8, name, "xor_stack")) @import("ast.zig").Type.u16 else .u8));
    }
}

fn packet(a: std.mem.Allocator, low: u8, high: u8, amount: u16, limit: u16) ![]u8 {
    return std.fmt.allocPrint(a,
        \\; zeropage_section_begin owner=function:f kind=code
        \\f:
        \\    lda #{d}
        \\    clc
        \\    adc #{d}
        \\    tax
        \\    lda #{d}
        \\    adc #{d}
        \\    cmp #{d}
        \\    bcc zeropage_stack_guard_12_ok
        \\    bne zeropage_stack_guard_12_overflow
        \\    cpx #{d}
        \\    beq zeropage_stack_guard_12_ok
        \\{s}zeropage_stack_guard_12_overflow:
        \\    jmp zeropage_stack_overflow_trap
        \\zeropage_stack_guard_12_ok:
        \\    rts
        \\; zeropage_section_end owner=function:f kind=code
        \\
    , .{ low, amount & 255, high, amount >> 8, limit >> 8, limit & 255, if (limit & 255 != 0) "    bcc zeropage_stack_guard_12_ok\n" else "" });
}

test "literal stack guard models carry page crossing equality and both final comparisons" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_]struct { input: u16, amount: u16, limit: u16, compare_low: bool }{
        .{ .input = 0xc807, .amount = 2, .limit = 0xc900, .compare_low = false },
        .{ .input = 0xc8ff, .amount = 2, .limit = 0xc9f9, .compare_low = true },
        .{ .input = 0xc8ff, .amount = 1, .limit = 0xc900, .compare_low = true },
        .{ .input = 0xc900, .amount = 0, .limit = 0xc900, .compare_low = true },
    }) |case| {
        const text = try packet(a, @intCast(case.input & 255), @intCast(case.input >> 8), case.amount, case.limit);
        const graph = try layout.parseForSize(a, text);
        const selected = pass.match(graph, 1, .{ .start = 0xc800, .end = case.limit }) orelse return error.ExpectedPacket;
        try std.testing.expectEqual(case.input + case.amount, selected.result);
        try std.testing.expectEqual(case.compare_low, selected.low_compare);
        const native = try pass.selected(a, selected, "zeropage_stack_guard_12_ok", 10);
        try std.testing.expect(std.mem.indexOf(u8, native, "clv") != null);
    }
    for ([_]struct { input: u16, amount: u16 }{ .{ .input = 0xc9f9, .amount = 1 }, .{ .input = 0xc7ff, .amount = 1 }, .{ .input = 0xc8ff, .amount = 0x1001 } }) |case| {
        const text = try packet(a, @intCast(case.input & 255), @intCast(case.input >> 8), case.amount, 0xc9f9);
        const graph = try layout.parseForSize(a, text);
        try std.testing.expect(pass.match(graph, 1, .{ .start = 0xc800, .end = 0xc9f9 }) == null);
    }
}

test "literal stack guard retains changed arithmetic labels entries notes and unsafe source fallbacks" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/calls/xor_stack.zp64", a, .limited(65536));
    const p = try parser.parseSource(a, text);
    const before = try pipeline.emitBeforeLiteralStackGuardsForTest(a, p.program);
    for ([_][2][]const u8{
        .{ "    adc #$02\n", "    sbc #$02\n" },
        .{ "    adc #$02\n", "intrude:\n    adc #$02\n" },
        .{ "    adc #$02\n", "; unknown guard fact\n    adc #$02\n" },
        .{ "    beq zeropage_stack_guard_0_ok\n", "    bne zeropage_stack_guard_0_ok\n" },
        .{ "workload_step:\n", "workload_step:\n    sed\n" },
    }) |change| {
        try std.testing.expect(std.mem.indexOf(u8, before, change[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, change[0], change[1]);
        try std.testing.expect((try pass.rewrite(a, p.program, changed)) == null);
    }
    var program = p.program;
    program.zeropage_options.zero_page.declared = true;
    try std.testing.expect((try pass.rewrite(a, program, before)) == null);
    program = p.program;
    program.zeropage_options.stack = null;
    try std.testing.expect((try pass.rewrite(a, program, before)) == null);
    const public = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, text, "fn workload_step", "export fn workload_step"));
    try std.testing.expect((try pass.rewrite(a, public.program, before)) == null);
}

test "stack guard compact removes only certified fallthrough and preserves all calls" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const compact = @import("codegen/tass64/compact_fallthrough.zig");
    for ([_][]const u8{ "calls/xor_stack", "calls/byte_nested_stack", "arithmetic/divide_stack", "arithmetic/divide_static" }, 0..) |name, i| {
        const path = try std.fmt.allocPrint(a, "examples/benchmarks/{s}.zp64", .{name});
        const text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
        // parseSource alone has no CLI import loader. Inline the real
        // arithmetic dependency and give the wrapper a separate name.
        const input = if (i < 2) text else blk: {
            const engine = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/spreadsheet/numbers.zp64", a, .limited(65536));
            const body = try std.mem.replaceOwned(u8, a, engine[std.mem.indexOfScalar(u8, engine, '\n').?..], "math.", "");
            const wrapper = try std.mem.replaceOwned(u8, a, text[std.mem.indexOf(u8, text, "memory {").?..], "divide(", "bridge(");
            const calls = try std.mem.replaceOwned(u8, a, wrapper, "math.bridge(", "divide(");
            const start = std.mem.indexOf(u8, calls, "fn bridge(").?;
            break :blk try std.mem.concat(a, u8, &.{ calls[0..start], body, calls[start..] });
        };
        const p = (try parser.parseSource(a, input)).program;
        const selected = try pipeline.emitBeforeRecurrenceInlineForTest(a, p);
        const final = try pipeline.emitProgram(a, p);
        const after = try compact.rewrite(a, p, selected, selected) orelse return error.NoCompaction;
        if (i >= 2) {
            const shifts = @import("codegen/tass64/private_word_shifts.zig");
            const shortened = try shifts.rewrite(a, p, after) orelse return error.MissingWordShifts;
            const step = @import("codegen/tass64/restoring_step.zig");
            const fused = try step.rewrite(a, p, shortened) orelse return error.NoRestoringStep;
            try std.testing.expectEqualStrings(fused, final);
            try std.testing.expect(try step.rewrite(a, p, final) == null);
            try std.testing.expect(std.mem.indexOf(u8, final, "    clc\nwhile_0_top:\nwhile_0_body:\n    clv\n    rol divide_quotient\n    rol divide_quotient+1") != null);
            try std.testing.expect(std.mem.indexOf(u8, final, "    stx divide_remainder+1\n    sty divide_count\n    lda divide_quotient\n    and #$fe\n    tay\n    cmp divide_quotient") != null);
            try std.testing.expect(std.mem.indexOf(u8, final, "    sta divide_count\n") == null);
            try std.testing.expect(std.mem.indexOf(u8, final, "    ldx divide_quotient+1\n    stx zeropage_shift_value+1\n    lda divide_quotient\n    rts") != null);
            const body = final[std.mem.indexOf(u8, final, "while_0_top:").?..std.mem.indexOf(u8, final, "while_0_done:").?];
            try std.testing.expect(std.mem.indexOf(u8, body, "    dey\n    bne while_0_body") != null);
            // Retain the old schedule when X isn't proved by an adjacent STX.
            for ([_][]const u8{ "    sta divide_remainder+1", "    stx divide_remainder+1\n    inx", "    stx divide_remainder+1\nother_entry:" }) |prior| {
                const with_setup = try std.fmt.allocPrint(a, "{s}\n    lda #16", .{prior});
                const different = try std.mem.replaceOwned(u8, a, shortened, "    stx divide_remainder+1\n    lda #16", with_setup);
                try std.testing.expect(!std.mem.eql(u8, different, shortened));
                if (try step.rewrite(a, p, different)) |fallback| {
                    try std.testing.expect(std.mem.indexOf(u8, fallback, "    ldx divide_remainder+1\n    ldy #16\nwhile_0_top:") != null);
                    try std.testing.expect(std.mem.indexOf(u8, fallback, "    dey\n    bne while_0_body") == null);
                }
            }
            try std.testing.expect(std.mem.indexOf(u8, body, "    rol divide_remainder\n    txa\n    rol\n    tax") != null);
            for ([_][]const u8{ "    pha\n", "    pla\n", "    lda divide_remainder+1", "    sta divide_remainder+1" }) |dead|
                try std.testing.expect(std.mem.indexOf(u8, body, dead) == null);
            try std.testing.expect(std.mem.indexOf(u8, body, "    inc divide_quotient\n") == null);
            try std.testing.expect(std.mem.indexOf(u8, body, "    asl divide_quotient\n") == null);
            try std.testing.expect(std.mem.indexOf(u8, body, "    sbc divide_denominator+1\n    tax\nif_1_else:\nif_1_done:\n    dey\n    bne while_0_body\n    rol divide_quotient\n    rol divide_quotient+1") != null);
            for ([_][2][]const u8{
                .{ "    lda #16", "    lda #15" },
                .{ "    jsr benchmark", "    jsr benchmark\n    lda $0100" },
                .{ "    jsr benchmark", "    jsr benchmark\n    ldx $01ff" },
                .{ "    sta divide_count", "    sta divide_count\n    lda zeropage_math_tmp" },
                .{ "    jsr benchmark", "zeropage_restore_while_0_done_even:\n    jsr benchmark" },
                .{ "    ora divide_quotient", "    jsr benchmark\n    ora divide_quotient" },
                .{ "    and #$fe", "    and #$fc" },
                .{ "    cpx divide_denominator+1", "    cpx divide_bits+1" },
                .{ "    sta divide_count", "    sta $d020" },
                .{ "    ora divide_quotient", "    eor divide_quotient" },
                .{ "    jsr benchmark", "    bcc while_0_top\n    jsr benchmark" },
                .{ "    txa\n    pha\n    pla", "    txa\nintrude:\n    pha\n    pla" },
            }) |change| {
                const unsafe = try std.mem.replaceOwned(u8, a, shortened, change[0], change[1]);
                try std.testing.expect(!std.mem.eql(u8, unsafe, shortened));
                if (try step.rewrite(a, p, unsafe) != null) {
                    std.debug.print("accepted unexpected change {s}\n", .{change[1]});
                    return error.UnsafeRestoringStep;
                }
            }
            try std.testing.expect(std.mem.indexOf(u8, body, "divide_bits") == null);
            try std.testing.expect(std.mem.indexOf(u8, final, "    and #$c0\nzeropage_restore_while_0_done_binary:") != null);
            // A different initial quotient cannot share the dividend word.
            const changed_init = try std.mem.replaceOwned(u8, a, shortened, "    txa\n    sta divide_quotient", "    lda #1\n    sta divide_quotient");
            const unpacked = try step.rewrite(a, p, changed_init) orelse return error.NoFallback;
            try std.testing.expect(std.mem.indexOf(u8, unpacked, "    asl divide_bits\n    rol divide_bits+1") != null);
            try std.testing.expect(std.mem.indexOf(u8, shortened, "    lda divide_quotient\n    tay") != null);
            try std.testing.expect(try shifts.rewrite(a, p, final) == null);
            for ([_][2][]const u8{
                .{ "    sta divide_bits\n    stx divide_bits+1", "    sta divide_bits\n    stx divide_count" },
                .{ "    asl\n    tay", "    asl\nentry_inside:\n    tay" },
                .{ "    ldx divide_quotient+1\n    lda divide_quotient\n    asl", "    ldx divide_count+1\n    lda divide_count\n    asl" },
                .{ "    ldx divide_bits+1\n    lda divide_bits", "    ldx $d001\n    lda $d000" },
                .{ "    lda #16", "    lda $0100" },
            }) |change| {
                const changed = try std.mem.replaceOwned(u8, a, after, change[0], change[1]);
                try std.testing.expect(!std.mem.eql(u8, after, changed));
                try std.testing.expect(try shifts.rewrite(a, p, changed) == null);
            }
        } else try std.testing.expectEqualStrings(after, final);
        try std.testing.expectEqual(std.mem.count(u8, selected, "    jsr "), std.mem.count(u8, final, "    jsr "));
        try std.testing.expect(std.mem.indexOf(u8, final, "    .fill ") == null);
        if (i < 3) {
            try std.testing.expect(std.mem.indexOf(u8, final, "zeropage_stack_overflow_trap:\n    brk") != null);
            try std.testing.expect(std.mem.indexOf(u8, final, "    jmp zeropage_stack_guard_0_ok") == null);
            try std.testing.expect(std.mem.indexOf(u8, final, if (i == 2) "    cpx #249\nzeropage_stack_guard_0_ok:" else "    cmp #201\nzeropage_stack_guard_0_ok:") != null);
            const live = try std.mem.replaceOwned(u8, a, selected, "    jsr benchmark", "    bne zeropage_stack_guard_0_overflow\n    jsr benchmark");
            try std.testing.expect(!std.mem.eql(u8, live, selected));
            try std.testing.expect(try compact.rewrite(a, p, live, live) == null);
        }
        if (i == 1) {
            // Move the original BCS and its destination to $090c/$0918
            // (post-fetch PCs). Shortening would straddle $0900.
            const shifted = try std.mem.replaceOwned(u8, a, selected, "workload_step:\n", "workload_step:\n" ++ "    nop\n" ** 153);
            try std.testing.expect(try compact.rewrite(a, p, shifted, shifted) == null);
            for ([_][2][]const u8{
                .{ ".fill 10,0", ".fill 10,1" },
                .{ "    clv", "    lda #<workload_step" },
                .{ "    clv", "    lda $080d" },
            }) |mutation| {
                const unsafe = try std.mem.replaceOwned(u8, a, selected, mutation[0], mutation[1]);
                try std.testing.expect(!std.mem.eql(u8, selected, unsafe));
                try std.testing.expect(try compact.rewrite(a, p, unsafe, unsafe) == null);
            }
            var placed = p;
            placed.zeropage_options.zero_page.declared = true;
            try std.testing.expect(try compact.rewrite(a, placed, selected, selected) == null);
        }
        if (i >= 2) try std.testing.expect(std.mem.indexOf(u8, final, "    jmp zeropage_word_funnel_") == null);
        const changed = try std.mem.replaceOwned(u8, a, selected, "    clv", "    clc");
        if (!std.mem.eql(u8, changed, selected)) try std.testing.expect(try compact.rewrite(a, p, selected, changed) == null);
        try std.testing.expect(try compact.rewrite(a, p, after, after) == null);
    }
}
