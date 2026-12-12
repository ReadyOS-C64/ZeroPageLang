// In two consecutive one-bit word shifts, the second defines A, X, Y,
// N, Z and C before consuming any of the first shift's register outputs.
// Both stores to shift scratch remain. Memory ASL/ROL do extra writes,
// so use only unaliased ordinary private RAM, never IO or stack frames.
const std = @import("std");
const ast = @import("../../ast.zig");
const layout = @import("branch_layout.zig");
const finite = @import("finite_loop_control.zig");
const storage = @import("storage_model.zig");
const word = @import("word_funnel.zig");
const regions = @import("regional_control.zig");
const code = @import("unreachable_code.zig");
const Inst = @import("instruction.zig").Instruction;
const Allocator = std.mem.Allocator;
const Text = []const u8;

const Pair = struct {
    owner: Text,
    first: Text,
    second: Text,

    fn owned(self: Pair, ctx: regions.Context) !bool {
        const shift = try word.owned(ctx, "compiler:scratch", "zeropage_shift_value") orelse return false;
        const one = try word.owned(ctx, self.owner, self.first) orelse return false;
        const two = try word.owned(ctx, self.owner, self.second) orelse return false;
        return ctx.model.disjoint(one, 2, two, 2) and ctx.model.disjoint(one, 2, shift, 2) and ctx.model.disjoint(two, 2, shift, 2);
    }
};

fn operand(a: Allocator, ctx: regions.Context, f: ast.Function, lines: []const Text) !?Text {
    const low = Inst.parse(lines[1]) orelse return null;
    if (low.op != .lda or low.operand != .direct or low.operand.direct.offset != 0) return null;
    const name = low.operand.direct.name;
    const prefix = try std.mem.concat(a, u8, &.{ f.name, "_" });
    if (!std.mem.startsWith(u8, name, prefix) or !word.wordName(ctx.program, f, name[prefix.len..], 256)) return null;
    const expected = try std.fmt.allocPrint(a,
        \\    ldx {0s}+1
        \\    lda {0s}
        \\    asl
        \\    tay
        \\    txa
        \\    rol
        \\    tax
        \\    tya
        \\    stx zeropage_shift_value+1
        \\    sta {0s}
        \\    stx {0s}+1
    , .{name});
    if (!std.mem.eql(u8, expected, try std.mem.join(a, "\n", lines))) return null;
    return name;
}

fn emit(out: *std.Io.Writer, name: Text) !void {
    try out.print(
        \\    asl {0s}
        \\    rol {0s}+1
        \\    ldx {0s}+1
        \\    stx zeropage_shift_value+1
        \\
    , .{name});
}

pub fn admissible(a: Allocator, p: ast.Program, text: Text) !?struct { graph: layout.Analysis, pcs: []const u32 } {
    const g = try layout.parseForSize(a, text);
    if (!g.complete or !try code.permitsPrivateStackRewriteWithOverflowTrap(a, g, p)) return null;
    for (g.nodes.items) |n| {
        if (n.zone == .data and layout.label(n.text) == null and storage.dataBytes(n.text) == null) return null;
        const inst = Inst.parse(n.text) orelse continue;
        if (inst.operand == .indexed or inst.operand == .unknown) return null;
        if (inst.operand == .immediate and @import("instruction.zig").integer(inst.operand.immediate) == null) return null;
    }
    return .{ .graph = g, .pcs = try code.instructionPCs(a, g) orelse return null };
}

pub fn rewrite(allocator: Allocator, p: ast.Program, text: Text) !?[]u8 {
    if (std.mem.count(u8, text, "    asl\n    tay\n    txa\n    rol\n    tax\n    tya\n    stx zeropage_shift_value+1\n") < 2 or
        !@import("word_loop_layout.zig").privateProgram(p)) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const before = try admissible(a, p, text) orelse return null;
    const ctx = try regions.prepareStaticRegions(a, p, text) orelse return null;
    const lines = ctx.lines;
    var out: std.Io.Writer.Allocating = .init(a);
    var edits: std.ArrayList(Pair) = .empty;
    var copied: usize = 0;
    for (lines, 0..) |line, start| {
        const owner = storage.sectionOwner(line, "code") orelse continue;
        const f = p.findFunction(owner) orelse continue;
        if (@import("frame_layout.zig").effectivePolicy(p, owner) != .static) continue;
        var end = start + 1;
        while (end < lines.len and !std.mem.startsWith(u8, lines[end], "; zeropage_section_end ")) : (end += 1) {}
        if (end == lines.len) return null;
        const g = try layout.parseForSize(a, try std.mem.join(a, "\n", lines[start .. end + 1]));
        if (!ctx.admits(owner, start, end, g) or !finite.branchesFit(g)) continue;
        var i = start + 1;
        while (i + 22 <= end) : (i += 1) {
            if (!std.mem.eql(u8, lines[i + 2], "    asl")) continue;
            const pair = Pair{ .owner = owner, .first = try operand(a, ctx, f, lines[i..][0..11]) orelse continue, .second = try operand(a, ctx, f, lines[i + 11 ..][0..11]) orelse continue };
            if (!try pair.owned(ctx)) continue;
            for (lines[copied..i]) |raw| try out.writer.print("{s}\n", .{raw});
            try emit(&out.writer, pair.first);
            try emit(&out.writer, pair.second);
            try out.writer.print("    lda {s}\n    tay\n", .{pair.second});
            try edits.append(a, pair);
            copied = i + 22;
            i = copied - 1;
        }
    }
    if (edits.items.len == 0) return null;
    try out.writer.writeAll(try std.mem.join(a, "\n", lines[copied..]));
    const result = out.written();
    const checked = try regions.prepareStaticRegions(a, p, result) orelse return null;
    for (edits.items) |pair| if (!try pair.owned(checked)) return null;
    const after = try admissible(a, p, result) orelse return null;
    const old = before.graph.nodes.items;
    // Each matched 22-instruction region becomes ten instructions.
    // No label, branch or address directive can occur inside a match.
    var j: usize = 0;
    for (old, 0..) |n, i| {
        const inst = Inst.parse(n.text) orelse continue;
        if (!layout.conditional(inst.op)) continue;
        while (j < after.pcs.len) : (j += 1) {
            const next = Inst.parse(after.graph.nodes.items[j].text) orelse continue;
            if (layout.conditional(next.op)) break;
        }
        if (j == after.pcs.len or !std.mem.eql(u8, n.text, after.graph.nodes.items[j].text)) return null;
        const name = inst.operand.direct.name;
        const prev = before.pcs[before.graph.target(name) orelse return null];
        const dest = after.pcs[after.graph.target(name) orelse return null];
        if ((before.pcs[i] + 2) >> 8 == prev >> 8 and (after.pcs[j] + 2) >> 8 != dest >> 8) return null;
        j += 1;
    }
    if (before.pcs[old.len - 1] != after.pcs[after.pcs.len - 1] + 14 * edits.items.len) return null;
    return try allocator.dupe(u8, result);
}
