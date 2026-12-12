const std = @import("std");
const ast = @import("../../ast.zig");
const layout = @import("branch_layout.zig");
const machine = @import("instruction.zig");
const storage = @import("storage_model.zig");
const literal_io = @import("literal_pointer_io.zig");
const word_multiply = @import("word_multiply.zig");
const image = @import("unreachable_code.zig");

const prefix = "zeropage_affine_reduce_";
const group_prefix = "zeropage_affine_group_";
const capture = "zeropage_mul_lhs";

fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}

fn identifier(expr: ast.Expr) ?[]const u8 {
    return if (expr == .value and expr.value == .ident) expr.value.ident else null;
}

fn integer(expr: ast.Expr) ?u16 {
    return if (expr == .value and expr.value == .int) expr.value.int else null;
}

const Shape = struct {
    index: []const u8,
    total: []const u8,
    count: []const u8,
    seed: []const u8,
    factor: u16,
    bias: u16,
    grouped: bool,
    addition_chain: bool = false,
    temporary: ?[]const u8 = null,
    doublings: u4 = 0,
};

fn indexOffset(expr: ast.Expr, name: []const u8, offset: u16) bool {
    if (offset == 0) return same(identifier(expr) orelse return false, name);
    return expr == .add and same(identifier(expr.add.lhs.*) orelse return false, name) and integer(expr.add.rhs.*) == offset;
}

const Term = struct { factor: u16, bias: u16, addition_chain: bool = false };

// Recognize the original left-associated word expression, never a synthetic
// multiplication AST. A small finite chain gives an exact native packet below.
fn indexAdditions(expr: ast.Expr, index: []const u8, remaining: u16) ?u16 {
    if (remaining == 0) return null;
    if (same(identifier(expr) orelse "", index)) return 1;
    if (expr != .add or !same(identifier(expr.add.rhs.*) orelse "", index)) return null;
    const count = indexAdditions(expr.add.lhs.*, index, remaining - 1) orelse return null;
    return if (count < 16) count + 1 else null;
}

fn sourceTerm(expr: ast.Expr, index: []const u8, offset: u16) ?Term {
    if (expr != .add) return null;
    if (offset == 0) if (indexAdditions(expr.add.lhs.*, index, 16)) |factor| {
        if (factor < 2) return null;
        return .{ .factor = factor, .bias = integer(expr.add.rhs.*) orelse return null, .addition_chain = true };
    };
    if (expr.add.lhs.* != .mul) return null;
    const mul = expr.add.lhs.mul;
    const factor = if (integer(mul.rhs.*)) |right| blk: {
        if (!indexOffset(mul.lhs.*, index, offset)) return null;
        break :blk right;
    } else blk: {
        if (!indexOffset(mul.rhs.*, index, offset)) return null;
        break :blk integer(mul.lhs.*) orelse return null;
    };
    if (factor < 2) return null;
    return .{ .factor = factor, .bias = integer(expr.add.rhs.*) orelse return null };
}

fn sourceShape(function: ast.Function) ?Shape {
    if (function.exported or function.return_type != .u16 or function.params.len != 2 or function.body.len < 4) return null;
    const init_index, const init_total, const stmt = function.body[0..3].*;
    const result = function.body[function.body.len - 1];
    if (init_index != .var_decl or init_total != .var_decl or stmt != .while_stmt or result != .return_expr) return null;
    const index = init_index.var_decl;
    const total = init_total.var_decl;
    if (!index.mutable or !total.mutable or index.ty == null or index.ty.? != .u16 or
        total.ty == null or total.ty.? != .u16 or integer(index.init) != 0) return null;
    if (!same(identifier(result.return_expr) orelse return null, total.name)) return null;
    const seed = identifier(total.init) orelse return null;
    const loop = stmt.while_stmt;
    const condition = switch (loop.condition) {
        .lt => loop.condition.lt,
        .lte => loop.condition.lte,
        else => return null,
    };
    const grouped = loop.condition == .lte;
    const terms: u16 = if (grouped) 3 else 1;
    if (!indexOffset(condition.lhs.*, index.name, if (grouped) 3 else 0)) return null;
    const count = identifier(condition.rhs.*) orelse return null;
    for (function.params) |param| {
        if (!(param.ty == .u8 and same(param.name, count)) and !(param.ty == .u16 and same(param.name, seed))) return null;
    }
    // The temporary lives only inside this pure loop body. Require its entire
    // original definition/use chain and an immediate function return: no
    // address escapes, side uses or synthetic multiplication expression.
    if (!grouped and function.body.len == 4 and loop.body.len >= 4 and loop.body.len <= 18 and loop.body[0] == .var_decl) {
        const local = loop.body[0].var_decl;
        if (!local.mutable or local.ty == null or local.ty.? != .u16 or
            !same(identifier(local.init) orelse return null, index.name)) return null;
        for ([_][]const u8{ index.name, total.name, count, seed }) |name| if (same(local.name, name)) return null;
        for (loop.body[1 .. loop.body.len - 2]) |double| {
            if (double != .assign or !same(double.assign.name, local.name) or double.assign.value != .add or
                !same(identifier(double.assign.value.add.lhs.*) orelse return null, local.name) or
                !same(identifier(double.assign.value.add.rhs.*) orelse return null, local.name)) return null;
        }
        const accumulate = loop.body[loop.body.len - 2];
        const advance = loop.body[loop.body.len - 1];
        if (accumulate != .add_assign or !same(accumulate.add_assign.name, total.name) or accumulate.add_assign.value != .add or
            !same(identifier(accumulate.add_assign.value.add.lhs.*) orelse return null, local.name) or
            advance != .add_assign or !same(advance.add_assign.name, index.name) or integer(advance.add_assign.value) != 1) return null;
        const doublings: u4 = @intCast(loop.body.len - 3);
        return .{ .index = index.name, .total = total.name, .count = count, .seed = seed, .factor = @as(u16, 1) << doublings, .bias = integer(accumulate.add_assign.value.add.rhs.*) orelse return null, .grouped = false, .temporary = local.name, .doublings = doublings };
    }
    if (loop.body.len != terms + 1) return null;
    const advance = loop.body[terms];
    if (advance != .add_assign or !same(advance.add_assign.name, index.name) or integer(advance.add_assign.value) != terms) return null;
    var first: Term = undefined;
    for (loop.body[0..terms], 0..) |accumulate, offset| {
        if (accumulate != .add_assign or !same(accumulate.add_assign.name, total.name)) return null;
        const term = sourceTerm(accumulate.add_assign.value, index.name, @intCast(offset)) orelse return null;
        if (grouped and term.addition_chain) return null;
        if (offset == 0) {
            first = term;
        } else if (term.factor != first.factor or term.bias != first.bias) return null;
    }
    return .{ .index = index.name, .total = total.name, .count = count, .seed = seed, .factor = first.factor, .bias = first.bias, .grouped = grouped, .addition_chain = first.addition_chain };
}

const Slots = struct {
    index: []const u8,
    total: []const u8,
    count: []const u8,
    seed: []const u8,
    temporary: ?[]const u8 = null,

    fn resolve(a: std.mem.Allocator, model: storage.Model, function: []const u8, shape: Shape) !?Slots {
        const names = [_][]const u8{ shape.index, shape.total, shape.count, shape.seed };
        const widths = [_]u32{ 2, 2, 1, 2 };
        var slots: [4][]const u8 = undefined;
        var locations: [4]storage.Location = undefined;
        for (names, widths, &slots, &locations, 0..) |name, width, *slot, *location, i| {
            slot.* = try std.fmt.allocPrint(a, "{s}_{s}", .{ function, name });
            location.* = model.resolveObject(.{ .name = slot.* }, width) orelse return null;
            if (!same(model.frames.items[location.frame].owner, function)) return null;
            for (locations[0..i], widths[0..i]) |other, other_width| {
                if (!model.disjoint(location.*, width, other, other_width)) return null;
            }
        }
        var temporary: ?[]const u8 = null;
        if (shape.temporary) |name| {
            const label = try std.fmt.allocPrint(a, "{s}_{s}", .{ function, name });
            const local = model.resolveObject(.{ .name = label }, 2) orelse return null;
            if (!same(model.frames.items[local.frame].owner, function)) return null;
            for (locations, widths) |other, width| if (!model.disjoint(local, 2, other, width)) return null;
            temporary = label;
        }
        return .{ .index = slots[0], .total = slots[1], .count = slots[2], .seed = slots[3], .temporary = temporary };
    }
};

const Cursor = struct {
    lines: []const layout.Line,
    index: usize,
    scope: usize,

    fn next(self: *Cursor) ?[]const u8 {
        if (self.index >= self.lines.len or self.lines[self.index].scope != self.scope) return null;
        defer self.index += 1;
        return self.lines[self.index].text;
    }

    fn exact(self: *Cursor, expected: []const u8) bool {
        return same(self.next() orelse return false, expected);
    }

    fn sequence(self: *Cursor, expected: []const []const u8) bool {
        for (expected) |line| if (!self.exact(line)) return false;
        return true;
    }

    fn literal(self: *Cursor, op: machine.Op, value: u16) bool {
        const instruction = machine.Instruction.parse(self.next() orelse return false) orelse return false;
        return instruction.op == op and instruction.operand == .immediate and machine.integer(instruction.operand.immediate) == value;
    }

    fn direct(self: *Cursor, op: machine.Op, name: []const u8, offset: i32) bool {
        const instruction = machine.Instruction.parse(self.next() orelse return false) orelse return false;
        return instruction.op == op and instruction.operand == .direct and
            instruction.operand.direct.offset == offset and same(instruction.operand.direct.name, name);
    }

    fn label(self: *Cursor) ?[]const u8 {
        return layout.label(self.next() orelse return null);
    }

    fn target(self: *Cursor, op: machine.Op) ?[]const u8 {
        const instruction = machine.Instruction.parse(self.next() orelse return null) orelse return null;
        return if (instruction.op == op and instruction.operand == .direct and instruction.operand.direct.offset == 0)
            instruction.operand.direct.name
        else
            null;
    }
};

const shift_word = &[_][]const u8{ "asl", "pha", "txa", "rol", "tax", "pla" };
const swap = &[_][]const u8{ "pha", "txa" };
const restore = &[_][]const u8{ "tax", "pla" };

fn matchLiteralAdd(c: *Cursor, literal: u16) bool {
    return c.exact("clc") and c.literal(.adc, literal & 255) and c.sequence(swap) and
        c.literal(.adc, literal >> 8) and c.sequence(restore);
}

fn matchProduct(c: *Cursor, index: []const u8, factor: u16, offset: u16, addition_chain: bool) bool {
    if (!c.direct(.ldx, index, 1) or !c.direct(.lda, index, 0)) return false;
    if (offset != 0 and !matchLiteralAdd(c, offset)) return false;
    if (addition_chain) {
        if (offset != 0) return false;
        for (1..factor) |_| if (!c.exact("clc") or !c.direct(.adc, index, 0) or !c.sequence(swap) or
            !c.direct(.adc, index, 1) or !c.sequence(restore)) return false;
        return true;
    }
    if (std.math.isPowerOfTwo(factor)) {
        const shifts = @ctz(factor);
        if (shifts >= 8) {
            for (0..shifts - 8) |_| if (!c.exact("asl")) return false;
            return c.exact("tax") and c.literal(.lda, 0);
        }
        for (0..shifts) |_| if (!c.sequence(shift_word)) return false;
        return true;
    }
    const plan = word_multiply.choose(factor, offset != 0) orelse return false;
    const input = if (offset == 0) index else capture;
    if (offset != 0 and (!c.direct(.sta, input, 0) or !c.direct(.stx, input, 1))) return false;
    var bit = plan.shifts;
    while (bit != 0) {
        bit -= 1;
        if (!c.sequence(shift_word)) return false;
        const mask = @as(u16, 1) << bit;
        if ((plan.adds | plan.subtracts) & mask == 0) continue;
        const subtract = plan.subtracts & mask != 0;
        const op: machine.Op = if (subtract) .sbc else .adc;
        if (!c.exact(if (subtract) "sec" else "clc") or !c.direct(op, input, 0) or
            !c.sequence(swap) or !c.direct(op, input, 1) or !c.sequence(restore)) return false;
    }
    return true;
}

fn matchTemporaryProduct(c: *Cursor, slots: Slots, doublings: u4) bool {
    const local = slots.temporary orelse return false;
    if (!c.direct(.ldx, slots.index, 1) or !c.direct(.lda, slots.index, 0) or
        !c.direct(.sta, local, 0) or !c.direct(.stx, local, 1)) return false;
    for (0..doublings) |_| {
        if (!c.direct(.ldx, local, 1)) return false;
        const low = c.*;
        if (!c.direct(.lda, local, 0)) c.* = low;
        if (!c.exact("clc") or !c.direct(.adc, local, 0) or !c.sequence(swap) or
            !c.direct(.adc, local, 1) or !c.sequence(restore) or
            !c.direct(.sta, local, 0) or !c.direct(.stx, local, 1)) return false;
    }
    if (!c.direct(.ldx, local, 1)) return false;
    const low = c.*;
    if (!c.direct(.lda, local, 0)) c.* = low;
    return true;
}

const Loop = struct {
    first: usize,
    last: usize, // unchanged done label
    top: []const u8,
    compare: []const u8,
    body: []const u8,
    done: []const u8,
    inc_label: ?[]const u8,
};

fn hasSuffix(label: []const u8, stem: []const u8, suffix: []const u8) bool {
    return std.mem.startsWith(u8, label, stem) and same(label[stem.len..], suffix);
}

fn matchLoop(graph: layout.Analysis, function: []const u8, shape: Shape, slots: Slots) ?Loop {
    const entry = graph.target(function) orelse return null;
    const node = graph.nodes.items[entry];
    if (node.zone != .code or node.index == 0 or
        !same(storage.sectionOwner(graph.raw.items[node.index - 1], "code") orelse return null, function)) return null;
    var c: Cursor = .{ .lines = graph.nodes.items, .index = entry + 1, .scope = node.scope };
    if (!c.literal(.ldx, 0) or !c.literal(.lda, 0) or !c.direct(.sta, slots.index, 0) or
        !c.direct(.stx, slots.index, 1) or !c.direct(.ldx, slots.seed, 1) or !c.direct(.lda, slots.seed, 0) or
        !c.direct(.sta, slots.total, 0) or !c.direct(.stx, slots.total, 1)) return null;
    const first = c.index;
    const top = c.label() orelse return null;
    if (!std.mem.startsWith(u8, top, "while_") or !std.mem.endsWith(u8, top, "_top")) return null;
    const stem = top[0 .. top.len - 3];
    if (!c.direct(.ldx, slots.index, 1) or !c.direct(.lda, slots.index, 0) or
        (shape.grouped and !matchLiteralAdd(&c, 3)) or !c.literal(.cpx, 0)) return null;
    const compare = c.target(.bne) orelse return null;
    if (!c.direct(.cmp, slots.count, 0) or !same(c.label() orelse return null, compare)) return null;
    var short_done: ?[]const u8 = null;
    var long_body: ?[]const u8 = null;
    if (shape.grouped) {
        long_body = c.target(.beq) orelse return null;
        if (!same(c.target(.bcc) orelse return null, long_body.?)) return null;
    } else {
        const branch = c;
        short_done = c.target(.bcs);
        if (short_done == null) {
            c = branch;
            long_body = c.target(.bcc) orelse return null;
        }
    }
    const done = short_done orelse (c.target(.jmp) orelse return null);
    const body = c.label() orelse return null;
    if (!hasSuffix(body, stem, "body") or !hasSuffix(done, stem, "done") or
        (long_body != null and !same(long_body.?, body))) return null;
    for (0..@as(usize, if (shape.grouped) 3 else 1)) |offset| {
        const product = if (shape.temporary != null) matchTemporaryProduct(&c, slots, shape.doublings) else matchProduct(&c, slots.index, shape.factor, @intCast(offset), shape.addition_chain);
        if (!product or !matchLiteralAdd(&c, shape.bias) or
            !c.exact("clc") or !c.direct(.adc, slots.total, 0) or !c.direct(.sta, slots.total, 0) or
            !c.exact("txa") or !c.direct(.adc, slots.total, 1) or !c.direct(.sta, slots.total, 1)) return null;
    }

    var inc_label: ?[]const u8 = null;
    const tail = c;
    if (!shape.grouped and c.direct(.inc, slots.index, 0)) {
        const join = c.target(.bne) orelse return null;
        if (!std.mem.startsWith(u8, join, "zeropage_word_increment_") or
            !c.direct(.inc, slots.index, 1) or !same(c.label() orelse return null, join)) return null;
        inc_label = join;
        const before_reload = c;
        if (!c.direct(.lda, slots.index, 0)) c = before_reload;
    } else {
        c = tail;
        if (!c.literal(.ldx, 0) or !c.literal(.lda, if (shape.grouped) 3 else 1) or !c.exact("clc") or !c.direct(.adc, slots.index, 0) or
            !c.direct(.sta, slots.index, 0) or !c.exact("txa") or !c.direct(.adc, slots.index, 1) or
            !c.direct(.sta, slots.index, 1)) return null;
    }
    if (!same(c.target(.jmp) orelse return null, top)) return null;
    const last = c.index;
    if (!same(c.label() orelse return null, done)) return null;
    return .{ .first = first, .last = last, .top = top, .compare = compare, .body = body, .done = done, .inc_label = inc_label };
}

fn isolated(graph: layout.Analysis, loop: Loop) bool {
    for (graph.nodes.items, 0..) |node, i| {
        if (i >= loop.first and i < loop.last) continue;
        for ([_][]const u8{ loop.top, loop.compare, loop.body }) |name| {
            if (layout.tokenPresent(node.text, name)) return false;
        }
        if (loop.inc_label) |name| if (layout.tokenPresent(node.text, name)) return false;
    }
    return true;
}

fn writeTermAdd(w: *std.Io.Writer, loop: Loop, slots: Slots, use_y: bool) !void {
    try w.print("{s}:\n{s}:\n    clc\n", .{ loop.compare, loop.body });
    if (use_y) {
        try w.writeAll("    tya\n");
    } else try w.print("    lda {s}\n", .{slots.index});
    try w.print("    adc {s}\n    sta {s}\n    lda {s}+1\n    adc {s}+1\n    sta {s}+1\n", .{ slots.total, slots.total, slots.index, slots.total, slots.total });
}

fn writeLoop(w: *std.Io.Writer, loop: Loop, shape: Shape, slots: Slots) !void {
    const use_y = shape.factor & 255 != 0;
    try w.print("{s}:\n    ldx {s}\n    txa\n    sec\n    beq {s}\n", .{ loop.top, slots.count, loop.done });
    // Keep the caller's Y in the private low slot until the epilogue
    // publishes the original source index. A zero trip skips the save.
    if (use_y) {
        try w.print("    sty {s}\n    ldy #${x:0>2}\n", .{ slots.index, shape.bias & 255 });
    } else if (shape.bias & 255 != 0) {
        try w.print("    lda #${x:0>2}\n    sta {s}\n", .{ shape.bias & 255, slots.index });
    }
    if (shape.bias >> 8 != 0) try w.print("    lda #${x:0>2}\n    sta {s}+1\n", .{ shape.bias >> 8, slots.index });
    try writeTermAdd(w, loop, slots, use_y);
    try w.print("    dex\n    beq " ++ prefix ++ "{s}\n", .{loop.top});
    if (use_y) {
        try w.print("    tya\n    clc\n    adc #${x:0>2}\n    tay\n", .{shape.factor & 255});
    } else try w.writeAll("    clc\n");
    if (shape.factor >> 8 != 0) {
        try w.print("    lda {s}+1\n    adc #${x:0>2}\n    sta {s}+1\n", .{ slots.index, shape.factor >> 8, slots.index });
    } else try w.print("    bcc {s}\n    inc {s}+1\n", .{ loop.body, slots.index });
    try w.print("    jmp {s}\n", .{loop.body});
    if (loop.inc_label) |name| try w.print("{s}:\n", .{name});
    // The last bias addition used the stack at this depth. Reproduce
    // its pending byte, then restore the counter and the compare flags.
    try w.print(prefix ++ "{s}:\n", .{loop.top});
    if (use_y) {
        try w.print("    tya\n    pha\n    pla\n    ldy {s}\n", .{slots.index});
    } else try w.print("    lda {s}\n    pha\n    pla\n", .{slots.index});
    try w.print("    lda {s}\n    sta {s}\n    stx {s}+1\n    cpx #0\n", .{ slots.count, slots.index, slots.index });
    // INC leaves the last high accumulator ADC's overflow intact.
    if (loop.inc_label == null) try w.writeAll("    clv\n");
}

const closed_prefix = "zeropage_affine_closed_";

// Multiply the byte in A by a compact constant into the original index word.
// X retains that byte during Horner/signed-digit evaluation; Y and hardware
// stack are untouched. All arithmetic is explicitly modulo65536.
fn writeConstantProduct(w: *std.Io.Writer, index: []const u8, factor: u16, label: []const u8, phase: []const u8) !void {
    if (std.math.isPowerOfTwo(factor)) {
        const shifts = @ctz(factor);
        if (shifts >= 8) {
            for (0..shifts - 8) |_| try w.writeAll("    asl\n");
            try w.print("    sta {s}+1\n    lda #0\n    sta {s}\n", .{ index, index });
        } else if (shifts == 1) {
            try w.print("    asl\n    sta {s}\n    lda #0\n    rol\n    sta {s}+1\n", .{ index, index });
        } else {
            try w.print("    sta {s}+1\n", .{index});
            for (0..shifts) |_| try w.writeAll("    asl\n");
            try w.print("    sta {s}\n    lda {s}+1\n", .{ index, index });
            for (0..8 - shifts) |_| try w.writeAll("    lsr\n");
            try w.print("    sta {s}+1\n", .{index});
        }
        return;
    }
    if (factor == 3) {
        // A is a byte: 2*q has at most one high bit; the final low add
        // contributes at most one more. Keep both carries independently.
        try w.print("    sta {s}\n    asl\n    ldx #0\n    bcc " ++ closed_prefix ++ "carry_{s}_{s}\n    inx\n" ++ closed_prefix ++ "carry_{s}_{s}:\n    clc\n    adc {s}\n    sta {s}\n    txa\n    adc #0\n    sta {s}+1\n", .{ index, phase, label, phase, label, index, index, index });
        return;
    }
    try w.print("    ldx #0\n    stx {s}+1\n    sta {s}\n    tax\n", .{ index, index });
    const plan = word_multiply.choose(factor, false).?;
    var bit = plan.shifts;
    while (bit != 0) {
        bit -= 1;
        try w.print("    asl {s}\n    rol {s}+1\n", .{ index, index });
        const mask = @as(u16, 1) << bit;
        if ((plan.adds | plan.subtracts) & mask == 0) continue;
        const subtract = plan.subtracts & mask != 0;
        try w.writeAll("    txa\n");
        if (subtract) try w.writeAll("    eor #255\n");
        try w.print("    {s}\n    adc {s}\n    sta {s}\n    lda {s}+1\n    adc #{d}\n    sta {s}+1\n", .{ if (subtract) "sec" else "clc", index, index, index, @as(u8, if (subtract) 255 else 0), index });
    }
}

fn writeWordBias(w: *std.Io.Writer, index: []const u8, bias: u16) !void {
    try w.print("    lda {s}\n    clc\n    adc #{d}\n    sta {s}\n    lda {s}+1\n    adc #{d}\n    sta {s}+1\n", .{ index, bias & 255, index, index, bias >> 8, index });
}

// With an explicit CLV latch only the last affine term's low spill byte is
// observable. Compute that byte directly instead of reconstructing a word
// whose high byte the original exit immediately overwrites.
fn writeLastLow(w: *std.Io.Writer, index: []const u8, factor: u16, bias: u16) !void {
    const low = factor & 255;
    if (low == 0) {
        try w.print("    lda #{d}\n", .{bias & 255});
        return;
    }
    if (std.math.isPowerOfTwo(low)) {
        for (0..@ctz(low)) |_| try w.writeAll("    asl\n");
    } else {
        const plan = word_multiply.choose(low, false).?;
        try w.print("    sta {s}\n", .{index});
        var bit = plan.shifts;
        while (bit != 0) {
            bit -= 1;
            try w.writeAll("    asl\n");
            const mask = @as(u16, 1) << bit;
            if ((plan.adds | plan.subtracts) & mask != 0) try w.print("    {s}\n    {s} {s}\n", .{ if (plan.subtracts & mask != 0) "sec" else "clc", if (plan.subtracts & mask != 0) "sbc" else "adc", index });
        }
    }
    try w.print("    clc\n    adc #{d}\n", .{bias & 255});
}

// seed+n*b+a*n*(n-1)/2. Factor integer parity BEFORE modular reduction:
// odd n: n*(a*(n/2)+b); even n: (n/2)*(a*(n-1)+2*b).
// No new RAM, narrowed source objects, Y use, division or helper calls.
fn writeClosedLoop(w: *std.Io.Writer, function: []const u8, loop: Loop, shape: Shape, slots: Slots) !void {
    try writeClosedLoopForExit(w, function, loop, shape, slots, false);
}

fn writeClosedLoopForExit(w: *std.Io.Writer, function: []const u8, loop: Loop, shape: Shape, slots: Slots, stack_exit: bool) !void {
    const p = closed_prefix;
    try w.print("{s}:\n    ldx {s}\n    txa\n    sec\n    bne " ++ closed_prefix ++ "init_{s}\n    jmp {s}\n" ++ closed_prefix ++ "init_{s}:\n{s}:\n{s}:\n", .{ loop.top, slots.count, loop.top, loop.done, loop.top, loop.compare, loop.body });
    try w.print("; zeropage_recurrence_values_unavailable owner={s} state={s} counter={s} reason=private_closed_affine_reduction\n", .{ function, slots.total, slots.index });
    try w.print("; zeropage_affine_closed_summary owner={s} counter={s} state={s} count={s} index_factor={d} addend={d}\n", .{ function, slots.index, slots.total, slots.count, shape.factor, shape.bias });
    try w.print("    lsr\n    bcs " ++ p ++ "q_{s}\n    lda {s}\n    sec\n    sbc #1\n" ++ p ++ "q_{s}:\n", .{ loop.top, slots.count, loop.top });
    try writeConstantProduct(w, slots.index, shape.factor, loop.top, "first");
    try w.print("    lda {s}\n    lsr\n    tax\n    bcc " ++ p ++ "even_{s}\n", .{ slots.count, loop.top });
    try writeWordBias(w, slots.index, shape.bias);
    try w.print("    ldx {s}\n    jmp " ++ p ++ "product_{s}\n" ++ p ++ "even_{s}:\n", .{ slots.count, loop.top, loop.top });
    try writeWordBias(w, slots.index, shape.bias *% 2);
    try w.print(p ++ "product_{s}:\n    txa\n    lsr\n    tax\n    bcc " ++ p ++ "skip_{s}\n    lda {s}\n    clc\n    adc {s}\n    sta {s}\n    lda {s}+1\n    adc {s}+1\n    sta {s}+1\n", .{ loop.top, loop.top, slots.total, slots.index, slots.total, slots.total, slots.index, slots.total });
    try w.print(p ++ "skip_{s}:\n    txa\n    beq " ++ p ++ "last_{s}\n    asl {s}\n    rol {s}+1\n    jmp " ++ p ++ "product_{s}\n" ++ p ++ "last_{s}:\n", .{ loop.top, loop.top, slots.index, slots.index, loop.top, loop.top });
    if (stack_exit) {
        // The matched stack latch publishes index+1 in Y and leaves V clear.
        // Its word bridges have no pending hardware spill. The iteration-local
        // temporary has ended; only the full index/total regain RAM values.
        try w.print("    lda {s}\n    sta {s}\n    stx {s}+1\n    ldy {s}\n    cpx #0\n    clv\n", .{ slots.count, slots.index, slots.index, slots.count });
        try w.print("; zeropage_recurrence_values_available owner={s} state={s} counter={s} width=2 source=actual_ram\n", .{ function, slots.total, slots.index });
        return;
    }
    // Reconstruct the final original affine term, including its last actual
    // PHA/PLA byte. Earlier running-term code already kept only this spill.
    if (loop.inc_label != null or shape.factor & 255 != 0) try w.print("    lda {s}\n    sec\n    sbc #1\n", .{slots.count});
    if (loop.inc_label != null) {
        try writeConstantProduct(w, slots.index, shape.factor, loop.top, "last");
        try writeWordBias(w, slots.index, shape.bias);
        try w.print("    lda {s}\n", .{slots.index});
    } else try writeLastLow(w, slots.index, shape.factor, shape.bias);
    if (loop.inc_label) |name| try w.print("{s}:\n", .{name});
    try w.writeAll("    pha\n    pla\n");
    // The inverse word subtraction has the same overflow as the last word
    // addition. Recover V without changing the final sum; restore full index
    // and failed-header A=count/X=0/N=0/Z=1/C=1 afterwards.
    if (loop.inc_label != null) try w.print("    sec\n    lda {s}\n    sbc {s}\n    lda {s}+1\n    sbc {s}+1\n", .{ slots.total, slots.index, slots.total, slots.index });
    if (loop.inc_label != null) try w.writeAll("    ldx #0\n");
    try w.print("    lda {s}\n    sta {s}\n    stx {s}+1\n    cpx #0\n", .{ slots.count, slots.index, slots.index });
    if (loop.inc_label == null) try w.writeAll("    clv\n");
    try w.print("; zeropage_recurrence_values_available owner={s} state={s} counter={s} width=2 source=actual_ram\n", .{ function, slots.total, slots.index });
}

const CaptureStorage = enum { none, resident, zero_page };

fn captureStorage(graph: layout.Analysis, model: storage.Model, slots: Slots, managed: bool) ?CaptureStorage {
    if (model.resolveObject(.{ .name = capture }, 2)) |word| {
        if (!same(model.frames.items[word.frame].owner, "compiler:scratch")) return null;
        for ([_][]const u8{ slots.index, slots.total, slots.count, slots.seed }, [_]u32{ 2, 2, 1, 2 }) |name, width| {
            const slot = model.resolveObject(.{ .name = name }, width) orelse return null;
            if (!model.disjoint(word, 2, slot, width)) return null;
        }
        return .resident;
    }
    if (!managed or graph.target(capture) != null) return null;
    var address: ?u32 = null;
    var claim: ?u32 = null;
    const equate = capture ++ " = address(";
    const marker = "; zeropage_zp_claim label=" ++ capture ++ " addr=";
    for (graph.raw.items) |line| {
        if (std.mem.startsWith(u8, line, equate)) {
            if (address != null or !std.mem.endsWith(u8, line, ")")) return null;
            address = machine.integer(line[equate.len .. line.len - 1]) orelse return null;
        } else if (std.mem.startsWith(u8, line, marker)) {
            const fields = line[marker.len..];
            const split = std.mem.indexOfScalar(u8, fields, ' ') orelse return null;
            if (claim != null or !std.mem.startsWith(u8, fields[split..], " size=2 kind=scratch ")) return null;
            claim = machine.integer(fields[0..split]) orelse return null;
        }
    }
    const physical = address orelse return null;
    if (physical < 2 or physical > 254 or claim != physical) return null;
    return .zero_page;
}

fn writeGroup(w: *std.Io.Writer, loop: Loop, shape: Shape, slots: Slots, captured: CaptureStorage) !void {
    // Sum the three affine terms modulo a word. Each group advances
    // the source index by three, so the group sum advances by 9*factor.
    const initial = (shape.factor +% shape.bias) *% 3;
    const delta = shape.factor *% 9;
    // The memory form can omit initialization of a zero low byte.
    // Keep it when saving and restoring Y would then grow this kernel.
    const use_y = initial & 255 != 0 and delta & 255 != 0;
    try w.print(
        "{s}:\n    ldx {s}\n    cpx #3\n    bcs " ++ group_prefix ++ "init_{s}\n" ++
            "    ldx #0\n    lda #3\n    pha\n    pla\n    clv\n    cmp {s}\n    jmp {s}\n" ++
            group_prefix ++ "init_{s}:\n",
        .{ loop.top, slots.count, loop.top, slots.count, loop.done, loop.top },
    );
    if (use_y) {
        try w.print("    sty {s}\n    ldy #{d}\n", .{ slots.index, initial & 255 });
    } else if (initial & 255 != 0) {
        try w.print("    lda #{d}\n    sta {s}\n", .{ initial & 255, slots.index });
    }
    if (initial >> 8 != 0) try w.print("    lda #{d}\n    sta {s}+1\n", .{ initial >> 8, slots.index });
    try writeTermAdd(w, loop, slots, use_y);
    try w.print("    dex\n    dex\n    dex\n    cpx #3\n    bcc " ++ group_prefix ++ "exit_{s}\n", .{loop.top});
    if (delta & 255 != 0) {
        if (use_y) {
            try w.print("    tya\n    clc\n    adc #{d}\n    tay\n", .{delta & 255});
        } else try w.print("    lda {s}\n    clc\n    adc #{d}\n    sta {s}\n", .{ slots.index, delta & 255, slots.index });
    } else try w.writeAll("    clc\n");
    if (delta >> 8 != 0) {
        try w.print("    lda {s}+1\n    adc #{d}\n    sta {s}+1\n", .{ slots.index, delta >> 8, slots.index });
    } else try w.print("    bcc {s}\n    inc {s}+1\n", .{ loop.body, slots.index });
    try w.print("    jmp {s}\n", .{loop.body});
    // X holds the remainder. Restore the consumed index and the last
    // original captured operand, which was (index before the group)+2.
    try w.print(group_prefix ++ "exit_{s}:\n", .{loop.top});
    if (use_y) try w.print("    ldy {s}\n", .{slots.index});
    try w.writeAll("    txa\n    eor #$ff\n");
    if (captured != .none) {
        // The exit comparison left C clear. In binary mode count plus
        // the complemented remainder gives index-1 and sets C, since
        // an entered group consumed at least three elements.
        try w.print("    adc {s}\n    sta " ++ capture ++ "\n    adc #0\n", .{slots.count});
    } else try w.print("    sec\n    adc {s}\n", .{slots.count});
    try w.print("    sta {s}\n", .{slots.index});
    try w.writeAll("    ldx #0\n");
    if (captured != .none) try w.writeAll("    stx " ++ capture ++ "+1\n");
    try w.print("    stx {s}+1\n", .{slots.index});
    // Both paths reproduce the failed header, including its stack byte
    // and the ninth bit of index+3 when the count is 255.
    try w.print(
        group_prefix ++ "failed_{s}:\n    ldx {s}+1\n    lda {s}\n    clc\n    adc #3\n" ++
            "    pha\n    txa\n    adc #0\n    tax\n    pla\n    cpx #0\n" ++
            "    bne " ++ group_prefix ++ "compared_{s}\n    cmp {s}\n" ++ group_prefix ++ "compared_{s}:\n",
        .{ loop.top, slots.index, slots.index, loop.top, slots.count, loop.top },
    );
}

fn encodedBytes(graph: layout.Analysis, first: usize, last: usize, captured: CaptureStorage) ?usize {
    var bytes = graph.maxBytes(first, last) orelse return null;
    if (captured == .zero_page) {
        for (graph.nodes.items[first..last]) |node| {
            const inst = machine.Instruction.parse(node.text) orelse continue;
            if (inst.operand == .direct and same(inst.operand.direct.name, capture) and
                std.mem.indexOf(u8, node.text, " @w ") == null)
            {
                // The matched capture operations are ordinary byte
                // opcodes with a two-byte zero-page encoding.
                bytes -= 1;
            }
        }
    }
    return bytes;
}

fn shortBranchesFit(graph: layout.Analysis, external_done: []const u8) bool {
    for (graph.nodes.items, 0..) |node, i| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (!layout.conditional(inst.op)) continue;
        if (inst.operand != .direct or inst.operand.direct.offset != 0) return false;
        const name = inst.operand.direct.name;
        const target = graph.target(name) orelse
            (if (same(name, external_done)) graph.nodes.items.len else return false);
        const bytes = if (target > i) graph.maxBytes(i + 1, target) else graph.maxBytes(target, i);
        if ((bytes orelse return false) > @as(usize, if (target > i) 127 else 126)) return false;
    }
    return true;
}

const Edit = struct {
    start: usize,
    end: usize,
    text: []const u8,
    fallback: []const u8,
    closed: bool = false,

    fn lessThan(_: void, first: Edit, second: Edit) bool {
        return first.start < second.start;
    }
};

fn applyEdits(a: std.mem.Allocator, graph: layout.Analysis, edits: []const Edit, prefer_closed: bool) !?[]u8 {
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    var copied: usize = 0;
    for (edits) |edit| {
        if (edit.start < copied) return null;
        for (graph.raw.items[copied..edit.start]) |line| try out.writer.print("{s}\n", .{line});
        try out.writer.writeAll(if (prefer_closed) edit.text else edit.fallback);
        copied = edit.end;
    }
    for (graph.raw.items[copied..], copied..) |line, i| {
        try out.writer.writeAll(line);
        if (i + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

/// Use a countdown and a running term for a closed modular word reduction.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteImpl(a, program, assembly, true);
}

// Inspection of the established fallback through the shared pipeline. No CLI
// switch or production caller disables the closed recipe.
pub fn rewriteRunningTermsForTest(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteImpl(a, program, assembly, false);
}

fn rewriteImpl(a: std.mem.Allocator, program: ast.Program, assembly: []const u8, allow_closed: bool) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.stack != null or
        options.memory.placements.len != 0 or options.abi.default_frame != .static or
        std.ascii.indexOfIgnoreCase(assembly, prefix) != null or
        std.ascii.indexOfIgnoreCase(assembly, closed_prefix) != null or
        std.ascii.indexOfIgnoreCase(assembly, group_prefix) != null) return null;
    // Static ABI roots stay retained and keep all declared cells/interfaces.
    // Only their pure internal loop is eligible under the complete proofs.
    for (options.abi.functions) |policy| if (policy.frame != .static) return null;
    var have_shape = false;
    var new_admission = options.abi.functions.len != 0;
    for (program.functions) |function| {
        if (function.exported and !same(function.name, "main")) return null;
        if (sourceShape(function)) |shape| {
            have_shape = true;
            new_admission = new_admission or shape.addition_chain or shape.temporary != null;
        }
    }
    if (!have_shape) return null;
    // New source/root forms may have different compiler-private register
    // temporaries after later passes. Preserve every explicit CPU/HW observer.
    if (new_admission and try @import("placement_domains.zig").observesPrivateStack(a, program, .{ .start = 0x100, .end = 0x200 })) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    for (graph.nodes.items) |node| {
        if (same(node.text, "sed")) return null;
    }
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collect(assembly);
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const temp = arena.allocator();
    var edits: std.ArrayList(Edit) = .empty;
    for (program.functions) |function| {
        const shape = sourceShape(function) orelse continue;
        const slots = (try Slots.resolve(temp, model, function.name, shape)) orelse continue;
        const loop = matchLoop(graph, function.name, shape, slots) orelse continue;
        if (!isolated(graph, loop)) continue;
        const captured = if (shape.grouped and !std.math.isPowerOfTwo(shape.factor))
            captureStorage(graph, model, slots, options.zero_page.declared) orelse continue
        else
            .none;
        var replacement: std.Io.Writer.Allocating = .init(temp);
        if (shape.grouped) {
            try writeGroup(&replacement.writer, loop, shape, slots, captured);
        } else try writeLoop(&replacement.writer, loop, shape, slots);
        const fragment = try layout.parseForSize(temp, replacement.written());
        const old_bytes = encodedBytes(graph, loop.first, loop.last, captured) orelse continue;
        const new_bytes = encodedBytes(fragment, 0, fragment.nodes.items.len, captured) orelse continue;
        if (!fragment.complete or new_bytes > old_bytes or !shortBranchesFit(fragment, loop.done)) continue;
        const fallback = replacement.written();
        var selected_closed = false;
        if (allow_closed and !shape.grouped and
            (std.math.isPowerOfTwo(shape.factor) or word_multiply.choose(shape.factor, false) != null))
        {
            var candidate: std.Io.Writer.Allocating = .init(temp);
            try writeClosedLoop(&candidate.writer, function.name, loop, shape, slots);
            const proposed = try layout.parseForSize(temp, candidate.written());
            const bytes = encodedBytes(proposed, 0, proposed.nodes.items.len, .none);
            // Bound actual growth against the already compact running-term
            // replacement, not the original expensive multiplication loop.
            if (proposed.complete and bytes != null and bytes.? <= new_bytes + 128 and shortBranchesFit(proposed, loop.done)) {
                replacement = candidate;
                selected_closed = true;
            }
        }
        try edits.append(temp, .{
            .start = graph.nodes.items[loop.first].index,
            .end = graph.nodes.items[loop.last].index,
            .text = replacement.written(),
            .fallback = fallback,
            .closed = selected_closed,
        });
    }
    if (edits.items.len == 0 or !try literal_io.closedImage(a, program, assembly, graph, model)) return null;
    std.mem.sort(Edit, edits.items, {}, Edit.lessThan);
    const preferred = (try applyEdits(a, graph, edits.items, true)) orelse return null;
    errdefer a.free(preferred);
    var have_closed = false;
    for (edits.items) |edit| have_closed = have_closed or edit.closed;
    if (have_closed) {
        // Old running-term edits only shrink. Closed edits may grow: repeat
        // the COMPLETE resident visibility, memory separation and configured
        // image-limit proof against the aggregate new image, not its old end.
        var proposed = try layout.parseForSize(a, preferred);
        defer proposed.deinit(a);
        var new_model = storage.Model.init(a);
        defer new_model.deinit();
        try new_model.collect(preferred);
        const upper = try image.residentLayoutUpperBound(a, preferred);
        if (!proposed.complete or upper == null or upper.? > options.image.address_limit or !try literal_io.closedImage(a, program, preferred, proposed, new_model)) {
            const running = try applyEdits(a, graph, edits.items, false);
            a.free(preferred);
            return running;
        }
    }
    return preferred;
}

const stack_prefix = "zeropage_affine_stack_";
const frames = @import("frame_layout.zig");
const private_stack = @import("private_stack_memory.zig");
const stack_pointers = @import("stack_pointer_proof.zig");

const StackSlots = struct {
    aliases: Slots,
    addresses: [4]u16, // index, total, count, seed
    fp: u16,
    bytes: u16,
};

fn resolveStackSlots(a: std.mem.Allocator, program: ast.Program, function: ast.Function, id: usize, shape: Shape, offset: u16) !?StackSlots {
    const arena = program.zeropage_options.stack.?;
    var plan = try frames.planFunction(a, program, function, .stack);
    defer plan.deinit(a);
    if (@as(u32, offset) + plan.byte_size > arena.size) return null;
    const names = [_][]const u8{ shape.index, shape.total, shape.count, shape.seed };
    const widths = [_]u16{ 2, 2, 1, 2 };
    var addresses: [4]u16 = undefined;
    var aliases: [4][]const u8 = undefined;
    for (names, widths, 0..) |name, width, i| {
        const slot = plan.findSlot(name) orelse return null;
        if (slot.size != width or slot.offset + width > plan.byte_size or
            (i < 2 and slot.kind != .local) or (i >= 2 and slot.kind != .param) or
            (width == 1 and slot.ty != .u8) or (width == 2 and slot.ty != .u16)) return null;
        addresses[i] = @intCast(@as(u32, arena.base) + offset + slot.offset);
        for (addresses[0..i], widths[0..i]) |other, other_width| {
            if (@as(u32, addresses[i]) < @as(u32, other) + other_width and
                @as(u32, other) < @as(u32, addresses[i]) + width) return null;
        }
        aliases[i] = try std.fmt.allocPrint(a, stack_prefix ++ "{d}_{d}", .{ id, i });
    }
    if (shape.temporary) |name| {
        const slot = plan.findSlot(name) orelse return null;
        if (slot.kind != .local or slot.ty != .u16 or slot.size != 2 or slot.offset + 2 > plan.byte_size) return null;
        const address = @as(u32, arena.base) + offset + slot.offset;
        for (addresses, widths) |other, width| {
            if (address < @as(u32, other) + width and @as(u32, other) < address + 2) return null;
        }
    }
    return .{ .aliases = .{ .index = aliases[0], .total = aliases[1], .count = aliases[2], .seed = aliases[3] }, .addresses = addresses, .fp = arena.base + offset, .bytes = plan.byte_size };
}

fn stackAddress(c: *Cursor, op: machine.Op, address: u16) bool {
    const inst = machine.Instruction.parse(c.next() orelse return false) orelse return false;
    return inst.op == op and inst.operand == .address and inst.operand.address == address;
}

fn stackAdd(c: *Cursor, low: u16) bool {
    return c.exact("clc") and stackAddress(c, .adc, low) and c.sequence(&.{ "tay", "txa" }) and
        stackAddress(c, .adc, low + 1) and c.sequence(&.{ "tax", "tya" });
}

fn stackLiteral(c: *Cursor, value: u16) bool {
    if (!c.exact("clc")) return false;
    if (value & 255 != 0) {
        if (!c.literal(.adc, value & 255)) return false;
    } else {
        const before = c.*;
        if (!c.literal(.adc, 0)) c.* = before;
    }
    return c.sequence(&.{ "tay", "txa" }) and c.literal(.adc, value >> 8) and c.sequence(&.{ "tax", "tya" });
}

fn stackLoop(graph: layout.Analysis, function: []const u8, shape: Shape, slots: StackSlots) ?Loop {
    const entry = graph.target(function) orelse return null;
    const node = graph.nodes.items[entry];
    if (node.zone != .code or node.index == 0 or
        !same(storage.sectionOwner(graph.raw.items[node.index - 1], "code") orelse return null, function)) return null;
    const index, const total, const count, const seed = slots.addresses;
    var c: Cursor = .{ .lines = graph.nodes.items, .index = entry + 1, .scope = node.scope };
    if (!c.literal(.ldx, 0)) return null;
    const zero = c;
    if (!c.exact("txa")) {
        c = zero;
        if (!c.literal(.lda, 0)) return null;
    }
    if (!stackAddress(&c, .sta, index) or !stackAddress(&c, .stx, index + 1) or
        !stackAddress(&c, .ldx, seed + 1) or !stackAddress(&c, .lda, seed) or
        !stackAddress(&c, .sta, total) or !stackAddress(&c, .stx, total + 1)) return null;
    const first = c.index;
    const top = c.label() orelse return null;
    if (!std.mem.startsWith(u8, top, "while_") or !std.mem.endsWith(u8, top, "_start")) return null;
    if (!stackAddress(&c, .lda, index + 1) or !c.literal(.cmp, 0)) return null;
    const compare = c.target(.bne) orelse return null;
    if (!stackAddress(&c, .lda, index) or !stackAddress(&c, .cmp, count) or
        !same(c.label() orelse return null, compare)) return null;
    const yes = c.target(.bcc) orelse return null;
    const no = c.label() orelse return null;
    if (!std.mem.startsWith(u8, compare, "stack_cmp_") or !std.mem.endsWith(u8, compare, "_flags") or
        !std.mem.startsWith(u8, no, "stack_cmp_") or !std.mem.endsWith(u8, no, "_false") or !c.exact("sec")) return null;
    const done = c.target(.jmp) orelse return null;
    if (!same(c.label() orelse return null, yes)) return null;
    const join = c.label() orelse return null;
    const body = c.label() orelse return null;
    if (!std.mem.startsWith(u8, yes, "stack_cmp_") or !std.mem.endsWith(u8, yes, "_true") or
        !std.mem.startsWith(u8, join, "stack_cmp_") or !std.mem.endsWith(u8, join, "_done") or
        !std.mem.startsWith(u8, body, "zeropage_stack_cond_") or !std.mem.endsWith(u8, body, "_body") or
        !hasSuffix(done, top[0 .. top.len - 5], "end")) return null;
    if (!stackAddress(&c, .ldx, index + 1) or !stackAddress(&c, .lda, index)) return null;
    if (shape.addition_chain) {
        for (1..shape.factor) |_| if (!stackAdd(&c, index)) return null;
    } else if (shape.temporary != null) {
        for (0..shape.doublings) |_| if (!c.sequence(&.{ "asl", "tay", "txa", "rol", "tax", "tya" })) return null;
    } else return null;
    if (!stackLiteral(&c, shape.bias) or !stackAdd(&c, total) or
        !stackAddress(&c, .sta, total) or !stackAddress(&c, .stx, total + 1) or
        !stackAddress(&c, .ldx, index + 1) or !stackAddress(&c, .lda, index) or !stackLiteral(&c, 1) or
        !stackAddress(&c, .sta, index) or !stackAddress(&c, .stx, index + 1) or
        !same(c.target(.jmp) orelse return null, top)) return null;
    const last = c.index;
    if (!same(c.label() orelse return null, done) or !stackAddress(&c, .ldx, total + 1) or
        !stackAddress(&c, .lda, total) or !c.exact("rts")) return null;
    // Every removed local label must be closed, not merely the selected three.
    for (graph.nodes.items[first..last]) |local| if (layout.label(local.text)) |name| {
        for (graph.nodes.items, 0..) |outside, i| {
            if (i >= first and i < last) continue;
            if (layout.tokenPresent(outside.text, name)) return null;
        }
    };
    return .{ .first = first, .last = last, .top = top, .compare = compare, .body = body, .done = done, .inc_label = null };
}

fn exactStackBound(bound: stack_pointers.PointerBounds, address: u32) bool {
    return bound == .known and bound.known.minimum == address and bound.known.maximum == address;
}

fn stackImage(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !bool {
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete or !try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return false;
    const domain = (try private_stack.prove(a, program, graph.raw.items)) orelse return false;
    const upper = (try image.residentLayoutUpperBound(a, assembly)) orelse return false;
    if (upper > program.zeropage_options.image.address_limit or
        !(upper <= domain.start or program.zeropage_options.image.load_addr >= domain.end)) return false;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    var functions = try @import("loop_invariants.zig").collectFunctions(a, graph.raw.items);
    defer functions.deinit(a);
    const proof = (try stack_pointers.prove(a, graph, &model, domain, functions.items)) orelse return false;
    proof.deinit(a);
    return true;
}

/// Closed stack sums reuse the source matcher and arithmetic recipe. Actual
/// original source contexts AND native FP/SP facts must agree. Full frames,
/// capacity/traps, real entries/calls and all physical-observer guards stay.
pub fn rewriteStack(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (program.zeropage_options.stack == null or
        std.ascii.indexOfIgnoreCase(assembly, stack_prefix) != null or
        std.ascii.indexOfIgnoreCase(assembly, closed_prefix) != null or
        std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    var have_shape = false;
    for (program.functions) |f| if (frames.effectivePolicy(program, f.name) == .stack and f.body.len == 4 and sourceShape(f) != null) {
        have_shape = true;
    };
    if (!have_shape or !try frames.canElideLiteralMathScratch(a, program)) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete or !try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    for (graph.nodes.items) |node| if (machine.Instruction.parse(node.text)) |inst| switch (inst.op) {
        .sed, .cli, .sei, .rti, .txs => return null,
        else => {},
    };
    const domain = (try private_stack.prove(a, program, graph.raw.items)) orelse return null;
    const contexts = try @import("stack_states.zig").knownFrameOffsets(a, program);
    defer a.free(contexts);
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    var functions = try @import("loop_invariants.zig").collectFunctions(a, graph.raw.items);
    defer functions.deinit(a);
    const proof = (try stack_pointers.prove(a, graph, &model, domain, functions.items)) orelse return null;
    defer proof.deinit(a);
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const temp = arena.allocator();
    var edits: std.ArrayList(Edit) = .empty;
    var definitions: std.Io.Writer.Allocating = .init(temp);
    for (program.functions, 0..) |function, id| {
        if (frames.effectivePolicy(program, function.name) != .stack or function.body.len != 4) continue;
        const shape = sourceShape(function) orelse continue;
        if (shape.grouped or (!shape.addition_chain and shape.temporary == null)) continue;
        const offset = contexts[id] orelse continue;
        const slots = (try resolveStackSlots(temp, program, function, id, shape, offset)) orelse continue;
        const entry = graph.target(function.name) orelse continue;
        if (entry + 1 >= graph.nodes.items.len) continue;
        const raw = graph.nodes.items[entry + 1].index;
        if (!exactStackBound(proof.frame_pointer_bounds[raw], slots.fp) or
            !exactStackBound(proof.stack_pointer_bounds[raw], @as(u32, slots.fp) + slots.bytes)) continue;
        const loop = stackLoop(graph, function.name, shape, slots) orelse continue;
        var text: std.Io.Writer.Allocating = .init(temp);
        try text.writer.print("; zeropage_stack_affine_closed_summary owner={s} fp={d} frame_bytes={d} count_width=1 seed_width=2 index_width=2 state_width=2\n", .{ function.name, slots.fp, slots.bytes });
        try writeClosedLoopForExit(&text.writer, function.name, loop, shape, slots.aliases, true);
        const fragment = try layout.parseForSize(temp, text.written());
        const before = graph.maxBytes(loop.first, loop.last) orelse continue;
        const after = fragment.maxBytes(0, fragment.nodes.items.len) orelse continue;
        if (!fragment.complete or after > before + 128 or !shortBranchesFit(fragment, loop.done)) continue;
        // Equates belong outside code sections. They allocate no target RAM
        // and keep the shared symbolic +1 operands fully parseable/provable.
        for ([_][]const u8{ slots.aliases.index, slots.aliases.total, slots.aliases.count, slots.aliases.seed }, slots.addresses) |name, address| {
            try definitions.writer.print("{s} = ${x:0>4}\n", .{ name, address });
        }
        try edits.append(temp, .{ .start = graph.nodes.items[loop.first].index, .end = graph.nodes.items[loop.last].index, .text = text.written(), .fallback = "" });
    }
    if (edits.items.len == 0) return null;
    std.mem.sort(Edit, edits.items, {}, Edit.lessThan);
    const body = (try applyEdits(temp, graph, edits.items, true)) orelse return null;
    const result = try std.mem.concat(a, u8, &.{ definitions.written(), body });
    errdefer a.free(result);
    if (!try stackImage(a, program, result)) {
        a.free(result);
        return null;
    }
    return result;
}
