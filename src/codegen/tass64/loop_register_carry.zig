// A store at the latch establishes a register/byte equality independently
// of the value computed by the body, even after a call or decimal ADC.
// Meet it with the first entry, and keep every physical store.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const cfg = @import("cfg_dead_values.zig");
const image = @import("unreachable_code.zig");
const Stack = @import("repeated_stack_setup.zig").Context;
const Allocator = std.mem.Allocator;
const Inst = machine.Instruction;

pub const Context = struct {
    graph: layout.Analysis,
    model: storage.Model,
    stack: ?Stack = null,
    pcs: []const u32,

    fn build(a: Allocator, p: ast.Program, text: []const u8) !?Context {
        return buildForMode(a, p, text, false);
    }

    pub fn buildForMode(a: Allocator, p: ast.Program, text: []const u8, all_decimal_modes: bool) !?Context {
        if (p.zeropage_options.stack != null) {
            const stack = try Stack.buildForMode(a, p, text, all_decimal_modes) orelse return null;
            return .{ .graph = stack.graph, .model = stack.model, .stack = stack, .pcs = try image.instructionPCs(a, stack.graph) orelse return null };
        }
        const graph = try layout.parseForSize(a, text);
        if (!graph.complete or !try image.permitsPrivateStackRewrite(a, graph, p)) return null;
        var model = storage.Model.init(a);
        try model.collect(text);
        return .{ .graph = graph, .model = model, .pcs = try image.instructionPCs(a, graph) orelse return null };
    }

    pub fn owned(self: Context, inst: Inst) ?storage.Location {
        if (inst.operand != .direct) return null;
        const cell = self.model.resolveObject(inst.operand.direct, 1) orelse return null;
        const frame = self.model.frames.items[cell.frame];
        return if (frame.lower >= 0x200 and frame.upper <= 0xa000) cell else null;
    }

    fn disjoint(self: Context, cell: storage.Location, inst: Inst) bool {
        if (self.owned(inst)) |other| return self.model.disjoint(cell, 1, other, 1);
        const stack = self.stack orelse return false;
        return stack.domain.covers(self.model, cell, 1, inst);
    }

    // Walk only the straight suffix of an incoming edge. A call kills all
    // facts. The return value need never be inferred from callee internals.
    pub fn supplied(self: Context, edge: usize, cell: storage.Location, reg: u16) bool {
        const ns = self.graph.nodes.items;
        var i = edge;
        while (i > 0) {
            i -= 1;
            if (ns[i].scope != ns[edge].scope) return false;
            const inst = Inst.parse(ns[i].text) orelse return false;
            const effect = inst.effects();
            if (effect.barrier or effect.writes & reg != 0 or effect.memory == .stack) return false;
            if (effect.memory == .none or self.disjoint(cell, inst)) continue;
            if (effect.memory == .write and effect.reads == reg) {
                const dst = self.owned(inst) orelse return false;
                return std.meta.eql(cell, dst);
            }
            return false;
        }
        return false;
    }

    pub fn referencesOnly(self: Context, at: usize, allowed: ?usize) bool {
        const ns = self.graph.nodes.items;
        const name = layout.label(ns[at].text) orelse return false;
        for (ns, 0..) |n, i| {
            if (i != at and i != allowed and layout.tokenPresent(n.text, name)) return false;
        }
        return true;
    }
};

const Plan = struct {
    head: usize,
    preload: bool,
    body_load: ?usize = null,
    exit_load: ?usize = null,

    fn mark(self: Plan, ns: []const layout.Line, q: *cfg.OutputQuery) void {
        q.markRemoved(ns[self.head + 1].index);
        if (self.body_load) |i| q.markRemoved(ns[i].index);
        if (self.exit_load) |i| q.markRemoved(ns[i].index);
    }
};

// The counter compare overwrites NZ. X or Y can independently carry
// another byte through the comparison and the taken exit, including
// restoration of a disjoint software stack pointer.
fn plan(ctx: Context, q: *cfg.OutputQuery, back: usize, jump: Inst) ?Plan {
    const ns = ctx.graph.nodes.items;
    const head = ctx.graph.target(jump.operand.direct.name) orelse return null;
    if (head == 0 or head + 5 >= back or back + 1 >= ns.len or ns[head].zone != .code or ns[head].runtime or
        ns[head - 1].scope != ns[head].scope or ns[head].scope != ns[back + 1].scope or ns[head + 1].index != ns[head].index + 1) return null;
    const counter = Inst.parse(ns[head + 1].text) orelse return null;
    const cmp = Inst.parse(ns[head + 2].text) orelse return null;
    const branch = Inst.parse(ns[head + 3].text) orelse return null;
    if (counter.op != .lda or cmp.op != .cmp or !layout.conditional(branch.op) or branch.operand != .direct or
        ctx.graph.target(branch.operand.direct.name) != back + 1 or !ctx.referencesOnly(head, back)) return null;
    const index = ctx.owned(counter) orelse return null;
    if (!ctx.supplied(back, index, machine.a)) return null;
    var start = head;
    while (start > 0 and ns[start - 1].scope == ns[head].scope and layout.label(ns[start - 1].text) == null) start -= 1;
    for (q.analysis.nodes.items[ns[start].index .. ns[back].index + 1]) |node| if (node.boundary) return null;
    var result = Plan{ .head = head, .preload = !ctx.supplied(head, index, machine.a) };
    const body = head + 4;
    if (!ctx.referencesOnly(body, null)) return result;
    const load = Inst.parse(ns[body + 1].text) orelse return result;
    const reg = switch (load.op) {
        .ldx => machine.x,
        .ldy => machine.y,
        else => return result,
    };
    const cell = ctx.owned(load) orelse return result;
    if (!ctx.supplied(head, cell, reg) or !ctx.supplied(back, cell, reg) or
        (cmp.operand != .immediate and ctx.owned(cmp) == null)) return result;
    result.body_load = body + 1;
    if (!ctx.referencesOnly(back + 1, head + 3)) return result;
    for (ns[back + 2 ..], back + 2..) |n, i| {
        if (n.scope != ns[head].scope) break;
        const inst = Inst.parse(n.text) orelse break;
        const effect = inst.effects();
        if (inst.op == load.op and std.meta.eql(ctx.owned(inst), @as(?storage.Location, cell))) {
            for (q.analysis.nodes.items[ns[back + 1].index..n.index]) |node| if (node.boundary) return result;
            result.exit_load = i;
            break;
        }
        if (effect.barrier or effect.writes & reg != 0 or effect.memory == .stack or
            (effect.memory != .none and !ctx.disjoint(cell, inst))) break;
    }
    return result;
}

fn verify(old: Context, new: Context, q: cfg.OutputQuery, preload: []const bool) bool {
    const ns = old.graph.nodes.items;
    var j: usize = 0;
    var shrink: u32 = 0;
    for (ns, 0..) |n, i| {
        if (q.removed[n.index]) {
            if (i + 1 >= ns.len or old.pcs[i + 1] != old.pcs[i] + 3) return false;
            if (!preload[ns[i - 1].index]) shrink += 3;
            continue;
        }
        if (preload[n.index]) {
            if (j >= new.pcs.len or new.pcs[j] + shrink != old.pcs[i] or
                !std.mem.eql(u8, new.graph.nodes.items[j].text, ns[i + 1].text)) return false;
            j += 1;
        }
        if (j >= new.pcs.len or new.pcs[j] + shrink != old.pcs[i] + @as(u32, if (preload[n.index]) 3 else 0)) return false;
        const kept = new.graph.nodes.items[j];
        if (!std.mem.eql(u8, n.text, kept.text)) return false;
        if (old.stack) |stack| {
            const after = new.stack.?.proof;
            if (!std.meta.eql(stack.proof.frame_pointer_bounds[n.index], after.frame_pointer_bounds[kept.index]) or
                !std.meta.eql(stack.proof.stack_pointer_bounds[n.index], after.stack_pointer_bounds[kept.index]) or
                !std.meta.eql(stack.proof.access_bounds[n.index], after.access_bounds[kept.index])) return false;
        }
        if (Inst.parse(n.text)) |inst| if (layout.conditional(inst.op)) {
            const name = inst.operand.direct.name;
            const before = old.pcs[old.graph.target(name) orelse return false];
            const after = new.pcs[new.graph.target(name) orelse return false];
            if ((old.pcs[i] + 2) >> 8 == before >> 8 and (new.pcs[j] + 2) >> 8 != after >> 8) return false;
        };
        j += 1;
    }
    return j == new.pcs.len;
}

pub fn rewrite(allocator: Allocator, p: ast.Program, text: []const u8) !?[]u8 {
    const opt = p.zeropage_options;
    if (p.zeropage_module != null or p.module_bindings.len != 0 or opt.modules != null or opt.zero_page.declared or
        opt.memory.placements.len != 0 or std.mem.indexOf(u8, text, "    jmp ") == null or std.mem.indexOf(u8, text, "_top:") == null) return null;
    for (p.functions) |f| if (f.exported and !std.mem.eql(u8, f.name, "main")) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try Context.build(a, p, text) orelse return null;
    var q = try cfg.OutputQuery.initWithSourceConsumers(a, text);
    const preload = try a.alloc(bool, q.removed.len);
    @memset(preload, false);
    var changed = false;
    for (ctx.graph.nodes.items, 0..) |n, i| {
        const inst = Inst.parse(n.text) orelse continue;
        if (inst.op != .jmp or inst.operand != .direct) continue;
        const edit = plan(ctx, &q, i, inst) orelse continue;
        if (edit.preload) preload[ctx.graph.nodes.items[edit.head].index] = true;
        edit.mark(ctx.graph.nodes.items, &q);
        changed = true;
    }
    if (!changed) return null;
    // A removed load cannot be the flag kill justifying a different removal.
    for (q.removed, 0..) |removed, raw| {
        if (removed and !try q.deadAfterLine(raw, machine.nz)) return null;
    }
    var out: std.Io.Writer.Allocating = .init(a);
    for (ctx.graph.raw.items, 0..) |line, i| {
        if (preload[i]) try out.writer.print("{s}\n", .{ctx.graph.raw.items[i + 1]});
        if (q.removed[i]) continue;
        try out.writer.writeAll(line);
        if (i + 1 < q.removed.len) try out.writer.writeByte('\n');
    }
    const proposed = out.written();
    const final = try Context.build(a, p, proposed) orelse return null;
    if (!verify(ctx, final, q, preload)) return null;
    return try allocator.dupe(u8, proposed);
}
