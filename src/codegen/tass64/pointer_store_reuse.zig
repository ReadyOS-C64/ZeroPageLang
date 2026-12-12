const std = @import("std");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const finite = @import("finite_loop_control.zig");
const formals = @import("loop_formal_invariants.zig");
const predecessors = @import("cfg_predecessors.zig").Graph;
const literals = @import("literal_formal_values.zig");
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn valueLoad(n: layout.Line) bool {
    const op = machine.Instruction.parse(n.text) orelse return false;
    return op.op == .lda and (lowLoad(n) != null or op.operand == .immediate and (machine.integer(op.operand.immediate) orelse 256) <= 255);
}
fn lowLoad(n: layout.Line) ?machine.Symbol {
    const op = machine.Instruction.parse(n.text) orelse return null;
    if (op.op != .lda or op.operand != .direct or !finite.direct(n, .lda, op.operand.direct.name, 0)) return null;
    return op.operand.direct;
}
// Every incoming path must reach a retained X definition of this same byte.
// The acyclic backward proof stops at the definition, never borrows a loop's
// previous iteration. The caller separately certifies indirect stores and
// complete source/frame/pointer ownership; no arbitrary call is crossed.
fn highAvailable(a: std.mem.Allocator, ctx: regions.Context, graph: layout.Analysis, incoming: *predecessors, at: usize, ref: machine.Symbol, indirect: []const bool) !bool {
    const target = ctx.model.resolveObject(ref, 1) orelse return false;
    @memset(incoming.seen, false);
    incoming.pending.clearRetainingCapacity();
    try incoming.pending.append(a, at);
    incoming.seen[at] = true;
    while (incoming.pending.pop()) |node| {
        var edge = incoming.heads[node];
        if (edge == predecessors.absent) return false;
        while (edge != predecessors.absent) {
            const p = incoming.edges.items[edge].from;
            edge = incoming.edges.items[edge].next;
            if (p >= node or graph.nodes.items[p].scope != graph.nodes.items[at].scope) return false;
            if (p + 1 == node) for (graph.raw.items[graph.nodes.items[p].index + 1 .. graph.nodes.items[node].index]) |raw| {
                if (std.mem.startsWith(u8, trim(raw), "; zeropage_")) return false;
            };
            const n = graph.nodes.items[p];
            if (layout.label(n.text) == null) {
                const op = machine.Instruction.parse(n.text) orelse return false;
                if ((finite.direct(n, .ldx, ref.name, ref.offset) or finite.direct(n, .stx, ref.name, ref.offset))) continue;
                const effect = op.effects();
                if ((effect.barrier and op.op != .jmp and !layout.conditional(op.op)) or op.op == .jsr or op.op == .rts or effect.writes & (machine.x | machine.d | machine.i | machine.sp) != 0 or effect.memory == .stack) return false;
                if (effect.memory == .write or effect.memory == .read_write) {
                    if (p < indirect.len and indirect[p]) {
                        // Already coupled to actual supported source stores.
                    } else if (op.operand == .direct) {
                        const r = op.operand.direct;
                        if (!(same(r.name, "zeropage_ptr_tmp") and (r.offset == 0 or r.offset == 1))) {
                            const loc = ctx.model.resolveObject(r, 1) orelse return false;
                            if (!ctx.model.disjoint(loc, 1, target, 1)) return false;
                        }
                    } else return false;
                }
            }
            if (!incoming.seen[p]) {
                incoming.seen[p] = true;
                try incoming.pending.append(a, p);
            }
        }
    }
    return true;
}
/// Called only inside the complete R255 source/native loop certificate, BEFORE
/// its actual call is redirected. `indirect` marks individually validated real
/// source stores, not a comment or a pretend native CFG. All ALU operations and
/// value/source writes stay. Drops only redundant X/Y loads and equal P-low
/// publication between consecutive address packets. Every original call PC is
/// before these edits. Returns raw-line removals and exact byte count.
// The isolated size graph has no outer P equate and conservatively counts
// its store as absolute (3B). The complete ownership gate proves the actual
// opcode is zero-page (2B): retain both extents rather than padding by a guess.
pub const Plan = struct { removed: []bool, pairs: usize, bytes: usize, max_bytes: usize };
pub fn plan(a: std.mem.Allocator, ctx: regions.Context, graph: layout.Analysis, owner: []const u8, offset: []const u8, indirect: []const bool, values: []const literals.Value, call_at: usize) !?Plan {
    if (!try @import("pointer_add_forwarding.zig").permitsStoreSchedulingScratch(a, ctx.program, ctx.lines, ctx.model)) return null;
    const loc = ctx.model.resolveObject(.{ .name = offset }, 2) orelse return null;
    if (!same(ctx.model.frames.items[loc.frame].owner, owner) or !formals.protectedOrigins(ctx, loc)) return null;
    const removed = try a.alloc(bool, graph.raw.items.len);
    @memset(removed, false);
    var incoming = try predecessors.init(a, graph);
    defer incoming.deinit(a);
    const ns = graph.nodes.items;
    var pairs: usize = 0;
    for (ns, 0..) |_, at| {
        if (at < 20 or at <= call_at or at >= indirect.len or !indirect[at] or !indirect[at - 11]) continue;
        const first = at - 11;
        // Adjacent canonical packets with no labels, notes, calls or other
        // entries between the first low load and the second actual store.
        var adjacent = true;
        for (first - 9..at + 1) |i| if (ns[i].index != ns[first - 9].index + i - (first - 9) or layout.label(ns[i].text) != null) {
            adjacent = false;
            break;
        };
        if (!adjacent or !finite.direct(ns[at - 10], .ldx, offset, 1) or !finite.direct(ns[first - 9], .lda, offset, 0) or !finite.direct(ns[at - 9], .lda, offset, 0)) continue;
        const low1 = machine.Instruction.parse(ns[first - 7].text) orelse continue;
        const low2 = machine.Instruction.parse(ns[at - 7].text) orelse continue;
        if (low1.op != .adc or low2.op != .adc or low1.operand != .immediate or low2.operand != .immediate) continue;
        const low = machine.integer(low1.operand.immediate) orelse continue;
        if (low > 255 or machine.integer(low2.operand.immediate) != low) continue;
        const high = machine.Instruction.parse(ns[first - 4].text) orelse continue;
        if (high.op != .adc or high.operand != .immediate) continue;
        const h = machine.integer(high.operand.immediate) orelse continue;
        if (h > 255) continue;
        // An actual closed pointer formal must supply this literal full word.
        // The whole-source index enclosure rules out wrap back into the
        // compiler's page-zero pair; ordinary source-frame separation above
        // protects the offset word. Source address ABI is D-clear.
        const base = low + 256 * h;
        var bound = false;
        for (values) |v| if (same(v.owner, owner) and v.word == base and base >= 0x200 and @as(u64, base) + ctx.index_bytes < 65536) {
            bound = true;
        };
        if (!bound or !try highAvailable(a, ctx, graph, &incoming, first - 9, .{ .name = offset, .offset = 1 }, indirect)) continue;
        // Both full sourceIndirect certificates already establish CLC/ADC,
        // TXA, both P stores, LDY0 and LDA-value/STA(P),Y. These explicit
        // checks keep this API fail-closed even with an incorrect bit mask.
        for ([_]usize{ first, at }) |store| {
            if (!same(ns[store].text, "sta (zeropage_ptr_tmp),y") or !same(ns[store - 8].text, "clc") or !same(ns[store - 5].text, "txa") or !finite.direct(ns[store - 6], .sta, "zeropage_ptr_tmp", 0) or !finite.direct(ns[store - 3], .sta, "zeropage_ptr_tmp", 1) or !finite.immediate(ns[store - 2], .ldy, 0) or !valueLoad(ns[store - 1])) {
                adjacent = false;
                break;
            }
        }
        if (!adjacent) continue;
        removed[ns[at - 10].index] = true;
        removed[ns[at - 6].index] = true;
        removed[ns[at - 2].index] = true;
        pairs += 1;
    }
    return if (pairs == 0) null else .{ .removed = removed, .pairs = pairs, .bytes = 7 * pairs, .max_bytes = 8 * pairs };
}
