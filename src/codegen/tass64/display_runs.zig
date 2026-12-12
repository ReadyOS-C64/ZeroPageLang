// Local plans for display stores. The caller must separately certify the
// private save byte, closed code, stack observers and the final image layout.
const std = @import("std");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const Text = []const u8;
const Allocator = std.mem.Allocator;
const fmt = std.fmt.allocPrint;

fn trim(s: Text) Text {
    return std.mem.trim(u8, s, " \t\r");
}
fn same(a: Text, b: Text) bool {
    return std.mem.eql(u8, a, b);
}
const Store = struct { value: u8, target: Text };
fn store(lines: []const Text, i: usize) ?Store {
    if (i + 1 >= lines.len) return null;
    const load = trim(lines[i]);
    const write = trim(lines[i + 1]);
    if (!std.mem.startsWith(u8, load, "lda #") or !std.mem.startsWith(u8, write, "sta $") or write.len != 9) return null;
    const value = std.fmt.parseInt(u8, load[5..], 10) catch return null;
    const address = std.fmt.parseInt(u16, write[5..], 16) catch return null;
    if (!(address >= 0x0400 and address < 0x0800) and !(address >= 0xd800 and address < 0xdc00)) return null;
    return .{ .value = value, .target = write[4..] };
}

test "store packet excludes devices, labels, indexed accesses and out of range bytes" {
    const pair = [_]Text{ "    lda #255", "    sta $dbff" };
    try std.testing.expectEqual(255, store(&pair, 0).?.value);
    for ([_]Text{ "sta $d020", "sta $0800", "sta $dc00", "sta $0400,x", "sta $03ff", "middle:", "sta $d800+1" }) |bad|
        try std.testing.expect(store(&.{ pair[0], bad }, 0) == null);
    try std.testing.expect(store(&.{ "lda #256", pair[1] }, 0) == null);
}

test "the final store recovers X and the final load defines A and NZ" {
    const lines = [_]Text{ "lda #32", "sta $0400", "lda #7", "sta $d800" } ** 9;
    const r = try pack(std.testing.allocator, &lines, 0, "save") orelse return error.NoRun;
    defer std.testing.allocator.free(r.code);
    try std.testing.expectEqual(lines.len, r.end);
    try std.testing.expectEqual(24, r.bytes);
    try std.testing.expectEqual(22, r.cycles);
    try std.testing.expect(std.mem.startsWith(u8, r.code, "    stx save\n    ldx #7\n    lda #32\n"));
    try std.testing.expect(std.mem.endsWith(u8, r.code, "    ldx save\n    lda #7\n    sta $d800\n"));
    try std.testing.expectEqual(8, std.mem.count(u8, r.code, "    stx $d800\n"));
    try std.testing.expect(try pack(std.testing.allocator, lines[0..12], 0, "save") == null);
}

pub const Packet = struct {
    end: usize,
    code: []u8,
    bytes: usize,
    cycles: usize,
    constant: u8,
};

// A repeated value in the second half of each pair can stay in X.
// STA/STX do not change flags. Reload X before the last immediate LDA,
// which restores the original accumulator, sign and zero flag together.
fn pack(a: Allocator, lines: []const Text, first: usize, save: Text) !?Packet {
    const fixed = (store(lines, first + 2) orelse return null).value;
    var end = first;
    while (store(lines, end) != null) {
        const right = store(lines, end + 2) orelse break;
        if (right.value != fixed) break;
        end += 4;
    }
    if (end - first < 16) return null;
    var buf: std.Io.Writer.Allocating = .init(a);
    defer buf.deinit();
    const w = &buf.writer;
    try w.print("    stx {s}\n    ldx #{d}\n", .{ save, fixed });
    var value: ?u8 = null;
    var omitted: usize = 0;
    var i = first;
    while (i < end) : (i += 2) {
        const s = store(lines, i).?;
        if (i + 2 == end) {
            try w.print("    ldx {s}\n", .{save});
            value = null;
        } else if (s.value == fixed) {
            try w.print("    stx {s}\n", .{s.target});
            omitted += 1;
            continue;
        }
        if (value != s.value) {
            try w.print("    lda #{d}\n", .{s.value});
        } else omitted += 1;
        try w.print("    sta {s}\n", .{s.target});
        value = s.value;
    }
    // Two absolute RAM accesses (4 + 4 cycles) and an immediate (2).
    if (omitted * 2 < 10) return null;
    return .{ .code = try buf.toOwnedSlice(), .end = end, .bytes = omitted * 2 - 8, .cycles = omitted * 2 - 10, .constant = fixed };
}

const Exit = struct {
    last: usize, // first line after the optional call
    end: usize, // first line after the physical JMP or RTS and padding
    jumps: usize,
};

fn skip(lines: []const Text, start: usize, labels: bool) usize {
    var i = start;
    while (i < lines.len) : (i += 1) {
        const t = trim(lines[i]);
        if (t.len == 0 or same(t, "; discard return value") or
            same(t, "; fixed-width return tail jumps=1 bytes=3")) continue;
        if (!labels or layout.label(t) == null) break;
    }
    return i;
}

// A fallthrough is a legal destination. A removed exit must itself have
// no intervening label. The only accepted continuation is a plain return,
// reached directly or through a single local unconditional jump.
fn terminal(lines: []const Text, start: usize) ?Exit {
    var last = start;
    if (last + 3 < lines.len and std.mem.startsWith(u8, trim(lines[last]), "lda #")) {
        for ([_]machine.Op{ .lda, .sta, .sta, .jsr }, 0..) |op, j| {
            const inst = machine.Instruction.parse(trim(lines[last + j])) orelse return null;
            if (inst.op != op) return null;
            if (j == 0) {
                if (inst.operand != .immediate or (machine.integer(inst.operand.immediate) orelse 256) > 255) return null;
            } else if (inst.operand != .direct or inst.operand.direct.offset != 0) return null;
        }
        last += 4;
    }
    const at = skip(lines, last, false);
    if (at >= lines.len) return null;
    if (layout.label(trim(lines[at])) != null) {
        const dest = skip(lines, at, true);
        if (dest >= lines.len or !same(trim(lines[dest]), "rts")) return null;
        return .{ .last = last, .end = last, .jumps = 0 };
    }
    if (same(trim(lines[at]), "rts")) {
        var end = at + 1;
        while (end < lines.len and same(trim(lines[end]), "nop")) end += 1;
        return .{ .last = last, .end = end, .jumps = 0 };
    }
    const t = trim(lines[at]);
    if (!std.mem.startsWith(u8, t, "jmp ")) return null;
    var found: ?usize = null;
    for (lines, 0..) |line, i| {
        if (!same(layout.label(trim(line)) orelse continue, t[4..])) continue;
        if (found != null) return null;
        found = skip(lines, i + 1, true);
    }
    const dest = found orelse return null;
    if (dest >= lines.len or !same(trim(lines[dest]), "rts")) return null;
    return .{ .last = last, .end = at + 1, .jumps = 1 };
}

const Run = struct {
    first: usize,
    end: usize,
    constant: u8,
    cycles: usize,
    exit: ?Exit = null,
    shared: bool = false,
};

fn common(lines: []const Text, left: Run, right: Run) ?usize {
    const a = left.exit orelse return null;
    const b = right.exit orelse return null;
    if (a.end == a.last or left.constant != right.constant or left.shared or right.shared) return null;
    // A jump into the other arm may replace an existing jump. Charge only
    // the net cost on this edge, including the destination's own exit.
    if (left.cycles + 3 * a.jumps < 3 + 3 * b.jumps) return null;
    var n: usize = 0;
    while (n < a.last - left.first and n < b.last - right.first and
        same(lines[a.last - n - 1], lines[b.last - n - 1])) n += 1;
    // Leave both private X saves and constant loads in place. Start at an
    // immediate LDA to kill both incoming A and N/Z, with X still constant.
    while (n > 0) : (n -= 1) {
        const ia = a.last - n;
        const ib = b.last - n;
        if (ia < left.first + 2 or ib < right.first + 2) continue;
        if (ia + 3 >= left.end or ib + 3 >= right.end) return null;
        if (std.mem.startsWith(u8, trim(lines[ia]), "lda #")) return n;
    }
    return null;
}

pub const Plan = struct { text: Text, packets: usize, joins: usize, min_cycles: usize };

// Operate on a single closed function section. The plan retains every
// original label. Each packet belongs to at most one pair. No call or
// control flow can enter a packet between save and restore.
pub fn plan(a: Allocator, lines: []const Text, save: Text, prefix: Text) !?Plan {
    var code: std.ArrayList(Text) = .empty;
    var runs: std.ArrayList(Run) = .empty;
    var min_cycles: usize = std.math.maxInt(usize);
    var i: usize = 0;
    while (i < lines.len) {
        if (try pack(a, lines, i, save)) |packet| {
            const first = code.items.len;
            var it = std.mem.tokenizeScalar(u8, packet.code, '\n');
            while (it.next()) |line| try code.append(a, line);
            try runs.append(a, .{ .first = first, .end = code.items.len, .constant = packet.constant, .cycles = packet.cycles });
            min_cycles = @min(min_cycles, packet.cycles);
            i = packet.end;
        } else {
            try code.append(a, lines[i]);
            i += 1;
        }
    }
    if (runs.items.len == 0 or runs.items.len > 128) return null;
    const raw = code.items;
    for (runs.items) |*run| run.exit = terminal(raw, run.end);
    const Join = struct { start: usize, end: usize, target: usize, label: Text };
    var joins: std.ArrayList(Join) = .empty;
    for (runs.items, 0..) |*left, k| {
        var count: usize = 0;
        var best: ?*Run = null;
        for (runs.items[k + 1 ..]) |*right| {
            const n = common(raw, left.*, right.*) orelse continue;
            if (n > count) {
                count = n;
                best = right;
            }
        }
        const right = best orelse continue;
        const l = left.exit.?;
        const r = right.exit.?;
        const label = try fmt(a, "{s}_{d}", .{ prefix, joins.items.len });
        try joins.append(a, .{ .start = l.last - count, .end = l.end, .target = r.last - count, .label = label });
        left.shared = true;
        right.shared = true;
        min_cycles = @min(min_cycles, left.cycles + 3 * l.jumps - 3 - 3 * r.jumps);
    }
    var out: std.Io.Writer.Allocating = .init(a);
    const w = &out.writer;
    i = 0;
    outer: while (i < raw.len) {
        for (joins.items) |j| {
            if (i == j.target) try w.print("{s}:\n", .{j.label});
            if (i == j.start) {
                try w.print("    jmp {s}\n", .{j.label});
                i = j.end;
                continue :outer;
            }
        }
        try w.print("{s}\n", .{raw[i]});
        i += 1;
    }
    return .{ .text = out.written(), .packets = runs.items.len, .joins = joins.items.len, .min_cycles = min_cycles };
}

test "shared suffixes require matching stores, a return and a profitable edge" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const first = [_]Text{ "lda #33", "sta $0400", "lda #7", "sta $d800" };
    const rest = [_]Text{ "lda #44", "sta $0420", "lda #7", "sta $d820" } ** 10;
    const second = [_]Text{ "lda #35", "sta $0400", "lda #7", "sta $d800" };
    const both = first ++ rest ++ [_]Text{ "jmp done", "other:" } ++ second ++ rest ++ [_]Text{ "done:", "rts" };
    const r = try plan(a, &both, "save", "join") orelse return error.NoPlan;
    try std.testing.expectEqual(1, r.joins);
    try std.testing.expectEqual(2, r.packets);
    try std.testing.expectEqual(1, std.mem.count(u8, r.text, "    ldx save\n"));
    try std.testing.expectEqual(2, std.mem.count(u8, r.text, "    stx save\n"));
    for ([_]Text{ "inx", "jmp other", "jsr work", "pha", "bne other" }) |bad| {
        var changed = both;
        changed[changed.len - 1] = bad;
        try std.testing.expectEqual(0, (try plan(a, &changed, "save", "join")).?.joins);
    }
    var changed = both;
    changed[changed.len - 3] = "sta $d821";
    try std.testing.expectEqual(0, (try plan(a, &changed, "save", "join")).?.joins);
}
