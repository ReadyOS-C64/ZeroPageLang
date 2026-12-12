// A closed binary recurrence can carry its low byte in the display
// pointer, its high byte in X and the index in the surviving leaf formal.
// Publish the other private RAM results once on the only outgoing edge.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const placement = @import("constant_placement.zig");
const Plan = @import("rotated_loop.zig").Plan;
const Text = []const u8;
const fmt = std.fmt.allocPrint;

fn operand(line: Text, op: machine.Op) ?Text {
    const ins = machine.Instruction.parse(std.mem.trim(u8, line, " ")) orelse return null;
    if (ins.op != op or ins.operand != .direct or ins.operand.direct.offset != 0) return null;
    return ins.operand.direct.name;
}

pub const Bytes = struct {
    used: [32]u32 = undefined,
    count: usize = 0,

    pub fn claim(self: *Bytes, image: placement.Image, name: Text, width: u32) bool {
        _ = image.model.resolveObject(.{ .name = name }, width) orelse return false;
        const base = image.labels.get(name) orelse return false;
        if (base < 0x801 or base + width > 0x8000 or self.count + width > self.used.len) return false;
        for (0..width) |j| {
            const addr = base + @as(u32, @intCast(j));
            if (std.mem.indexOfScalar(u32, self.used[0..self.count], addr) != null) return false;
            self.used[self.count] = addr;
            self.count += 1;
        }
        return true;
    }
};

// Recover the source mask producer in the final image. The seed executes
// the full shift. On every backedge the high byte is already zero, so
// LSR low produces exactly the carry, N and Z of LSR high / ROR low.
fn narrowMask(a: std.mem.Allocator, p: ast.Program, text: Text, plan: Plan, high: Text, low: Text, counter: Text, capture: Text, limit: u32) !bool {
    const join = try fmt(a, "{s}masked", .{plan.prefix});
    return std.ascii.indexOfIgnoreCase(text, join) == null and try replayMask(a, p, text, plan, high, low, counter, capture, limit, plan.code);
}

pub fn replayMask(a: std.mem.Allocator, p: ast.Program, text: Text, plan: Plan, high: Text, low: Text, counter: Text, capture: Text, limit: u32, rotated: Text) !bool {
    if (limit > 9) return false;
    const owner = p.findFunction(plan.owner) orelse return false;
    const finite = @import("finite_predicate.zig");
    for (owner.body) |stmt| {
        if (stmt != .for_stmt) continue;
        const loop = stmt.for_stmt;
        if (loop.source != .range or loop.source.range != .int or loop.source.range.int != limit or
            loop.body.len != 2 or loop.body[1] != .if_stmt or loop.body[1].if_stmt.condition != .call) continue;
        const prefix = try fmt(a, "zeropage_loop_mask_{s}_{d}_", .{ plan.owner, loop.id });
        if (!std.mem.eql(u8, high, try fmt(a, "{s}high", .{prefix})) or
            !std.mem.eql(u8, low, try fmt(a, "{s}low", .{prefix}))) continue;
        const helper = p.findFunction(loop.body[1].if_stmt.condition.call.target) orelse return false;
        const predicate = try finite.plan(a, p, helper, @intCast(limit)) orelse return false;
        var names: [3]Text = undefined;
        for (helper.params, 0..) |param, i| names[i] = try fmt(a, "{s}_{s}", .{ helper.name, param.name });
        const setup = try @import("loop_predicate_masks.zig").setupForProof(a, predicate, names[0..helper.params.len], prefix, .{ low, high });
        // Verify the preceding zero in A, both counter bytes and the
        // precise setup through the already validated loop entry.
        const head = try fmt(a, "    lda #0\n    sta {0s}\n    sta {0s}+1\n; invariant loop capture high owner={1s} source={2s} counter={0s} count={3d} width=2 high=1 dead_zero=1 padding=2\n    sta {2s}+1\n; zeropage_loop_begin id={4d} count={3d}\n; loop predicate mask owner={1s} callee={5s} count={3d} words=1\n", .{ counter, plan.owner, capture, limit, loop.id, helper.name });
        const region = try std.mem.concat(a, u8, &.{ head, setup, plan.replacement });
        const start = std.mem.indexOf(u8, text, region) orelse return false;
        // An external jump into the original header, including the seed
        // path, could skip the mask initializer. The exit is shared.
        const body = region[0 .. std.mem.lastIndexOfScalar(u8, region, '\n') orelse return false];
        const layout = @import("branch_layout.zig");
        for ([_]Text{ text[0..start], text[start + region.len ..] }) |outside| {
            var it = std.mem.splitScalar(u8, outside, '\n');
            while (it.next()) |line| {
                const inst = machine.Instruction.parse(line) orelse continue;
                if (inst.op != .jmp and inst.op != .jsr and !layout.conditional(inst.op)) continue;
                if (inst.operand != .direct) continue;
                const target = try fmt(a, "\n{s}:\n", .{inst.operand.direct.name});
                if (std.mem.indexOf(u8, body, target) != null) return false;
            }
        }
        // All references to the setup's labels and its private mask
        // belong to the producer, its scratch declarations and two bodies.
        const storage = try fmt(a, "{s}:\n    .byte 0\n{s}:\n    .byte 0\n", .{ low, high });
        if (std.mem.count(u8, text, storage) != 1) return false;
        const expected = std.mem.count(u8, region, prefix) + std.mem.count(u8, storage, prefix) + std.mem.count(u8, rotated, prefix);
        if (std.mem.count(u8, text, prefix) != expected) return false;
        return true;
    }
    return false;
}

// Only after display_placement.indirect has proved the closed application's
// address origins and occupancy. Plan.code comes from the inliner, before
// placement. Never infer a loop from a user label or a partial suffix.
pub fn rewrite(a: std.mem.Allocator, p: ast.Program, text: Text, index: u32, plan: Plan) !?Text {
    const prefix = plan.prefix;
    const sections = try fmt(a, "; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=compiler:rotate_{s} kind=code lifetime=static address=near\n", .{plan.owner});
    const before = try std.mem.concat(a, u8, &.{ "    jmp zeropage_resume_init\n    .fill 32,0\n", sections, plan.code });
    if (std.mem.count(u8, text, before) != 1 or std.mem.count(u8, text, plan.replacement) != 1) return null;
    const image = try placement.Image.scan(a, p, text, index) orelse return null;
    const rotate = try fmt(a, "{s}rotate", .{prefix});
    const pc = image.labels.get(rotate) orelse return null;
    if (pc & 255 != 0 or !placement.unobserved(image, pc - 32, pc + plan.width)) return null;
    const label = try fmt(a, "{s}:", .{rotate});
    const first = for (image.lines, 0..) |line, i| {
        if (std.mem.eql(u8, line, label)) break i;
    } else return null;
    if (first + 50 >= image.lines.len or std.mem.count(u8, plan.code, "\n") != 50) return null;
    // Fixed parts of the producer's layout. The body from the leaf
    // parameter store through the arm join is copied verbatim.
    const lines = image.lines[first..][0..50];
    // The two seed jumps in the unchanged replacement are the only
    // external entries. Reject extra references even to internal labels.
    for ([_]Text{ "rotate", "high", "binary", "set", "next" }, [_]usize{ 2, 2, 3, 2, 2 }) |suffix, count| {
        if (std.mem.count(u8, text, try fmt(a, "{s}{s}", .{ prefix, suffix })) != count) return null;
    }
    // Retargeting an absolute JMP also changes its encoded operand
    // outside the gap. An indexed load could observe those bytes.
    const entry = try fmt(a, "    jmp {s}binary", .{prefix});
    var entries: usize = 0;
    for (image.lines, 0..) |line, i| {
        if (!std.mem.eql(u8, line, entry)) continue;
        if (!placement.unobserved(image, image.pc[i] + 1, image.pc[i + 1])) return null;
        entries += 1;
    }
    if (entries != 2) return null;
    const capture = operand(lines[1], .sta) orelse return null;
    const formal = operand(lines[2], .sta) orelse return null;
    const state = operand(lines[5], .adc) orelse return null;
    const output = operand(lines[12], .sta) orelse return null;
    const scratch = operand(lines[14], .sty) orelse return null;
    const counter = operand(lines[45], .inc) orelse return null;
    const stride = machine.Instruction.parse(std.mem.trim(u8, lines[4], " ")) orelse return null;
    if (stride.op != .lda or stride.operand != .indexed or stride.operand.indexed.base.offset != 0 or !std.mem.endsWith(u8, lines[4], ",y")) return null;
    const compare = machine.Instruction.parse(std.mem.trim(u8, lines[47], " ")) orelse return null;
    if (compare.op != .cmp or compare.operand != .immediate) return null;
    const count_limit = machine.integer(compare.operand.immediate) orelse return null;
    if (count_limit < 4 or count_limit > 32) return null;
    if (!std.mem.eql(u8, lines[13], try fmt(a, "    stx {s}+1", .{output}))) return null;
    var bytes: Bytes = .{};
    for ([_]Text{ capture, formal, scratch, operand(lines[15], .sty) orelse return null, counter, operand(lines[16], .lsr) orelse return null, operand(lines[17], .ror) orelse return null }) |name| {
        if (!bytes.claim(image, name, 1)) return null;
    }
    if (!bytes.claim(image, state, 2) or !bytes.claim(image, output, 2) or !bytes.claim(image, stride.operand.indexed.base.name, count_limit)) return null;
    for ([_]usize{ 24, 30, 36, 42 }) |i| {
        const load = machine.Instruction.parse(std.mem.trim(u8, lines[i], " ")) orelse return null;
        if (load.operand != .immediate and !bytes.claim(image, operand(lines[i], .lda) orelse return null, 1)) return null;
    }
    var buf: std.Io.Writer.Allocating = .init(a);
    const w = &buf.writer;
    // Use 31 bytes immediately before the aligned loop. CPY sets C,
    // LDY #0 restores Z/N, and no exit instruction changes V or X.
    try w.writeAll("    jmp zeropage_resume_init\n    .fill 1,0\n");
    try w.writeAll(sections);
    try w.print("{s}exit:\n    dey\n    sty {s}\n    sty {s}\n    sty {s}\n", .{ prefix, capture, formal, scratch });
    try w.print("    stx {s}+1\n    stx {s}+1\n    lda zeropage_ptr_tmp\n    sta {s}\n    sta {s}\n    lda #{d}\n    ldy #0\n{s}\n", .{ state, output, state, output, count_limit, lines[49] });
    const narrow = try narrowMask(a, p, text, plan, operand(lines[16], .lsr).?, operand(lines[17], .ror).?, counter, capture, count_limit);
    try w.writeAll(try emitBody(a, plan, if (narrow) .narrow else .wide) orelse return null);
    const edited = try std.mem.replaceOwned(u8, a, text, before, buf.written());
    const final = try placement.Image.scan(a, p, edited, index) orelse return null;
    if (final.labels.count() != image.labels.count() + 1 + @as(usize, @intFromBool(narrow)) or final.pc[final.lines.len] != image.pc[image.lines.len] or final.labels.get(rotate) != pc) return null;
    var labels = image.labels.iterator();
    while (labels.next()) |item| {
        const addr = item.value_ptr.*;
        if (addr >= pc and addr < pc + plan.width) continue;
        if (final.labels.get(item.key_ptr.*) != addr) return null;
    }
    return edited;
}

pub const Mode = enum { wide, narrow, screen };

// Reproduce the exact earlier schedule when checking a later candidate.
// All operands come from the real recurrence inliner, including both arms.
pub fn emitBody(a: std.mem.Allocator, plan: Plan, mode: Mode) !?Text {
    const prefix = plan.prefix;
    var lines: [50]Text = undefined;
    var it = std.mem.tokenizeScalar(u8, plan.code, '\n');
    for (&lines) |*line| line.* = it.next() orelse return null;
    if (it.next() != null) return null;
    const low = operand(lines[17], .ror) orelse return null;
    const pixel = operand(lines[15], .sty) orelse return null;
    const counter = operand(lines[45], .inc) orelse return null;
    const compare = machine.Instruction.parse(lines[47]) orelse return null;
    if (compare.op != .cmp or compare.operand != .immediate) return null;
    const count_limit = machine.integer(compare.operand.immediate) orelse return null;
    var buf: std.Io.Writer.Allocating = .init(a);
    const w = &buf.writer;
    // CPY leaves carry clear on every taken backedge. The two arms
    // overwrite only the pointer high byte after caching the low byte.
    try w.print("{s}\n{s}\n    adc zeropage_ptr_tmp\n{s}\n{s}\n{s}\n", .{ lines[0], lines[4], lines[7], lines[8], lines[9] });
    if (mode != .wide) {
        try w.print("{s}\n    lsr {s}\n{s}masked:\n", .{ lines[15], low, prefix });
    } else {
        try w.print("{s}\n", .{lines[11]});
        for (lines[15..18]) |line| try w.print("{s}\n", .{line});
    }
    if (mode == .screen) {
        if (!std.mem.eql(u8, lines[22], "    adc #4") or !std.mem.eql(u8, lines[34], "    adc #3") or
            !std.mem.eql(u8, lines[28], "    adc #216") or !std.mem.eql(u8, lines[40], "    adc #216")) return null;
        try w.print("    sta zeropage_ptr_tmp\n{s}screen:\n    ldy #0\n    stx zeropage_ptr_tmp+1\n{s}\n", .{ prefix, lines[21] });
        // LDA, STA and TXA preserve the branch carry. Add $d8-$04
        // on the clear arm and one less on the set arm.
        for ([_]usize{ 24, 36 }, 0..) |first, arm| {
            try w.print("{s}\n    sta (zeropage_ptr_tmp),y\n    txa\n    adc #{d}\n    sta zeropage_ptr_tmp+1\n{s}\n    sta (zeropage_ptr_tmp),y\n", .{ lines[first], 0xd8 - 4 - arm, lines[first + 6] });
            if (arm == 0) try w.print("{s}\n{s}\n", .{ lines[32], lines[33] });
        }
        try w.print("{s}\n", .{lines[44]});
    } else for (lines[18..45]) |line| try w.print("{s}\n", .{line});
    try w.print("    ldy {s}\n    iny\n    cpy #{d}\n{s}\n    sty {s}\n", .{ pixel, count_limit, lines[48], counter });
    // CPY sets carry on exit. For X in 4..7, SBC #4 restores the
    // offset high with C=1 and V=0, matching CPY after ADC #216 on
    // 0..3. The shared exit restores A/Y/N/Z before the original join.
    if (mode == .screen) try w.writeAll("    txa\n    sbc #4\n    tax\n");
    try w.print("    jmp {s}exit\n", .{prefix});
    if (mode == .wide) {
        try w.writeAll("    .fill 22,0\n");
    } else {
        try w.print("{s}\n", .{lines[11]});
        if (mode == .screen) try w.writeAll("    sta zeropage_ptr_tmp\n    txa\n    clc\n    adc #4\n    tax\n");
        try w.print("{s}\n{s}\n{s}\n    jmp {s}{s}\n    .fill {d},0\n", .{
            lines[15], lines[16], lines[17], prefix, if (mode == .screen) "screen" else "masked", @as(u8, if (mode == .screen) 11 else 13),
        });
    }
    return buf.written();
}
