const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/transient_stack_stores.zig");
const frame = @import("codegen/tass64/frame_layout.zig");
const a = std.testing.allocator;
fn read(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
test "transient stack writes preserve full source frames and all real nested calls" {
    for ([_][]const u8{ "examples/benchmarks/calls/nested_stack.zp64", "examples/benchmarks/calls/byte_nested_stack.zp64", "examples/benchmarks/calls/real_calls/nested_stack.zp64" }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const original = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(original);
        const before = try pipeline.emitBeforeTransientStackForTest(a, parsed.program);
        defer a.free(before);
        const after = try pass.rewrite(a, parsed.program, before) orelse return error.ExpectedTransientRewrite;
        defer a.free(after);
        try std.testing.expect(before.len > after.len);
        try std.testing.expectEqual(std.mem.count(u8, before, "    sta zeropage_stack_sp\n") - 1, std.mem.count(u8, after, "    sta zeropage_stack_sp\n"));
        for (parsed.program.functions) |f| {
            const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{f.name});
            defer a.free(call);
            try std.testing.expectEqual(std.mem.count(u8, before, call), std.mem.count(u8, after, call));
            if (frame.effectivePolicy(parsed.program, f.name) == .stack) {
                var layout = try frame.planFunction(a, parsed.program, f, .stack);
                defer layout.deinit(a);
                var bytes: usize = 0;
                for (f.params) |p| bytes += if (p.ty == .u16) @as(usize, 2) else 1;
                try std.testing.expect(layout.byte_size >= bytes);
            }
        }
        const final = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(final);
        try std.testing.expectEqualStrings(original, final);
    }
}
test "transient stack writes retain direct alias dependent address call trap and unknown observers" {
    const source = try read("examples/benchmarks/calls/nested_stack.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeTransientStackForTest(a, parsed.program);
    defer a.free(before);
    const site = "    sta zeropage_stack_sp\n    lda $c806\n";
    try std.testing.expect(std.mem.indexOf(u8, before, site) != null);
    for ([_][]const u8{
        "    lda zeropage_stack_sp\n",        "    lda $f7\n",                                      "    ldy #0\n    lda (zeropage_stack_sp),y\n",
        "    jsr workload_mix\n",             "    rts\n",                                          "    lda $d020\n",
        "; zeropage_future_stack_observer\n", "    bcc skip_overwrite\n    rts\nskip_overwrite:\n",
    }) |observe| {
        const replacement = try std.mem.concat(a, u8, &.{ "    sta zeropage_stack_sp\n", observe, "    lda $c806\n" });
        defer a.free(replacement);
        const changed = try std.mem.replaceOwned(u8, a, before, site, replacement);
        defer a.free(changed);
        const result = try pass.rewrite(a, parsed.program, changed);
        defer if (result) |r| a.free(r);
        try std.testing.expect(result == null);
    }
    const alias = try std.mem.replaceOwned(u8, a, before, "zeropage_stack_sp = $f7", "zeropage_stack_sp = $f7\nsp_alias = $f7");
    defer a.free(alias);
    const dependent = try std.mem.replaceOwned(u8, a, alias, site, "    sta zeropage_stack_sp\n    ldy #0\n    lda (sp_alias),y\n    lda $c806\n");
    defer a.free(dependent);
    const result = try pass.rewrite(a, parsed.program, dependent);
    defer if (result) |r| a.free(r);
    try std.testing.expect(result == null);
}
test "transient stack writes preserve public software arena and code observers" {
    const source = try read("examples/benchmarks/calls/nested_stack.zp64");
    defer a.free(source);
    for ([_][2][]const u8{
        .{ "export fn main() void {", "export fn observer() void {}\nexport fn main() void {" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x00f7);_=watch.*;" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x081c);_=watch.*;" },
        .{ "export fn main() void {", "export fn main() void {asm {\n nop\n}\n" },
    }) |pair| {
        const changed = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        defer a.free(changed);
        const parsed = try parser.parseSource(a, changed);
        defer parsed.deinit(a);
        const before = try pipeline.emitBeforeTransientStackForTest(a, parsed.program);
        defer a.free(before);
        const result = try pass.rewrite(a, parsed.program, before);
        defer if (result) |r| a.free(r);
        try std.testing.expect(result == null);
    }
}

test "transient stack overwrite proof follows every forward arm and retained witness" {
    const source = try read("examples/benchmarks/calls/nested_stack.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeTransientStackForTest(a, parsed.program);
    defer a.free(before);
    const site = "    sta zeropage_stack_sp\n    lda $c806\n";
    for ([_][]const u8{
        "    lda #$0e\n    sta zeropage_stack_sp\n    lda #$0f\n    sta zeropage_stack_sp\n",
        "    lda $c100\n    beq alternate\n    lda #$0e\n    sta zeropage_stack_sp\n    jmp joined\nalternate:\n    lda #$0f\n    sta zeropage_stack_sp\njoined:\n",
    }) |extra| {
        const replacement = try std.mem.concat(a, u8, &.{ "    sta zeropage_stack_sp\n", extra, "    lda $c806\n" });
        defer a.free(replacement);
        const changed = try std.mem.replaceOwned(u8, a, before, site, replacement);
        defer a.free(changed);
        const after = try pass.rewrite(a, parsed.program, changed);
        defer if (after) |r| a.free(r);
        try std.testing.expect(after != null);
        try std.testing.expectEqual(std.mem.count(u8, before, "    sta zeropage_stack_sp\n") - 1, std.mem.count(u8, after.?, "    sta zeropage_stack_sp\n"));
    }
    for ([_][]const u8{
        "    lda $c100\n    beq observe\n    jmp joined\nobserve:\n    lda zeropage_stack_sp\njoined:\n",
        "cycle:\n    lda $c100\n    beq cycle\n",
    }) |extra| {
        const replacement = try std.mem.concat(a, u8, &.{ "    sta zeropage_stack_sp\n", extra, "    lda $c806\n" });
        defer a.free(replacement);
        const changed = try std.mem.replaceOwned(u8, a, before, site, replacement);
        defer a.free(changed);
        const after = try pass.rewrite(a, parsed.program, changed);
        defer if (after) |r| a.free(r);
        try std.testing.expect(after == null);
    }
}
