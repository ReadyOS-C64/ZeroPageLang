const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const storage = @import("storage_model.zig");
const layout = @import("branch_layout.zig");
const cfg = @import("cfg_dead_values.zig");
const image = @import("unreachable_code.zig");
const frames = @import("frame_layout.zig");
const values = @import("register_values.zig");
const Edit = union(enum) { keep, drop, copy_x, operand: machine.Symbol };
const Match = struct { last: usize, low: usize, high: ?usize = null, low_load: usize, high_load: ?usize = null, from_x: bool = false, left: machine.Symbol };
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn commutative(op: machine.Op) bool {
    return op == .adc or op == .@"and" or op == .ora or op == .eor;
}
fn plain(model: storage.Model, i: machine.Instruction, width: u32) bool {
    if (i.operand != .direct or i.operand.direct.offset != 0) return false;
    const p = model.resolveObject(i.operand.direct, width) orelse return false;
    const f = model.frames.items[p.frame];
    return f.lower >= 0x200 and f.upper <= 0xa000;
}
fn rhs(model: storage.Model, i: machine.Instruction, width: u32) bool {
    if (i.operand == .immediate) return (machine.integer(i.operand.immediate) orelse return false) <= 255;
    return plain(model, i, width);
}
fn gap(graph: layout.Analysis, query: cfg.OutputQuery, first: usize, next: usize) bool {
    const a = graph.nodes.items[first];
    const b = graph.nodes.items[next];
    if (a.scope == 0 or b.scope != a.scope or b.zone != .code or layout.label(b.text) != null) return false;
    for (graph.raw.items[a.index + 1 .. b.index], a.index + 1..) |raw, i| {
        const text = trim(raw);
        const q = query.analysis.nodes.items[i];
        if (q.boundary or q.source_reads != 0 or (text.len != 0 and text[0] != ';') or
            std.mem.startsWith(u8, text, "; zeropage_inline_begin ") or std.mem.startsWith(u8, text, "; zeropage_inline_end ")) return false;
    }
    return true;
}
fn parsed(graph: layout.Analysis, index: usize) ?machine.Instruction {
    if (index >= graph.nodes.items.len or graph.nodes.items[index].zone != .code) return null;
    return machine.Instruction.parse(graph.nodes.items[index].text);
}
fn nextAt(graph: layout.Analysis, query: cfg.OutputQuery, index: usize) ?usize {
    if (index + 1 >= graph.nodes.items.len or !gap(graph, query, index, index + 1)) return null;
    return index + 1;
}
fn isNone(i: machine.Instruction, op: machine.Op) bool {
    return i.op == op and i.operand == .none;
}
fn sameBase(i: machine.Instruction, base: machine.Symbol, offset: i64) bool {
    return i.operand == .direct and std.mem.eql(u8, i.operand.direct.name, base.name) and i.operand.direct.offset == offset;
}
fn byteMatch(graph: layout.Analysis, query: cfg.OutputQuery, model: storage.Model, known: *values.AvailableBytes, at: usize) !?Match {
    const load = parsed(graph, at) orelse return null;
    if (load.op != .lda or !plain(model, load, 1)) return null;
    var j = nextAt(graph, query, at) orelse return null;
    var op = parsed(graph, j) orelse return null;
    if (isNone(op, .clc) or isNone(op, .sec)) {
        j = nextAt(graph, query, j) orelse return null;
        op = parsed(graph, j) orelse return null;
    }
    if (!commutative(op.op) or !rhs(model, op, 1) or !try known.matches(0, op)) return null;
    return .{ .last = j, .low = j, .low_load = at, .left = load.operand.direct };
}
// A high byte of an owned word may already be held in X. Keep the
// complete word allocation/type; this selects one existing byte instruction.
fn xHighMatch(graph: layout.Analysis, query: cfg.OutputQuery, model: storage.Model, known: *values.AvailableBytes, at: usize) !?Match {
    const load = parsed(graph, at) orelse return null;
    if (load.op != .lda or load.operand != .direct or load.operand.direct.offset != 1) return null;
    var base = load;
    base.operand.direct.offset = 0;
    if (!plain(model, base, 2)) return null;
    var j = nextAt(graph, query, at) orelse return null;
    var op = parsed(graph, j) orelse return null;
    if (isNone(op, .clc) or isNone(op, .sec)) {
        j = nextAt(graph, query, j) orelse return null;
        op = parsed(graph, j) orelse return null;
    }
    if (!commutative(op.op) or op.operand != .direct or op.operand.direct.offset != 1) return null;
    var other = op;
    other.operand.direct.offset = 0;
    if (!plain(model, other, 2) or !try known.matches(1, op)) return null;
    return .{ .last = j, .low = j, .low_load = at, .from_x = true, .left = load.operand.direct };
}
fn wordMatch(graph: layout.Analysis, query: cfg.OutputQuery, model: storage.Model, known: *values.AvailableBytes, at: usize) !?Match {
    const high = parsed(graph, at) orelse return null;
    if (high.op != .ldx or high.operand != .direct or high.operand.direct.offset != 1) return null;
    const lo_at = nextAt(graph, query, at) orelse return null;
    const low = parsed(graph, lo_at) orelse return null;
    if (low.op != .lda or !plain(model, low, 2) or !sameBase(high, low.operand.direct, 1)) return null;
    var j = nextAt(graph, query, lo_at) orelse return null;
    var op = parsed(graph, j) orelse return null;
    if (isNone(op, .clc) or isNone(op, .sec)) {
        j = nextAt(graph, query, j) orelse return null;
        op = parsed(graph, j) orelse return null;
    }
    if (!commutative(op.op) or !rhs(model, op, 2) or !try known.matches(0, op)) return null;
    const low_op = j;
    j = nextAt(graph, query, j) orelse return null;
    if (!isNone(parsed(graph, j) orelse return null, .tay)) return null;
    j = nextAt(graph, query, j) orelse return null;
    if (!isNone(parsed(graph, j) orelse return null, .txa)) return null;
    j = nextAt(graph, query, j) orelse return null;
    const hi_op = parsed(graph, j) orelse return null;
    if (hi_op.op != op.op) return null;
    if (op.operand == .direct) {
        if (!sameBase(hi_op, op.operand.direct, 1)) return null;
    } else if (hi_op.operand != .immediate or (machine.integer(hi_op.operand.immediate) orelse return null) > 255) return null;
    if (!try known.matches(1, hi_op)) return null;
    const high_op = j;
    j = nextAt(graph, query, j) orelse return null;
    if (!isNone(parsed(graph, j) orelse return null, .tax)) return null;
    j = nextAt(graph, query, j) orelse return null;
    if (!isNone(parsed(graph, j) orelse return null, .tya)) return null;
    return .{ .last = j, .low = low_op, .high = high_op, .low_load = lo_at, .high_load = at, .left = low.operand.direct };
}
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or options.abi.default_frame != .static or std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    for (program.functions) |f| if (frames.effectivePolicy(program, f.name) != .static or (f.exported and !std.mem.eql(u8, f.name, "main"))) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    defer query.deinit();
    var known = values.AvailableBytes.init(a, model);
    defer known.deinit();
    const edits = try a.alloc(Edit, graph.raw.items.len);
    defer a.free(edits);
    @memset(edits, .keep);
    var pos: usize = 0;
    var cursor: usize = 0;
    var changed: usize = 0;
    while (pos < graph.nodes.items.len) {
        const node = graph.nodes.items[pos];
        for (query.analysis.nodes.items[cursor..node.index]) |q| if (q.boundary) {
            known.clear();
        };
        cursor = node.index + 1;
        if (node.zone != .code or layout.label(node.text) != null) {
            known.clear();
            pos += 1;
            continue;
        }
        const inst = parsed(graph, pos) orelse {
            known.clear();
            pos += 1;
            continue;
        };
        const candidate = (try wordMatch(graph, query, model, &known, pos)) orelse (try byteMatch(graph, query, model, &known, pos)) orelse (try xHighMatch(graph, query, model, &known, pos));
        if (candidate) |m| {
            edits[graph.nodes.items[m.low_load].index] = if (m.from_x) .copy_x else .drop;
            if (m.high_load) |index| edits[graph.nodes.items[index].index] = .drop;
            edits[graph.nodes.items[m.low].index] = .{ .operand = m.left };
            if (m.high) |index| edits[graph.nodes.items[index].index] = .{ .operand = .{ .name = m.left.name, .offset = 1 } };
            for (graph.nodes.items[pos .. m.last + 1]) |n| {
                if (edits[n.index] == .drop) continue;
                var actual = if (edits[n.index] == .copy_x) machine.Instruction.parse("txa").? else machine.Instruction.parse(n.text) orelse unreachable;
                if (edits[n.index] == .operand) actual.operand = .{ .direct = edits[n.index].operand };
                try known.advance(actual);
            }
            cursor = graph.nodes.items[m.last].index + 1;
            pos = m.last + 1;
            changed += 1;
        } else {
            try known.advance(inst);
            pos += 1;
        }
    }
    if (changed == 0 or !try image.permitsPrivateStackRewrite(a, graph, program)) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (graph.raw.items, edits, 0..) |raw, edit, i| {
        switch (edit) {
            .drop => continue,
            .keep => try out.writer.writeAll(raw),
            .copy_x => try out.writer.writeAll("    txa"),
            .operand => |ref| {
                const inst = machine.Instruction.parse(trim(raw)).?;
                try out.writer.print("    {s} {s}", .{ @tagName(inst.op), ref.name });
                if (ref.offset != 0) try out.writer.print("+{d}", .{ref.offset});
            },
        }
        if (i + 1 < edits.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const source = "fn f()callconv(.static)void{}export fn main()void{f();}";
const head = "* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const tail = "    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_a:\n    .byte 0\nf_b:\n    .byte 0\nf_c:\n    .byte 0\nf_wa:\n    .word 0\nf_wb:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
fn check(body: []const u8, want: ?[]const u8) !void {
    const parsed_source = try parser.parseSource(ta, source);
    defer parsed_source.deinit(ta);
    const input = try std.mem.concat(ta, u8, &.{ head, body, tail });
    defer ta.free(input);
    const result = try rewrite(ta, parsed_source.program, input);
    defer if (result) |s| ta.free(s);
    if (want) |expected| {
        const full = try std.mem.concat(ta, u8, &.{ head, expected, tail });
        defer ta.free(full);
        try std.testing.expectEqualStrings(full, result orelse return error.MissingCommute);
    } else try std.testing.expect(result == null);
}
test "commute byte ordinary operands using actual available A and preserve carry selection" {
    for ([_][]const u8{ "adc", "and", "ora", "eor" }) |op| for ([_][]const u8{ "", "    clc\n", "    sec\n" }) |flag| {
        const input = try std.fmt.allocPrint(ta, "    lda f_b\n    lda f_a\n{s}    {s} f_b\n", .{ flag, op });
        defer ta.free(input);
        const expected = try std.fmt.allocPrint(ta, "    lda f_b\n{s}    {s} f_a\n", .{ flag, op });
        defer ta.free(expected);
        try check(input, expected);
    };
    try check("    lda #7\n    sta f_b\n    lda f_a\n    adc f_b\n", "    lda #7\n    sta f_b\n    adc f_a\n");
    try check("    lda #7\n    lda f_a\n    adc #7\n", "    lda #7\n    adc f_a\n");
}
test "commute complete word AX operands and preserve the low carry chain" {
    for ([_][]const u8{ "adc", "and", "ora", "eor" }) |op| {
        const prefix = "    ldx f_wb+1\n    lda f_wb\n";
        const input = try std.fmt.allocPrint(ta, "{s}    ldx f_wa+1\n    lda f_wa\n    clc\n    {s} f_wb\n    tay\n    txa\n    {s} f_wb+1\n    tax\n    tya\n", .{ prefix, op, op });
        defer ta.free(input);
        const expected = try std.fmt.allocPrint(ta, "{s}    clc\n    {s} f_wa\n    tay\n    txa\n    {s} f_wa+1\n    tax\n    tya\n", .{ prefix, op, op });
        defer ta.free(expected);
        try check(input, expected);
    }
    try check("    ldx #129\n    lda #7\n    ldx f_wa+1\n    lda f_wa\n    clc\n    adc #7\n    tay\n    txa\n    adc #129\n    tax\n    tya\n", "    ldx #129\n    lda #7\n    clc\n    adc f_wa\n    tay\n    txa\n    adc f_wa+1\n    tax\n    tya\n");
}
test "commute rejects stale aliases unknown memory control and mode changes" {
    for ([_][]const u8{ "    inc f_b\n", "    lda #9\n", "    sta f_b,x\n", "    lda $dc04\n", "    sta $c100\n", "    pha\n    pla\n", "    sed\n", "    jsr helper\nhelper:\n", "    bne join\njoin:\n" }) |barrier| {
        const input = try std.mem.concat(ta, u8, &.{ "    lda f_b\n", barrier, "    lda f_a\n    adc f_b\n" });
        defer ta.free(input);
        try check(input, null);
    }
    try check("    lda f_b\n    lda f_a\n    sbc f_b\n", null);
    try check("    lda f_b\n    lda f_a\n    cmp f_b\n", null);
    try check("    lda $c100\n    lda f_a\n    adc $c100\n", null);
    try check("    lda f_b\n    lda f_a\n    adc f_b,x\n", null);
}
test "commute protects source consumers boundaries and complete word halves" {
    const base = "    lda f_b\n    lda f_a\n";
    for ([_][]const u8{ "; zeropage_private_local_store owner=f binding=a label=f_a byte=0 register=a\n", "; zeropage_future_event register=a\n", "; zeropage_inline_begin function=child\n", "inside:\n" }) |event| {
        const text = try std.mem.concat(ta, u8, &.{ base, event, "    adc f_b\n" });
        defer ta.free(text);
        try check(text, null);
    }
    try check("    ldx #9\n    lda #7\n    ldx f_wa+1\n    lda f_wa\n    clc\n    adc f_wb\n    tay\n    txa\n    adc f_wb+1\n    tax\n    tya\n", null);
    try check("    ldx f_wb+1\n    lda f_wb\n    ldx f_wa+1\n    lda f_wa\n    clc\n    adc f_wb\n    tay\n    txa\n    sbc f_wb+1\n    tax\n    tya\n", "    ldx f_wb+1\n    lda f_wb\n    ldx f_wa+1\n    clc\n    adc f_wa\n    tay\n    txa\n    sbc f_wb+1\n    tax\n    tya\n");
}
test "commute subsequent facts follow rewritten instructions and retain image public guards" {
    try check("    lda f_b\n    lda f_a\n    clc\n    adc f_b\n    sta f_c\n    lda f_a\n    ora f_c\n", "    lda f_b\n    clc\n    adc f_a\n    sta f_c\n    ora f_a\n");
    const p = try parser.parseSource(ta, "export fn f()void{}export fn main()void{f();}");
    defer p.deinit(ta);
    try std.testing.expect((try rewrite(ta, p.program, head ++ "    lda f_b\n    lda f_a\n    adc f_b\n" ++ tail)) == null);
    const q = try parser.parseSource(ta, source);
    defer q.deinit(ta);
    const observed = head ++ "    lda f_b\n    lda f_a\n    adc f_b\n" ++ tail ++ "observed:\n    .word f\n";
    try std.testing.expect((try rewrite(ta, q.program, observed)) == null);
}

test "commute a high byte from actual available X without changing the word type" {
    for ([_][]const u8{ "adc", "and", "ora", "eor" }) |op| for ([_][]const u8{ "", "    clc\n", "    sec\n" }) |flag| {
        const input = try std.fmt.allocPrint(ta, "    ldx f_wb+1\n    lda f_wa+1\n{s}    {s} f_wb+1\n", .{ flag, op });
        defer ta.free(input);
        const expected = try std.fmt.allocPrint(ta, "    ldx f_wb+1\n    txa\n{s}    {s} f_wa+1\n", .{ flag, op });
        defer ta.free(expected);
        try check(input, expected);
    };
    try check("    ldx #129\n    stx f_wb+1\n    lda f_wa+1\n    adc f_wb+1\n", "    ldx #129\n    stx f_wb+1\n    txa\n    adc f_wa+1\n");
}

test "commute high X rejects stale bytes source consumers and nonword offsets" {
    for ([_][]const u8{ "    ldx #0\n", "    inc f_wb+1\n", "    sta f_wb+1\n", "    sta f_wb,x\n", "    sed\n", "    jsr other\nother:\n" }) |barrier| {
        const input = try std.mem.concat(ta, u8, &.{ "    ldx f_wb+1\n", barrier, "    lda f_wa+1\n    adc f_wb+1\n" });
        defer ta.free(input);
        try check(input, null);
    }
    try check("    ldx f_wb+1\n    lda f_wa+1\n; zeropage_private_local_store owner=f binding=a label=f_a byte=0 register=a\n    adc f_wb+1\n", null);
    try check("    ldx f_wb+1\n    lda f_wa+1\n    sbc f_wb+1\n", null);
    try check("    ldx f_wb+2\n    lda f_wa+2\n    adc f_wb+2\n", null);
    try check("    ldx f_wb+1\n    lda f_a\n    adc f_wb+1\n", null);
}
