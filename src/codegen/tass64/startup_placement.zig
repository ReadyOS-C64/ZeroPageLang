// Compact the straight-line initializer at the real entry. Reuse its
// unreachable bytes for a closed suffix of compiler argument scratch.
const std = @import("std");
const ast = @import("../../ast.zig");
const Image = @import("constant_placement.zig").Image;
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const Text = []const u8;
const Allocator = std.mem.Allocator;
const resume_label = "zeropage_resume_init";
const main_begin = "; zeropage_section_begin owner=function:main kind=code lifetime=static address=near";
const scratch_begin = "; zeropage_section_begin owner=compiler kind=scratch lifetime=static address=near";
const scratch_end = "; zeropage_section_end owner=compiler kind=scratch";

fn same(x: Text, y: Text) bool {
    return std.mem.eql(u8, x, y);
}
fn trim(s: Text) Text {
    return std.mem.trim(u8, s, " \t\r");
}

const Prefix = struct { first: usize, end: usize, text: Text, saved: u32 };

// Carry exact register and N/Z facts only through ordinary direct stores.
// A repeated scratch write needs a previous identical physical-byte write.
// Keep all user stores, including redundant ones, in their original order.
fn compact(a: Allocator, image: Image) !?Prefix {
    const first = for (image.lines, 0..) |line, i| {
        if (same(trim(line), "main:")) break i + 1;
    } else return null;
    if (first < 2 or !same(trim(image.lines[first - 2]), main_begin) or
        image.labels.get("zeropage_entry") != image.pc[first]) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    var regs = [_]?u8{null} ** 3;
    var nz: ?u8 = null;
    var writes = std.AutoHashMap(u32, u8).init(a);
    var saved: u32 = 0;
    var end = first;
    var gain: u32 = 0;
    while (end < image.lines.len) : (end += 1) {
        const text = trim(image.lines[end]);
        const op = machine.Instruction.parse(text) orelse return null;
        const width = image.pc[end + 1] - image.pc[end];
        var line = image.lines[end];
        switch (op.op) {
            .sta, .stx, .sty => {
                if (op.operand != .direct or width != 3) return null;
                const ref = op.operand.direct;
                const loc = image.model.resolveObject(ref, 1) orelse return null;
                const frame = image.model.frames.items[loc.frame];
                const scratch = same(frame.owner, "compiler:scratch");
                if (!scratch and !same(frame.owner, "main")) return null;
                const at = (image.labels.get(ref.name) orelse return null) + @as(u32, @intCast(ref.offset));
                if (at < 0x200 or at >= 0x8000) return null;
                const value = regs[
                    switch (op.op) {
                        .sta => @as(usize, 0),
                        .stx => 1,
                        else => 2,
                    }
                ] orelse return null;
                if (scratch and writes.get(at) == value) {
                    saved += width;
                    gain += 4;
                    continue;
                }
                try writes.put(at, value);
            },
            .lda, .ldx, .ldy, .txa, .tya, .tax, .tay => {
                const dest: usize = switch (op.op) {
                    .ldx, .tax => 1,
                    .ldy, .tay => 2,
                    else => 0,
                };
                const value: u8 = if (op.operand == .immediate) blk: {
                    const v = op.operand.immediate;
                    if (v.len > 1 and (v[0] == '<' or v[0] == '>')) break;
                    if (width != 2) return null;
                    break :blk std.math.cast(u8, machine.integer(v) orelse return null) orelse return null;
                } else blk: {
                    if (width != 1 or op.operand != .none) return null;
                    break :blk regs[
                        switch (op.op) {
                            .txa => @as(usize, 1),
                            .tya => 2,
                            .tax, .tay => 0,
                            else => return null,
                        }
                    ] orelse return null;
                };
                const flags: u8 = if (value == 0) 2 else value & 0x80;
                if (regs[dest] == value and nz == flags) {
                    saved += width;
                    gain += 2;
                    continue;
                }
                if (op.op == .lda and width == 2 and regs[1] == value) {
                    line = "    txa";
                    saved += 1;
                }
                regs[dest] = value;
                nz = flags;
            },
            else => return null,
        }
        try out.writer.print("{s}\n", .{line});
    }
    if (end == image.lines.len or saved < 5 or gain <= 3) return null;
    return .{ .first = first, .end = end, .text = out.written(), .saved = saved };
}

// The only incoming edge to this X-indexed copy body is its own BNE.
// Reject even a second branch to a co-located label. CPX #0 means 256.
pub fn copyWidth(image: Image, i: usize) ?u32 {
    const lines = image.lines;
    const op = machine.Instruction.parse(trim(lines[i])) orelse return null;
    if (i < 3) return null;
    const top = i - @as(usize, if (op.op == .sta) 2 else 1);
    if (top + 5 >= lines.len or !same(trim(lines[top - 1]), "ldx #0") or !same(trim(lines[top + 3]), "inx")) return null;
    const label = layout.label(trim(lines[top])) orelse return null;
    for ([_]machine.Op{ .lda, .sta }, 1..) |kind, j| {
        const access = machine.Instruction.parse(trim(lines[top + j])) orelse return null;
        if (access.op != kind or access.operand != .indexed or access.operand.indexed.register != machine.x) return null;
    }
    const cmp = machine.Instruction.parse(trim(lines[top + 4])) orelse return null;
    const back = machine.Instruction.parse(trim(lines[top + 5])) orelse return null;
    if (cmp.op != .cpx or cmp.operand != .immediate or back.op != .bne or back.operand != .direct or
        !same(back.operand.direct.name, label) or back.operand.direct.offset != 0) return null;
    const n = machine.integer(cmp.operand.immediate) orelse return null;
    if (n == 0 or n > 255) return null;
    for (lines, 0..) |line, j| {
        if (j == top + 5) continue;
        const edge = machine.Instruction.parse(trim(line)) orelse continue;
        if (edge.op != .jmp and edge.op != .jsr and !layout.conditional(edge.op)) continue;
        if (edge.operand == .direct and image.labels.get(edge.operand.direct.name) == image.pc[top]) return null;
    }
    return n;
}

const Range = struct { start: u32, end: u32 };
fn protect(bits: []bool, start: i64, width: u32) bool {
    if (start < 0 or start + width > bits.len) return false;
    const lo: usize = @intCast(start);
    @memset(bits[lo .. lo + width], true);
    return true;
}
fn free(bits: []const bool, span: Range) bool {
    return std.mem.indexOfScalar(bool, bits[span.start..span.end], true) == null;
}

// Exclude observers of every changed operand as well as both locations
// of the moved bytes. Unrelated indexed operations get their full domain.
// All image addresses are ordinary RAM. Ignored NMOS dummy reads do not
// supply a value. The original bounded source/literal audit runs first.
fn observers(a: Allocator, image: Image, frame: usize, first: u32, uses: *std.ArrayList(Use)) !?[]bool {
    const bits = try a.alloc(bool, 65536);
    @memset(bits, false);
    for (image.lines, 0..) |line, i| {
        const text = trim(line);
        const inst = machine.Instruction.parse(text) orelse continue;
        if (inst.op == .jmp or inst.op == .jsr or layout.conditional(inst.op)) continue;
        switch (inst.operand) {
            .address => |addr| if (!protect(bits, addr, 1)) return null,
            .unknown => {
                const idx = @import("absolute_index_bounds.zig").parse(text) orelse return null;
                if (!protect(bits, idx.address, 256)) return null;
            },
            .immediate => |v| {
                if (v.len < 2 or (v[0] != '<' and v[0] != '>')) continue;
                const ref = machine.parseOperand(v[1..]);
                if (ref != .direct) return null;
                const loc = image.model.resolveObject(ref.direct, 1) orelse return null;
                if (loc.frame == frame) return null;
                const base = (image.labels.get(ref.direct.name) orelse return null) + @as(u32, @intCast(ref.direct.offset));
                const storage_frame = image.model.frames.items[loc.frame];
                if (!protect(bits, base - loc.offset, storage_frame.bytes + @max(255, image.index_bytes))) return null;
            },
            .direct, .indexed => {
                const indexed = inst.operand == .indexed;
                const ref = if (indexed) inst.operand.indexed.base else inst.operand.direct;
                if (same(ref.name, "zeropage_ptr_tmp")) continue;
                const base = @as(i64, image.labels.get(ref.name) orelse return null) + ref.offset;
                if (image.model.labels.get(ref.name)) |loc| {
                    if (loc.frame == frame) {
                        if (indexed or image.model.resolveObject(ref, 1) == null or image.pc[i + 1] - image.pc[i] != 3) return null;
                        switch (inst.op) {
                            .lda, .ldx, .ldy, .sta, .stx, .sty => {},
                            else => return null,
                        }
                        try uses.append(a, .{ .at = image.pc[i] + 1, .offset = @as(u32, @intCast(base)) - first });
                        continue;
                    }
                }
                if (!protect(bits, base, if (indexed) copyWidth(image, i) orelse 256 else 1)) return null;
            },
            else => {},
        }
    }
    return bits;
}

const Use = struct { at: u32, offset: u32 };

// Run only after a complete successful closed-image table placement.
// No intervening passes may reuse the old image or its address facts.
pub fn rewrite(a: Allocator, p: ast.Program, assembly: Text, index_bytes: u32) !?Text {
    if (std.mem.indexOf(u8, assembly, resume_label) != null) return null;
    const image = try Image.scan(a, p, assembly, index_bytes) orelse return null;
    const init = try compact(a, image) orelse return null;
    const lines = image.lines;
    const start = image.pc[init.first];
    const stop = image.pc[init.end];
    const arg = image.model.resolveObject(.{ .name = "zeropage_call_arg_0" }, 2) orelse return null;
    const frame = image.model.frames.items[arg.frame];
    if (arg.offset != 0 or !same(frame.owner, "compiler:scratch") or frame.bytes < 2 or frame.bytes % 2 != 0) return null;
    const tail = for (lines, 0..) |line, i| {
        if (same(trim(line), "zeropage_call_arg_0:")) break i;
    } else return null;
    const last = tail + frame.bytes;
    if (tail <= init.end or last >= lines.len or !same(trim(lines[tail - 1]), scratch_begin) or
        !same(trim(lines[last]), scratch_end) or image.pc[last] != image.pc[lines.len]) return null;
    var offset: usize = 0;
    while (offset < frame.bytes) : (offset += 2) {
        const name = try std.fmt.allocPrint(a, "zeropage_call_arg_{d}", .{offset / 2});
        const loc = image.model.resolveObject(.{ .name = name }, 2) orelse return null;
        if (loc.frame != arg.frame or loc.offset != offset or !same(layout.label(trim(lines[tail + offset])) orelse return null, name) or
            !same(trim(lines[tail + offset + 1]), ".word 0")) return null;
    }
    const old = image.pc[tail];
    var uses: std.ArrayList(Use) = .empty;
    const bits = try observers(a, image, arg.frame, old, &uses) orelse return null;
    if (!free(bits, .{ .start = start, .end = stop })) return null;
    var cut: u32 = 0;
    for (uses.items) |use| {
        if (use.at < stop or !free(bits, .{ .start = use.at, .end = use.at + 2 })) cut = @max(cut, (use.offset | 1) + 1);
    }
    while (cut < frame.bytes) : (cut += 2) {
        const count = frame.bytes - cut;
        if (count > init.saved - 3 or !free(bits, .{ .start = old + cut, .end = old + frame.bytes })) continue;
        const base = stop - count;
        var out: std.Io.Writer.Allocating = .init(a);
        const w = &out.writer;
        for (lines[0..init.first]) |line| try w.print("{s}\n", .{line});
        try w.writeAll(init.text);
        try w.print("    jmp " ++ resume_label ++ "\n    .fill {d},0\n", .{init.saved - 3 - count});
        try w.writeAll("; zeropage_section_end owner=function:main kind=code\n" ++ scratch_begin ++ "\n");
        for (lines[tail + cut .. last + 1]) |line| try w.print("{s}\n", .{line});
        try w.writeAll(main_begin ++ "\n" ++ resume_label ++ ":\n");
        for (lines[init.end .. tail - 1]) |line| try w.print("{s}\n", .{line});
        if (cut != 0) {
            for (lines[tail - 1 .. tail + cut]) |line| try w.print("{s}\n", .{line});
            try w.writeAll(scratch_end ++ "\n");
        }
        try w.writeAll(try std.mem.join(a, "\n", lines[last + 1 ..]));
        const final = try Image.scan(a, p, out.written(), index_bytes) orelse return null;
        if (final.labels.get(resume_label) != stop or final.pc[final.lines.len] + count != image.pc[lines.len] or
            final.labels.count() != image.labels.count() + 1) return null;
        var entries = image.labels.iterator();
        while (entries.next()) |e| {
            const addr = e.value_ptr.*;
            const expected = if (addr >= old + cut) base + (addr - (old + cut)) else addr;
            if (final.labels.get(e.key_ptr.*) != expected) return null;
        }
        return out.written();
    }
    return null;
}
