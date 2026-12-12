const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const cfg = @import("cfg_dead_values.zig");
const image = @import("unreachable_code.zig");
const private = @import("private_stack_memory.zig");
const frames = @import("frame_layout.zig");

fn trim(line: []const u8) []const u8 {
    return std.mem.trim(u8, line, " \t\r");
}
fn literal(inst: machine.Instruction) ?u8 {
    if (inst.operand != .immediate) return null;
    return std.math.cast(u8, machine.integer(inst.operand.immediate) orelse return null);
}
fn operandText(line: []const u8) []const u8 {
    const text = trim(line);
    const end = std.mem.indexOfAny(u8, text, " \t") orelse return "";
    return std.mem.trimStart(u8, text[end..], " \t");
}
const Values = [3]?u8;
fn nextValues(values: *Values, inst: machine.Instruction) void {
    const before = values.*;
    const effect = inst.effects();
    if (effect.barrier) {
        values.* = @splat(null);
        return;
    }
    for ([_]u16{ machine.a, machine.x, machine.y }, 0..) |mask, i| {
        if (effect.writes & mask != 0) values[i] = null;
    }
    switch (inst.op) {
        .lda => values[0] = literal(inst),
        .ldx => values[1] = literal(inst),
        .ldy => values[2] = literal(inst),
        .tax => values[1] = before[0],
        .tay => values[2] = before[0],
        .txa => values[0] = before[1],
        .tya => values[0] = before[2],
        .inx, .dex => if (before[1]) |v| {
            values[1] = if (inst.op == .inx) v +% 1 else v -% 1;
        },
        .iny, .dey => if (before[2]) |v| {
            values[2] = if (inst.op == .iny) v +% 1 else v -% 1;
        },
        .@"and", .ora, .eor => if (literal(inst)) |v| {
            if (before[0]) |a| {
                values[0] = switch (inst.op) {
                    .@"and" => a & v,
                    .ora => a | v,
                    .eor => a ^ v,
                    else => unreachable,
                };
            } else if (inst.op == .@"and" and v == 0) {
                values[0] = 0;
            } else if (inst.op == .ora and v == 255) values[0] = 255;
        },
        .asl, .lsr => if (inst.operand == .none) {
            if (before[0]) |v| values[0] = if (inst.op == .asl) v << 1 else v >> 1;
        },
        else => {}, // ADC/SBC and carry-dependent rotates stay unknown.
    }
}

// The memory operation is retained with exactly the same addressing mode and
// operand. Only a proven neutral accumulator input disappears; no numeric,
// indexed, indirect, volatile, ROM or MMIO read is deleted by this pass.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or
        std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    for (program.functions) |f| if (f.exported and !std.mem.eql(u8, f.name, "main")) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    var source = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    defer source.deinit();
    var values: Values = @splat(null);
    var owner: ?[]const u8 = null;
    var changed: usize = 0;
    var staged: std.Io.Writer.Allocating = .init(a);
    defer staged.deinit();
    for (graph.raw.items, 0..) |raw, i| {
        const line = trim(raw);
        if (storage.sectionOwner(line, "code")) |name| owner = name;
        if (std.mem.startsWith(u8, line, "; zeropage_section_end ")) owner = null;
        const node = source.analysis.nodes.items[i];
        if (owner == null or node.boundary or node.label) values = @splat(null);
        const instruction = if (owner != null) machine.Instruction.parse(line) else null;
        var folded = false;
        if (instruction) |inst| {
            if (inst.operand != .none and (inst.operand != .unknown or layout.literalIndex(line) != null) and values[0] != null and
                (((inst.op == .ora or inst.op == .eor) and values[0].? == 0) or
                    (inst.op == .@"and" and values[0].? == 255)))
            {
                try staged.writer.print("    lda {s}", .{operandText(line)});
                var load = inst;
                load.op = .lda;
                nextValues(&values, load);
                folded = true;
                changed += 1;
            } else nextValues(&values, inst);
        }
        if (!folded) try staged.writer.writeAll(raw);
        if (i + 1 < graph.raw.items.len) try staged.writer.writeByte('\n');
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
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, staged.written());
    defer query.deinit();
    var removed: usize = 0;
    var i = query.analysis.nodes.items.len;
    while (i > 0) {
        i -= 1;
        const node = query.analysis.nodes.items[i];
        if (node.scope == 0 or node.boundary) continue;
        const inst = node.instruction orelse continue;
        const effect = inst.effects();
        // Register-only producers may die after replacing their old A use.
        // Keep every memory/stack operation and every source event.
        if (effect.barrier or effect.memory != .none or effect.writes & machine.a == 0) continue;
        query.markRemoved(i); // Its own loop-backedge kill cannot justify it.
        if (try query.deadAfterLine(i, effect.writes)) {
            removed += 1;
        } else query.restoreLine(i);
    }
    if (removed == 0) return null; // Same-width canonical spelling alone has no gain.
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    var lines = std.mem.splitScalar(u8, staged.written(), '\n');
    var index: usize = 0;
    while (lines.next()) |line| : (index += 1) {
        if (query.removed[index]) continue;
        try out.writer.writeAll(line);
        if (index + 1 < query.analysis.nodes.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const src = "fn f(v:u16)u16{var seen:u16=v;return seen;}export fn main()void{_=f(7);}";
const head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const tail = "    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_v:\n    .word 0\nf_seen:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\nzeropage_ptr_tmp = $fb\n";
fn expectBody(body: []const u8, expected: ?[]const u8) !void {
    const parsed = try parser.parseSource(ta, src);
    defer parsed.deinit(ta);
    const input = try std.mem.concat(ta, u8, &.{ head, body, tail });
    defer ta.free(input);
    const result = try rewrite(ta, parsed.program, input);
    defer if (result) |v| ta.free(v);
    if (expected) |middle| {
        const wanted = try std.mem.concat(ta, u8, &.{ head, middle, tail });
        defer ta.free(wanted);
        try std.testing.expectEqualStrings(wanted, result orelse return error.ExpectedKnownByteRewrite);
    } else try std.testing.expect(result == null);
}
test "known bytes retain the real read for zero OR XOR and FF AND" {
    try expectBody("    lda #0\n    ora f_v\n", "    lda f_v\n");
    try expectBody("    lda #0\n    eor f_v\n", "    lda f_v\n");
    try expectBody("    lda #255\n    and f_v\n", "    lda f_v\n");
    for ([_][]const u8{ "$d020", "$c100", "$c100,x", "$c100,y", "f_v,x", "f_v,y", "(zeropage_ptr_tmp),y", "(zeropage_ptr_tmp,x)" }) |arg| {
        const body = try std.fmt.allocPrint(ta, "    lda #0\n    ora {s}\n", .{arg});
        defer ta.free(body);
        const expected = try std.fmt.allocPrint(ta, "    lda {s}\n", .{arg});
        defer ta.free(expected);
        try expectBody(body, expected);
    }
}
test "known bytes forward register constants with wrap and remove dead producers" {
    try expectBody("    ldx #255\n    inx\n    txa\n    ora f_v\n", "    ldx #255\n    inx\n    lda f_v\n");
    try expectBody("    ldy #0\n    dey\n    tya\n    and f_v\n", "    ldy #0\n    dey\n    lda f_v\n");
    try expectBody("    lda #255\n    eor #255\n    ora f_v\n", "    lda f_v\n");
    try expectBody("    lda #0\n    ora #0\n    ora f_v\n", "    lda f_v\n");
}
test "known bytes preserve source publications flags and physical stack observers" {
    const event = "    ; zeropage_private_local_store owner=f binding=seen label=f_seen byte=0 register=a\n";
    // The source event consumes the literal, so canonical spelling alone wins nothing.
    try expectBody("    lda #0\n" ++ event ++ "    ora f_v\n", null);
    try expectBody("    lda #0\n    pha\n    ora f_v\n    pla\n", null);
    try expectBody("    lda #0\n    php\n    ora f_v\n    plp\n", null);
    try expectBody("    lda #0\n    bne f\n    ora f_v\n", null);
}
test "known bytes stop at entries unknown source consumers and changing A" {
    try expectBody("    lda #0\nentry:\n    ora f_v\n", null);
    try expectBody("    lda #0\n    ; zeropage_future_consumer register=a\n    ora f_v\n", null);
    try expectBody("    lda #0\n    adc #0\n    ora f_v\n", null);
    try expectBody("    lda #0\n    sbc #0\n    ora f_v\n", null);
    try expectBody("    lda #0\n    jsr f\n    ora f_v\n", null);
    try expectBody("    lda #0\n    pla\n    ora f_v\n", null);
    try expectBody("    lda #1\n    ora f_v\n", null);
}
test "known bytes keep preceding memory reads and live carry from pure arithmetic" {
    try expectBody("    lda $d020\n    and #0\n    ora f_v\n", "    lda $d020\n    lda f_v\n");
    try expectBody("    lda #128\n    asl\n    ora f_v\n", null); // Carry is live, so there is no saving.
    try expectBody("    lda #128\n    asl\n    ora f_v\n    clc\n", "    lda f_v\n    clc\n");
    try expectBody("    lda #0\n    ora $d020\n    adc #7\n    lda #0\n    eor f_v\n    clc\n    clv\n", "    lda $d020\n    lda f_v\n    clc\n    clv\n");
}
test "known bytes keep a live source producer while optimizing a later independent value" {
    const event = "    ; zeropage_private_local_store owner=f binding=seen label=f_seen byte=0 register=a\n";
    try expectBody("    lda #0\n" ++ event ++ "    ora f_v\n    sta f_seen\n    lda #0\n    eor f_v\n", "    lda #0\n" ++ event ++ "    lda f_v\n    sta f_seen\n    lda f_v\n");
}
test "known bytes retain public module placement and hardware image observers" {
    const parsed = try parser.parseSource(ta, src);
    defer parsed.deinit(ta);
    const input = head ++ "    lda #0\n    ora f_v\n" ++ tail;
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
    for ([_][]const u8{ "0x100", "0x2000" }) |address| {
        const text = try std.fmt.allocPrint(ta, "fn f(v:u16)u16{{return v;}}export fn main()void{{const p:*volatile u8=@ptrFromInt({s});_=p.*;_=f(7);}}", .{address});
        defer ta.free(text);
        const observed = try parser.parseSource(ta, text);
        defer observed.deinit(ta);
        try std.testing.expect((try rewrite(ta, observed.program, input)) == null);
    }
    try std.testing.expect((try rewrite(ta, parsed.program, head ++ "; inline asm\n    lda #0\n    ora f_v\n" ++ tail)) == null);
}
