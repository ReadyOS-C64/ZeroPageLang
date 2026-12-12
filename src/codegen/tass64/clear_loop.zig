// Loop duplication is legal only for the exact runtime clear. X starts
// at zero, increments after four ordered stores, and wraps after 256 trips.
const std = @import("std");
const runtime = @import("runtime.zig");
const placement = @import("constant_placement.zig");
const ast = @import("../../ast.zig");
const Text = []const u8;
const Allocator = std.mem.Allocator;
const same = std.mem.eql;
const label = "zeropage_clear_unrolled";
const body =
    \\    sta $0400,x
    \\    sta $0500,x
    \\    sta $0600,x
    \\    sta $06e8,x
    \\    inx
    \\
;
const tail = "clearScreenLoop:\n" ++ body ++ "    bne clearScreenLoop\n    rts\n";

pub fn routine(a: Allocator, text: Text) !?Text {
    var buf: std.Io.Writer.Allocating = .init(a);
    try runtime.emitClearScreenRoutine(&buf.writer);
    const clear = buf.written();
    if (std.mem.indexOf(u8, text, clear) == null or
        !std.mem.startsWith(u8, clear, "clearScreen:\n    ldx #0\n    lda #32\n") or
        !std.mem.endsWith(u8, clear, tail) or std.mem.count(u8, text, "clearScreenLoop") != 3) return null;
    return clear;
}

pub fn emit(w: *std.Io.Writer, name: Text, copies: u32) !void {
    try w.print("{s}:\n", .{name});
    for (0..copies) |_| try w.writeAll(body);
    try w.print("    bne {s}\n    rts\n", .{name});
}

const Choice = struct { copies: u32, width: u32 };
fn choose(start: u32, capacity: u32) ?Choice {
    // A ninth copy would not divide 256. Sixteen would exceed the
    // signed backedge range. Price the branch from its following PC.
    for ([_]u32{ 8, 4, 2 }) |copies| {
        const width = 13 * copies + 3;
        if (width <= capacity and (start & 255) + width <= 256)
            return .{ .copies = copies, .width = width };
    }
    return null;
}

test "clear duplication uses the largest exact divisor with a same-page latch" {
    try std.testing.expectEqual(8, choose(0x995, 107).?.copies);
    try std.testing.expectEqual(4, choose(0x996, 107).?.copies);
    try std.testing.expectEqual(4, choose(0x900, 106).?.copies);
    try std.testing.expectEqual(2, choose(0x900, 54).?.copies);
    try std.testing.expect(choose(0x900, 28) == null);
    try std.testing.expect(choose(0x9e4, 109) == null);
}

test "clear duplication refuses altered bodies and extra entries" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var buf: std.Io.Writer.Allocating = .init(a);
    try runtime.emitClearScreenRoutine(&buf.writer);
    const clear = buf.written();
    try std.testing.expect(try routine(a, clear) != null);
    for ([_]Text{ "jmp clearScreenLoop", "bne clearScreenLoop", "jsr clearScreenLoop" }) |edge|
        try std.testing.expect(try routine(a, try std.mem.concat(a, u8, &.{ clear, edge })) == null);
    for ([_]Text{ "ldx #0", "lda #32", "sta $06e8,x", "inx", "bne clearScreenLoop", "rts" }) |frag|
        try std.testing.expect(try routine(a, try std.mem.replaceOwned(u8, a, clear, frag, "nop")) == null);
}

// Called only with the unclaimed suffix of the gap proved private by
// startup placement and the validated rotation. Check the separate
// three-byte patch site for aliases. The old entry and loop PCs, stack
// return address and all other instruction and data addresses stay put.
pub fn inGap(a: Allocator, p: ast.Program, text: Text, image: placement.Image, start: u32, end: u32) !?Text {
    if (start >= end or p.zeropage_options.declared or p.module_bindings.len != 0 or
        std.ascii.indexOfIgnoreCase(text, label) != null) return null;
    const choice = choose(start, end - start) orelse return null;
    _ = try routine(a, text) orelse return null;
    const patch = image.labels.get("clearScreenLoop") orelse return null;
    if (!placement.unobserved(image, patch, patch + 3)) return null;
    const gap = for (image.lines, 0..) |line, i| {
        if (image.pc[i] != start or image.pc[i + 1] != end) continue;
        const expected = try std.fmt.allocPrint(a, "    .fill {d},0", .{end - start});
        if (same(u8, line, expected)) break i;
    } else return null;
    if (gap + 1 >= image.lines.len or !std.mem.startsWith(u8, image.lines[gap + 1], "; zeropage_section_end owner=compiler:rotate_")) return null;
    var buf: std.Io.Writer.Allocating = .init(a);
    const w = &buf.writer;
    for (image.lines[0..gap]) |line| try w.print("{s}\n", .{line});
    try w.print("{s}\n; zeropage_section_begin owner=compiler:clear_unrolled kind=code lifetime=static address=near\n", .{image.lines[gap + 1]});
    try emit(w, label, choice.copies);
    if (start + choice.width < end) try w.print("    .fill {d},0\n", .{end - start - choice.width});
    try w.writeAll("; zeropage_section_end owner=compiler:clear_unrolled kind=code\n");
    try w.writeAll(try std.mem.join(a, "\n", image.lines[gap + 2 ..]));
    // Only the first absolute store changes. The remainder is unreachable
    // and keeps the original runtime extent, including any alignment jump.
    const edited = try std.mem.replaceOwned(u8, a, buf.written(), "clearScreenLoop:\n    sta $0400,x\n", "clearScreenLoop:\n    jmp " ++ label ++ "\n");
    const final = try placement.Image.scan(a, p, edited, image.index_bytes) orelse return null;
    if (final.pc[final.lines.len] != image.pc[image.lines.len] or final.labels.get(label) != start or
        final.labels.count() != image.labels.count() + 1) return null;
    var entries = image.labels.iterator();
    while (entries.next()) |e| if (final.labels.get(e.key_ptr.*) != e.value_ptr.*) return null;
    return edited;
}
