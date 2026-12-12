// Final placement for closed images. Indirect images require an additional
// source bound, a certified private gap and native indexed read checks.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const loops = @import("loop_invariants.zig");
const runs = @import("display_runs.zig");
const Image = @import("constant_placement.zig").Image;
const Text = []const u8;
const Allocator = std.mem.Allocator;
const save = "zeropage_literal_save";
const prefix = "zeropage_display_tail_";

fn trim(t: Text) Text {
    return std.mem.trim(u8, t, " \t\r");
}
fn same(x: Text, y: Text) bool {
    return std.mem.eql(u8, x, y);
}

fn display(addr: u32, len: u32) bool {
    return (addr >= 0x0400 and addr + len <= 0x0800) or (addr >= 0xd800 and addr + len <= 0xdc00);
}

fn direct(image: Image) bool {
    for (image.lines) |line| {
        const t = trim(line);
        if (std.mem.startsWith(u8, t, "; inline asm")) return false;
        const op = machine.Instruction.parse(t) orelse continue;
        switch (op.op) {
            .tsx, .txs, .plp, .php, .brk, .rti, .sei, .cli, .sed => return false,
            .jsr, .jmp, .bcc, .bcs, .bne, .beq, .bmi, .bpl, .bvc, .bvs => {
                if (op.operand != .direct or op.operand.direct.offset != 0 or !same(trim(t[3..]), op.operand.direct.name)) return false;
                continue;
            },
            else => {},
        }
        switch (op.operand) {
            .none => {},
            .immediate => |v| if ((machine.integer(v) orelse 256) > 255) return false,
            .direct => |ref| if (image.model.resolveObject(ref, 1) == null) return false,
            .address => |addr| if (op.op != .sta or !display(addr, 1)) return false,
            .unknown => {
                const idx = @import("absolute_index_bounds.zig").parse(t) orelse return false;
                if (op.op != .sta or !display(idx.address, 256)) return false;
            },
            .indexed, .indirect => return false,
        }
    }
    return true;
}

// Branch instructions are never edited by the store planner. Compare the
// exact taken-edge page cost, including the post-operand PC. Conditional
// clear-screen alignment can also introduce a new three-cycle jump.
pub fn pages(before: Image, after: Image) bool {
    return shiftedPages(before, after, 0, 0);
}

fn shift(pc: u32, cut: u32, pad: u32) u32 {
    return if (pc >= cut) pc + pad else pc;
}

fn shiftedPages(before: Image, after: Image, cut: u32, pad: u32) bool {
    var j: usize = 0;
    for (before.lines, 0..) |raw, i| {
        const t = trim(raw);
        const branch = machine.Instruction.parse(t) orelse continue;
        if (!layout.conditional(branch.op)) continue;
        while (j < after.lines.len) : (j += 1) {
            const b = machine.Instruction.parse(trim(after.lines[j])) orelse continue;
            if (layout.conditional(b.op)) break;
        }
        if (j == after.lines.len or !same(t, trim(after.lines[j]))) return false;
        const name = branch.operand.direct.name;
        const old = before.labels.get(name) orelse return false;
        const new = after.labels.get(name) orelse return false;
        if ((before.pc[i] + 2) >> 8 == old >> 8 and (shift(after.pc[j], cut, pad) + 2) >> 8 != shift(new, cut, pad) >> 8) return false;
        j += 1;
    }
    for (after.lines[j..]) |line| {
        const op = machine.Instruction.parse(trim(line)) orelse continue;
        if (layout.conditional(op.op)) return false;
    }
    if (before.labels.get("clearScreenLoop")) |old| {
        const start = before.labels.get("clearScreen") orelse return false;
        const now = after.labels.get("clearScreenLoop") orelse return false;
        const next = after.labels.get("clearScreen") orelse return false;
        if (old == start + 4 and (now != next + 4 or (shift(now, cut, pad) & 255) > 0xf0)) return false;
    }
    return true;
}

pub const scratch = "; zeropage_section_begin owner=compiler kind=scratch lifetime=static address=near\n" ++ save ++ ":\n    .byte 0\n; zeropage_section_end owner=compiler kind=scratch\n";
pub fn rewrite(allocator: Allocator, p: ast.Program, assembly: Text) !?[]u8 {
    if (std.mem.count(u8, assembly, "    sta $d") < 4) return null;
    const options = p.zeropage_options;
    if (p.zeropage_module != null or p.module_bindings.len != 0 or options.declared or options.zero_page.declared or options.modules != null or options.stack != null or options.abi.default_frame != .static or options.abi.functions.len != 0 or options.memory.placements.len != 0 or options.image.load_addr != 0x0801) return null;
    for (p.functions) |f| if (f.exported and !same(f.name, "main")) return null;
    if (std.ascii.indexOfIgnoreCase(assembly, save) != null or std.ascii.indexOfIgnoreCase(assembly, prefix) != null or std.mem.indexOf(u8, assembly, "(zeropage_ptr_tmp)") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const index = try @import("placement_domains.zig").boundedLeafIndexBytes(a, p, .{ .start = 0x100, .end = 0x400 }) orelse return null;
    const before = try Image.scan(a, p, assembly, index) orelse return null;
    if (!direct(before)) return null;
    const fs = try loops.collectFunctions(a, before.lines);
    const plan = try packets(a, p, before, fs.items) orelse return null;
    const text = try std.mem.concat(a, u8, &.{ plan.text, scratch });
    const after = try Image.scan(a, p, text, index) orelse return null;
    if (!fits(before, after, plan.joins, after.pc[after.lines.len] - 1)) return null;
    const best = try @import("display_compaction.zig").compact(a, p, after, text, pages);
    return try allocator.dupe(u8, best);
}

const Plan = struct { text: Text, cut: usize, joins: usize };
fn packets(a: Allocator, p: ast.Program, before: Image, fs: []const loops.Function) !?Plan {
    var cut: usize = 0;
    var buf: std.Io.Writer.Allocating = .init(a);
    const w = &buf.writer;
    var last: usize = 0;
    var joins: usize = 0;
    for (fs, 0..) |f, i| {
        if (p.findFunction(f.name) == null) continue;
        const label = try std.fmt.allocPrint(a, prefix ++ "{d}", .{i});
        const part = try runs.plan(a, before.lines[f.first..f.end], save, label) orelse continue;
        for (before.lines[last..f.first]) |line| try w.print("{s}\n", .{line});
        try w.writeAll(part.text);
        if (last == 0) cut = buf.written().len;
        last = f.end;
        joins += part.joins;
    }
    if (last == 0) return null;
    for (before.lines[last..]) |line| try w.print("{s}\n", .{line});
    return .{ .text = buf.written(), .cut = cut, .joins = joins };
}
fn fits(before: Image, after: Image, joins: usize, slot: u32) bool {
    const end = after.pc[after.lines.len];
    if (end >= before.pc[before.lines.len] or after.labels.get(save) != slot or
        after.labels.count() != before.labels.count() + joins + 1 or !pages(before, after)) return false;
    var keys = before.labels.keyIterator();
    while (keys.next()) |key| if (!after.labels.contains(key.*)) return false;
    return true;
}

// The table and every instruction that could be read past it must be
// identical, including the address bytes of references to distant data.
// All references here have fixed widths and ordinary RAM addresses.
fn stableWindow(before: Image, after: Image, base: u32) bool {
    const stop = base + 256;
    if (stop > after.pc[after.lines.len]) return false;
    var j: usize = 0;
    for (before.lines, 0..) |raw, i| {
        const pc = before.pc[i];
        if (pc >= stop) break;
        if (pc < base or pc == before.pc[i + 1]) continue;
        while (j < after.lines.len and (after.pc[j] < pc or after.pc[j] == after.pc[j + 1])) j += 1;
        if (j >= after.lines.len or after.pc[j] != pc or after.pc[j + 1] != before.pc[i + 1] or !same(raw, after.lines[j])) return false;
        const t = trim(raw);
        const op = machine.Instruction.parse(t) orelse {
            if (!std.mem.startsWith(u8, t, ".byte ") and !std.mem.startsWith(u8, t, ".fill ") and !same(t, ".word 0")) return false;
            continue;
        };
        const name = switch (op.operand) {
            .direct => |ref| ref.name,
            .indexed => |idx| idx.base.name,
            .immediate => |v| if (machine.integer(v) == null) return false else continue,
            else => continue,
        };
        if (before.labels.get(name) != after.labels.get(name)) return false;
    }
    return true;
}

// Only the compiler's own protected pointer and balanced spills may
// observe low memory. The literal audit and the occupancy proof constrain
// all indirect data accesses. No record address may change.
pub fn addresses(before: Image, after: Image, root: Text, checked: []const usize) bool {
    return checkAddresses(before, after, root, checked, false, &.{});
}

// After display compaction, screen and color literals can also be stored from X.
// Preserve the original producer-side restriction before that pass.
pub fn finalAddresses(before: Image, after: Image, root: Text, checked: []const usize) bool {
    return checkAddresses(before, after, root, checked, true, &.{});
}

// Only after the late layout pass proves the exact table load sites.
pub fn boundedAddresses(before: Image, after: Image, root: Text, checked: []const usize, bounded: []const usize) bool {
    return checkAddresses(before, after, root, checked, true, bounded);
}

fn checkAddresses(before: Image, after: Image, root: Text, checked: []const usize, compacted: bool, bounded: []const usize) bool {
    const base = before.labels.get(root) orelse return false;
    if (after.labels.get(root) != base) return false;
    for (before.lines, 0..) |line, i| {
        const t = trim(line);
        const op = machine.Instruction.parse(t) orelse continue;
        switch (op.op) {
            .tsx, .txs, .sed, .sei, .cli, .brk, .rti => return false,
            .jsr, .jmp, .bcc, .bcs, .bne, .beq, .bmi, .bpl, .bvc, .bvs => {
                if (op.op == .jsr and same(t, "jsr $ffe4")) continue;
                if (op.operand != .direct or !same(trim(t[3..]), op.operand.direct.name)) return false;
                continue;
            },
            else => {},
        }
        switch (op.operand) {
            .none => {},
            .immediate => |v| {
                if ((machine.integer(v) orelse 256) <= 255) continue;
                if (v.len < 2 or (v[0] != '<' and v[0] != '>')) return false;
                const ref = machine.parseOperand(v[1..]);
                if (ref != .direct or ref.direct.offset != 0 or before.labels.get(ref.direct.name) != base or after.labels.get(ref.direct.name) != base) return false;
            },
            .address => |addr| {
                if (compacted and op.op == .stx and display(addr, 1)) continue;
                if (op.op != .sta or (!display(addr, 1) and addr != 0xd020)) return false;
            },
            .unknown => {
                const idx = @import("absolute_index_bounds.zig").parse(t) orelse return false;
                if (op.op != .sta or !display(idx.address, 256)) return false;
            },
            .direct => |ref| {
                if (same(ref.name, "zeropage_ptr_tmp") or (same(ref.name, "zeropage_keyboard_key") and ref.offset == 0)) continue;
                if (before.model.resolveObject(ref, 1) == null or after.model.resolveObject(ref, 1) == null) return false;
            },
            .indexed => |idx| {
                const name = idx.base.name;
                const old = before.labels.get(name) orelse return false;
                const now = after.labels.get(name) orelse return false;
                if (old == now and op.op == .lda and idx.base.offset == 0 and
                    (std.mem.startsWith(u8, name, "zeropage_loop_step_") or std.mem.startsWith(u8, name, "zeropage_selector_add_")))
                {
                    if (std.mem.indexOfScalar(usize, bounded, i) == null and !stableWindow(before, after, old)) return false;
                    continue;
                }
                if (std.mem.indexOfScalar(usize, checked, i) == null) return false;
                if (old != now and op.op != .sta) {
                    const loc = before.model.labels.get(name) orelse return false;
                    const frame = before.model.frames.items[loc.frame];
                    const first = @as(i64, now) + idx.base.offset;
                    if (first < 0x801 or (first & 255) + frame.bytes - loc.offset - idx.base.offset > 256) return false;
                }
            },
            .indirect => if (op.op != .lda and op.op != .sta) return false,
        }
    }
    return true;
}

// Called only after successful table placement and loop rotation. The
// clear loop owns the remaining private padding. Split off its last byte
// so the map records real scratch and all previous data stays initialized.
pub fn indirect(a: Allocator, p: ast.Program, assembly: Text, index: u32) !?Text {
    const gap = "    .fill 2,0\n; zeropage_section_end owner=compiler:clear_unrolled kind=code\n";
    if (std.mem.count(u8, assembly, gap) != 1 or std.ascii.indexOfIgnoreCase(assembly, save) != null or
        std.ascii.indexOfIgnoreCase(assembly, prefix) != null or p.zeropage_options.image.load_addr != 0x801) return null;
    const proof = try @import("occupancy.zig").prove(a, p) orelse return null;
    const root = try std.mem.concat(a, u8, &.{ "main_", proof.root });
    const before = try Image.scan(a, p, assembly, index) orelse return null;
    const loc = before.model.resolve(.{ .name = root }, proof.bytes) orelse return null;
    if (loc.offset != 0 or !same(before.model.frames.items[loc.frame].owner, "main")) return null;
    const fs = try loops.collectFunctions(a, before.lines);
    const checked = try @import("constant_placement.zig").checkedReads(a, p, before, fs.items) orelse return null;
    const plan = try packets(a, p, before, fs.items) orelse return null;
    const start = std.mem.indexOf(u8, plan.text, gap) orelse return null;
    if (start + gap.len >= plan.cut) return null;
    const head = try std.mem.concat(a, u8, &.{ plan.text[0..start], "    .fill 1,0\n; zeropage_section_end owner=compiler:clear_unrolled kind=code\n", scratch, plan.text[start + gap.len .. plan.cut] });
    const tail = plan.text[plan.cut..];
    const trial = try std.mem.concat(a, u8, &.{ head, tail });
    const initial = try Image.scan(a, p, trial, index) orelse return null;
    const slot = (before.labels.get("zeropage_clear_unrolled") orelse return null) + 108;
    // The section must end with a physical return. Padding after it can
    // shift the following functions without creating a new executed edge.
    if (!std.mem.endsWith(u8, std.mem.trimEnd(u8, head, " \t\r\n"), "    rts")) return null;
    const boundary = std.mem.count(u8, head, "\n");
    if (boundary >= initial.lines.len or !std.mem.startsWith(u8, initial.lines[boundary], "; zeropage_section_end owner=function:")) return null;
    const cut = initial.pc[boundary];
    // Estimate alignment cheaply, then reparse and verify the actual
    // conditional clear alignment and all taken branch pages.
    for (0..65) |n| {
        if (!shiftedPages(before, initial, cut, @intCast(n))) continue;
        const text = if (n == 0) trial else try std.fmt.allocPrint(a, "{s}    .fill {d},0\n{s}", .{ head, n, tail });
        const after = if (n == 0) initial else try Image.scan(a, p, text, index) orelse return null;
        if (!fits(before, after, plan.joins, slot) or !addresses(before, after, root, checked)) return null;
        return try @import("display_layout.zig").compact(a, p, before, checked, after, boundary, @intCast(n), root) orelse text;
    }
    return null;
}
