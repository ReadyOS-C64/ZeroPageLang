// Final static calls in a closed display loop. Occupancy and display
// placement have already proved the record prefix, display destinations,
// indexed copies and the two unbounded read windows. Keep all real call
// and return PCs, including the cold decimal path.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const loops = @import("loop_invariants.zig");
const placement = @import("constant_placement.zig");
const Image = placement.Image;
const Fn = loops.Function;
const Text = []const u8;
const Allocator = std.mem.Allocator;
const fmt = std.fmt.allocPrint;

fn same(x: Text, y: Text) bool {
    return std.mem.eql(u8, x, y);
}
fn trim(t: Text) Text {
    return std.mem.trim(u8, t, " \t\r");
}
fn find(fs: []const Fn, name: Text) ?Fn {
    for (fs) |f| if (same(f.name, name)) return f;
    return null;
}
fn direct(t: Text, op: machine.Op) ?Text {
    const ins = machine.Instruction.parse(t) orelse return null;
    if (ins.op != op or ins.operand != .direct or ins.operand.direct.offset != 0) return null;
    return ins.operand.direct.name;
}
fn object(im: Image, owner: Text, name: Text, width: u32) ?u32 {
    const loc = im.model.resolveObject(.{ .name = name }, width) orelse return null;
    if (!same(im.model.frames.items[loc.frame].owner, owner)) return null;
    const addr = im.labels.get(name) orelse return null;
    return if (addr >= 0x801 and addr + width <= 0x8000) addr else null;
}
fn writes(ins: machine.Instruction) bool {
    const m = ins.effects().memory;
    return m == .write or m == .read_write;
}
fn inside(im: Image, f: Fn, addr: u32) bool {
    return addr >= im.pc[f.first] and addr < im.pc[f.end];
}
fn target(im: Image, ins: machine.Instruction) ?u32 {
    if (ins.operand != .direct or ins.operand.direct.offset != 0) return null;
    return im.labels.get(ins.operand.direct.name);
}

// The leaf may branch locally but cannot invalidate either staged byte.
fn readOnly(im: Image, f: Fn) bool {
    var last: ?machine.Op = null;
    for (im.lines[f.first..f.end]) |raw| {
        const t = trim(raw);
        if (t.len == 0 or t[0] == ';' or t[t.len - 1] == ':') continue;
        const ins = machine.Instruction.parse(t) orelse return false;
        last = ins.op;
        if (@import("branch_layout.zig").conditional(ins.op)) {
            if (!inside(im, f, target(im, ins) orelse return false)) return false;
        } else switch (ins.op) {
            .lda, .cmp, .nop, .rts => {},
            else => return false,
        }
    }
    return last == .rts;
}

const Edits = struct {
    lines: []Text,
    fn set(self: Edits, i: usize, t: Text) void {
        self.lines[i] = t;
    }
    fn skip(self: Edits, a: Allocator, first: usize, end: usize, label: Text, pad: usize) !void {
        self.set(first, try fmt(a, "    jmp {s}\n    .fill {d},0\n{s}:", .{ label, pad, label }));
        for (first + 1..end) |i| self.set(i, "");
    }
};

fn forward(a: Allocator, im: Image, fs: []const Fn, f: Fn, e: Edits) !bool {
    const lines = im.lines;
    const arg = [_]Text{ "zeropage_call_arg_0", "zeropage_call_arg_1" };
    for (f.first..f.end) |call| {
        const name = direct(lines[call], .jsr) orelse continue;
        if (call < f.first + 8 or call + 6 >= f.end) continue;
        const i = call - 8;
        const packet = lines[i..call];
        if (!same(packet[1], "    sta " ++ arg[0]) or !same(packet[3], "    sta " ++ arg[1]) or
            !same(packet[4], "    lda " ++ arg[0]) or !same(packet[6], "    lda " ++ arg[1])) continue;
        const leaf = find(fs, name) orelse return false;
        if (!readOnly(im, leaf)) return false;
        var protected: [6]u32 = undefined;
        for (0..2) |j| {
            protected[j] = object(im, f.name, direct(packet[2 * j], .lda) orelse return false, 1) orelse return false;
            protected[2 + j] = object(im, "compiler:scratch", arg[j], 1) orelse return false;
            protected[4 + j] = object(im, name, direct(packet[5 + 2 * j], .sta) orelse return false, 1) orelse return false;
        }
        for (protected, 0..) |addr, j| if (std.mem.indexOfScalar(u32, protected[0..j], addr) != null) return false;
        // Repeated loads would set A/N/Z. Require a surviving load of
        // the second byte with only stores between it and the repeat.
        var last: ?u32 = null;
        var k = call + 1;
        while (k + 4 < f.end) : (k += 1) {
            if (same(lines[k], packet[0]) and same(lines[k + 1], packet[1]) and same(lines[k + 2], packet[2]) and same(lines[k + 3], packet[3])) break;
            const t = trim(lines[k]);
            if (t.len == 0 or t[0] == ';') continue;
            const ins = machine.Instruction.parse(t) orelse return false;
            if (ins.operand != .direct or im.model.resolveObject(ins.operand.direct, 1) == null) return false;
            const addr = (im.labels.get(ins.operand.direct.name) orelse return false) + @as(u32, @intCast(ins.operand.direct.offset));
            switch (ins.op) {
                .lda => last = addr,
                .sta => if (std.mem.indexOfScalar(u32, protected[0..4], addr) != null) return false,
                else => return false,
            }
        } else return false;
        if (last != protected[1] or !placement.unobserved(im, im.pc[i], im.pc[k + 4])) return false;
        e.set(i + 2, packet[5]);
        e.set(i + 3, packet[2]);
        e.set(i + 4, packet[3]);
        e.set(i + 5, packet[7]);
        try e.skip(a, i + 6, call, "zeropage_forward_leaf", 3);
        try e.skip(a, k, k + 4, "zeropage_forward_staged", 9);
        return true;
    }
    return false;
}

// Recheck the final high-byte producers of the two proven display
// destinations. Rotation uses ADC #3 with carry set on the taken arm.
fn displayStore(lines: []const Text, i: usize, rotated: bool, ordinal: usize) bool {
    if (i < 8 or ordinal >= 4) return false;
    const screen = ordinal % 2 == 0;
    const high = i - 2 - @as(usize, @intFromBool(screen and !rotated));
    const add: Text = if (!screen) "adc #216" else if (rotated and ordinal == 2) "adc #3" else "adc #4";
    if (!same(trim(lines[high]), "sta zeropage_ptr_tmp+1") or !same(trim(lines[high - 1]), add)) return false;
    const load = machine.Instruction.parse(lines[i - 1]) orelse return false;
    if (load.op != .lda or (load.operand != .immediate and load.operand != .direct)) return false;
    if (rotated) return screen or (same(trim(lines[high - 2]), "clc") and same(trim(lines[high - 3]), "txa"));
    if (!same(trim(lines[high - 2]), "txa")) return false;
    if (screen) return same(trim(lines[i - 2]), "ldy #0") and same(trim(lines[high - 3]), "sta zeropage_ptr_tmp") and same(trim(lines[high - 4]), "adc #0");
    return same(trim(lines[high - 3]), "adc #0") and same(trim(lines[high - 4]), "clc");
}

// Check every native callee, including the split-off rotation. Only
// the already proved display arms can issue indirect writes. Refuse
// non-local control, recursion, indexed writes and aliases by address.
fn stable(a: Allocator, im: Image, fs: []const Fn, owner: Fn, protected: []const u32) !bool {
    const section = try fmt(a, "; zeropage_section_begin owner=compiler:rotate_{s} kind=code lifetime=static address=near", .{owner.name});
    const start = for (im.lines, 0..) |line, i| {
        if (same(line, section)) break i + 1;
    } else return false;
    var end = start;
    while (end < im.lines.len and !std.mem.startsWith(u8, im.lines[end], "; zeropage_section_end ")) end += 1;
    if (end == im.lines.len) return false;
    const rotate = Fn{ .name = section, .first = start, .end = end };
    var queue: std.ArrayList(Fn) = .empty;
    try queue.appendSlice(a, &.{ owner, rotate });
    var at: usize = 0;
    while (at < queue.items.len) : (at += 1) {
        const f = queue.items[at];
        var indirect: usize = 0;
        for (im.lines[f.first..f.end], f.first..) |line, i| {
            const ins = machine.Instruction.parse(line) orelse continue;
            if (ins.op == .jsr) {
                const child = find(fs, direct(line, .jsr) orelse return false) orelse return false;
                if (child.first == owner.first) return false;
                for (queue.items) |seen| {
                    if (child.first == seen.first) break;
                } else try queue.append(a, child);
            } else if (ins.op == .jmp or @import("branch_layout.zig").conditional(ins.op)) {
                const dst = target(im, ins) orelse return false;
                if (!inside(im, f, dst) and !(at < 2 and (inside(im, owner, dst) or inside(im, rotate, dst)))) return false;
            } else if (writes(ins)) {
                if (same(trim(line), "sta (zeropage_ptr_tmp),y")) {
                    if (at >= 2 or !displayStore(im.lines, i, at == 1, indirect)) return false;
                    indirect += 1;
                    continue;
                }
                if (ins.operand != .direct) return false;
                const ref = ins.operand.direct;
                if (same(ref.name, "zeropage_ptr_tmp") and (ref.offset == 0 or ref.offset == 1)) continue;
                _ = im.model.resolveObject(ref, 1) orelse return false;
                const addr = (im.labels.get(ref.name) orelse return false) + @as(u32, @intCast(ref.offset));
                if (std.mem.indexOfScalar(u32, protected, addr) != null) return false;
            }
        }
        if (indirect != @as(usize, if (at < 2) 4 else 0)) return false;
    }
    return true;
}

fn ident(expr: ast.Expr, name: Text) bool {
    return expr == .value and expr.value == .ident and same(expr.value.ident, name);
}
const Moved = struct { top: Text, body: Text };

fn hoist(a: Allocator, im: Image, fs: []const Fn, caller: ast.Function, callee: ast.Function, owner: Fn, e: Edits) !?Moved {
    if (caller.params.len != 2 or caller.body.len != 3 or caller.body[2] != .for_stmt or callee.params.len != 5) return null;
    const f = find(fs, caller.name) orelse return null;
    const loop = caller.body[2].for_stmt;
    if (loop.source != .range or loop.source.range != .int or loop.body.len != 1 or loop.body[0] != .call) return null;
    const count = loop.source.range.int;
    const item = loop.item_name orelse return null;
    const call = loop.body[0].call;
    if (count < 2 or count > 255 or !same(call.target, owner.name) or call.args.len != 5 or !ident(call.args[3], item) or
        !ident(call.args[4], caller.params[1].name) or call.args[2] != .array_index or !ident(call.args[2].array_index.index.*, item)) return null;
    const cursor = try fmt(a, "{s}_{s}", .{ caller.name, caller.params[1].name });
    var protected: [6]u32 = undefined;
    protected[0] = object(im, caller.name, cursor, 1) orelse return null;
    var formal: [5]Text = undefined;
    for (callee.params, 0..) |param, j| {
        formal[j] = try fmt(a, "{s}_{s}", .{ owner.name, param.name });
        const addr = object(im, owner.name, formal[j], if (j < 2) 2 else 1) orelse return null;
        if (j < 2) {
            if (param.ty != .pointer) return null;
            protected[1 + 2 * j] = addr;
            protected[2 + 2 * j] = addr + 1;
        } else if (j == 4) protected[5] = addr;
    }
    for (protected, 0..) |addr, j| if (std.mem.indexOfScalar(u32, protected[0..j], addr) != null) return null;
    const index = try fmt(a, "{s}_for_{d}_index", .{ caller.name, loop.id });
    const capture = try fmt(a, "{s}_{s}", .{ caller.name, item });
    const top = try fmt(a, "for_{d}_top", .{loop.id});
    const body = try fmt(a, "for_{d}_body", .{loop.id});
    const scheduled = try fmt(a, "zeropage_scheduled_call_{s}_{d}", .{ caller.name, loop.id });
    var buffer: std.Io.Writer.Allocating = .init(a);
    const w = &buffer.writer;
    try w.print("{s}:\n", .{caller.name});
    for ([_]u16{ 4, 216 }, 0..) |hi, j| {
        if (caller.body[j] != .var_decl) return null;
        const v = caller.body[j].var_decl;
        if (v.mutable or v.init != .ptr_from_int or !ident(call.args[j], v.name)) return null;
        const addr = v.init.ptr_from_int.*;
        if (addr != .value or addr.value != .int or addr.value.int != hi * 256) return null;
        const name = try fmt(a, "{s}_{s}", .{ caller.name, v.name });
        _ = object(im, caller.name, name, 2) orelse return null;
        try w.print("    ldx #{d}\n    lda #0\n    sta {s}\n    stx {s}+1\n", .{ hi, name, name });
    }
    try w.print("    lda #0\n    sta {s}\n    sta {s}+1\n; zeropage_loop_begin id={d} count={d}\n", .{ index, index, loop.id, count });
    try w.print("{s}:\n    lda {s}\n    cmp #{d}\n    bcs for_{d}_done\n{s}:\n", .{ top, index, count, loop.id, body });
    const capture_store = f.first + std.mem.count(u8, buffer.written(), "\n") + 1;
    try w.print("; zeropage_loop_capture source={s}\n    sta {s}\n    lda #0\n    sta {s}+1\n", .{ capture, capture, capture });
    try w.print("; loop call scheduling owner={s} callee={s} bytes=7\n", .{ caller.name, owner.name });
    for ([_]u16{ 4, 216 }, 0..) |hi, j| try w.print("    ldx #{d}\n    sta zeropage_call_arg_{d}\n    stx zeropage_call_arg_{d}+1\n", .{ hi, j, j });
    const reload = f.first + std.mem.count(u8, buffer.written(), "\n");
    try w.print("    lda {s}\n    tay\n", .{capture});
    if (caller.params[0].ty == .pointer) {
        const ptr = try fmt(a, "{s}_{s}", .{ caller.name, caller.params[0].name });
        _ = object(im, caller.name, ptr, 2) orelse return null;
        try w.print("    ; zeropage_pointer_read source={s} bytes=1\n    lda {s}\n    sta zeropage_ptr_tmp\n    lda {s}+1\n    sta zeropage_ptr_tmp+1\n    lda (zeropage_ptr_tmp),y\n", .{ ptr, ptr, ptr });
    } else {
        const arr = try fmt(a, "{s}_{s}", .{ caller.name, call.args[2].array_index.name });
        _ = object(im, caller.name, arr, count) orelse return null;
        try w.print("    lda {s},y\n", .{arr});
    }
    try w.print("    sta zeropage_call_arg_2\n    sta {s}\n    sty zeropage_call_arg_3\n    sty {s}\n", .{ formal[2], formal[3] });
    const publish = f.first + std.mem.count(u8, buffer.written(), "\n");
    try w.print("    lda #0\n    sta {s}\n    sta {s}\n    lda #4\n    sta {s}+1\n    stx {s}+1\n", .{ formal[0], formal[1], formal[0], formal[1] });
    try w.print("    lda {s}\n    sta zeropage_call_arg_4\n    sta {s}\n    jmp {s}\n", .{ cursor, formal[4], scheduled });
    const lines = im.lines;
    if (publish + 10 >= f.end or !same(buffer.written()[0 .. buffer.written().len - 1], try std.mem.join(a, "\n", lines[f.first .. publish + 10]))) return null;
    var jsr = publish + 10;
    while (jsr < f.end and same(lines[jsr], "    nop")) jsr += 1;
    const suffix = try fmt(a, "{s}:\n    jsr {s}\n    ; discard return value\nfor_{d}_next:\n    inc {s}\n    jmp {s}\nfor_{d}_done:\n; zeropage_loop_end id={d}\n    rts", .{ scheduled, owner.name, loop.id, index, top, loop.id, loop.id });
    if (!same(suffix, std.mem.trimEnd(u8, try std.mem.join(a, "\n", lines[jsr..f.end]), "\n"))) return null;
    if ((@import("single_call_leaf.zig").singleDirectCallLine(lines, owner.name) orelse return null) != jsr + 1) return null;
    for (lines, 0..) |raw, i| {
        if (i >= f.first and i < f.end) continue;
        const ins = machine.Instruction.parse(raw) orelse continue;
        if (ins.op != .jsr and ins.op != .jmp and !@import("branch_layout.zig").conditional(ins.op)) continue;
        if (same(trim(raw), "jsr $ffe4")) continue;
        const dst = target(im, ins) orelse return null;
        if (inside(im, f, dst) and (ins.op != .jsr or dst != im.pc[f.first])) return null;
    }
    if (!placement.unobserved(im, im.pc[f.first], im.pc[jsr]) or !try stable(a, im, fs, owner, &protected)) return null;
    // The original LDX/LDA pairs still feed the caller's stores. Store
    // both copies while live. The index initializer overwrites A/N/Z.
    for (0..2) |j| {
        const i = f.first + 4 + j * 4;
        e.set(i, try fmt(a, "{s}\n    sta {s}\n    stx {s}+1", .{ lines[i], formal[j], formal[j] }));
    }
    e.set(f.first + 9, try fmt(a, "{s}\n{s}\n{s}", .{ lines[publish + 6], lines[publish + 8], lines[f.first + 9] }));
    for (publish..publish + 6) |i| e.set(i, "");
    e.set(publish + 8, "");
    // Forward the captured index in Y. The exact single-entry packet
    // above uses only LDA/LDX and stores before the old reload. Both
    // read recipes start with LDA, replacing A/N/Z before their next use.
    _ = object(im, caller.name, capture, 2) orelse return null;
    e.set(capture_store, try fmt(a, "{s}\n    tay", .{lines[capture_store]}));
    e.set(reload, "");
    e.set(reload + 1, "");
    e.set(publish + 9, try fmt(a, "{s}" ++ "\n    nop" ** 4, .{lines[publish + 9]}));
    return .{ .top = top, .body = body };
}

pub fn rewrite(a: Allocator, p: ast.Program, text: Text, index: u32, name: Text) !?Text {
    if (std.ascii.indexOfIgnoreCase(text, "zeropage_forward_") != null) return null;
    const im = try Image.scan(a, p, text, index) orelse return null;
    const fs = (try loops.collectFunctions(a, im.lines)).items;
    const owner = find(fs, name) orelse return null;
    const callee = p.findFunction(name) orelse return null;
    const e = Edits{ .lines = try a.dupe(Text, im.lines) };
    if (!try forward(a, im, fs, owner, e)) return null;
    const moved = for (p.functions) |f| {
        if (try hoist(a, im, fs, f, callee, owner, e)) |result| break result;
    } else return null;
    var kept: usize = 0;
    for (e.lines, im.lines) |line, original| {
        if (line.len == 0 and original.len != 0) continue;
        e.lines[kept] = line;
        kept += 1;
    }
    const edited = try std.mem.join(a, "\n", e.lines[0..kept]);
    const out = try Image.scan(a, p, edited, index) orelse return null;
    if (out.labels.count() != im.labels.count() + 2 or out.pc[out.lines.len] != im.pc[im.lines.len] or
        !@import("display_placement.zig").pages(im, out)) return null;
    var it = im.labels.iterator();
    while (it.next()) |entry| {
        const key = entry.key_ptr.*;
        const off: u32 = if (same(key, moved.top) or same(key, moved.body)) 18 else 0;
        if (out.labels.get(key) != entry.value_ptr.* + off) return null;
    }
    return edited;
}
