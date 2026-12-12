const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const links = @import("codegen/tass64/saved_frame_links.zig");
const frames = @import("codegen/tass64/frame_layout.zig");
test "static bridge links bind actual source frames and remove only unread relative writes" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/calls/xor_stack.zp64", a, .limited(65536));
    const p = try parser.parseSource(a, source);
    const saved = try std.json.Stringify.valueAlloc(a, p.program, .{});
    const before = try pipeline.emitBeforeStaticBridgeLinksForTest(a, p.program);
    const after = try links.rewriteStaticBridges(a, p.program, before) orelse return error.ExpectedStaticBridgeLinks;
    try std.testing.expectEqualStrings(try std.mem.replaceOwned(u8, a, before, "    sta (zeropage_stack_sp),y\n", ""), after);
    try std.testing.expectEqualStrings(saved, try std.json.Stringify.valueAlloc(a, p.program, .{}));
    for ([_][]const u8{ "    jsr workload_xor\n", "    sta workload_xor_state\n", "    stx workload_xor_state+1\n", "    sta zeropage_stack_sp\n", "    iny\n", "    ldy #$00\n" }) |kept| try std.testing.expect(std.mem.indexOf(u8, after, kept) != null);
    try std.testing.expect((try links.rewriteStaticBridges(a, p.program, after)) == null);
}
test "static bridge links reject actual readers changed payload and native pointer context" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/calls/xor_stack.zp64", a, .limited(65536));
    const p = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeStaticBridgeLinksForTest(a, p.program);
    const frame = try frames.planFunction(a, p.program, p.program.findFunction("workload_step").?, .stack);
    const link = @as(u32, p.program.zeropage_options.stack.?.base) + frame.byte_size;
    for ([_][2][]const u8{
        .{ "workload_xor:\n", try std.fmt.allocPrint(a, "workload_xor:\n    lda ${x:0>4}\n", .{link}) },
        .{ "workload_xor:\n", try std.fmt.allocPrint(a, "workload_xor:\n    ldx ${x:0>4}\n", .{link + 1}) },
        .{ "workload_xor:\n", try std.fmt.allocPrint(a, "workload_xor:\n    ldy #{d}\n    lda (zeropage_stack_fp),y\n", .{frame.byte_size}) },
        .{ "    ldy #$00\n    lda #$00\n    sta (zeropage_stack_sp),y", "    ldy #$01\n    lda #$00\n    sta (zeropage_stack_sp),y" },
        .{ "    ldy #$00\n    lda #$00\n    sta (zeropage_stack_sp),y", "    ldy #$00\n    lda #$01\n    sta (zeropage_stack_sp),y" },
        .{ "    lda #$c8\n    sta (zeropage_stack_sp),y", "    lda #$c7\n    sta (zeropage_stack_sp),y" },
        .{ "    sta (zeropage_stack_sp),y\n    iny\n", "    sta (zeropage_stack_sp),y\n    dey\n" },
        .{ "    jsr workload_xor\n", "    lda #1\n    sta zeropage_stack_fp\n    jsr workload_xor\n" },
    }) |edit| {
        try std.testing.expect(std.mem.indexOf(u8, before, edit[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, edit[0], edit[1]);
        try std.testing.expect((try links.rewriteStaticBridges(a, p.program, changed)) == null);
    }
}
test "static bridge links cover renamed cross page source frames without narrowing parameters" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/calls/xor_stack.zp64", a, .limited(65536));
    for ([_][2][]const u8{ .{ "workload_step", "advanceWord" }, .{ "workload_xor", "mixWord" }, .{ "at 0xc800 size 256", "at 0xc8f8 size 256" } }) |edit| source = try std.mem.replaceOwned(u8, a, source, edit[0], edit[1]);
    const p = try parser.parseSource(a, source);
    const saved = try std.json.Stringify.valueAlloc(a, p.program, .{});
    const before = try pipeline.emitBeforeStaticBridgeLinksForTest(a, p.program);
    const after = try links.rewriteStaticBridges(a, p.program, before) orelse return error.ExpectedCrossPageBridge;
    try std.testing.expectEqualStrings(saved, try std.json.Stringify.valueAlloc(a, p.program, .{}));
    try std.testing.expect(std.mem.indexOf(u8, after, "    jsr mixWord\n") != null);
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, after, "    sta (zeropage_stack_sp),y\n"));
}
test "static bridge links preserve source arena code hardware public and capacity fallbacks" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/calls/xor_stack.zp64", a, .limited(65536));
    const original = try parser.parseSource(a, source);
    const frame = try frames.planFunction(a, original.program, original.program.findFunction("workload_step").?, .stack);
    for ([_][2][]const u8{
        .{ "fn workload_xor(", "export fn workload_xor(" },
        .{ "at 0xc800 size 256", try std.fmt.allocPrint(a, "at 0xc800 size {d}", .{frame.byte_size + 1}) },
        .{ "export fn main() void {", "export fn main() void {const p:*volatile u8=@ptrFromInt(0xc807);_=p.*;" },
        .{ "export fn main() void {", "export fn main() void {const p:*volatile u8=@ptrFromInt(0x0805);_=p.*;" },
        .{ "export fn main() void {", "export fn main() void {const p:*volatile u8=@ptrFromInt(0x0105);_=p.*;" },
    }) |edit| {
        const p = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, source, edit[0], edit[1]));
        const before = try pipeline.emitBeforeStaticBridgeLinksForTest(a, p.program);
        try std.testing.expect((try links.rewriteStaticBridges(a, p.program, before)) == null);
    }
}
