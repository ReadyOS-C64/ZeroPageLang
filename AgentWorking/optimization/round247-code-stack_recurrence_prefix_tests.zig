const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/stack_recurrence_prefix.zig");
const source_query = @import("codegen/tass64/loop_recurrence.zig");
const frames = @import("codegen/tass64/frame_layout.zig");
const a = std.testing.allocator;
fn read(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
test "stack prefix algebra retains original configured interfaces and strict static query" {
    const source = try read("examples/benchmarks/calls/leaf_stack.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const f = parsed.program.findFunction("workload_run").?;
    try std.testing.expect(try source_query.analyze(a, parsed.program, f) == null);
    const shape = (try source_query.analyzeRetainedCalls(a, parsed.program, f)) orelse return error.MissingSourceAlgebra;
    try std.testing.expectEqualDeep(source_query.Form{ .state = 1, .index = 1, .constant = 0x8103 }, shape.update);
    try std.testing.expectEqual(@as(usize, 1), shape.helper_count);
    try std.testing.expectEqual(@as(usize, 2), parsed.program.findFunction(shape.helpers[0].?).?.params.len);
    const changed = try std.mem.replaceOwned(u8, a, source, "fn workload_step", "export fn workload_step");
    defer a.free(changed);
    const public = try parser.parseSource(a, changed);
    defer public.deinit(a);
    try std.testing.expect(try source_query.analyzeRetainedCalls(a, public.program, public.program.findFunction("workload_run").?) == null);
}
test "stack prefix uses original full stack call with explicit decimal and small-count fallback" {
    for ([_][]const u8{ "examples/benchmarks/calls/leaf_stack.zp64", "examples/benchmarks/calls/expression_stack.zp64", "examples/benchmarks/calls/real_calls/leaf_stack.zp64" }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const original = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(original);
        const before = try pipeline.emitBeforeStackPrefixForTest(a, parsed.program);
        defer a.free(before);
        const after = try pipeline.emitProgram(a, parsed.program);
        defer a.free(after);
        try std.testing.expect(std.mem.indexOf(u8, after, "; stack recurrence prefix owner=workload_run callee=workload_step ") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "    php\n    pla\n    and #8\n    bne zeropage_stack_prefix_") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "    cmp #4\n    bcc zeropage_stack_prefix_") != null);
        for (parsed.program.functions) |f| {
            const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{f.name});
            defer a.free(call);
            try std.testing.expectEqual(std.mem.count(u8, before, call), std.mem.count(u8, after, call));
        }
        const helper = parsed.program.findFunction("workload_step").?;
        for (helper.params) |p| try std.testing.expect(p.ty == .u16);
        var frame = try frames.planFunction(a, parsed.program, helper, .stack);
        defer frame.deinit(a);
        try std.testing.expect(frame.byte_size >= 4);
        const final = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(final);
        try std.testing.expectEqualStrings(original, final);
        const again = try pass.rewrite(a, parsed.program, after);
        defer if (again) |s| a.free(s);
        try std.testing.expect(again == null);
    }
}
test "stack prefix native gate rejects uninitialized parameters unknown effects entries and Y" {
    const source = try read("examples/benchmarks/calls/leaf_stack.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeStackPrefixForTest(a, parsed.program);
    defer a.free(before);
    for ([_][2][]const u8{
        .{ "    sta $c800\n", "    nop\n" },
        .{ "    lda $c802\n", "    lda $c806\n" },
        .{ "workload_step:\n", "workload_step:\n    sta $c804\n" },
        .{ "while_0_body:\n", "while_0_body:\n; zeropage_future_register_consumer\n" },
        .{ "    jsr workload_step\n    ldy #$c8", "    jsr workload_step\n    tay" },
        .{ "    jsr workload_run\n", "    jsr while_0_top\n" },
        .{ "while_0_body:\n", "while_0_body:\nzeropage_stack_prefix_workload_run_i_body:\n" },
        .{ "    sta $c800\n", "    bne unstaged\n    sta $c800\nunstaged:\n" },
        .{ "    jsr workload_step\n", "    bne skipped_call\n    jsr workload_step\nskipped_call:\n" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        defer a.free(changed);
        const result = try pass.rewrite(a, parsed.program, changed);
        defer if (result) |s| a.free(s);
        try std.testing.expect(result == null);
    }
}

test "stack prefix keeps source observers and unsupported source algebra on ordinary fallback" {
    const source = try read("examples/benchmarks/calls/leaf_stack.zp64");
    defer a.free(source);
    for ([_][2][]const u8{
        .{ "export fn main() void {", "export fn observer() void {}\nexport fn main() void {" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0xc800);_=watch.*;" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x01ff);_=watch.*;" },
        .{ "export fn main() void {", "export fn main() void {asm {\n nop\n}\n" },
        .{ "count: u8", "count: u16" },
    }) |pair| {
        const changed = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        defer a.free(changed);
        const parsed = try parser.parseSource(a, changed);
        defer parsed.deinit(a);
        const before = try pipeline.emitBeforeStackPrefixForTest(a, parsed.program);
        defer a.free(before);
        const result = try pass.rewrite(a, parsed.program, before);
        defer if (result) |s| a.free(s);
        try std.testing.expect(result == null);
    }
}

test "stack prefix retains complete nested call tree with shared doubling recurrence" {
    const source = try read("examples/benchmarks/calls/nested_stack.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const shape = (try source_query.analyzeRetainedCalls(a, parsed.program, parsed.program.findFunction("workload_run").?)) orelse return error.MissingSummary;
    try std.testing.expectEqualDeep(source_query.Form{ .state = 2, .index = 9, .constant = 0x305 }, shape.update);
    try std.testing.expectEqual(@as(usize, 2), shape.helper_count);
    const before = try pipeline.emitBeforeStackPrefixForTest(a, parsed.program);
    defer a.free(before);
    const after = try pass.rewrite(a, parsed.program, before) orelse return error.MissingNestedPrefix;
    defer a.free(after);
    try std.testing.expect(std.mem.indexOf(u8, after, "; stack recurrence prefix owner=workload_run callee=workload_update ") != null);
    try std.testing.expect(std.mem.indexOf(u8, after, "multiplier=2 index_factor=9 addend=773") != null);
    for ([_][]const u8{ "workload_update", "workload_mix" }) |name| {
        const entry = try std.fmt.allocPrint(a, "{s}:\n", .{name});
        defer a.free(entry);
        const old_start = std.mem.indexOf(u8, before, entry).?;
        const new_start = std.mem.indexOf(u8, after, entry).?;
        const end = try std.fmt.allocPrint(a, "; zeropage_section_end owner=function:{s} kind=code", .{name});
        defer a.free(end);
        const old_end = old_start + std.mem.indexOf(u8, before[old_start..], end).?;
        const new_end = new_start + std.mem.indexOf(u8, after[new_start..], end).?;
        try std.testing.expectEqualStrings(before[old_start..old_end], after[new_start..new_end]);
    }
}

test "stack prefix nested proof rejects inherited reads partial definitions callbacks and entries" {
    const source = try read("examples/benchmarks/calls/nested_stack.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeStackPrefixForTest(a, parsed.program);
    defer a.free(before);
    for ([_][2][]const u8{
        .{ "    sta $c80d\n", "    nop\n" },
        .{ "    lda $c80f\n", "    lda $c811\n" },
        .{ "    sta $c806\n", "    bne missing_left\n    sta $c806\nmissing_left:\n" },
        .{ "workload_mix:\n", "workload_mix:\n    bne optional_store\n    sta $c811\noptional_store:\n" },
        .{ "    jsr workload_mix\n", "    jsr benchmark\n" },
        .{ "    jsr workload_run\n", "    jsr zeropage_stack_bias_carry_0\n" },
        .{ "workload_mix:\n", "workload_mix:\n    lda zeropage_stack_fp\n" },
        .{ "    sta $c80d\n", "    sta $c80d\n; zeropage_future_register_consumer\n" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        defer a.free(changed);
        const result = try pass.rewrite(a, parsed.program, changed);
        defer if (result) |text| a.free(text);
        try std.testing.expect(result == null);
    }
}
