// Keep the low half of an intermediate word on the hardware stack and
// send arithmetic bytes directly to their private destinations.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const frames = @import("frame_layout.zig");
const Context = @import("loop_register_carry.zig").Context;
const image = @import("word_loop_layout.zig");
const Allocator = std.mem.Allocator;
const Inst = machine.Instruction;
const Line = layout.Line;
const Text = []const u8;

fn eq(a: Text, b: Text) bool {
    return std.mem.eql(u8, a, b);
}

// Each instruction must be inside a single straight-line packet. Even
// non-emitting annotations may record a source consumer or an entry.
fn contiguous(ns: []const Line) bool {
    for (ns, 0..) |n, i| {
        if (n.runtime or n.zone != .code or n.scope != ns[0].scope or n.index != ns[0].index + i) return false;
    }
    return true;
}

fn literalMath(n: Line) ?machine.Op {
    const inst = Inst.parse(n.text) orelse return null;
    if (inst.op != .adc and inst.op != .sbc) return null;
    if (inst.operand != .immediate or (machine.integer(inst.operand.immediate) orelse return null) > 255) return null;
    return inst.op;
}

// The earlier PHA owns the top byte. PLA/PHA restores that same byte,
// TAX/TXA preserves A and the next LDX overwrites X and both NZ flags.
fn alreadyPushed(ns: []const Line) bool {
    if (ns.len < 9 or !contiguous(ns[0..9]) or !eq(ns[0].text, "pha") or !eq(ns[1].text, "txa")) return false;
    const math = Inst.parse(ns[2].text) orelse return false;
    if (math.op != .adc and math.op != .sbc) return false;
    for (ns[3..8], [_]Text{ "tax", "pla", "pha", "txa", "pha" }) |line, expected|
        if (!eq(line.text, expected)) return false;
    const load = Inst.parse(ns[8].text) orelse return false;
    if (load.op != .ldx) return false;
    if (layout.literalIndex(ns[8].text)) |operand| return operand.register == machine.y;
    return load.operand == .direct or load.operand == .immediate or load.operand == .address;
}

// Only an immediate high operand may follow the hoisted low store.
// Neither STA nor TXA changes carry. PLA/TAX then kill A, X and NZ.
fn staticScratch(ctx: Context, ns: []const Line) bool {
    if (ns.len < 10 or !contiguous(ns[0..10])) return false;
    const op = literalMath(ns[0]) orelse return false;
    if (literalMath(ns[3]) != op or !eq(ns[1].text, "pha") or !eq(ns[2].text, "txa")) return false;
    for (ns[4..10], [_]Text{ "tax", "pla", "sta zeropage_math_tmp", "stx zeropage_math_tmp+1", "pla", "tax" }) |line, expected|
        if (!eq(line.text, expected)) return false;
    const cell = ctx.model.resolveObject(.{ .name = "zeropage_math_tmp" }, 2) orelse return false;
    const f = ctx.model.frames.items[cell.frame];
    return eq(f.owner, "compiler:scratch") and f.lower >= 0x200 and f.upper <= 0xa000;
}

// Prove Y still holds FP low on this path. Numeric indexed operands are
// deliberately opaque in the general effects model, so whitelist only
// loads and arithmetic using Y. No intervening store may change FP.
fn holdsIndex(ns: []const Line, i: usize) bool {
    var j = i;
    while (j > 0) {
        j -= 1;
        if (!contiguous(ns[j..][0..2])) return false;
        if (eq(ns[j].text, "ldy zeropage_stack_fp")) return true;
        const inst = Inst.parse(ns[j].text) orelse return false;
        switch (inst.op) {
            .lda, .ldx, .adc, .sbc, .pha, .pla, .tax, .txa, .clc, .sec => {},
            else => return false,
        }
    }
    return false;
}

fn indexedScratch(a: Allocator, p: ast.Program, ctx: Context, i: usize) !bool {
    const stack = ctx.stack orelse return false;
    const all = ctx.graph.nodes.items;
    const ns = all[i..];
    if (ns.len < 12 or !contiguous(ns[0..12])) return false;
    const op = literalMath(ns[0]) orelse return false;
    if (literalMath(ns[3]) != op or !eq(ns[1].text, "tay") or !eq(ns[2].text, "txa") or
        !eq(ns[4].text, "tax") or !eq(ns[5].text, "tya") or !eq(ns[6].text, "ldy zeropage_stack_fp") or
        !eq(ns[8].text, "txa") or !eq(ns[10].text, "pla") or !eq(ns[11].text, "tax") or !holdsIndex(all, i)) return false;
    const owner = for (stack.code) |f| {
        if (f.first < ns[0].index and ns[11].index < f.end) break f.name;
    } else return false;
    if (frames.effectivePolicy(p, owner) != .stack) return false;
    const frame = try frames.planFunction(a, p, p.findFunction(owner) orelse return false, .stack);
    const slot = frame.findSlot("zeropage_math_tmp") orelse return false;
    if (slot.kind != .compiler_scratch or slot.size != 2) return false;
    const fp = stack.proof.frame_pointer_bounds[ns[0].index];
    if (fp != .known or fp.known.minimum < stack.domain.start or
        @as(u32, fp.known.maximum) + frame.byte_size > stack.domain.end) return false;
    const page = fp.known.minimum & 0xff00;
    for ([_]usize{ 7, 9 }, 0..) |k, byte| {
        const addr = layout.literalIndex(ns[k].text) orelse return false;
        const offset = @as(u32, slot.offset) + byte;
        const bounds = stack.proof.access_bounds[ns[k].index];
        if (!std.mem.startsWith(u8, ns[k].text, "sta ") or addr.register != machine.y or addr.address != page + offset or
            !std.meta.eql(fp, stack.proof.frame_pointer_bounds[ns[k].index]) or bounds != .known or
            bounds.known.minimum != fp.known.minimum + offset or bounds.known.maximum != fp.known.maximum + offset or
            bounds.known.maximum & 0xff00 != page) return false;
    }
    return true;
}

pub fn rewrite(allocator: Allocator, p: ast.Program, text: Text) !?[]u8 {
    if (std.mem.indexOf(u8, text, "    tax\n    pla\n    pha\n    txa\n") == null and
        std.mem.indexOf(u8, text, "    stx zeropage_math_tmp+1\n    pla\n    tax\n") == null and
        std.mem.indexOf(u8, text, "    tya\n    ldy zeropage_stack_fp\n    sta ") == null) return null;
    if (!image.privateProgram(p)) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try Context.buildForMode(a, p, text, true) orelse return null;
    if (!image.movable(ctx)) return null;
    const ns = ctx.graph.nodes.items;
    const lines = ctx.graph.raw.items;
    const original = try a.alloc(usize, lines.len);
    var out: std.Io.Writer.Allocating = .init(a);
    var count: usize = 0;
    var pos: usize = 0;
    var i: usize = 0;
    while (pos < lines.len) {
        while (i < ns.len and ns[i].index < pos) i += 1;
        var take: []const usize = &.{0};
        var consumed: usize = 1;
        var high: ?usize = null;
        if (i < ns.len and ns[i].index == pos) {
            if (alreadyPushed(ns[i..])) {
                take = &.{ 0, 1, 2, 7 };
                consumed = 8;
            } else if (staticScratch(ctx, ns[i..])) {
                take = &.{ 0, 6, 2, 3, 7 };
                high = 7;
                consumed = 8;
            } else if (try indexedScratch(a, p, ctx, i)) {
                take = &.{ 0, 7, 2, 3, 9 };
                consumed = 10;
            }
        }
        for (take) |offset| {
            original[count] = pos + offset;
            if (count != 0) try out.writer.writeByte('\n');
            count += 1;
            try out.writer.writeAll(if (offset == high) "    sta zeropage_math_tmp+1" else lines[pos + offset]);
        }
        pos += consumed;
    }
    if (count == lines.len) return null;
    const result = try image.verifyShortening(a, p, ctx, out.written(), original[0..count]) orelse return null;
    return try allocator.dupe(u8, result.text);
}
