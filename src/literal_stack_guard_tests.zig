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
        try std.testing.expectEqualStrings(after, try pipeline.emitProgram(a, p.program));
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
