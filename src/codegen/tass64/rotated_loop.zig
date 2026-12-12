// Loop versioning for a certified, private word recurrence. Capture the
// exact instructions immediately after inlining. Install only after startup
// placement proves a private gap and the loop still matches byte for byte.
const std = @import("std");
const ast = @import("../../ast.zig");
const layout = @import("branch_layout.zig");
const machine = @import("instruction.zig");
const Image = @import("constant_placement.zig").Image;
const Text = []const u8;
const Allocator = std.mem.Allocator;
const fmt = std.fmt.allocPrint;
fn trim(t: Text) Text {
    return std.mem.trim(u8, t, " \t\r");
}
fn same(x: Text, y: Text) bool {
    return std.mem.eql(u8, x, y);
}

pub const Plan = struct {
    original: Text,
    replacement: Text,
    code: Text,
    prefix: Text,
    owner: Text,
    width: u32,

    // Only called with the output of startup_placement. Its range checks
    // cover every byte between the jump and the relocated argument words.
    pub fn apply(self: Plan, a: Allocator, p: ast.Program, assembly: Text, index_bytes: u32) !?Text {
        if (std.mem.count(u8, assembly, self.original) != 1) return null;
        const image = try Image.scan(a, p, assembly, index_bytes) orelse return null;
        const gap = for (image.lines, 0..) |line, i| {
            if (same(trim(line), "jmp zeropage_resume_init")) break i + 1;
        } else return null;
        if (gap + 1 >= image.lines.len or !same(trim(image.lines[gap + 1]), "; zeropage_section_end owner=function:main kind=code")) return null;
        const bytes = image.pc[gap + 1] - image.pc[gap];
        if (!same(trim(image.lines[gap]), try fmt(a, ".fill {d},0", .{bytes}))) return null;
        // Place all branches and destinations in one page. The two arms
        // each contain two loads of either an immediate or a RAM byte.
        const start = std.mem.alignForward(u32, image.pc[gap], 256);
        const lead = start - image.pc[gap];
        const after = image.pc[gap + 1];
        if (lead + self.width > bytes) return null;
        var out: std.Io.Writer.Allocating = .init(a);
        const w = &out.writer;
        try w.writeAll(try std.mem.join(a, "\n", image.lines[0..gap]));
        try w.writeByte('\n');
        if (lead != 0) try w.print("    .fill {d},0\n", .{lead});
        try w.print("; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=compiler:rotate_{s} kind=code lifetime=static address=near\n{s}", .{ self.owner, self.code });
        if (start + self.width < after) try w.print("    .fill {d},0\n", .{after - start - self.width});
        try w.print("; zeropage_section_end owner=compiler:rotate_{s} kind=code\n", .{self.owner});
        try w.writeAll(try std.mem.join(a, "\n", image.lines[gap + 2 ..]));
        const edited = try std.mem.replaceOwned(u8, a, out.written(), self.original, self.replacement);
        const final = try Image.scan(a, p, edited, index_bytes) orelse return null;
        if (final.labels.count() != image.labels.count() + 5 or final.pc[final.lines.len] != image.pc[image.lines.len] or
            final.labels.get(try fmt(a, "{s}rotate", .{self.prefix})) != start) return null;
        var entries = image.labels.iterator();
        while (entries.next()) |e| if (final.labels.get(e.key_ptr.*) != e.value_ptr.*) return null;
        return try @import("clear_loop.zig").inGap(a, p, edited, final, start + self.width, after) orelse edited;
    }
};

const Arm = struct {
    first: Text,
    second: Text,
    first_page: u8,
    second_page: u8,
};

const Reader = struct {
    lines: []const Text,
    i: usize,
    fn take(r: *Reader, t: Text) bool {
        if (r.i >= r.lines.len or !same(trim(r.lines[r.i]), t)) return false;
        r.i += 1;
        return true;
    }
    fn name(r: *Reader, op: machine.Op) ?Text {
        if (r.i >= r.lines.len) return null;
        const inst = machine.Instruction.parse(trim(r.lines[r.i])) orelse return null;
        if (inst.op != op or inst.operand != .direct or inst.operand.direct.offset != 0) return null;
        r.i += 1;
        return inst.operand.direct.name;
    }
    fn value(r: *Reader, width: *u32) ?Text {
        if (r.i >= r.lines.len) return null;
        const line = r.lines[r.i];
        const op = machine.Instruction.parse(trim(line)) orelse return null;
        if (op.op != .lda) return null;
        switch (op.operand) {
            .direct => width.* += 1,
            .immediate => {},
            else => return null,
        }
        r.i += 1;
        return line;
    }
    fn skipLabels(r: *Reader) void {
        while (r.i < r.lines.len and layout.label(trim(r.lines[r.i])) != null) r.i += 1;
    }
    fn page(r: *Reader) ?u8 {
        if (r.i >= r.lines.len) return null;
        const inst = machine.Instruction.parse(trim(r.lines[r.i])) orelse return null;
        if (inst.op != .adc or inst.operand != .immediate) return null;
        const n = machine.integer(inst.operand.immediate) orelse return null;
        if (n < 2 or n > 255) return null;
        r.i += 1;
        return @intCast(n);
    }
    fn arm(r: *Reader, low: Text, width: *u32) ?Arm {
        if (!r.take("adc #0") or !r.take("sta zeropage_ptr_tmp") or !r.take("txa")) return null;
        const first_page = r.page() orelse return null;
        if (!r.take("sta zeropage_ptr_tmp+1") or !r.take("ldy #0")) return null;
        const first = r.value(width) orelse return null;
        if (!r.take("sta (zeropage_ptr_tmp),y") or !same(r.name(.lda) orelse return null, low) or
            !r.take("clc") or !r.take("adc #0") or !r.take("txa")) return null;
        const second_page = r.page() orelse return null;
        if (!r.take("sta zeropage_ptr_tmp+1")) return null;
        const second = r.value(width) orelse return null;
        if (!r.take("sta (zeropage_ptr_tmp),y")) return null;
        return .{ .first = first, .second = second, .first_page = first_page, .second_page = second_page };
    }
};

// This is a consumer of the successful inliner only. Its producer replay
// proves the count, capture, protected cache, indirect stores and controls.
// The ready label is emitted only after the binary index proof succeeds.
pub fn plan(a: Allocator, prior: Text, assembly: Text) !?Plan {
    if (std.mem.indexOf(u8, assembly, "_ready:") == null) return null;
    var list: std.ArrayList(Text) = .empty;
    var it = std.mem.splitScalar(u8, assembly, '\n');
    while (it.next()) |line| try list.append(a, line);
    const lines = list.items;
    var owner: ?Text = null;
    const ready = for (lines, 0..) |line, i| {
        const t = trim(line);
        if (@import("storage_model.zig").sectionOwner(t, "code")) |name| owner = name;
        if (std.mem.startsWith(u8, t, "zeropage_loop_inline_") and std.mem.endsWith(u8, t, "_ready:")) break i;
    } else return null;
    const label = trim(lines[ready]);
    if (std.ascii.indexOfIgnoreCase(prior, label) != null) return null;
    // The pipeline frees the inlined image before placement runs.
    const prefix = try a.dupe(u8, label[0 .. label.len - "ready:".len]);
    const jump = try fmt(a, "    jmp {s}ready\n", .{prefix});
    const entry = try fmt(a, "{s}entry:", .{prefix});
    const begin = for (lines[0..ready], 0..) |line, i| {
        if (same(trim(line), entry)) break i;
    } else return null;
    if (begin < 2 or ready < begin + 12 or ready + 6 >= lines.len) return null;
    var r = Reader{ .lines = lines, .i = begin + 4 };
    const formal = r.name(.ldy) orelse return null;
    if (!r.take(try fmt(a, "beq {s}seed", .{prefix}))) return null;
    const stride = r.i;
    r.i += 1;
    const state = r.name(.adc) orelse return null;
    if (!same(r.name(.sta) orelse return null, state)) return null;
    r.i = ready - 1;
    const capture = r.name(.ldy) orelse return null;
    r.i += 1;
    const low = r.name(.sta) orelse return null;
    r.i += 3;
    if (!std.mem.startsWith(u8, trim(lines[r.i]), "; regional leaf inline ")) return null;
    r.i += 1;
    r.skipLabels();
    const mask = r.i;
    if (r.name(.lsr) == null or r.name(.ror) == null) return null;
    r.skipLabels();
    const otherwise = r.name(.bcc) orelse return null;
    r.skipLabels();
    // Four immediate value loads need 99 bytes in total. Each absolute
    // value load adds one byte. Image.scan verifies the final extent.
    var width: u32 = 99;
    if (!r.take("clc")) return null;
    const yes = r.arm(low, &width) orelse return null;
    const join = r.name(.jmp) orelse return null;
    while (r.take("nop")) {}
    if (!r.take(try fmt(a, "{s}:", .{otherwise}))) return null;
    r.skipLabels();
    const no = r.arm(low, &width) orelse return null;
    if (!r.take(try fmt(a, "{s}:", .{join}))) return null;
    r.skipLabels();
    const counter = r.name(.inc) orelse return null;
    const top = r.name(.jmp) orelse return null;
    while (r.take("nop")) {}
    if (r.i >= lines.len) return null;
    const end = r.i;
    const done = layout.label(trim(lines[end])) orelse return null;
    const first = for (lines[0..begin], 0..) |line, i| {
        if (same(layout.label(trim(line)) orelse continue, top)) break i;
    } else return null;
    r.i = first + 1;
    if (!same(r.name(.lda) orelse return null, counter)) return null;
    const cmp = r.i;
    const compare = machine.Instruction.parse(trim(lines[cmp])) orelse return null;
    if (compare.op != .cmp or compare.operand != .immediate or
        (machine.integer(compare.operand.immediate) orelse 256) > 32) return null;
    r.i += 1;
    const body = r.name(.bcc) orelse return null;
    if (!same(r.name(.jmp) orelse return null, done) or !r.take(try fmt(a, "{s}:", .{body}))) return null;
    for ([_]Text{ capture, formal }) |source| {
        while (r.i < begin and std.mem.startsWith(u8, trim(lines[r.i]), ";")) r.i += 1;
        if (!same(r.name(.sta) orelse return null, source)) return null;
    }
    while (r.i < begin and std.mem.startsWith(u8, trim(lines[r.i]), ";")) r.i += 1;
    if (r.i != begin) return null;
    const original = try std.mem.join(a, "\n", lines[first .. end + 1]);
    if (std.mem.count(u8, original, jump) != 2) return null;
    const replacement = try std.mem.replaceOwned(u8, a, original, jump, try fmt(a, "    jmp {s}binary\n", .{prefix}));

    var out: std.Io.Writer.Allocating = .init(a);
    const w = &out.writer;
    // Only nonzero iterations take this backedge. CMP left carry clear.
    // X still holds the published high byte across both pointer stores.
    try w.print("{s}rotate:\n    sta {s}\n    sta {s}\n    tay\n", .{ prefix, capture, formal });
    for (lines[stride .. stride + 3]) |line| try w.print("{s}\n", .{line});
    try w.print("    bcc {0s}high\n    inx\n{0s}high:\n    stx {1s}+1\n{0s}binary:\n", .{ prefix, state });
    for (lines[ready + 1 .. ready + 5]) |line| try w.print("{s}\n", .{line});
    for (lines[mask .. mask + 2]) |line| try w.print("{s}\n", .{line});
    // On the set edge reduce the first page by one to absorb carry.
    // The second high addition resets C on both paths and replaces V.
    try w.print("    sta zeropage_ptr_tmp\n    ldy #0\n    txa\n    bcs {s}set\n", .{prefix});
    for ([_]Arm{ no, yes }, 0..) |values, arm| {
        if (arm == 1) try w.print("{s}set:\n", .{prefix});
        try w.print("    adc #{d}\n    sta zeropage_ptr_tmp+1\n{s}\n    sta (zeropage_ptr_tmp),y\n    txa\n    clc\n    adc #{d}\n    sta zeropage_ptr_tmp+1\n{s}\n    sta (zeropage_ptr_tmp),y\n", .{ values.first_page - arm, values.first, values.second_page, values.second });
        if (arm == 0) try w.print("    jmp {s}next\n", .{prefix});
    }
    try w.print("{0s}next:\n    inc {1s}\n    lda {1s}\n{2s}\n    bcc {0s}rotate\n    jmp {3s}\n", .{ prefix, counter, lines[cmp], done });
    return .{ .original = original, .replacement = replacement, .code = out.written(), .prefix = prefix, .owner = try a.dupe(u8, owner orelse return null), .width = width };
}
