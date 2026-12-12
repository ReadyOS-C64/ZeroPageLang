// A fixed-extent selector preserves layout by jumping over padding. Once
// the pipeline has finished, an unchanged certified image can fall through
// instead, provided moving the rest of the image is safe and profitable.
const std = @import("std");
const ast = @import("../../ast.zig");
const layout = @import("branch_layout.zig");
const machine = @import("instruction.zig");
const region = @import("unreachable_code.zig");
const storage = @import("storage_model.zig");
const Text = []const u8;
const Allocator = std.mem.Allocator;
const Inst = machine.Instruction;

fn same(a: Text, b: Text) bool {
    return std.mem.eql(u8, a, b);
}
fn starts(a: Text, b: Text) bool {
    return std.mem.startsWith(u8, a, b);
}
fn jump(line: layout.Line) ?Text {
    const inst = Inst.parse(line.text) orelse return null;
    if (inst.op != .jmp or inst.operand != .direct or inst.operand.direct.offset != 0) return null;
    return inst.operand.direct.name;
}

const Plan = struct {
    graph: layout.Analysis,
    pcs: []const u32,
    edits: []Edit,
    const Edit = enum { keep, packet, alignment, redundant };

    // No symbol may reach an overflow stub except the original guard.
    // Its selector already replaced those conditional branches with JMP.
    fn guard(self: Plan, i: usize, target: Text) bool {
        const ns = self.graph.nodes.items;
        if (i + 3 >= ns.len or !starts(target, "zeropage_stack_guard_") or !std.mem.endsWith(u8, target, "_ok")) return false;
        const fail = layout.label(ns[i + 1].text) orelse return false;
        if (!std.mem.endsWith(u8, fail, "_overflow") or !same(fail[0 .. fail.len - 8], target[0 .. target.len - 2]) or
            !same(ns[i + 2].text, "jmp zeropage_stack_overflow_trap") or self.graph.target(target) != i + 3) return false;
        for (ns, 0..) |n, k| if (k != i + 1 and layout.tokenPresent(n.text, fail)) return false;
        return true;
    }

    fn select(self: Plan, a: Allocator) !bool {
        const ns = self.graph.nodes.items;
        const lines = self.graph.raw.items;
        var found = false;
        for (ns, 0..) |n, i| {
            if (n.zone == .data and layout.label(n.text) == null and storage.dataBytes(n.text) == null) return false;
            if (starts(n.text, ".fill ")) {
                if (i == 0 or i + 1 >= ns.len or !std.mem.endsWith(u8, n.text, ",0")) return false;
                const size = machine.integer(n.text[6 .. n.text.len - 2]) orelse return false;
                if (size > 255 or self.pcs[i + 1] - self.pcs[i] != size) return false;
                const prev = ns[i - 1];
                if (n.zone == .unsectioned) {
                    // Between two closed code sections, following RTS.
                    if (prev.zone != .code or !same(prev.text, "rts") or ns[i + 1].zone != .code or
                        n.index == 0 or !same(lines[n.index - 1], try std.fmt.allocPrint(a, "; call input loop layout padding bytes={d}", .{size}))) return false;
                    self.edits[n.index - 1] = .alignment;
                    self.edits[n.index] = .alignment;
                    continue;
                }
                if (n.zone != .code or n.runtime or prev.scope != n.scope or prev.index + 1 != n.index) return false;
                const target = jump(prev) orelse return false;
                const end = self.graph.target(target) orelse return false;
                if (end == i + 1 and starts(target, "zeropage_word_funnel_")) {
                    // The selector's only outgoing edge is the next label.
                } else if (!self.guard(i, target)) return false;
                if (ns[end].scope != n.scope or ns[end].index != n.index + end - i) return false;
                @memset(self.edits[prev.index..ns[end].index], .packet);
                found = true;
                continue;
            }
            if (n.zone != .code or n.runtime) continue;
            const inst = Inst.parse(n.text) orelse continue;
            // No embedded addresses or relocatable indexed data. All
            // remaining operands keep their addressing mode and page cost.
            if (inst.operand == .immediate and machine.integer(inst.operand.immediate) == null) return false;
            if (inst.operand == .indexed or inst.operand == .unknown or std.mem.indexOf(u8, n.text, "@w") != null) return false;
            if (inst.op == .rts and i > 0 and ns[i - 1].scope == n.scope and ns[i - 1].index + 1 == n.index and same(ns[i - 1].text, "rts"))
                self.edits[n.index] = .redundant;
            if (jump(n)) |target| {
                const to = self.graph.target(target) orelse return false;
                if (to > i and ns[to].scope == n.scope and self.pcs[to] == self.pcs[i] + 3)
                    self.edits[n.index] = .redundant;
            }
        }
        return found;
    }

    fn render(self: Plan, a: Allocator, p: ast.Program, alignment: bool, redundant: bool) !?Text {
        const lines = self.graph.raw.items;
        var out: std.Io.Writer.Allocating = .init(a);
        const original = try a.alloc(usize, lines.len);
        var kept: usize = 0;
        for (lines, self.edits, 0..) |line, edit, i| {
            if (edit == .packet or (alignment and edit == .alignment) or (redundant and edit == .redundant)) continue;
            if (kept != 0) try out.writer.writeByte('\n');
            if (starts(line, "; constant stack guard ") or starts(line, "; word funnel owner=")) {
                try out.writer.writeAll(try std.mem.replaceOwned(u8, a, line, " extent=", " original_extent="));
            } else try out.writer.writeAll(line);
            original[kept] = i;
            kept += 1;
        }
        const next = try layout.parseForSize(a, out.written());
        if (!next.complete or !try region.permitsPrivateStackRewriteWithOverflowTrap(a, next, p)) return null;
        const pcs = try region.instructionPCs(a, next) orelse return null;
        const ns = self.graph.nodes.items;
        var old: usize = 0;
        for (next.nodes.items, 0..) |n, i| {
            while (old < ns.len and ns[old].index < original[n.index]) old += 1;
            if (old == ns.len or ns[old].index != original[n.index] or ns[old].zone != n.zone) return null;
            if (i + 1 < pcs.len and old + 1 < ns.len and pcs[i + 1] - pcs[i] != self.pcs[old + 1] - self.pcs[old]) return null;
            const inst = Inst.parse(n.text) orelse continue;
            if (!layout.conditional(inst.op)) continue;
            const dest = inst.operand.direct.name;
            const was = self.pcs[self.graph.target(dest) orelse return null];
            const now = pcs[next.target(dest) orelse return null];
            if ((self.pcs[old] + 2) >> 8 == was >> 8 and (pcs[i] + 2) >> 8 != now >> 8) return null;
        }
        return out.written();
    }
};

pub fn rewrite(allocator: Allocator, program: ast.Program, certified: Text, text: Text) !?[]u8 {
    if (!same(certified, text) or !@import("word_loop_layout.zig").privateProgram(program)) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const graph = try layout.parsePaddedLayout(a, text);
    if (!graph.complete or !try region.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    const pcs = try region.instructionPCs(a, graph) orelse return null;
    const edits = try a.alloc(Plan.Edit, graph.raw.items.len);
    @memset(edits, .keep);
    const plan = Plan{ .graph = graph, .pcs = pcs, .edits = edits };
    if (!try plan.select(a)) return null;
    for ([_]bool{ true, false }) |alignment| {
        for ([_]bool{ true, false }) |redundant| {
            if (try plan.render(a, program, alignment, redundant)) |result| return try allocator.dupe(u8, result);
        }
    }
    return null;
}
