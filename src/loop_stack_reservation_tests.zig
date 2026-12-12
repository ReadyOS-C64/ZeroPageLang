const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/loop_stack_reservation.zig");
const frame = @import("codegen/tass64/frame_layout.zig");
const a = std.testing.allocator;
fn read(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}

test "loop stack reservation retains original full source callees frames and calling policies" {
    for ([_][]const u8{ "examples/benchmarks/calls/leaf_stack.zp64", "examples/benchmarks/calls/nested_stack.zp64", "examples/benchmarks/calls/branch_stack.zp64" }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const original = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(original);
        const before = try pipeline.emitBeforeLoopStackForTest(a, parsed.program);
        defer a.free(before);
        const after = try pipeline.emitProgram(a, parsed.program);
        defer a.free(after);
        try std.testing.expect(std.mem.indexOf(u8, after, "; loop stack reservation owner=workload_run loop=while_0 ") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "; loop stack restoration owner=workload_run loop=while_0 ") != null);
        const start = std.mem.indexOf(u8, after, "while_0_top:\n").?;
        const done = std.mem.indexOfPos(u8, after, start, "while_0_done:\n").?;
        try std.testing.expect(std.mem.indexOf(u8, after[start..done], "    sta zeropage_stack_sp") == null);
        try std.testing.expect(std.mem.indexOf(u8, after[start..done], "    sty zeropage_stack_sp") == null);
        for (parsed.program.functions) |f| {
            const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{f.name});
            defer a.free(call);
            try std.testing.expectEqual(std.mem.count(u8, before, call), std.mem.count(u8, after, call));
            if (frame.effectivePolicy(parsed.program, f.name) == .stack) {
                var plan = try frame.planFunction(a, parsed.program, f, .stack);
                defer plan.deinit(a);
                var bytes: usize = 0;
                for (f.params) |param| {
                    try std.testing.expect(param.ty == .u16 or param.ty == .u8);
                    bytes += if (param.ty == .u16) @as(usize, 2) else 1;
                }
                try std.testing.expect(plan.byte_size >= bytes);
            }
        }
        const current = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(current);
        try std.testing.expectEqualStrings(original, current);
    }
}

test "loop stack reservation supports an actual stacked caller without manufacturing a narrowed helper" {
    const source = try read("examples/benchmarks/calls/leaf_stack.zp64");
    defer a.free(source);
    const changed = try std.mem.replaceOwned(u8, a, source, "fn workload_run(seed: u16, count: u8) u16", "fn workload_run(seed: u16, count: u8) callconv(.stack) u16");
    defer a.free(changed);
    const parsed = try parser.parseSource(a, changed);
    defer parsed.deinit(a);
    const text = try pipeline.emitProgram(a, parsed.program);
    defer a.free(text);
    try std.testing.expect(std.mem.indexOf(u8, text, "; loop stack reservation owner=workload_run ") != null);
    const caller = parsed.program.findFunction("workload_run").?;
    try std.testing.expect(caller.params[0].ty == .u16 and caller.params[1].ty == .u8);
    try std.testing.expect(frame.effectivePolicy(parsed.program, caller.name) == .stack);
}

test "loop stack reservation retains physical reads actual context bounds entries and live exit flags" {
    const source = try read("examples/benchmarks/calls/leaf_stack.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeLoopStackForTest(a, parsed.program);
    defer a.free(before);
    for ([_][2][]const u8{
        .{ "while_0_body:\n", "while_0_body:\n    lda zeropage_stack_sp\n" },
        .{ "while_0_body:\n", "while_0_body:\n    ldy #0\n    lda (zeropage_stack_sp),y\n" },
        .{ "zeropage_stack_sp = $f7", "zeropage_stack_sp = $f7\nreserved_alias = $f7" },
        .{ "zeropage_stack_sp = $f7", "zeropage_stack_sp = $f8" },
        .{ "    jsr workload_run\n", "    jsr while_0_body\n" },
        .{ "while_0_done:\n", "while_0_done:\n    beq reserved_flags\nreserved_flags:\n" },
        .{ "while_0_body:\n", "while_0_body:\n; zeropage_future_stack_reader\n" },
        .{ "while_0_body:\n", "while_0_body:\n    lda $c100\n    beq reserved_continue\n    rts\nreserved_continue:\n" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const first = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        defer a.free(first);
        const altered = if (std.mem.indexOf(u8, pair[1], "reserved_alias") != null)
            try std.mem.replaceOwned(u8, a, first, "while_0_body:\n", "while_0_body:\n    ldy #0\n    lda (reserved_alias),y\n")
        else
            try a.dupe(u8, first);
        defer a.free(altered);
        const result = try pass.rewrite(a, parsed.program, altered);
        defer if (result) |text| a.free(text);
        try std.testing.expect(result == null);
    }
}

test "loop stack reservation preserves whole source observers and all incoming helper contexts" {
    const source = try read("examples/benchmarks/calls/leaf_stack.zp64");
    defer a.free(source);
    for ([_][2][]const u8{
        .{ "fn workload_step(", "export fn workload_step(" },
        .{ "export fn main() void { benchmark(); }", "export fn main() void {benchmark(); const p:*volatile u8=@ptrFromInt(0x00f7);_=p.*;}" },
        .{ "export fn main() void { benchmark(); }", "export fn main() void {benchmark(); const p:*volatile u8=@ptrFromInt(0x0100);_=p.*;}" },
        .{ "export fn main() void { benchmark(); }", "export fn main() void {benchmark(); const p:*volatile u8=@ptrFromInt(0x081c);_=p.*;}" },
        .{ "export fn main() void { benchmark(); }", "fn other()callconv(.stack)u16{return workload_step(1,2);}\nexport fn main()void{benchmark();_=other();}" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, source, pair[0]) != null);
        const altered = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        defer a.free(altered);
        const parsed = try parser.parseSource(a, altered);
        defer parsed.deinit(a);
        const assembly = try pipeline.emitProgram(a, parsed.program);
        defer a.free(assembly);
        try std.testing.expect(std.mem.indexOf(u8, assembly, "; loop stack reservation ") == null);
    }
}
