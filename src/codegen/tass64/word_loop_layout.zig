// A byte counter incremented in RAM leaves X available for a loop-carried
// word. Keep every store, including both zero bytes, and consider placing
// the whole caller ahead of its helpers to avoid branch padding.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const cfg = @import("cfg_dead_values.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const loops = @import("loop_invariants.zig");
const Context = @import("loop_register_carry.zig").Context;
const Allocator = std.mem.Allocator;
const Inst = machine.Instruction;
const Text = []const u8;

fn same(a: Text, b: Text) bool {
    return std.mem.eql(u8, a, b);
}

const Plan = struct {
    init: usize,
    body: usize,
    exit: usize,
};

fn match(ctx: Context, q: *cfg.OutputQuery, back: usize, jump: Inst) !?Plan {
    const ns = ctx.graph.nodes.items;
    const head = ctx.graph.target(jump.operand.direct.name) orelse return null;
    if (head < 5 or head + 8 >= back or back + 3 >= ns.len or ns[head].runtime or ns[head].zone != .code or
        ns[head - 5].scope != ns[head].scope or ns[back + 3].scope != ns[head].scope) return null;
    const init = head - 4;
    const zero = Inst.parse(ns[init].text) orelse return null;
    const low = Inst.parse(ns[init + 2].text) orelse return null;
    const high = Inst.parse(ns[init + 3].text) orelse return null;
    if (zero.op != .ldx or zero.operand != .immediate or machine.integer(zero.operand.immediate) != 0 or
        !same(ns[init + 1].text, "txa") or low.op != .sta or high.op != .stx or
        low.operand != .direct or high.operand != .direct or low.operand.direct.offset != 0 or high.operand.direct.offset != 1 or
        !same(low.operand.direct.name, high.operand.direct.name) or !std.mem.startsWith(u8, ns[init + 3].text, "stx ")) return null;
    const counter = ctx.model.resolveObject(low.operand.direct, 2) orelse return null;
    const load = Inst.parse(ns[head + 1].text) orelse return null;
    const cmp = Inst.parse(ns[head + 2].text) orelse return null;
    const inc = Inst.parse(ns[back - 2].text) orelse return null;
    if (load.op != .lda or cmp.op != .cmp or ctx.owned(cmp) == null or !std.meta.eql(ctx.owned(load), @as(?storage.Location, counter)) or
        inc.op != .inc or !std.meta.eql(ctx.owned(inc), @as(?storage.Location, counter)) or !same(ns[back - 1].text, "clv")) return null;
    var branch = head + 3;
    if (layout.label(ns[branch].text) != null) {
        if (!ctx.referencesOnly(branch, null)) return null;
        branch += 1;
    }
    const test_inst = Inst.parse(ns[branch].text) orelse return null;
    if (test_inst.op != .bcs or test_inst.operand != .direct or ctx.graph.target(test_inst.operand.direct.name) != back + 1 or
        !ctx.referencesOnly(head, back) or !ctx.referencesOnly(branch + 1, null) or !ctx.referencesOnly(back + 1, branch)) return null;

    // X is the seed high byte on entry. It can survive a low-SP update
    // because neither the update nor its immediate input consumes X.
    var body = branch + 2;
    if (ctx.stack != null and same(ns[body + 1].text, "sta zeropage_stack_sp")) {
        const sp = Inst.parse(ns[body].text) orelse return null;
        if (sp.op != .lda or sp.operand != .immediate or (machine.integer(sp.operand.immediate) orelse return null) > 255) return null;
        body += 2;
    }
    const exit = back + 2;
    if (body + 1 >= back or !ctx.model.ordinaryWordLoad(ctx.graph.raw.items, ns[body].text, ns[body + 1].text, false) or
        !same(ns[body].text, ns[exit].text) or !same(ns[body + 1].text, ns[exit + 1].text)) return null;
    const state = ctx.owned(Inst.parse(ns[body].text).?) orelse return null;
    const owner = ctx.model.frames.items[counter.frame].owner;
    const entry = ctx.graph.target(owner) orelse return null;
    if (ns[entry].scope != ns[head].scope or state.frame != counter.frame) return null;
    if (!ctx.model.disjoint(counter, 2, state, 1) or !ctx.supplied(init, state, machine.x) or !ctx.supplied(back, state, machine.x)) return null;
    for (q.analysis.nodes.items[ns[init].index..ns[body].index]) |node| {
        if (node.boundary or node.source_reads & (machine.x | machine.a | machine.nz) != 0) return null;
    }
    for (q.analysis.nodes.items[ns[body].index .. ns[exit + 1].index + 1]) |node| if (node.boundary) return null;
    for ([_]usize{ body, exit }) |i| {
        if (!try q.deadAfterLine(ns[i].index, machine.nz)) return null;
    }
    return .{ .init = init, .body = body, .exit = exit };
}

const Order = struct {
    first: usize,
    loop: usize,
    end: usize,
    // Only the compiler's validated inter-function padding may be removed.
    skip: []bool,
};

fn groupOrder(a: Allocator, p: ast.Program, ctx: Context, plan: Plan) !?Order {
    const lines = ctx.graph.raw.items;
    const ns = ctx.graph.nodes.items;
    const functions = try loops.collectFunctions(a, lines);
    const fs = functions.items;
    if (fs.len < 3 or !same(fs[0].name, "main")) return null;
    const loop = for (fs, 0..) |f, i| {
        if (f.first < ns[plan.init].index and f.end > ns[plan.exit].index) break i;
    } else return null;
    if (loop < 2 or loop + 1 >= fs.len) return null;
    const skip = try a.alloc(bool, lines.len);
    @memset(skip, false);
    for (fs[0 .. loop + 1], 0..) |f, i| {
        const fn_decl = p.findFunction(f.name) orelse return null;
        if (i != 0 and fn_decl.exported) return null;
        const entry = ctx.graph.target(f.name) orelse return null;
        if (ns[entry].index != f.first) return null;
        var next = entry + 1;
        while (next < ns.len and ns[next].index < f.end) next += 1;
        if (!same(ns[next - 1].text, "rts")) return null;
        var raw = f.end + 1;
        const limit = fs[i + 1].first - 1;
        // Both existing padding producers emit a note and a literal fill.
        if (i != 0 and raw + 1 < limit) {
            for ([_]Text{ "; stack setup branch padding bytes=", "; call input loop layout padding bytes=" }) |prefix| {
                if (!std.mem.startsWith(u8, lines[raw], prefix)) continue;
                const amount = machine.integer(lines[raw][prefix.len..]) orelse return null;
                if (amount == 0 or amount > 255 or !same(lines[raw + 1], try std.fmt.allocPrint(a, "    .fill {d},0", .{amount}))) return null;
                skip[raw] = true;
                skip[raw + 1] = true;
                raw += 2;
                break;
            }
        }
        if (raw == limit) continue;
        if (raw > limit or !same(storage.sectionOwner(lines[raw], "static_frame") orelse return null, f.name)) return null;
        raw += 1;
        while (raw < limit and !std.mem.startsWith(u8, lines[raw], "; zeropage_section_end ")) : (raw += 1) {
            const text = std.mem.trim(u8, lines[raw], " \t");
            if (text.len == 0 or text[0] == ';') continue;
            if (layout.label(text)) |label| {
                const cell = ctx.model.labels.get(label) orelse return null;
                if (!same(ctx.model.frames.items[cell.frame].owner, f.name)) return null;
            } else if (storage.dataBytes(text) == null) return null;
        }
        if (raw + 1 != limit) return null;
    }
    return .{ .first = fs[1].first - 1, .loop = fs[loop].first - 1, .end = fs[loop + 1].first - 1, .skip = skip };
}

fn sameStorage(old: Context, new: Context) bool {
    if (old.model.labels.count() != new.model.labels.count()) return false;
    var it = old.model.labels.iterator();
    while (it.next()) |item| {
        const prev = item.value_ptr.*;
        const next = new.model.labels.get(item.key_ptr.*) orelse return false;
        const x = old.model.frames.items[prev.frame];
        const y = new.model.frames.items[next.frame];
        if (prev.offset != next.offset or !same(x.owner, y.owner) or x.bytes != y.bytes or
            !x.valid or !y.valid or !x.ordinary_ram or !y.ordinary_ram or x.domain != y.domain) return false;
    }
    return true;
}

fn crosses(ctx: Context, i: usize, target: Text) ?bool {
    const pc = ctx.pcs[ctx.graph.target(target) orelse return null];
    return (ctx.pcs[i] + 2) >> 8 != pc >> 8;
}

pub const Result = struct {
    text: Text,
    end: u32,
    crossings: usize,
};

fn render(a: Allocator, p: ast.Program, ctx: Context, plan: Plan, order: ?Order) !?Result {
    const ns = ctx.graph.nodes.items;
    const lines = ctx.graph.raw.items;
    const original = try a.alloc(usize, lines.len);
    var out: std.Io.Writer.Allocating = .init(a);
    var count: usize = 0;
    for (0..lines.len) |pos| {
        var raw = pos;
        if (order) |o| {
            if (pos >= o.first and pos < o.end) {
                const split = o.first + (o.end - o.loop);
                raw = if (pos < split) o.loop + (pos - o.first) else o.first + (pos - split);
            }
            if (o.skip[raw]) continue;
        }
        if (raw == ns[plan.init + 1].index or raw == ns[plan.body].index or raw == ns[plan.exit].index) continue;
        original[count] = raw;
        if (count != 0) try out.writer.writeByte('\n');
        count += 1;
        if (raw == ns[plan.init].index) {
            try out.writer.writeAll("    lda #0");
        } else if (raw == ns[plan.init + 3].index) {
            try out.writer.print("    sta{s}", .{ns[plan.init + 3].text[3..]});
        } else try out.writer.writeAll(lines[raw]);
    }
    return verifyShortening(a, p, ctx, out.written(), original[0..count]);
}

// Map every retained line back to its original instruction, including
// reordered stores. The caller proves the semantics of each changed window.
pub fn verifyShortening(a: Allocator, p: ast.Program, ctx: Context, text: Text, original: []const usize) !?Result {
    return verifyMapped(a, p, ctx, text, original, null);
}

// A shortening may replace an absolute load with a shorter register
// transfer or literal at one proved site. Keep all pointer, layout and
// access checks for every other instruction, including every store.
pub fn verifyMapped(a: Allocator, p: ast.Program, ctx: Context, text: Text, original: []const usize, replaced_load: ?usize) !?Result {
    const ns = ctx.graph.nodes.items;
    const lines = ctx.graph.raw.items;
    const final = try Context.buildForMode(a, p, text, true) orelse return null;
    if (!sameStorage(ctx, final) or final.graph.raw.items.len != original.len) return null;
    const old_node = try a.alloc(?usize, lines.len);
    @memset(old_node, null);
    for (ns, 0..) |node, i| old_node[node.index] = i;
    var crossings: usize = 0;
    for (final.graph.nodes.items, 0..) |node, j| {
        const raw = original[node.index];
        const i = old_node[raw] orelse return null;
        if (ns[i].zone != node.zone or ns[i].runtime != node.runtime) return null;
        const shorter = raw == replaced_load;
        if (shorter) {
            const load = Inst.parse(ns[i].text) orelse return null;
            const replacement = Inst.parse(node.text) orelse return null;
            if (load.op != .ldx or (load.operand != .address and load.operand != .direct)) return null;
            if (!same(node.text, "tya") and !(replacement.op == .ldy and replacement.operand == .immediate and
                (machine.integer(replacement.operand.immediate) orelse return null) < 256)) return null;
        }
        if (ctx.stack) |stack| {
            const after = final.stack.?.proof;
            if (!std.meta.eql(stack.proof.frame_pointer_bounds[raw], after.frame_pointer_bounds[node.index]) or
                !std.meta.eql(stack.proof.stack_pointer_bounds[raw], after.stack_pointer_bounds[node.index]) or
                (!shorter and !std.meta.eql(stack.proof.access_bounds[raw], after.access_bounds[node.index]))) return null;
            if (shorter and after.access_bounds[node.index] != .unvisited) return null;
        }
        if (i + 1 < ns.len and j + 1 < final.pcs.len and node.zone == .code and layout.label(node.text) == null) {
            const old_width = ctx.pcs[i + 1] - ctx.pcs[i];
            const new_width = final.pcs[j + 1] - final.pcs[j];
            if (if (shorter) old_width != 3 or new_width >= old_width else old_width != new_width) return null;
        }
        const inst = Inst.parse(node.text) orelse continue;
        if (layout.conditional(inst.op)) {
            const target = inst.operand.direct.name;
            if (crosses(final, j, target) orelse return null) {
                if (!(crosses(ctx, i, target) orelse return null)) return null;
                crossings += 1;
            }
        }
    }
    const main = ctx.graph.target("main") orelse return null;
    if (ctx.pcs[main] != final.pcs[final.graph.target("main") orelse return null]) return null;
    if (ctx.pcs.len == 0 or final.pcs.len == 0) return null;
    // All edits precede the unchanged trailing RTS/data, so its starting
    // PC also gives the exact size difference.
    const last = final.pcs.len - 1;
    if (original[final.graph.nodes.items[last].index] != ns[ns.len - 1].index or
        final.pcs[last] >= ctx.pcs[ns.len - 1]) return null;
    return .{ .text = text, .end = final.pcs[last], .crossings = crossings };
}

// No embedded movable addresses, data aliases, unmodelled pointer reads
// or page-sensitive symbolic indexed operands in a relocatable program.
pub fn movable(ctx: Context) bool {
    const ns = ctx.graph.nodes.items;
    const main = ctx.graph.target("main") orelse return false;
    for (ns[main..]) |n| {
        if (layout.label(n.text) != null) continue;
        if (n.zone == .data) {
            if (storage.dataBytes(n.text) == null) return false;
            continue;
        }
        if (n.zone != .code) {
            if (!std.mem.startsWith(u8, n.text, ".fill ")) return false;
            continue;
        }
        const inst = Inst.parse(n.text) orelse return false;
        if (inst.op == .jsr or inst.op == .jmp or layout.conditional(inst.op)) continue;
        switch (inst.operand) {
            .none, .address => {},
            .immediate => |value| if (machine.integer(value) == null) return false,
            .direct => |ref| {
                if (ctx.model.resolveObject(ref, 1) != null) continue;
                if (!std.mem.startsWith(u8, ref.name, "zeropage_") or ref.offset < 0 or ref.offset > 1) return false;
                for (ns[0..main]) |def| {
                    if (std.mem.startsWith(u8, def.text, ref.name) and std.mem.startsWith(u8, def.text[ref.name.len..], " = ") and
                        (machine.integer(def.text[ref.name.len + 3 ..]) orelse return false) < 255) break;
                } else return false;
            },
            .unknown => if (layout.literalIndex(n.text) == null) return false,
            .indirect => {
                const proof = (ctx.stack orelse return false).proof;
                const bounds = proof.access_bounds[n.index];
                if (bounds != .known or bounds.known.minimum < 0xc000 or bounds.known.maximum >= 0xd000) return false;
            },
            .indexed => return false,
        }
    }
    return true;
}

pub fn privateProgram(p: ast.Program) bool {
    const opt = p.zeropage_options;
    if (p.zeropage_module != null or p.module_bindings.len != 0 or opt.modules != null or opt.zero_page.declared or
        opt.memory.placements.len != 0) return false;
    for (p.functions) |f| if (f.exported and !same(f.name, "main")) return false;
    return true;
}

pub fn rewrite(allocator: Allocator, p: ast.Program, text: Text) !?[]u8 {
    if (!privateProgram(p) or std.mem.indexOf(u8, text, "    inc ") == null or
        std.mem.indexOf(u8, text, "    txa\n    sta ") == null or std.mem.indexOf(u8, text, "    jmp ") == null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try Context.buildForMode(a, p, text, true) orelse return null;
    if (!movable(ctx)) return null;
    var q = try cfg.OutputQuery.initWithSourceConsumers(a, text);
    for (ctx.graph.nodes.items, 0..) |node, i| {
        const inst = Inst.parse(node.text) orelse continue;
        if (inst.op != .jmp or inst.operand != .direct) continue;
        const plan = try match(ctx, &q, i, inst) orelse continue;
        var best = try render(a, p, ctx, plan, null);
        if (try groupOrder(a, p, ctx, plan)) |order| {
            if (try render(a, p, ctx, plan, order)) |other| {
                if (best == null or other.end < best.?.end or (other.end == best.?.end and other.crossings < best.?.crossings)) best = other;
            }
        }
        if (best) |result| return try allocator.dupe(u8, result.text);
    }
    return null;
}
