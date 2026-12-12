// Once store sharing makes a branch short, pack whole returning routines
// around it. Compare each branch with its original post-operand PC, even
// when two functions change order. No profile or application names needed.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const loops = @import("loop_invariants.zig");
const storage = @import("storage_model.zig");
const Image = @import("constant_placement.zig").Image;
const Text = []const u8;
const Allocator = std.mem.Allocator;
const fmt = std.fmt.allocPrint;

fn trim(t: Text) Text {
    return std.mem.trim(u8, t, " \t\r");
}

// A bundle includes the code, any private fill and read-only tables,
// and its static frame. Never split a frame or move a fallthrough.
fn closed(lines: []const Text, f: loops.Function, next: loops.Function) bool {
    if (f.first >= f.end or f.end + 1 >= next.first) return false;
    if (!std.mem.eql(u8, layout.label(trim(lines[f.first])) orelse return false, f.name)) return false;
    var end = f.end;
    while (end > f.first and trim(lines[end - 1]).len == 0) end -= 1;
    if (end == f.first or !std.mem.eql(u8, trim(lines[end - 1]), "rts")) return false;
    var frame = false;
    for (lines[f.end + 1 .. next.first - 1]) |line| {
        const t = trim(line);
        if (storage.sectionOwner(t, "static_frame")) |owner| {
            if (frame or !std.mem.eql(u8, owner, f.name)) return false;
            frame = true;
        }
        if (t.len == 0 or t[0] == ';' or layout.label(t) != null or storage.dataBytes(t) != null) continue;
        if (!std.mem.startsWith(u8, t, ".fill ") or !std.mem.endsWith(u8, t, ",0")) return false;
    }
    return frame;
}

test "routine swaps require a return, matching frame and no trailing execution" {
    const lines = [_]Text{ "draw:", "rts", "; end", "    .fill 3,0", "; zeropage_section_begin owner=function:draw kind=static_frame", "slot:", ".byte 0", "; end", "; next" };
    const f: loops.Function = .{ .name = "draw", .first = 0, .end = 2 };
    const next: loops.Function = .{ .name = "next", .first = 9, .end = 10 };
    try std.testing.expect(closed(&lines, f, next));
    var altered = lines;
    altered[1] = "nop";
    try std.testing.expect(!closed(&altered, f, next));
    altered = lines;
    altered[4] = "; zeropage_section_begin owner=function:other kind=static_frame";
    try std.testing.expect(!closed(&altered, f, next));
    altered = lines;
    altered[3] = "jsr other";
    try std.testing.expect(!closed(&altered, f, next));
}

const Edge = struct { from: u32, to: u32 };
fn clearSafe(old: Image, new: Image) bool {
    const start = old.labels.get("clearScreen") orelse return false;
    const now = new.labels.get("clearScreen") orelse return false;
    return old.labels.get("clearScreenLoop") != start + 4 or new.labels.get("clearScreenLoop") == now + 4;
}

// Keep one row per source line, including removed rows, to bind the
// placement checks to the same branch before and after the permutation.
fn edges(a: Allocator, old: Image, new: Image, source: []const usize, shortened: usize) !?[]Edge {
    if (source.len != new.lines.len) return null;
    var result: std.ArrayList(Edge) = .empty;
    for (new.lines, 0..) |line, i| {
        const op = machine.Instruction.parse(line) orelse continue;
        if (!layout.conditional(op.op)) continue;
        const dest = new.labels.get(op.operand.direct.name) orelse return null;
        const prior = source[i];
        if (prior != shortened) {
            if (!std.mem.eql(u8, line, old.lines[prior])) return null;
            const was = old.labels.get(op.operand.direct.name) orelse return null;
            if ((old.pc[prior] + 2) >> 8 != was >> 8) continue;
        }
        try result.append(a, .{ .from = new.pc[i] + 2, .to = dest });
    }
    return result.items;
}

fn fits(branches: []const Edge, cut: u32, pad: u32) bool {
    for (branches) |edge| {
        // No instruction straddles the cut. A branch ending exactly
        // at it still belongs to the preceding block.
        const from = if (edge.from > cut) edge.from + pad else edge.from;
        const to = if (edge.to >= cut) edge.to + pad else edge.to;
        if (from >> 8 != to >> 8) return false;
    }
    return true;
}

test "page cost follows the branch operand and the relocated destination" {
    const branches = [_]Edge{.{ .from = 0x1efd, .to = 0x1f10 }};
    try std.testing.expect(!fits(&branches, 0x1e00, 2));
    try std.testing.expect(fits(&branches, 0x1e00, 3));
    try std.testing.expect(!fits(&branches, 0x1efd, 3));
}

pub fn compact(a: Allocator, p: ast.Program, original: Image, checked: []const usize, old: Image, boundary: usize, padding: u32, root: Text) !?Text {
    const functions = (try loops.collectFunctions(a, old.lines)).items;
    const fi = for (functions, 0..) |f, i| {
        if (f.end == boundary + @as(usize, @intFromBool(padding != 0))) break i;
    } else return null;
    const f = functions[fi];
    const i = f.first + 1;
    if (i + 7 >= boundary or !std.mem.eql(u8, layout.label(trim(old.lines[f.first])) orelse return null, f.name)) return null;
    const load = machine.Instruction.parse(old.lines[i]) orelse return null;
    if (load.op != .lda or load.operand != .direct or old.model.resolveObject(load.operand.direct, 1) == null) return null;
    const branch = machine.Instruction.parse(old.lines[i + 2]) orelse return null;
    const inverse = @import("short_branches.zig").inverse(branch.op) orelse return null;
    const jump = machine.Instruction.parse(old.lines[i + 3]) orelse return null;
    if (jump.op != .jmp or jump.operand != .direct or jump.operand.direct.offset != 0) return null;
    const lines = try a.dupe(Text, old.lines);
    if (padding != 0) {
        if (!std.mem.eql(u8, trim(lines[boundary]), try fmt(a, ".fill {d},0", .{padding}))) return null;
        lines[boundary] = "";
    }
    const count = @import("display_compaction.zig").liftPrefix(lines, i, true) orelse return null;
    const short = i + count + 2;
    if (short + 2 >= boundary) return null;
    // The original conditional skips exactly the JMP. Both new paths
    // are cheaper if the inverted branch is short and stays in page.
    lines[short] = try fmt(a, "    {s} {s}", .{ @tagName(inverse), jump.operand.direct.name });
    lines[short + 1] = "";
    // Compact removed lines while preserving original blank lines.
    const indices = try a.alloc(usize, lines.len);
    var length: usize = 0;
    var first_cut: usize = 0;
    for (lines, 0..) |line, k| {
        if (k == boundary) first_cut = length;
        if (line.len == 0 and old.lines[k].len != 0) continue;
        lines[length] = line;
        indices[length] = k;
        length += 1;
    }
    const compacted = lines[0..length];
    const order = indices[0..length];
    const moved = (try loops.collectFunctions(a, compacted)).items;
    if (moved.len != functions.len or moved[fi].end != first_cut) return null;
    var best: ?Text = null;
    var size = old.pc[old.lines.len];
    for ([_]bool{ false, true }) |swap| {
        var cut = first_cut;
        if (swap) {
            if (fi + 3 >= functions.len) break;
            const left = moved[fi + 1];
            const right = moved[fi + 2];
            const last = moved[fi + 3];
            if (!closed(compacted, moved[fi], left) or !closed(compacted, left, right) or !closed(compacted, right, last)) break;
            const lo = left.first - 1;
            const mid = right.first - 1;
            const end = last.first - 1;
            std.mem.rotate(Text, compacted[lo..end], mid - lo);
            std.mem.rotate(usize, order[lo..end], mid - lo);
            cut = lo + end - mid;
        }
        const raw = try std.mem.join(a, "\n", compacted);
        const trial = try Image.scan(a, p, raw, old.index_bytes) orelse continue;
        const branches = try edges(a, old, trial, order, short) orelse continue;
        const pc = trial.pc[cut];
        var offset: usize = 0;
        for (compacted[0..cut]) |line| offset += line.len + 1;
        var attempt = std.heap.ArenaAllocator.init(a);
        defer attempt.deinit();
        // The only conditional alignment follows clearScreen. Its
        // shortest encoding is the four-byte entry without a jump.
        const clear = trial.labels.get("clearScreen") orelse continue;
        const loop = trial.labels.get("clearScreenLoop") orelse continue;
        if (loop < clear + 4) continue;
        const minimum = trial.pc[trial.lines.len] - (loop - clear - 4);
        for (0..65) |n| {
            if (minimum + n >= size) break;
            if (!fits(branches, pc, @intCast(n))) continue;
            _ = attempt.reset(.retain_capacity);
            const tmp = attempt.allocator();
            const text = if (n == 0) raw else try fmt(tmp, "{s}    .fill {d},0\n{s}", .{ raw[0..offset], n, raw[offset..] });
            const after = if (n == 0) trial else try Image.scan(tmp, p, text, old.index_bytes) orelse continue;
            const end = after.pc[after.lines.len];
            if (end >= size) continue;
            if (!clearSafe(old, after) or after.labels.count() != old.labels.count()) continue;
            // Conditional clear alignment can change the shift of the
            // runtime. Recompute every real branch after the final scan.
            const final_order = if (n == 0) order else try std.mem.concat(tmp, usize, &.{ order[0..cut], &.{0}, order[cut..] });
            const actual = try edges(tmp, old, after, final_order, short) orelse continue;
            if (!fits(actual, 0, 0)) continue;
            if (!@import("display_placement.zig").addresses(original, after, root, checked)) continue;
            best = try a.dupe(u8, text);
            size = end;
            break;
        }
        if (best != null and size == trial.pc[trial.lines.len]) break;
    }
    return best;
}
