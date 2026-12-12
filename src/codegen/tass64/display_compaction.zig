// Second-stage optimization for certified direct images only. Work on the
// placed image so the byte budget includes padding and the private save.
const std = @import("std");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const clear_loop = @import("clear_loop.zig");
const Image = @import("constant_placement.zig").Image;
const Text = []const u8;
const Allocator = std.mem.Allocator;
const spill = "stx zeropage_literal_save";
const reload = "ldx zeropage_literal_save";

fn trim(t: Text) Text {
    return std.mem.trim(u8, t, " \t\r");
}
fn same(x: Text, y: Text) bool {
    return std.mem.eql(u8, x, y);
}
fn starts(x: Text, y: Text) bool {
    return std.mem.startsWith(u8, x, y);
}
fn target(t: Text) ?Text {
    const inst = machine.Instruction.parse(t) orelse return null;
    if (inst.op != .jmp and inst.op != .jsr and !layout.conditional(inst.op)) return null;
    if (inst.operand != .direct or inst.operand.direct.offset != 0) return null;
    return inst.operand.direct.name;
}
fn privateEntry(lines: []const Text, name: Text, expected: usize) bool {
    for (lines, 0..) |raw, i| {
        if (i != expected and same(target(trim(raw)) orelse continue, name)) return false;
    }
    return true;
}

// Delay a closed ordinary RAM comparison until after the common stores.
// No store touches the compared byte. The first divergent LDA on each
// arm kills the comparison's A/N/Z. Keep the original branch and labels.
fn lift(lines: []Text, i: usize) bool {
    return liftPrefix(lines, i, false) != null;
}

// The packed indirect path may have STX stores before the next LDA.
// They only consume X. Stop at any other operation or incoming edge.
fn killed(lines: []const Text, allow_x: bool) bool {
    for (lines) |line| {
        const op = machine.Instruction.parse(line) orelse return false;
        if (op.op == .lda and op.operand == .immediate) return true;
        if (!allow_x or op.op != .stx or op.operand != .address) return false;
    }
    return false;
}

pub fn liftPrefix(lines: []Text, i: usize, allow_x: bool) ?usize {
    if (i + 6 >= lines.len) return null;
    const load = machine.Instruction.parse(lines[i]) orelse return null;
    if (load.op != .lda or load.operand != .direct or !starts(trim(lines[i + 1]), "cmp #")) return null;
    if (same(load.operand.direct.name, "zeropage_literal_save")) return null;
    const branch = machine.Instruction.parse(lines[i + 2]) orelse return null;
    if (!layout.conditional(branch.op)) return null;
    const long = starts(trim(lines[i + 3]), "jmp ");
    const first = i + 3 + @as(usize, @intFromBool(long));
    const name = layout.label(trim(lines[first])) orelse return null;
    if (long and !same(target(trim(lines[i + 2])) orelse return null, name)) return null;
    const other = target(trim(lines[first - 1])) orelse return null;
    const left = first + 1;
    if (!same(trim(lines[left]), spill) or !starts(trim(lines[left + 1]), "ldx #")) return null;
    var right = left;
    while (right < lines.len) : (right += 1) {
        if (layout.label(trim(lines[right]))) |label| {
            if (!same(label, other)) return null;
            break;
        }
    }
    if (right == lines.len or !privateEntry(lines, name, if (long) i + 2 else lines.len) or
        !privateEntry(lines, other, first - 1)) return null;
    var exit = right;
    while (exit > left and same(trim(lines[exit - 1]), "nop")) exit -= 1;
    if (exit == left or !(same(trim(lines[exit - 1]), "rts") or starts(trim(lines[exit - 1]), "jmp "))) return null;
    right += 1;
    var n: usize = 0;
    while (right + n < lines.len and same(lines[left + n], lines[right + n])) : (n += 1) {
        const s = trim(lines[left + n]);
        if (n >= 2 and !(starts(s, "lda #") or starts(s, "sta $") or starts(s, "stx $"))) break;
    }
    while (n > 2) : (n -= 1) {
        if (right + n < lines.len and killed(lines[left + n ..], allow_x) and killed(lines[right + n ..], allow_x)) {
            std.mem.rotate(Text, lines[i .. left + n], left - i);
            @memset(lines[right .. right + n], "");
            return n;
        }
    }
    return null;
}

test "display prefix tolerates only X stores before the accumulator is redefined" {
    const prefix = [_]Text{ spill, "ldx #1", "lda #8", "sta $0400", "stx $d800" };
    const code = [_]Text{ "lda flag", "cmp #1", "beq yes", "jmp no", "yes:" } ++ prefix ++ [_]Text{ "stx $0401", "stx $d801", "lda #11", "rts", "no:" } ++ prefix ++ [_]Text{ "lda #12", "rts" };
    var changed = code;
    try std.testing.expectEqual(prefix.len, liftPrefix(&changed, 0, true).?);
    for ([_]Text{ "sta $0401", "sta tmp", "bne yes", "jsr helper", "rts", "label:", "stx $0401,y" }) |bad| {
        changed = code;
        changed[10] = bad;
        try std.testing.expect(!killed(changed[10..], true));
        if (liftPrefix(&changed, 0, true)) |n| try std.testing.expect(n < prefix.len);
    }
}

test "lift a common display prefix only across private entries and killed A" {
    const prefix = [_]Text{ spill, "ldx #1", "lda #8", "sta $0400", "stx $d800" };
    const code = [_]Text{ "lda flag", "cmp #1", "bne no", "yes:" } ++ prefix ++ [_]Text{ "lda #11", "rts", "no:" } ++ prefix ++ [_]Text{ "lda #12", "rts" };
    var changed = code;
    try std.testing.expect(lift(&changed, 0));
    try std.testing.expectEqualStrings("lda flag", changed[prefix.len]);
    for ([_]Text{ "jmp yes", "jmp no", "jsr no", "bcc yes" }) |edge| {
        var escaped = code ++ [_]Text{edge};
        try std.testing.expect(!lift(&escaped, 0));
    }
    for ([_]Text{ "sta $0401", "txa", "beq end", "rts" }) |bad| {
        changed = code;
        changed[code.len - 2] = bad;
        try std.testing.expect(!lift(&changed, 0));
    }
}

// X is restored before the next load of A. If that load is immediately
// overwritten, store the constant directly from X before restoring it.
fn simplify(a: Allocator, lines: []Text, i: usize, clear: bool) !void {
    if (!same(trim(lines[i]), spill) or i + 2 >= lines.len) return;
    const x = trim(lines[i + 1]);
    if (!starts(x, "ldx #")) return;
    var j = i + 2;
    while (j < lines.len) : (j += 1) {
        const s = trim(lines[j]);
        if (!(starts(s, "lda #") or starts(s, "sta $") or starts(s, "stx $"))) break;
    }
    if (j + 2 >= lines.len or !same(trim(lines[j]), reload) or
        !starts(trim(lines[j + 1]), "lda #") or
        !same(trim(lines[j + 1])[3..], x[3..]) or !starts(trim(lines[j + 2]), "sta $")) return;
    var k = i;
    search: while (k > 0) {
        k -= 1;
        const s = trim(lines[k]);
        if (clear and same(s, "jsr clearScreen") and same(x, "ldx #1")) {
            lines[i] = "";
            lines[i + 1] = "    inx";
            lines[j] = "    dex";
            break;
        }
        if (same(s, "; discard return value")) continue;
        if (same(s, reload)) {
            // Earlier, still unedited, straight-line packet. Skip its
            // private save/restore only if there is no incoming edge.
            while (k > 0) {
                k -= 1;
                const t = trim(lines[k]);
                if (same(t, spill)) break;
                if (!starts(t, "ldx #") and !starts(t, "lda #") and !starts(t, "sta $") and !starts(t, "stx $")) break :search;
            }
            if (!same(trim(lines[k]), spill)) break;
            continue;
        }
        if (starts(s, "jsr ") and preservesX(lines, s[4..])) continue;
        const inst = machine.Instruction.parse(s) orelse break;
        if (inst.op == .ldx and inst.operand == .immediate) {
            lines[i] = "";
            lines[j] = lines[k];
            break;
        }
        const effects = inst.effects();
        if (effects.barrier or effects.writes & machine.x != 0) break;
    }

    if (j + 3 < lines.len and starts(trim(lines[j + 3]), "lda ")) {
        lines[j + 1] = lines[j];
        lines[j] = try std.fmt.allocPrint(a, "    stx {s}", .{trim(lines[j + 2])[4..]});
        lines[j + 2] = "";
    }
}

test "X recovery respects control barriers and observable final flags" {
    const packet = [_]Text{ "jsr clearScreen", "sta flag", spill, "ldx #1", "lda #9", "sta $0400", reload, "lda #1", "sta $d800", "lda flag" };
    var changed = packet;
    try simplify(std.testing.allocator, &changed, 2, true);
    defer std.testing.allocator.free(changed[6]);
    try std.testing.expectEqualStrings("    inx", changed[3]);
    try std.testing.expectEqualStrings("    stx $d800", changed[6]);
    try std.testing.expectEqualStrings("    dex", changed[7]);
    for ([_]Text{ "jsr other", "entry:", "tax", "inx", "dex", "bne entry" }) |bad| {
        var blocked = packet;
        blocked[1] = bad;
        blocked[9] = "bne entry";
        try simplify(std.testing.allocator, &blocked, 2, true);
        try std.testing.expectEqualStrings(spill, blocked[2]);
        try std.testing.expectEqualStrings(reload, blocked[6]);
        try std.testing.expectEqualStrings("lda #1", blocked[7]);
    }
}

// Allow the clear-screen result through small straight-line leaf calls.
// Each instruction up to RTS must preserve X. An unknown callee is a kill.
fn preservesX(lines: []const Text, name: Text) bool {
    for (lines, 0..) |raw, i| {
        if (!same(layout.label(trim(raw)) orelse continue, name)) continue;
        for (lines[i + 1 ..]) |line| {
            const inst = machine.Instruction.parse(line) orelse return false;
            if (inst.op == .rts) return true;
            const e = inst.effects();
            if (e.barrier or e.writes & machine.x != 0) return false;
        }
        return false;
    }
    return false;
}

// After the spill, load the index directly into X. Keeping A avoids
// re-reading the spill. The next unconditional LDA must redefine NZ.
fn forward(a: Allocator, lines: []Text) !void {
    for (lines, 0..) |raw, i| {
        const s = trim(raw);
        if (!starts(s, "sta ") or i + 2 >= lines.len) continue;
        const store = machine.Instruction.parse(s) orelse continue;
        if (store.operand != .direct) continue;
        const read = trim(lines[i + 1]);
        if (!starts(read, "lda ")) continue;
        if (i + 5 >= lines.len or !same(trim(lines[i + 2]), "tax") or
            !starts(trim(lines[i + 3]), "lda ") or !same(trim(lines[i + 3])[4..], s[4..]) or
            !starts(trim(lines[i + 4]), "sta $") or !starts(trim(lines[i + 5]), "lda ")) continue;
        const index = machine.Instruction.parse(read) orelse continue;
        if (index.operand != .direct and index.operand != .immediate) continue;
        lines[i + 1] = try std.fmt.allocPrint(a, "    ldx {s}", .{read[4..]});
        lines[i + 2] = "";
        lines[i + 3] = "";
    }
}

test "index forwarding keeps the spill and refuses an observable NZ" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const seq = [_]Text{ "sta tmp", "lda index", "tax", "lda tmp", "sta $0400,x", "lda #3" };
    var lines = seq;
    try forward(arena.allocator(), &lines);
    try std.testing.expectEqualStrings("    ldx index", lines[1]);
    try std.testing.expectEqualStrings("sta tmp", lines[0]);
    for ([_]Text{ "bne label", "jsr fn", "rts", "start:" }) |edge| {
        lines = seq;
        lines[5] = edge;
        try forward(arena.allocator(), &lines);
        try std.testing.expectEqualStrings("tax", lines[2]);
    }
    try std.testing.expect(preservesX(&.{ "fn:", "lda a", "sec", "sbc b", "rts" }, "fn"));
    for ([_]Text{ "tax", "inx", "jsr g", "bne exit", "entry:" }) |bad|
        try std.testing.expect(!preservesX(&.{ "fn:", bad, "rts" }, "fn"));
}

fn prune(lines: []Text) void {
    for (lines, 0..) |raw, i| {
        const t = trim(raw);
        // Reclaim compiler alignment fill only across comments after
        // a return. A label or directive can start another region.
        if (same(t, "rts")) {
            var regional: ?usize = null;
            for (lines[i + 1 ..], i + 1..) |next, j| {
                const s = trim(next);
                if (s.len == 0) continue;
                if (starts(s, "; fixed-extent regional control owner=")) regional = j;
                if (s[0] == ';') continue;
                if (regional) |marker| {
                    if (starts(s, ".fill ") and std.mem.endsWith(u8, s, ",0") and
                        std.mem.indexOfScalar(u8, s, '*') == null)
                    {
                        lines[marker] = "";
                        lines[j] = "";
                    }
                }
                break;
            }
        }
        if (same(t, "rts") or starts(t, "jmp ")) {
            for (lines[i + 1 ..]) |*next| {
                const s = trim(next.*);
                if (s.len == 0) continue;
                if (!same(s, "nop") and !same(s, "rts") and !starts(s, "jmp ")) break;
                next.* = "";
            }
        }
        if (starts(t, "jmp ")) {
            for (lines[i + 1 ..]) |next| {
                if (trim(next).len == 0) continue;
                const dest = layout.label(trim(next)) orelse break;
                if (same(dest, t[4..])) {
                    lines[i] = "";
                    break;
                }
            }
        }
    }
}

pub fn compact(a: Allocator, p: @import("../../ast.zig").Program, base: Image, text: Text, pages: anytype) !Text {
    const clear = try clear_loop.routine(a, text);
    const lines = try a.dupe(Text, base.lines);
    for (0..lines.len) |i| _ = lift(lines, i);
    var i = lines.len;
    while (i > 0) {
        i -= 1;
        try simplify(a, lines, i, clear != null);
    }
    try forward(a, lines);
    prune(lines);
    var out: std.Io.Writer.Allocating = .init(a);
    for (lines) |s| if (s.len != 0) try out.writer.print("{s}\n", .{s});
    var compacted = out.written();
    if (std.mem.indexOf(u8, compacted, spill) == null) {
        const scratch = @import("display_placement.zig").scratch;
        if (!std.mem.endsWith(u8, compacted, scratch)) return text;
        compacted = compacted[0 .. compacted.len - scratch.len];
    }
    const budget = base.pc[base.lines.len];
    for ([_]usize{ 4, 2, 1 }) |factor| {
        var candidate: Text = compacted;
        if (factor > 1) {
            const routine = clear orelse continue;
            var loop: std.Io.Writer.Allocating = .init(a);
            try loop.writer.writeAll("clearScreen:\n    ldx #0\n    lda #32\n");
            try clear_loop.emit(&loop.writer, "clearScreenLoop", @intCast(factor));
            candidate = try std.mem.replaceOwned(u8, a, compacted, routine, loop.written());
        }
        const after = try Image.scan(a, p, candidate, base.index_bytes) orelse continue;
        if (after.pc[after.lines.len] >= budget or !pages(base, after)) continue;
        var names = base.labels.keyIterator();
        while (names.next()) |name| if (!after.labels.contains(name.*) and !same(name.*, "zeropage_literal_save")) return text;
        return candidate;
    }
    return text;
}
