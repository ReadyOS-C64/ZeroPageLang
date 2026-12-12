const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/word_funnel.zig");
const layout = @import("codegen/tass64/branch_layout.zig");
const source = "fn mix(a:u16,b:u16)u16{var result:u16=0;result=(a<<1)|(b>>15);return result;}export fn main()void{var aa:u16=1;var bb:u16=32768;_=mix(aa,bb);_=mix(bb,aa);}";
test "word funnel selects original source and final normalized native packet without changing ABI" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const p = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeWordFunnelForTest(a, p.program);
    const after = try pass.rewrite(a, p.program, before) orelse return error.ExpectedWordFunnel;
    try std.testing.expect(std.mem.indexOf(u8, after, "; word funnel owner=mix lhs=a rhs=b extent=49 variant=7") != null);
    try std.testing.expectEqual(std.mem.count(u8, before, "    jsr "), std.mem.count(u8, after, "    jsr "));
    try std.testing.expectEqualStrings(after, try pipeline.emitBeforeRecurrenceInlineForTest(a, p.program));
    try std.testing.expect((try pass.rewrite(a, p.program, after)) == null);
    const f = p.program.findFunction("mix").?;
    try std.testing.expect(f.params[0].ty == .u16 and f.params[1].ty == .u16 and f.return_type == .u16);
}
test "word funnel pattern family preserves fixed extents including identical operands" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_]bool{ false, true }) |same| for (0..24) |id| {
        const old = try pass.variant(a, "f_left", if (same) "f_left" else "f_right", id);
        const before = try layout.parseForSize(a, old);
        try std.testing.expect(before.complete);
        const bytes = before.maxBytes(0, before.nodes.items.len).?;
        try std.testing.expect(bytes >= 48 and bytes <= 56);
        const instructions: usize = if (id >= 12) 45 else 41;
        const new = if (id >= 12) try pass.selectedY(a, "f_left", if (same) "f_left" else "f_right", "zeropage_word_funnel_test_done", bytes - instructions) else try pass.selected(a, "f_left", if (same) "f_left" else "f_right", "zeropage_word_funnel_test_done", bytes - instructions);
        const after = try layout.parseForSize(a, new);
        try std.testing.expect(after.complete);
        try std.testing.expectEqual(@as(?usize, bytes), try pass.selectedExtentFor(a, new, bytes - instructions, instructions));
    };
}

test "word funnel rejects changed native effects entries notes and modes" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const p = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeWordFunnelForTest(a, p.program);
    for ([_][2][]const u8{
        .{ "    lsr\n", "    asl\n" },
        .{ "    sta zeropage_math_tmp\n", "    sta zeropage_shift_value\n" },
        .{ "    stx zeropage_shift_value+1\n", "    stx zeropage_shift_value+1\n    php\n    plp\n" },
        .{ "    stx zeropage_shift_value+1\n", "    stx zeropage_shift_value+1\n; observer barrier\n" },
        .{ "    stx zeropage_shift_value+1\n", "    stx zeropage_shift_value+1\nintrude:\n" },
        .{ "    lda mix_a\n", "    lda @b mix_a\n" },
    }) |change| {
        try std.testing.expect(std.mem.indexOf(u8, before, change[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, change[0], change[1]);
        try std.testing.expect((try pass.rewrite(a, p.program, changed)) == null);
    }
}

test "word funnel retains public configured and physical observer fallbacks" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const p = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeWordFunnelForTest(a, p.program);
    var configured = p.program;
    configured.zeropage_options.zero_page.declared = true;
    try std.testing.expect((try pass.rewrite(a, configured, before)) == null);
    configured = p.program;
    configured.zeropage_options.abi.default_frame = .stack;
    try std.testing.expect((try pass.rewrite(a, configured, before)) == null); // No actual arena/bindings.
    for ([_][]const u8{
        "export fn", // Additional public entry cannot borrow private-region permissions.
    }) |keyword| {
        const public = try std.mem.replaceOwned(u8, a, source, "fn mix", try std.mem.concat(a, u8, &.{ keyword, " mix" }));
        const parsed = try parser.parseSource(a, public);
        try std.testing.expect((try pass.rewrite(a, parsed.program, before)) == null);
    }
    // Actual retained observer, not an unreachable extra source declaration.
    const observer_source = try std.mem.replaceOwned(u8, a, try std.mem.concat(a, u8, &.{ source, "fn inspect()u8{const p:*volatile u8=@ptrFromInt(0x0801);return p.*;}" }), "_=mix(bb,aa);", "_=mix(bb,aa);_=inspect();");
    const observer = try parser.parseSource(a, observer_source);
    const native = try pipeline.emitBeforeWordFunnelForTest(a, observer.program);
    try std.testing.expect((try pass.rewrite(a, observer.program, native)) == null);
}

test "word funnel keeps actual static engine inside static and stack parameter examples" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // Use an unmodified common source engine. Only the full-word caller's ABI
    // and explicit private arena differ. This is not stack expression support.
    const engine = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/spreadsheet/numbers.zp64", a, .limited(65536));
    const prefix = try std.mem.replaceOwned(u8, a, engine, "const math = @import(\"numbers.zp64\");", "");
    for ([_]bool{ false, true }) |stack| {
        const wrapper = try std.fmt.allocPrint(a, "{s} fn bridge(a:u16,b:u16)callconv(.{s})u16{{const q=divide(a,b);return q+1;}}export fn main()void{{_=bridge(1,2);_=bridge(2,1);}}", .{ if (stack) "memory{region frames:c64 at 0xc8f9 size 256;stack in frames zp sp 0xe0 fp 0xe2;image prg{address_limit=0xc000;}}" else "", if (stack) "stack" else "static" });
        const unqualified = try std.mem.replaceOwned(u8, a, prefix, "math.", "");
        const parsed = try parser.parseSource(a, try std.mem.concat(a, u8, &.{ unqualified, wrapper }));
        const before = try pipeline.emitBeforeWordFunnelForTest(a, parsed.program);
        const after = try pass.rewrite(a, parsed.program, before) orelse return error.ExpectedMixedStaticRegion;
        try std.testing.expect(std.mem.indexOf(u8, after, "; word funnel owner=divide") != null);
        try std.testing.expectEqual(std.mem.count(u8, before, "    jsr "), std.mem.count(u8, after, "    jsr "));
    }
}
