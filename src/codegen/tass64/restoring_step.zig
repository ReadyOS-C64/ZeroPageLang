// A restoring division step in a private unsigned word loop. Match the
// already selected funnel and both in-place shifts, including every entry,
// scratch write and flag producer. No source or assembler name is reserved.
const std = @import("std");
const ast = @import("../../ast.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const finite = @import("finite_loop_control.zig");
const shifts = @import("private_word_shifts.zig");
const word = @import("word_funnel.zig");
const Inst = @import("instruction.zig").Instruction;
const Allocator = std.mem.Allocator;
const Text = []const u8;

fn same(a: Text, b: Text) bool {
    return std.mem.eql(u8, a, b);
}

fn name(line: Text) ?Text {
    const inst = Inst.parse(line) orelse return null;
    return if (inst.operand == .direct) inst.operand.direct.name else null;
}

const Pattern = struct {
    owner: Text,
    cells: [5]Text, // dividend bits, partial remainder, quotient, divisor, counter
    labels: [8]Text,
    reuse_x: bool = false,
    numerator: ?Text = null,

    fn owned(self: Pattern, ctx: regions.Context) !bool {
        var loc: [7]storage.Location = undefined;
        for (self.cells, 0..) |cell, i| {
            if (i < 4) {
                loc[i] = try word.owned(ctx, self.owner, cell) orelse return false;
            } else {
                loc[i] = ctx.model.resolveObject(.{ .name = cell }, 1) orelse return false;
                const span = ctx.bounds.frames[loc[i].frame] orelse return false;
                if (!same(ctx.model.frames.items[loc[i].frame].owner, self.owner) or span.first < 0x200 or span.end >= 0x8000) return false;
            }
        }
        loc[5] = try word.owned(ctx, "compiler:scratch", "zeropage_math_tmp") orelse return false;
        loc[6] = try word.owned(ctx, "compiler:scratch", "zeropage_shift_value") orelse return false;
        for (loc, 0..) |x, i| for (loc[0..i], 0..) |y, j| {
            if (!ctx.model.disjoint(x, if (i == 4) 1 else 2, y, if (j == 4) 1 else 2)) return false;
        };
        if (self.numerator) |n| {
            const source = try word.owned(ctx, self.owner, n) orelse return false;
            for (loc, 0..) |other, i| {
                if (!ctx.model.disjoint(source, 2, other, if (i == 4) 1 else 2)) return false;
            }
        }
        return true;
    }

    const init_len = 10;

    fn pack(self: *Pattern, a: Allocator, ctx: regions.Context, f: ast.Function, start: usize) !void {
        if (!self.reuse_x or start <= init_len) return;
        const first = start - init_len;
        if (!same(layout.label(ctx.lines[first - 1]) orelse return, self.owner)) return;
        const n = name(ctx.lines[first + 1]) orelse return;
        const prefix = try std.mem.concat(a, u8, &.{ self.owner, "_" });
        if (!std.mem.startsWith(u8, n, prefix) or !word.wordName(ctx.program, f, n[prefix.len..], 256)) return;
        const expected = try std.fmt.allocPrint(a,
            \\    ldx {0s}+1
            \\    lda {0s}
            \\    sta {1s}
            \\    stx {1s}+1
            \\    ldx #0
            \\    txa
            \\    sta {2s}
            \\    stx {2s}+1
            \\    sta {3s}
            \\    stx {3s}+1
        , .{ n, self.cells[0], self.cells[2], self.cells[1] });
        if (!same(expected, try std.mem.join(a, "\n", ctx.lines[first..start]))) return;
        self.numerator = n;
        if (!try self.owned(ctx)) self.numerator = null;
    }

    fn match(a: Allocator, ctx: regions.Context, f: ast.Function, start: usize, end: usize) !?Pattern {
        const lines = ctx.lines[start..end];
        if (lines.len < 84) return null;
        const owner = f.name;
        const prefix = try std.mem.concat(a, u8, &.{ owner, "_" });
        var self = Pattern{ .owner = owner, .cells = undefined, .labels = undefined };
        for ([_]usize{ 43, 17, 47, 55, 1 }, 0..) |at, i| {
            const value = name(lines[at]) orelse return null;
            if (!std.mem.startsWith(u8, value, prefix)) return null;
            if (i < 4 and !word.wordName(ctx.program, f, value[prefix.len..], 256)) return null;
            self.cells[i] = value;
        }
        for ([_]usize{ 2, 7, 40, 58, 60, 77, 78, 80 }, 0..) |at, i| {
            const sym = layout.label(lines[at]) orelse return null;
            for (ctx.lines, 0..) |line, k| {
                if (k >= start and k < start + 84) continue;
                if (layout.tokenPresent(line, sym)) return null;
            }
            self.labels[i] = sym;
        }
        const internal = try std.fmt.allocPrint(a, "zeropage_restore_{s}_", .{self.labels[7]});
        for (ctx.lines) |raw| if (std.ascii.indexOfIgnoreCase(raw, internal) != null) return null;
        if (!try self.owned(ctx)) return null;
        const expected = try self.render(a, false);
        if (!same(expected, try std.mem.join(a, "\n", lines[0..84]))) return null;
        // Nothing can enter between an adjacent STX and the LDA.
        // Otherwise keep the explicit reload and the previous countdown.
        const stored = try std.fmt.allocPrint(a, "    stx {s}+1", .{self.cells[1]});
        self.reuse_x = start > 0 and same(ctx.lines[start - 1], stored);
        return self;
    }

    // ASL/ROL passes bit 15 straight into the low remainder in RAM.
    // TXA preserves the outgoing carry for the high remainder in X.
    // No consumer needs the two old push payloads. The protected-stack
    // check in shifts.admissible excludes physical observers. No active
    // return address or saved register occupies either temporary byte.
    // Rotate the quotient after the comparison. On the no-subtract
    // path BCC leaves C clear. Otherwise the unsigned comparison and
    // two SBCs guarantee no final borrow, including in decimal mode.
    // TAX preserves C. The next shift overwrites the outgoing carry
    // and the exit comparison restores it on the last iteration.
    // Keep SEC/SBC for decimal mode and V. The only reads of count
    // and scratch in this closed loop consume its own stores. Carry the
    // counter in Y, then publish everything before the original return.
    // The last incoming dividend bit equals remainder bit zero on the
    // no-subtract edge. The last quotient bit identifies that edge.
    // Masking the bit also restores the pre-increment Y. Comparing this
    // even value to the quotient sets C exactly on the no-subtract edge.
    // Loads preserve C, so BCC skips the alternative without a JMP.
    fn render(self: Pattern, a: Allocator, comptime selected: bool) !Text {
        const c = self.cells;
        const l = self.labels;
        const prefix = self.owner.len + 1;
        if (!selected) return std.fmt.allocPrint(a,
            \\    lda #16
            \\    sta {4s}
            \\{5s}:
            \\    lda {4s}
            \\    cmp #0
            \\    bne {6s}
            \\    jmp {12s}
            \\{6s}:
            \\    lda #1
            \\    sta zeropage_math_tmp
            \\    lda {4s}
            \\    sec
            \\    sbc zeropage_math_tmp
            \\    sta {4s}
            \\; word funnel owner={13s} lhs={14s} rhs={15s} original_extent=50 variant=18
            \\    lda {0s}+1
            \\    asl
            \\    lda {1s}
            \\    rol
            \\    tay
            \\    lda {1s}+1
            \\    rol
            \\    tax
            \\    stx zeropage_shift_value+1
            \\    tya
            \\    and #1
            \\    sta zeropage_math_tmp
            \\    lda #0
            \\    sta zeropage_math_tmp+1
            \\    tya
            \\    and #$fe
            \\    pha
            \\    txa
            \\    pha
            \\    pla
            \\    pla
            \\    lda {0s}+1
            \\    asl
            \\    asl
            \\    tya
            \\{7s}:
            \\    sta {1s}
            \\    stx {1s}+1
            \\    asl {0s}
            \\    rol {0s}+1
            \\    ldx {0s}+1
            \\    stx zeropage_shift_value+1
            \\    asl {2s}
            \\    rol {2s}+1
            \\    ldx {2s}+1
            \\    stx zeropage_shift_value+1
            \\    lda {2s}
            \\    tay
            \\    ldx {1s}+1
            \\    lda {1s}
            \\    cpx {3s}+1
            \\    bne {8s}
            \\    cmp {3s}
            \\{8s}:
            \\    bcc {10s}
            \\{9s}:
            \\    ldx {3s}+1
            \\    lda {3s}
            \\    sta zeropage_math_tmp
            \\    stx zeropage_math_tmp+1
            \\    lda {1s}
            \\    sec
            \\    sbc zeropage_math_tmp
            \\    sta {1s}
            \\    lda {1s}+1
            \\    sbc zeropage_math_tmp+1
            \\    sta {1s}+1
            \\    lda #1
            \\    ora {2s}
            \\    sta {2s}
            \\    lda {2s}+1
            \\    sta {2s}+1
            \\{10s}:
            \\{11s}:
            \\    jmp {5s}
            \\{12s}:
            \\    ldx {2s}+1
            \\    lda {2s}
            \\    rts
        , .{ c[0], c[1], c[2], c[3], c[4], l[0], l[1], l[2], l[3], l[4], l[5], l[6], l[7], self.owner, c[1][prefix..], c[0][prefix..] });
        // The first SBC gives $0f in binary and $09 in decimal mode.
        // INY converts that to 16 or 10 binary trips. Subsequent decrements
        // from 15..1 or 9..1 cannot overflow. CLV supplies that flag on
        // the no-subtract path. ASL overwrites carry before its next use.
        // Pack unconsumed dividend bits and the partial quotient into
        // one word. Decimal mode consumes only ten bits, so publish the
        // remaining six at entry and exclude them from the packed word.
        // C holds the newest quotient bit across DEY/BNE/CLV. Prime it
        // with zero and flush it with one final word rotate at exit.
        const setup = if (self.numerator) |n| try std.fmt.allocPrint(a,
            \\    ldx #0
            \\    stx {0s}
            \\    stx {0s}+1
            \\    stx {1s}
            \\    lda #16
            \\    sec
            \\    sbc #1
            \\    tay
            \\    iny
            \\    lda {2s}
            \\    cpy #16
            \\    bcs zeropage_restore_{5s}_binary
            \\    asl
            \\    asl
            \\    sta {0s}+1
            \\    lda {2s}
            \\    and #$c0
            \\zeropage_restore_{5s}_binary:
            \\    sta {3s}
            \\    lda {2s}+1
            \\    sta {3s}+1
            \\    clc
            \\{4s}:
            \\{6s}:
            \\    clv
        , .{ c[0], c[1], n, c[2], l[0], l[7], l[1] }) else if (self.reuse_x) try std.fmt.allocPrint(a,
            \\    lda #16
            \\    sec
            \\    sbc #1
            \\    tay
            \\    iny
            \\{0s}:
            \\{1s}:
            \\    clv
        , .{ l[0], l[1] }) else try std.fmt.allocPrint(a,
            \\    ldx {0s}+1
            \\    ldy #16
            \\{1s}:
            \\{2s}:
            \\    tya
            \\    sec
            \\    sbc #1
            \\    tay
        , .{ c[1], l[0], l[1] });
        const rotate = try std.fmt.allocPrint(a, "    rol {0s}\n    rol {0s}+1", .{c[2]});
        const is_packed = self.numerator != null;
        const incoming = if (is_packed) rotate else try std.fmt.allocPrint(a, "    asl {0s}\n    rol {0s}+1", .{c[0]});
        const latch = try std.fmt.allocPrint(a, "    {s}\n    bne {s}", .{ if (self.reuse_x) "dey" else "tya", l[1] });
        return std.fmt.allocPrint(a,
            \\{5s}
            \\{0s}
            \\    rol {1s}
            \\    txa
            \\    rol
            \\    tax
            \\{7s}:
            \\    lda {1s}
            \\    cpx {3s}+1
            \\    bne {8s}
            \\    cmp {3s}
            \\{8s}:
            \\    bcc {10s}
            \\{9s}:
            \\    sbc {3s}
            \\    sta {1s}
            \\    txa
            \\    sbc {3s}+1
            \\    tax
            \\{10s}:
            \\{11s}:
            \\{6s}
            \\{13s}
            \\    stx {1s}+1
            \\    sty {4s}
            \\    lda {2s}
            \\    and #$fe
            \\    tay
            \\    cmp {2s}
            \\    bcs zeropage_restore_{12s}_even
            \\    lda {3s}
            \\    ldx {3s}+1
            \\    bcc zeropage_restore_{12s}_publish
            \\zeropage_restore_{12s}_even:
            \\    lda {1s}
            \\    and #1
            \\    ldx #0
            \\zeropage_restore_{12s}_publish:
            \\    sta zeropage_math_tmp
            \\    stx zeropage_math_tmp+1
            \\    sec
            \\{12s}:
            \\    ldx {2s}+1
            \\    stx zeropage_shift_value+1
            \\    lda {2s}
            \\    rts
        , .{ incoming, c[1], c[2], c[3], c[4], setup, if (is_packed) latch else rotate, l[2], l[3], l[4], l[5], l[6], l[7], if (is_packed) rotate else latch });
    }
};

pub fn rewrite(allocator: Allocator, p: ast.Program, text: Text) !?[]u8 {
    if (std.mem.indexOf(u8, text, " original_extent=50 variant=18\n") == null or !@import("word_loop_layout.zig").privateProgram(p)) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const before = try shifts.admissible(a, p, text) orelse return null;
    const ctx = try regions.prepareStaticRegions(a, p, text) orelse return null;
    var packed_attempted = false;
    if (try select(allocator, a, p, ctx, before, true, &packed_attempted)) |result| return result;
    // A new page crossing or ownership change may only affect packing.
    if (!packed_attempted) return null;
    return select(allocator, a, p, ctx, before, false, &packed_attempted);
}

fn select(allocator: Allocator, a: Allocator, p: ast.Program, ctx: regions.Context, before: anytype, allow_pack: bool, packed_attempted: *bool) !?[]u8 {
    const lines = ctx.lines;
    var out: std.Io.Writer.Allocating = .init(a);
    var copied: usize = 0;
    var edits: std.ArrayList(Pattern) = .empty;
    for (lines, 0..) |line, start| {
        const owner = storage.sectionOwner(line, "code") orelse continue;
        const f = p.findFunction(owner) orelse continue;
        if (@import("frame_layout.zig").effectivePolicy(p, owner) != .static) continue;
        var end = start + 1;
        while (end < lines.len and !std.mem.startsWith(u8, lines[end], "; zeropage_section_end ")) : (end += 1) {}
        if (end == lines.len) return null;
        if (end < start + 85) continue;
        const graph = try layout.parseForSize(a, try std.mem.join(a, "\n", lines[start .. end + 1]));
        if (!ctx.admits(owner, start, end, graph) or !finite.branchesFit(graph)) continue;
        for (lines[start + 1 .. end], start + 1..) |candidate, i| {
            if (!same(candidate, "    lda #16")) continue;
            var pattern = try Pattern.match(a, ctx, f, i, end) orelse continue;
            if (allow_pack) try pattern.pack(a, ctx, f, i);
            const first = if (pattern.numerator != null) i - Pattern.init_len else i;
            if (first != i) packed_attempted.* = true;
            for (lines[copied..first]) |raw| try out.writer.print("{s}\n", .{raw});
            try out.writer.print("{s}\n", .{try pattern.render(a, true)});
            try edits.append(a, pattern);
            copied = i + 84;
            break;
        }
    }
    if (edits.items.len == 0) return null;
    try out.writer.writeAll(try std.mem.join(a, "\n", lines[copied..]));
    const result = out.written();
    const checked = try regions.prepareStaticRegions(a, p, result) orelse return null;
    var saved: usize = 0;
    for (edits.items) |pattern| {
        if (!try pattern.owned(checked)) return null;
        saved += if (pattern.numerator != null) @as(usize, 64) else if (pattern.reuse_x) @as(usize, 75) else 73;
    }
    const after = try shifts.admissible(a, p, result) orelse return null;
    if (before.pcs[before.pcs.len - 1] != after.pcs[after.pcs.len - 1] + saved) return null;
    // Check the latch and both new exit branches at their final PCs.
    for (after.graph.nodes.items, 0..) |node, j| {
        const inst = Inst.parse(node.text) orelse continue;
        if (!layout.conditional(inst.op)) continue;
        const dest = after.pcs[after.graph.target(inst.operand.direct.name) orelse return null];
        const next = after.pcs[j] + 2;
        if (dest + 128 < next or dest > next + 127 or next >> 8 != dest >> 8) return null;
    }
    return try allocator.dupe(u8, result);
}
