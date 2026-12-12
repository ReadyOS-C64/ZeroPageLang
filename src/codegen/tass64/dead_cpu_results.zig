const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const cfg = @import("cfg_dead_values.zig");
const layout = @import("branch_layout.zig");
const image = @import("unreachable_code.zig");
const private = @import("private_stack_memory.zig");
const frames = @import("frame_layout.zig");

/// Remove only CPU results killed before every physical or source consumer.
/// Reads/writes of memory or SP, mode/status barriers, control flow and NOP stay.
/// Query the complete write mask after closing the candidate's own loop kill;
/// reverse order also closes every later deletion before an earlier proof.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or
        std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    for (program.functions) |f| if (f.exported and !std.mem.eql(u8, f.name, "main")) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    defer query.deinit();
    var changed: usize = 0;
    var index = query.analysis.nodes.items.len;
    while (index > 0) {
        index -= 1;
        const node = query.analysis.nodes.items[index];
        if (node.scope == 0 or node.boundary) continue;
        const inst = node.instruction orelse continue;
        const effect = inst.effects();
        if (effect.barrier or effect.memory != .none or effect.writes == 0 or
            (effect.reads | effect.writes) & machine.sp != 0) continue;
        query.markRemoved(index);
        if (try query.deadAfterLine(index, effect.writes)) {
            changed += 1;
        } else query.restoreLine(index);
    }
    if (changed == 0) return null;
    var stack = options.abi.default_frame != .static;
    for (program.functions) |f| if (frames.effectivePolicy(program, f.name) != .static) {
        stack = true;
    };
    if (stack) {
        if ((try private.prove(a, program, graph.raw.items)) == null or
            !try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    } else if (!try image.permitsPrivateStackRewrite(a, graph, program)) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (query.analysis.raw_lines.items, query.removed, 0..) |raw, drop, i| {
        if (drop) continue;
        try out.writer.writeAll(raw);
        if (i + 1 < query.analysis.nodes.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const src = "fn f()void{}export fn main()void{f();}";
const head = "* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const tail = "    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_v:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
fn check(body: []const u8, expected: ?[]const u8) !void {
    const parsed = try parser.parseSource(ta, src);
    defer parsed.deinit(ta);
    const input = try std.mem.concat(ta, u8, &.{ head, body, tail });
    defer ta.free(input);
    const result = try rewrite(ta, parsed.program, input);
    defer if (result) |s| ta.free(s);
    if (expected) |middle| {
        const want = try std.mem.concat(ta, u8, &.{ head, middle, tail });
        defer ta.free(want);
        try std.testing.expectEqualStrings(want, result orelse return error.ExpectedDeadResult);
    } else try std.testing.expect(result == null);
}
test "dead CPU results remove arithmetic only after every output dies" {
    try check("    adc #7\n    lda #9\n    clc\n    clv\n", "    lda #9\n    clc\n    clv\n");
    try check("    sbc #7\n    lda #9\n    sec\n    clv\n", "    lda #9\n    sec\n    clv\n");
    try check("    adc #7\n    lda #9\n    clc\n", null);
    try check("    adc #7\n    lda #9\n    clv\n", null);
}
test "dead CPU results handle comparisons index updates and flag definitions" {
    try check("    cmp #3\n    cpx #4\n", "    cpx #4\n");
    try check("    cpx #3\n    cpy #4\n", "    cpy #4\n");
    try check("    cpy #3\n    cmp #4\n", "    cmp #4\n");
    try check("    inx\n    ldx #9\n", "    ldx #9\n");
    try check("    dey\n    ldy #9\n", "    ldy #9\n");
    try check("    clv\n    adc #9\n", "    adc #9\n");
    try check("    sec\n    clc\n", "    clc\n");
}
test "dead CPU results close disappearing chains and their own backedge kills" {
    try check("    lda #9\n    tax\n    inx\n    ldx #3\n    lda #4\n", "    ldx #3\n    lda #4\n");
    try check("loop:\n    ldx #9\n    jmp loop\n", null);
    try check("    tax\n    txa\n", null);
}
test "dead CPU results preserve live flags source publications and unknown events" {
    try check("    inx\n    php\n    ldx #9\n    plp\n", null);
    try check("    clv\n    bvs done\ndone:\n    adc #3\n", null);
    const mark = "    ; zeropage_private_local_store owner=f binding=v label=f_v byte=1 register=x\n";
    try check("    inx\n" ++ mark ++ "    ldx #9\n", null);
    try check("    inx\n; zeropage_future_consumer register=x\n    ldx #9\n", null);
    try check("    inx\n    jsr f\n    ldx #9\n", null);
}
test "dead CPU results retain every memory or stack operation and NOP" {
    for ([_][]const u8{ "    lda $d020\n", "    lda f_v\n", "    lda f_v,x\n", "    inc f_v\n", "    pha\n    pla\n", "    php\n    plp\n", "    tsx\n", "    txs\n", "    nop\n" }) |prefix| {
        const body = try std.mem.concat(ta, u8, &.{ prefix, "    lda #1\n    ldx #2\n    ldy #3\n    clc\n    clv\n" });
        defer ta.free(body);
        try check(body, null);
    }
}
test "dead CPU results reject public module placement inline asm and address observers" {
    const parsed = try parser.parseSource(ta, src);
    defer parsed.deinit(ta);
    const input = head ++ "    inx\n    ldx #9\n" ++ tail;
    const functions = try ta.dupe(ast.Function, parsed.program.functions);
    defer ta.free(functions);
    var program = parsed.program;
    program.functions = functions;
    functions[0].exported = true;
    try std.testing.expect((try rewrite(ta, program, input)) == null);
    program = parsed.program;
    program.zeropage_module = .{ .id = "test", .abi = 1 };
    try std.testing.expect((try rewrite(ta, program, input)) == null);
    program = parsed.program;
    var placements = [_]ast.MemoryPlacement{.{ .name = "cold", .region_name = "window", .functions = &.{"f"} }};
    program.zeropage_options.memory.placements = &placements;
    try std.testing.expect((try rewrite(ta, program, input)) == null);
    try std.testing.expect((try rewrite(ta, parsed.program, input ++ "; inline asm\n")) == null);
    try std.testing.expect((try rewrite(ta, parsed.program, input ++ "observed:\n    .word f\n")) == null);
    for ([_][]const u8{ "0x100", "0x2000" }) |address| {
        const text = try std.fmt.allocPrint(ta, "fn f()void{{const p:*volatile u8=@ptrFromInt({s});_=p.*;}}export fn main()void{{f();}}", .{address});
        defer ta.free(text);
        const observed = try parser.parseSource(ta, text);
        defer observed.deinit(ta);
        try std.testing.expect((try rewrite(ta, observed.program, input)) == null);
    }
}
