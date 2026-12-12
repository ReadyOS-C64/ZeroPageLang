// Specialize the first iteration after rotation. This consumes only the
// closed, compacted image from private_placement. The binary backedge
// stays inside the rotated code. The old header remains a decimal loop.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const Image = @import("constant_placement.zig").Image;
const Plan = @import("rotated_loop.zig").Plan;
const publication = @import("rotate_publication.zig");
const loops = @import("loop_invariants.zig");
const Text = []const u8;
const Allocator = std.mem.Allocator;
const fmt = std.fmt.allocPrint;
const Inst = machine.Instruction;

fn same(x: Text, y: Text) bool {
    return std.mem.eql(u8, x, y);
}
fn direct(line: Text, op: machine.Op) ?Text {
    const ins = Inst.parse(line) orelse return null;
    if (ins.op != op or ins.operand != .direct or ins.operand.direct.offset != 0) return null;
    return ins.operand.direct.name;
}
fn unique(lines: []const Text, t: Text) ?usize {
    var result: ?usize = null;
    for (lines, 0..) |raw, i| if (same(raw, t)) {
        if (result != null) return null;
        result = i;
    };
    return result;
}

// Only direct reads of the leaf's own parameters or immediates. The
// caller's X is live throughout. No access to the early publications.
fn preserves(im: Image, f: loops.Function, params: [2]Text) bool {
    var last: ?machine.Op = null;
    for (im.lines[f.first..f.end]) |raw| {
        const t = std.mem.trim(u8, raw, " \t");
        if (t.len == 0 or layout.label(t) != null) continue;
        if (t[0] == ';') {
            if (std.mem.indexOf(u8, t, "register=") != null or std.mem.startsWith(u8, t, "; inline asm")) return false;
            continue;
        }
        const op = Inst.parse(t) orelse return false;
        last = op.op;
        if (layout.conditional(op.op)) {
            const dst = im.labels.get(direct(t, op.op) orelse return false) orelse return false;
            if (dst < im.pc[f.first] or dst >= im.pc[f.end]) return false;
        } else switch (op.op) {
            .lda, .cmp => {
                if (op.operand == .immediate) continue;
                const name = direct(t, op.op) orelse return false;
                if (!same(name, params[0]) and !same(name, params[1])) return false;
            },
            .nop, .rts => {},
            else => return false,
        }
    }
    return last == .rts;
}

pub fn emit(a: Allocator, p: ast.Program, im: Image, text: Text, plan: Plan) !?Text {
    if (!@import("word_loop_layout.zig").privateProgram(p) or p.zeropage_options.stack != null or p.zeropage_options.abi.functions.len != 0) return null;
    const lines = im.lines;
    const leaf = unique(lines, "zeropage_forward_leaf:") orelse return null;
    const staged = unique(lines, "zeropage_forward_staged:") orelse return null;
    if (leaf < 11 or leaf + 14 >= staged or staged + 5 >= lines.len) return null;
    const first = leaf - 10;
    const load = lines[first .. leaf + 14];
    const base = direct(load[0], .sta) orelse return null;
    const cell = direct(load[2], .lda) orelse return null;
    const selected = direct(load[5], .lda) orelse return null;
    const color = direct(load[11], .jsr) orelse return null;
    const chosen = direct(load[12], .sta) orelse return null;
    const params = [2]Text{ direct(load[4], .sta) orelse return null, direct(load[7], .sta) orelse return null };
    const seed = direct(load[15], .sta) orelse return null;
    const arg0 = direct(load[20], .sta) orelse return null;
    const arg1 = direct(load[22], .sta) orelse return null;
    const high = try fmt(a, "    stx {s}+1", .{base});
    if (direct(lines[first - 1], .jsr) == null or !same(load[1], high) or
        !same(load[3], "    sta zeropage_call_arg_0") or !same(load[6], "    sta zeropage_call_arg_1") or
        !same(load[8], "    jmp zeropage_forward_leaf") or !same(load[9], "    .fill 3,0") or
        !std.mem.startsWith(u8, load[13], "; loop invariant formal ") or !std.mem.startsWith(u8, load[18], "; loop invariant byte formals ") or
        !same(load[14], try fmt(a, "    lda {s}", .{base})) or !same(load[16], try fmt(a, "    lda {s}+1", .{base})) or
        !same(load[17], try fmt(a, "    sta {s}+1", .{seed})) or !same(load[19], load[2]) or !same(load[21], load[5]) or
        !same(load[23], "    jmp zeropage_forward_staged") or !same(lines[staged + 1], try fmt(a, "    ldx {s}+1", .{base})) or
        !same(lines[staged + 2], "    stx zeropage_call_arg_0+1") or !same(lines[staged + 3], "    lda #0")) return null;
    const fs = (try loops.collectFunctions(a, im.lines)).items;
    const f = for (fs) |item| {
        if (same(item.name, color)) break item;
    } else return null;
    if (!preserves(im, f, params)) return null;

    // Bind the original producer, the exact bounded mask setup, and the
    // exit stores which kill the skipped first-iteration publications.
    var ops: [50]Text = undefined;
    var iter = std.mem.tokenizeScalar(u8, plan.code, '\n');
    for (&ops) |*op| op.* = iter.next() orelse return null;
    const counter = direct(ops[45], .inc) orelse return null;
    const capture = direct(ops[1], .sta) orelse return null;
    const formal = direct(ops[2], .sta) orelse return null;
    const cache = direct(ops[5], .adc) orelse return null;
    const result = direct(ops[12], .sta) orelse return null;
    const index = direct(ops[15], .sty) orelse return null;
    const low_mask = direct(ops[17], .ror) orelse return null;
    const high_mask = direct(ops[16], .lsr) orelse return null;
    const cmp = Inst.parse(ops[47]) orelse return null;
    if (cmp.op != .cmp or cmp.operand != .immediate) return null;
    const limit = machine.integer(cmp.operand.immediate) orelse return null;
    if (limit < 4 or limit > 9) return null;
    if (!same(lines[staged + 4], try fmt(a, "    sta {s}", .{counter}))) return null;
    var bytes = publication.Bytes{};
    for ([_]Text{ base, seed, cache, result, capture, counter, "zeropage_call_arg_0" }) |name| if (!bytes.claim(im, name, 2)) return null;
    for ([_]Text{ cell, selected, chosen, params[0], params[1], arg0, arg1, formal, index, low_mask, high_mask, "zeropage_call_arg_1", "zeropage_call_arg_2" }) |name| if (!bytes.claim(im, name, 1)) return null;
    const prefix = plan.prefix;
    const top = layout.label(std.mem.sliceTo(plan.replacement, '\n')) orelse return null;
    const header = unique(lines, try fmt(a, "{s}:", .{top})) orelse return null;
    const entry = unique(lines, try fmt(a, "{s}entry:", .{prefix})) orelse return null;
    const decimal = unique(lines, try fmt(a, "{s}decimal:", .{prefix})) orelse return null;
    const done = unique(lines, try fmt(a, "{s}exit:", .{prefix})) orelse return null;
    if (staged + 5 >= header or header >= entry or entry + 5 >= decimal or decimal + 3 >= lines.len or done + 12 >= lines.len) return null;
    const rotated = try publication.emitBody(a, plan, .screen) orelse return null;
    if (!try publication.replayMask(a, p, text, plan, high_mask, low_mask, counter, capture, limit, rotated)) return null;
    if (std.mem.count(u8, text, rotated) != 1 or !same(ops[14], "    sty zeropage_call_arg_2")) return null;
    const exit = try fmt(a, "{s}exit:\n    dey\n    sty {s}\n    sty {s}\n    sty zeropage_call_arg_2\n    stx {s}+1\n    stx {s}+1\n    lda zeropage_ptr_tmp\n    sta {s}\n    sta {s}\n    lda #{d}\n    ldy #0\n{s}", .{ prefix, capture, formal, cache, result, cache, result, limit, ops[49] });
    if (!same(exit, try std.mem.join(a, "\n", lines[done .. done + 13]))) return null;
    const dispatch = try fmt(a, "    lda #153\n    adc #1\n    bcs {s}decimal\n    ldy {s}\n    beq {s}seed", .{ prefix, formal, prefix });
    if (!same(dispatch, try std.mem.join(a, "\n", lines[entry + 1 .. entry + 6]))) return null;
    const original = try fmt(a, "{s}seed:\n    ldx {s}+1\n    lda {s}\n    sta {s}\n    stx {s}+1\n    jmp {s}binary", .{ prefix, seed, seed, cache, cache, prefix });
    if (!same(original, try std.mem.join(a, "\n", lines[decimal - 6 .. decimal])) or !same(lines[decimal + 1], "    lda #16")) return null;
    // Only the decimal path can revisit the old header. The original
    // dispatch tests D on each visit. Require the cold helper to be a
    // local leaf preserving D, even when called with decimal mode set.
    const cold = direct(lines[decimal + 3], .jsr) orelse return null;
    const helper = for (fs) |item| {
        if (same(item.name, cold)) break item;
    } else return null;
    if (im.labels.get(cold) != im.pc[helper.first]) return null;
    var last: ?machine.Op = null;
    for (lines[helper.first..helper.end]) |line| {
        const op = Inst.parse(line) orelse continue;
        last = op.op;
        if (op.op == .jsr or op.op == .plp or op.op == .rti or op.op == .sed or op.op == .cld or op.effects().writes & machine.d != 0) return null;
        if (layout.conditional(op.op) or op.op == .jmp) {
            const target = im.labels.get(direct(line, op.op) orelse return null) orelse return null;
            if (target < im.pc[helper.first] or target >= im.pc[helper.end]) return null;
        }
    }
    if (last != .rts) return null;
    // No jump into either packet, the counter initializer or the body.
    // The only header backedge follows the decimal increment.
    const back = unique(lines, try fmt(a, "    jmp {s}", .{top})) orelse return null;
    if (back <= decimal or !same(lines[back - 1], ops[45])) return null;
    for (lines, 0..) |line, i| {
        const op = Inst.parse(line) orelse continue;
        if (!layout.conditional(op.op) and op.op != .jsr and op.op != .jmp) continue;
        if (same(line, "    jsr $ffe4")) continue;
        const to = im.labels.get(direct(line, op.op) orelse return null) orelse return null;
        if (to >= im.pc[first] and to < im.pc[leaf + 14] and i != first + 8) return null;
        if (to < im.pc[staged] or to >= im.pc[decimal]) continue;
        if (to == im.pc[staged] and i == leaf + 13) continue;
        if (i > staged and i < header and to >= im.pc[staged + 5] and to <= im.pc[header]) continue;
        if (i == back and to == im.pc[header]) continue;
        if (i >= header and i < decimal and to >= im.pc[header] and to < im.pc[decimal]) continue;
        return null;
    }
    var buf: std.Io.Writer.Allocating = .init(a);
    const w = &buf.writer;
    for (lines[0..first]) |raw| try w.print("{s}\n", .{raw});
    for ([_]usize{ 0, 15, 1 }) |j| try w.print("{s}\n", .{load[j]});
    try w.print("    stx {s}+1\n", .{seed});
    for ([_]usize{ 2, 3, 4, 20, 5, 6, 7, 22, 10, 11, 12, 13, 18, 23 }) |j| try w.print("{s}\n", .{load[j]});

    for (lines[leaf + 14 .. header], leaf + 14..) |raw, i| if (i != staged + 1) try w.print("{s}\n", .{raw});
    // The old CMP always cleared C for a live iteration. ADC detects D
    // without changing it. Re-run the original arithmetic on the cold
    // path so C and V agree even at the private helper's entry.
    try w.print("    clc\n    lda #153\n    adc #1\n    bcs {s}\n    ldy #0\n    ldx {s}+1\n    lda {s}\n    jmp {s}binary\n", .{ top, seed, seed, prefix });
    for (lines[header .. entry + 3]) |raw| try w.print("{s}\n", .{raw});
    try w.writeAll(try std.mem.join(a, "\n", lines[decimal..]));
    return buf.written();
}
