const std = @import("std");
const flow = @import("codegen/tass64/flag_flow.zig");
const layout = @import("codegen/tass64/branch_layout.zig");
const machine = @import("codegen/tass64/instruction.zig");
fn graph(a: std.mem.Allocator, body: []const u8) !layout.Analysis {
    const text = try std.mem.concat(a, u8, &.{ "; zeropage_section_begin owner=function:f kind=code\nf:\n", body, "; zeropage_section_end owner=function:f kind=code\n" });
    return layout.parseForSize(a, text);
}
fn at(g: layout.Analysis, label: []const u8) usize {
    return g.target(label).? + 1;
}
test "flag flow refines all eight conditional edges without assuming entry flags" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_]struct { op: []const u8, mask: u16, value: bool }{
        .{ .op = "bcc", .mask = machine.c, .value = false }, .{ .op = "bcs", .mask = machine.c, .value = true },
        .{ .op = "beq", .mask = machine.z, .value = true },  .{ .op = "bne", .mask = machine.z, .value = false },
        .{ .op = "bmi", .mask = machine.n, .value = true },  .{ .op = "bpl", .mask = machine.n, .value = false },
        .{ .op = "bvc", .mask = machine.v, .value = false }, .{ .op = "bvs", .mask = machine.v, .value = true },
    }) |case| {
        const g = try graph(a, try std.fmt.allocPrint(a, " {s} taken\nfall:\n nop\n rts\ntaken:\n nop\n rts\n", .{case.op}));
        const result = (try flow.analyze(a, g)).?;
        try std.testing.expectEqual(@as(u16, 0), result.before[0].known);
        try std.testing.expect(result.before[at(g, "taken")].is(case.mask, case.value));
        try std.testing.expect(result.before[at(g, "fall")].is(case.mask, !case.value));
    }
}
test "flag flow joins and backedges retain only all predecessor facts" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_]struct { tail: []const u8, known: bool }{
        .{ .tail = " clc\n", .known = true }, .{ .tail = " sec\n", .known = false },
    }) |case| {
        const g = try graph(a, try std.fmt.allocPrint(a, " bne alternative\n clc\n jmp join\nalternative:\n{s}join:\n clc\n rts\n", .{case.tail}));
        const r = (try flow.analyze(a, g)).?;
        try std.testing.expectEqual(case.known, r.before[at(g, "join")].redundant(machine.Instruction.parse("clc").?));
    }
    const g = try graph(a, "top:\n clc\n bne top\n rts\n");
    const r = (try flow.analyze(a, g)).?;
    try std.testing.expect(!r.before[at(g, "top")].redundant(machine.Instruction.parse("clc").?));
    const loop = try graph(a, " cmp #9\n bcc body\n rts\nbody:\n lda #9\n clc\n adc #1\n cmp #10\n bne exit\n jmp next\nexit:\n rts\nnext:\n cmp #9\n bcc body\n rts\n");
    const l = (try flow.analyze(a, loop)).?;
    try std.testing.expect(l.before[at(loop, "body") + 1].redundant(machine.Instruction.parse("clc").?));
}
test "flag flow calls status restores and real alternate entries kill facts" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "jsr external", "plp", "adc #1", "cmp value" }) |kill| {
        const g = try graph(a, try std.fmt.allocPrint(a, " clc\n {s}\ncheck:\n clc\n rts\n", .{kill}));
        const r = (try flow.analyze(a, g)).?;
        try std.testing.expect(!r.before[at(g, "check")].is(machine.c, false));
    }
    const g = try graph(a, " clc\n jmp check\ncaller:\n jsr check\n rts\ncheck:\n clc\n rts\n");
    const r = (try flow.analyze(a, g)).?;
    try std.testing.expect(!r.before[at(g, "check")].is(machine.c, false));
    for ([_][]const u8{ "jmp ($1234)", "jmp $1234", "jmp absent", "jsr external+1" }) |control| {
        const bad = try graph(a, try std.fmt.allocPrint(a, " clc\n {s}\n clc\n rts\n", .{control}));
        try std.testing.expect((try flow.analyze(a, bad)) == null);
    }
}
test "flag flow records only exact NMOS flag definitions and never removes mode changes" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const g = try graph(a, " clc\n php\n sta cell\ncheck:\n clc\n cmp #0\ncarry:\n sec\n lsr\nnegative:\n nop\n lda #128\nload:\n nop\n ora #255\nlogic:\n nop\n sed\nmode:\n sed\n rts\n");
    const r = (try flow.analyze(a, g)).?;
    try std.testing.expect(r.before[at(g, "check")].redundant(machine.Instruction.parse("clc").?));
    try std.testing.expect(r.before[at(g, "carry")].redundant(machine.Instruction.parse("sec").?));
    try std.testing.expect(r.before[at(g, "negative")].is(machine.n, false));
    try std.testing.expect(r.before[at(g, "load")].is(machine.n, true));
    try std.testing.expect(r.before[at(g, "logic")].is(machine.z, false));
    try std.testing.expect(r.before[at(g, "mode")].is(machine.d, true));
    try std.testing.expect(!r.before[at(g, "mode")].redundant(machine.Instruction.parse("sed").?));
}

fn source(a: std.mem.Allocator, path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
test "flag flow consumer retains complete original applications and fixed reserved caller extent" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const parser = @import("parser.zig");
    const pipeline = @import("codegen/tass64/pipeline.zig");
    const pass = @import("codegen/tass64/word_recurrence_inline.zig");
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const parsed = try parser.parseSource(a, try source(a, path));
        const saved = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        const input = try pipeline.emitBeforeRecurrenceInlineForTest(a, parsed.program);
        const before = (try pass.rewriteBeforeFlagFlowForTest(a, parsed.program, input)).?;
        const after = (try pass.rewrite(a, parsed.program, input)).?;
        try std.testing.expectEqualStrings(after, try pipeline.emitBeforeLoopCallsForTest(a, parsed.program));
        try std.testing.expectEqualStrings(saved, try std.json.Stringify.valueAlloc(a, parsed.program, .{}));
        try std.testing.expect(std.mem.indexOf(u8, after, "; exact flag flow owner=drawCell definitions=2 tail_bytes=2\n    .fill 2,0\n") != null);
        try std.testing.expectEqual(std.mem.count(u8, before, "    clc\n") - 2, std.mem.count(u8, after, "    clc\n"));
        try std.testing.expectEqual(std.mem.count(u8, before, "    jsr "), std.mem.count(u8, after, "    jsr "));
        try std.testing.expect(std.mem.indexOf(u8, after, "    lda #9\n    adc #1\n    cmp #10\n    bne zeropage_loop_inline_drawCell_pixelOffset_8_slow") != null);
        try std.testing.expect(std.mem.indexOf(u8, after, "zeropage_loop_inline_drawCell_pixelOffset_8_slow:\n    jsr pixelOffset\n") != null);
        const old = try layout.parseForSize(a, before);
        const new = try layout.parseForSize(a, after);
        try std.testing.expectEqual(old.maxBytes(0, old.nodes.items.len), new.maxBytes(0, new.nodes.items.len));
    }
}
test "flag flow consumer handles renamed full word source and keeps proof fallbacks" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const parser = @import("parser.zig");
    const pipeline = @import("codegen/tass64/pipeline.zig");
    const pass = @import("codegen/tass64/word_recurrence_inline.zig");
    var text = try source(a, "sampleapps/tictactoe/tictactoe.zp64");
    for ([_][2][]const u8{ .{ "drawCell", "paintTile" }, .{ "pixelOffset", "locateDot" }, .{ "for (0..9) |pixel|", "for (0..8) |pixel|" } }) |edit| text = try std.mem.replaceOwned(u8, a, text, edit[0], edit[1]);
    const parsed = try parser.parseSource(a, text);
    const before = try pipeline.emitBeforeRecurrenceInlineForTest(a, parsed.program);
    const after = (try pass.rewrite(a, parsed.program, before)).?;
    try std.testing.expect(std.mem.indexOf(u8, after, "; exact flag flow owner=paintTile definitions=2 tail_bytes=2") != null);
    for ([_][2][]const u8{
        .{ "    adc #1\n    cmp #10\n", "    adc #1\n    cmp #11\n" },
        .{ "paintTile:\n", "paintTile:\n    lda $0105\n" },
        .{ "paintTile:\n", "paintTile:\n    lda $1800\n" },
        .{ "    jmp locateDot\n", "    jsr locateDot\n" },
    }) |edit| {
        try std.testing.expect(std.mem.indexOf(u8, before, edit[0]) != null);
        const invalid = try std.mem.replaceOwned(u8, a, before, edit[0], edit[1]);
        try std.testing.expect((try pass.rewrite(a, parsed.program, invalid)) == null);
    }
}
