// Final placement for closed direct-address images. All data uses must be
// symbolic or fixed display stores. No indirect RAM or stack observations.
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
        if ((before.pc[i] + 2) >> 8 == old >> 8 and (after.pc[j] + 2) >> 8 != new >> 8) return false;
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
        if (old == start + 4 and now != next + 4) return false;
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
    var buf: std.Io.Writer.Allocating = .init(a);
    const w = &buf.writer;
    var last: usize = 0;
    var joins: usize = 0;
    for (fs.items, 0..) |f, i| {
        if (p.findFunction(f.name) == null) continue;
        const label = try std.fmt.allocPrint(a, prefix ++ "{d}", .{i});
        const part = try runs.plan(a, before.lines[f.first..f.end], save, label) orelse continue;
        for (before.lines[last..f.first]) |line| try w.print("{s}\n", .{line});
        try w.writeAll(part.text);
        last = f.end;
        joins += part.joins;
    }
    if (last == 0) return null;
    for (before.lines[last..]) |line| try w.print("{s}\n", .{line});
    try w.writeAll(scratch);
    const after = try Image.scan(a, p, buf.written(), index) orelse return null;
    const end = after.pc[after.lines.len];
    if (end >= before.pc[before.lines.len] or after.labels.get(save) != end - 1 or
        after.labels.count() != before.labels.count() + joins + 1 or !pages(before, after)) return null;
    var keys = before.labels.keyIterator();
    while (keys.next()) |key| if (!after.labels.contains(key.*)) return null;
    const best = try @import("display_compaction.zig").compact(a, p, after, buf.written(), pages);
    return try allocator.dupe(u8, best);
}
