// Use Y for a byte copied into two arguments when both successors kill
// Y, leaving the preceding word result in A/X across the predicate.
// Invoked only after the complete private recurrence and guard replay.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const Image = @import("constant_placement.zig").Image;
const Text = []const u8;
fn same(x: Text, y: Text) bool {
    return std.mem.eql(u8, x, y);
}
fn trim(line: Text) Text {
    return std.mem.trim(u8, line, " \t\r");
}

const Cursor = struct {
    image: Image,
    raw: usize,

    fn line(self: Cursor) Text {
        return if (self.raw < self.image.lines.len) trim(self.image.lines[self.raw]) else "";
    }
    fn take(self: *Cursor, text: Text) bool {
        if (!same(self.line(), text)) return false;
        self.raw += 1;
        return true;
    }
    fn symbol(self: *Cursor, op: machine.Op) ?Text {
        const t = self.line();
        const inst = machine.Instruction.parse(t) orelse return null;
        if (inst.op != op or inst.operand != .direct or inst.operand.direct.offset != 0) return null;
        const name = inst.operand.direct.name;
        if (!same(trim(t[@tagName(op).len..]), name)) return null;
        self.raw += 1;
        return name;
    }
    fn ram(self: *Cursor, op: machine.Op) ?Text {
        const name = self.symbol(op) orelse return null;
        _ = self.image.model.resolveObject(.{ .name = name }, 1) orelse return null;
        return name;
    }
    fn immediate(self: *Cursor, op: machine.Op) bool {
        const inst = machine.Instruction.parse(self.line()) orelse return false;
        if (inst.op != op or inst.operand != .immediate or (machine.integer(inst.operand.immediate) orelse 256) > 255) return false;
        self.raw += 1;
        return true;
    }
    fn labels(self: *Cursor) void {
        while (layout.label(self.line()) != null) self.raw += 1;
    }
    fn value(self: *Cursor) bool {
        return self.immediate(.lda) or self.ram(.lda) != null;
    }
    // Bind the first ADC itself. Its N/Z inputs are dead, C is unchanged
    // by the omitted LDA. No Y consumer is allowed before LDY #0.
    fn arm(self: *Cursor, low: Text) bool {
        if (!same(self.ram(.lda) orelse return false, low)) return false;
        _ = self.take("clc");
        if (!self.immediate(.adc) or !self.take("sta zeropage_ptr_tmp") or
            !self.take("txa") or !self.immediate(.adc) or !self.take("sta zeropage_ptr_tmp+1") or
            !self.take("ldy #0") or !self.value() or !self.take("sta (zeropage_ptr_tmp),y")) return false;
        // Keep the second full low addition for decimal mode. This tail
        // also ensures that no control transfer moves across the padding.
        return same(self.ram(.lda) orelse return false, low) and self.take("clc") and self.immediate(.adc) and
            self.take("txa") and self.immediate(.adc) and self.take("sta zeropage_ptr_tmp+1") and
            self.value() and self.take("sta (zeropage_ptr_tmp),y");
    }
};

pub fn rewrite(a: std.mem.Allocator, program: ast.Program, image: Image, prefix: Text, table_load: Text) !?Text {
    const entry = try std.fmt.allocPrint(a, "{s}done", .{prefix});
    const first = for (image.lines, 0..) |line, i| {
        if (same(layout.label(trim(line)) orelse continue, entry)) break i + 1;
    } else return null;
    var c = Cursor{ .image = image, .raw = first };
    const low = c.ram(.sta) orelse return null;
    const location = image.model.resolveObject(.{ .name = low }, 2) orelse return null;
    if (!c.take(try std.fmt.allocPrint(a, "stx {s}+1", .{low}))) return null;
    const load = c.raw;
    const selector = c.ram(.lda) orelse return null;
    const one = c.ram(.sta) orelse return null;
    const two = c.ram(.sta) orelse return null;
    if (!std.mem.startsWith(u8, c.line(), "; regional leaf inline owner=")) return null;
    c.raw += 1;
    c.labels();
    const high_mask = c.ram(.lsr) orelse return null;
    const low_mask = c.ram(.ror) orelse return null;
    for ([_]Text{ one, two, high_mask, low_mask }) |write| {
        const dest = image.model.resolveObject(.{ .name = write }, 1) orelse return null;
        if (!image.model.disjoint(location, 2, dest, 1)) return null;
    }
    c.labels();
    const branch = c.raw;
    const otherwise = c.symbol(.bcc) orelse return null;
    c.labels();
    const yes = c.raw;
    if (!c.arm(low)) return null;
    const jump = c.raw;
    const done = c.symbol(.jmp) orelse return null;
    const pad = c.raw;
    if (!same(layout.label(c.line()) orelse return null, otherwise)) return null;
    c.labels();
    const no = c.raw;
    if (!c.arm(low)) return null;
    const join = c.raw;
    if (!same(layout.label(c.line()) orelse return null, done)) return null;
    c.labels();
    if (c.ram(.inc) == null or c.symbol(.jmp) == null) return null;
    const end = c.raw;
    // Reject interior entries by physical PC, including co-located labels.
    // The only two internal edges are the matched fork and join.
    for (image.lines, 0..) |line, i| {
        const inst = machine.Instruction.parse(trim(line)) orelse continue;
        if (i == jump or i == branch or (inst.op != .jsr and inst.op != .jmp and !layout.conditional(inst.op))) continue;
        if (inst.operand == .address and inst.op == .jsr and inst.operand.address >= 0xe000) continue;
        if (inst.operand != .direct or inst.operand.direct.offset != 0) return null;
        const dest = image.labels.get(inst.operand.direct.name) orelse return null;
        if (dest > image.pc[first] and dest < image.pc[end]) return null;
    }
    var out: std.Io.Writer.Allocating = .init(a);
    for (image.lines, 0..) |line, i| {
        if (i == yes or i == no or i == load + 1 or i == load + 2) continue;
        if (i == pad or i == end) try out.writer.writeAll("    nop\n" ** 3);
        if (i == load) {
            try out.writer.print("    ldy {s}\n    sty {s}\n    sty {s}", .{ selector, one, two });
        } else try out.writer.writeAll(line);
        if (i + 1 < image.lines.len) try out.writer.writeByte('\n');
    }
    // Only the two unconditionally jumping tails move. Neither padding
    // run executes. The fork, both targets and all real JSRs stay put.
    const result = out.written();
    const final = try Image.scan(a, program, result, image.index_bytes) orelse return null;
    if (final.labels.count() != image.labels.count() or final.pc[final.lines.len] != image.pc[image.lines.len]) return null;
    var labels = image.labels.iterator();
    while (labels.next()) |label| {
        const old = label.value_ptr.*;
        if (final.labels.get(label.key_ptr.*) != (if (old == image.pc[join]) old - 3 else old)) return null;
    }
    return try forwardIndex(a, program, final, prefix, table_load, selector, low) orelse result;
}

// The capture replay proved two stores of the same A. Bind both again
// to the actual load operands, skipping only non-executable comments.
fn previousStore(image: Image, raw: *usize, name: Text) bool {
    while (raw.* > 0) {
        raw.* -= 1;
        var c = Cursor{ .image = image, .raw = raw.* };
        const t = c.line();
        if (t.len == 0 or t[0] == ';') continue;
        return same(c.ram(.sta) orelse return false, name);
    }
    return false;
}

// X is overwritten on each binary path before its next use. Keep the
// equal-cost table index in Y until the two STYs. The decimal path must
// still reload after the real JSR, which need not preserve Y.
fn forwardIndex(a: std.mem.Allocator, program: ast.Program, image: Image, prefix: Text, table_load: Text, selector: Text, low: Text) !?Text {
    const entry = try std.fmt.allocPrint(a, "{s}entry", .{prefix});
    const first = for (image.lines, 0..) |line, i| {
        if (same(layout.label(trim(line)) orelse continue, entry)) break i;
    } else return null;
    var c = Cursor{ .image = image, .raw = first + 1 };
    if (!c.take("lda #153") or !c.take("adc #1") or !c.take(try std.fmt.allocPrint(a, "bcs {s}decimal", .{prefix}))) return null;
    const index = c.raw;
    const formal = c.ram(.ldx) orelse return null;
    var capture = first;
    if (!previousStore(image, &capture, formal) or !previousStore(image, &capture, selector)) return null;
    if (!c.take(try std.fmt.allocPrint(a, "beq {s}seed", .{prefix}))) return null;
    const stride = c.raw;
    if (!std.mem.endsWith(u8, table_load, ",x") or !c.take(table_load)) return null;
    const state = c.ram(.adc) orelse return null;
    if (!same(c.ram(.sta) orelse return null, state) or
        !c.take(try std.fmt.allocPrint(a, "ldx {s}+1", .{state})) or
        !c.take(try std.fmt.allocPrint(a, "bcc {s}publish", .{prefix})) or !c.take("inx") or
        !c.take(try std.fmt.allocPrint(a, "{s}publish:", .{prefix}))) return null;
    const high = try std.fmt.allocPrint(a, "stx {s}+1", .{state});
    const jump = try std.fmt.allocPrint(a, "jmp {s}done", .{prefix});
    if (!c.take(high)) return null;
    const update_exit = c.raw;
    if (!c.take(jump)) return null;
    while (c.take("nop")) {}
    if (!c.take(try std.fmt.allocPrint(a, "{s}seed:", .{prefix}))) return null;
    const seed = c.line();
    c.raw += 1;
    const base = c.ram(.lda) orelse return null;
    if (!same(seed, try std.fmt.allocPrint(a, "ldx {s}+1", .{base})) or
        !same(c.ram(.sta) orelse return null, state) or !c.take(high)) return null;
    const seed_exit = c.raw;
    if (!c.take(jump) or !c.take(try std.fmt.allocPrint(a, "{s}decimal:", .{prefix})) or
        !c.take("lda #16") or !c.take(try std.fmt.allocPrint(a, "{s}slow:", .{prefix})) or
        c.symbol(.jsr) == null or !c.take(try std.fmt.allocPrint(a, "{s}done:", .{prefix}))) return null;
    const stores = c.raw;
    if (!same(c.ram(.sta) orelse return null, low) or !c.take(try std.fmt.allocPrint(a, "stx {s}+1", .{low})) or
        !same(c.ram(.ldy) orelse return null, selector)) return null;
    const src = image.model.resolveObject(.{ .name = selector }, 1) orelse return null;
    for ([_]Text{ state, low }) |word| {
        const dst = image.model.resolveObject(.{ .name = word }, 2) orelse return null;
        if (!image.model.disjoint(src, 1, dst, 2)) return null;
    }
    // The captured value must dominate both paths, including any labels
    // sharing a PC. Only the matched local branches and jumps enter here.
    for (image.lines, 0..) |line, i| {
        if (i > first and i <= seed_exit) continue;
        const op = machine.Instruction.parse(trim(line)) orelse continue;
        if (op.op != .jsr and op.op != .jmp and !layout.conditional(op.op)) continue;
        if (op.operand == .address and op.op == .jsr and op.operand.address >= 0xe000) continue;
        if (op.operand != .direct or op.operand.direct.offset != 0) return null;
        const dst = image.labels.get(op.operand.direct.name) orelse return null;
        if (dst > image.pc[capture] and dst <= image.pc[stores]) return null;
    }
    const ready = try std.fmt.allocPrint(a, "{s}ready", .{prefix});
    var out: std.Io.Writer.Allocating = .init(a);
    for (image.lines, 0..) |line, i| {
        if (i == stores + 2) continue;
        if (i == index) {
            try out.writer.print("    ldy {s}", .{formal});
        } else if (i == stride) {
            try out.writer.print("    {s}y", .{table_load[0 .. table_load.len - 1]});
        } else if (i == update_exit or i == seed_exit) {
            try out.writer.print("    jmp {s}", .{ready});
        } else {
            // STA/STX/STY leave N/Z alone. The proven LSR kills both.
            if (i == stores) try out.writer.print("{s}\n{s}:\n", .{ image.lines[stores + 2], ready });
            try out.writer.writeAll(line);
        }
        if (i + 1 < image.lines.len) try out.writer.writeByte('\n');
    }
    const final = try Image.scan(a, program, out.written(), image.index_bytes) orelse return null;
    if (final.labels.count() != image.labels.count() + 1 or final.pc[final.lines.len] != image.pc[image.lines.len] or
        final.labels.get(ready) != image.pc[stores] + 3) return null;
    var labels = image.labels.iterator();
    while (labels.next()) |label| if (final.labels.get(label.key_ptr.*) != label.value_ptr.*) return null;
    return out.written();
}
