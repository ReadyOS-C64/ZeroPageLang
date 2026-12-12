const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const frames = @import("frame_layout.zig");
const image = @import("unreachable_code.zig");
const cfg = @import("cfg_dead_values.zig");
const recurrence = @import("loop_recurrence.zig");
const summaries = @import("closed_word_recurrence.zig");
const tree = @import("fresh_call_tree.zig");
const Cell = struct { location: storage.Location };
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn direct(n: layout.Line, op: machine.Op, name: []const u8, offset: i32) bool {
    const i = machine.Instruction.parse(n.text) orelse return false;
    return i.op == op and i.operand == .direct and same(i.operand.direct.name, name) and i.operand.direct.offset == offset;
}
fn bit(cells: []const Cell, loc: storage.Location) ?usize {
    for (cells, 0..) |c, i| if (c.location.frame == loc.frame and c.location.offset == loc.offset) return i;
    return null;
}
fn claim(a: std.mem.Allocator, cells: *std.ArrayList(Cell), model: storage.Model, loc: storage.Location, width: u32) !bool {
    const f = model.frames.items[loc.frame];
    if (!f.valid or !f.ordinary_ram or f.lower < 0x200 or f.upper > 0x8000 or loc.offset + width > f.bytes) return false;
    for (0..width) |j| {
        const cell = storage.Location{ .frame = loc.frame, .offset = loc.offset + @as(u32, @intCast(j)) };
        if (bit(cells.items, cell) != null) continue;
        if (cells.items.len == 4096) return false;
        for (cells.items) |other| if (!model.disjoint(other.location, 1, cell, 1)) return false;
        try cells.append(a, .{ .location = cell });
    }
    return true;
}
fn branchesFit(graph: layout.Analysis) bool {
    for (graph.nodes.items, 0..) |n, i| {
        const op = machine.Instruction.parse(n.text) orelse continue;
        if (!layout.conditional(op.op)) continue;
        if (op.operand != .direct or op.operand.direct.offset != 0) return false;
        const to = graph.target(op.operand.direct.name) orelse return false;
        const size = graph.maxBytes(if (to > i) i + 1 else to, if (to > i) to else i + 1) orelse return false;
        if (size > (if (to > i) @as(usize, 127) else 128)) return false;
    }
    return true;
}
fn bodyProved(a: std.mem.Allocator, p: ast.Program, s: recurrence.Shape, graph: layout.Analysis, query: *cfg.OutputQuery, model: storage.Model, owner: []const u8, first: usize, end: usize, state: []const u8, index: []const u8) !bool {
    const ns = graph.nodes.items;
    var cells: std.ArrayList(Cell) = .empty;
    var funcs: std.ArrayList(tree.Function) = .empty;
    var initial = tree.Bits.initEmpty();
    // The original loop state and full induction word are the only inherited
    // values. Every scratch/local/formal read must be freshly defined thereafter.
    for ([_][]const u8{ state, index }) |name| {
        const loc = model.resolveObject(.{ .name = name }, 2) orelse return false;
        if (!same(model.frames.items[loc.frame].owner, owner) or !try claim(a, &cells, model, loc, 2)) return false;
        initial.set(bit(cells.items, loc).?);
        initial.set(bit(cells.items, .{ .frame = loc.frame, .offset = loc.offset + 1 }).?);
    }
    try funcs.append(a, .{ .name = owner, .first = first, .end = end, .params = initial, .callable = false, .must_call = s.helpers[0].? });
    for (s.helpers[0..s.helper_count]) |name| {
        const f = p.findFunction(name.?) orelse return false;
        if (frames.effectivePolicy(p, f.name) != .static) return false;
        const entry = graph.target(f.name) orelse return false;
        var stop = entry + 1;
        while (stop < ns.len and ns[stop].scope == ns[entry].scope) : (stop += 1) {}
        var owned = false;
        for (model.frames.items, 0..) |frame, fi| if (same(frame.owner, f.name)) {
            owned = true;
            if (!try claim(a, &cells, model, .{ .frame = fi, .offset = 0 }, frame.bytes)) return false;
        };
        if (!owned) return false;
        var params = tree.Bits.initEmpty();
        for (f.params) |param| {
            if (param.ty != .u16) return false;
            const symbol = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, param.name });
            const loc = model.resolveObject(.{ .name = symbol }, 2) orelse return false;
            if (!same(model.frames.items[loc.frame].owner, f.name)) return false;
            for (0..2) |j| params.set(bit(cells.items, .{ .frame = loc.frame, .offset = loc.offset + @as(u32, @intCast(j)) }) orelse return false);
        }
        try funcs.append(a, .{ .name = f.name, .first = entry, .end = stop, .params = params });
    }
    // Claim actual complete ordinary compiler argument words, never arbitrary
    // numeric aliases or the pointer/MMIO scratch used by outside consumers.
    for (0..32) |i| {
        const name = try std.fmt.allocPrint(a, "zeropage_call_arg_{d}", .{i});
        const loc = model.resolveObject(.{ .name = name }, 2) orelse continue;
        if (!same(model.frames.items[loc.frame].owner, "compiler:scratch") or !try claim(a, &cells, model, loc, 2)) return false;
    }
    var calls: usize = 0;
    for (ns[first..end]) |node| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (inst.op == .jsr) {
            if (inst.operand != .direct or inst.operand.direct.offset != 0 or !same(inst.operand.direct.name, s.helpers[0].?)) return false;
            calls += 1;
        }
        // There is one actual top call; the shared all-path meet also proves
        // every native staging path executes it before the continuation.
        if (inst.op == .rts) return false;
    }
    if (calls != 1) return false;
    const incoming_y_dead = try query.deadAfterLine(ns[first].index - 1, machine.y);
    const accesses = try a.alloc(?tree.Access, ns.len);
    @memset(accesses, null);
    for (funcs.items) |f| for (ns[f.first..f.end], f.first..) |node, i| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        // Incoming Y must be dead before any read/call in the caller body,
        // or the complete body/tree must preserve it across iterations.
        if (!incoming_y_dead and inst.effects().writes & machine.y != 0) return false;
        if (inst.effects().memory == .none or inst.effects().memory == .stack or inst.op == .jsr or inst.op == .rts or inst.op == .jmp or layout.conditional(inst.op)) continue;
        if (inst.operand != .direct) return false;
        const loc = model.resolveObject(inst.operand.direct, 1) orelse return false;
        accesses[i] = .{ .byte = bit(cells.items, loc) orelse return false };
    };
    var engine: tree.Engine = .{ .a = a, .graph = graph, .query = query, .functions = funcs.items, .accesses = accesses, .allow_spills = true };
    return try engine.analyze(0, initial) != null;
}

/// Summarize a private binary recurrence prefix, retaining the full actual
/// last static call tree, frame contents and declared interfaces unchanged.
pub fn rewrite(allocator: std.mem.Allocator, p: ast.Program, assembly: []const u8) !?[]u8 {
    const o = p.zeropage_options;
    if (o.stack != null or p.zeropage_module != null or o.modules != null or o.memory.placements.len != 0 or o.zero_page.declared or o.abi.default_frame != .static or std.mem.indexOf(u8, assembly, "; static recurrence prefix ") != null or std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    for (p.functions) |f| if (frames.effectivePolicy(p, f.name) != .static or (f.exported and !same(f.name, "main"))) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const graph = try layout.parseForSize(a, assembly);
    if (!graph.complete or !try image.permitsPrivateStackRewrite(a, graph, p)) return null;
    var model = storage.Model.init(a);
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    const ns = graph.nodes.items;
    for (p.functions) |f| {
        const s = try recurrence.analyzeRetainedCalls(a, p, f) orelse continue;
        if (s.helper_count == 0) continue;
        const linear = s.update.state == 1 and s.update.index == 1;
        const doubling = s.update.state == 2 and s.update.index >= 3 and s.update.index <= 129 and std.math.isPowerOfTwo(s.update.index - 1);
        if (!linear and !doubling) continue;
        const state = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, s.state });
        const index = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, s.index });
        const count = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, s.count });
        const counter = model.resolveObject(.{ .name = index }, 2) orelse continue;
        const bound = model.resolveObject(.{ .name = count }, 1) orelse continue;
        const value = model.resolveObject(.{ .name = state }, 2) orelse continue;
        if (!same(model.frames.items[counter.frame].owner, f.name) or !same(model.frames.items[bound.frame].owner, f.name) or !same(model.frames.items[value.frame].owner, f.name) or !model.disjoint(counter, 2, bound, 1) or !model.disjoint(value, 2, counter, 2) or !model.disjoint(value, 2, bound, 1)) continue;
        for (ns, 0..) |node, top| {
            const label = layout.label(node.text) orelse continue;
            if (!std.mem.startsWith(u8, label, "while_") or !std.mem.endsWith(u8, label, "_top") or top < 4 or top + 6 >= ns.len) continue;
            if (!same(ns[top - 4].text, "ldx #0") or !same(ns[top - 3].text, "txa") or !direct(ns[top - 2], .sta, index, 0) or !direct(ns[top - 1], .stx, index, 1)) continue;
            if (!direct(ns[top + 1], .lda, index, 0) or !direct(ns[top + 2], .cmp, count, 0) or layout.label(ns[top + 3].text) == null or layout.label(ns[top + 5].text) == null) continue;
            const branch = machine.Instruction.parse(ns[top + 4].text) orelse continue;
            if (branch.op != .bcs or branch.operand != .direct or branch.operand.direct.offset != 0) continue;
            const done = graph.target(branch.operand.direct.name) orelse continue;
            if (done < top + 12 or ns[done].scope != node.scope or !direct(ns[done - 1], .jmp, label, 0) or !same(ns[done - 2].text, "clv") or !direct(ns[done - 3], .inc, index, 0) or !direct(ns[done - 4], .stx, state, 1) or !direct(ns[done - 5], .sta, state, 0)) continue;
            if (!try query.deadAfterLine(ns[top + 5].index, machine.a) or !try bodyProved(a, p, s, graph, &query, model, f.name, top + 6, done - 3, state, index)) continue;
            // Every original entry into the transformed header/body/latch must
            // remain under the original counter initialization and gate.
            var sealed = true;
            for (graph.raw.items, 0..) |raw, i| {
                const text = std.mem.trim(u8, raw, " \t\r");
                if (i == node.index or i == ns[done - 1].index or text.len == 0 or text[0] == ';') continue;
                if (layout.tokenPresent(text, label)) sealed = false;
            }
            for (ns[top + 5 .. done]) |inside| if (layout.label(inside.text)) |name| for (graph.raw.items, 0..) |raw, i| {
                const text = std.mem.trim(u8, raw, " \t\r");
                if ((i < node.index or i > ns[done - 1].index) and text.len != 0 and text[0] != ';' and layout.tokenPresent(text, name)) sealed = false;
            };
            if (!sealed) continue;
            var end = done;
            while (end < ns.len and ns[end].scope == node.scope) : (end += 1) {}
            const tail = ns[end - 1].index + 1;
            const repeat = try std.fmt.allocPrint(a, "zeropage_static_prefix_{s}_repeat", .{index});
            const plain = try std.fmt.allocPrint(a, "zeropage_static_prefix_{s}_body", .{index});
            const summary = try std.fmt.allocPrint(a, "zeropage_static_prefix_{s}_summary", .{index});
            for ([_][]const u8{ repeat, plain, summary }) |name| for (graph.raw.items) |raw| {
                const text = std.mem.trim(u8, raw, " \t\r");
                if (text.len != 0 and text[0] != ';' and layout.tokenPresent(text, name)) sealed = false;
            };
            if (!sealed) continue;
            var out: std.Io.Writer.Allocating = .init(a);
            for (graph.raw.items, 0..) |raw, i| {
                if (i == ns[top + 5].index + 1) try out.writer.print("; static recurrence prefix owner={s} callee={s} counter={s} state={s} count={s} minimum=4 preserve_y=1\n    lda {s}\n    cmp #4\n    bcc {s}\n    php\n    pla\n    and #8\n    bne {s}\n    jmp {s}\n{s}:\n    lda {s}\n    cmp {s}\n    bcs {s}\n{s}:\n", .{ f.name, s.helpers[0].?, index, state, count, count, plain, repeat, summary, repeat, index, count, branch.operand.direct.name, plain });
                if (i == tail) {
                    try out.writer.print("{s}:\n    dec {s}\n", .{ summary, count });
                    if (!try summaries.writeProvedSummary(&out.writer, f.name, state, index, count, s.update, true)) return null;
                    try out.writer.print("    inc {s}\n    clv\n    jmp {s}\n", .{ count, repeat });
                }
                if (i == ns[done - 1].index) try out.writer.print("    jmp {s}\n", .{repeat}) else try out.writer.print("{s}\n", .{raw});
            }
            const final = try layout.parseForSize(a, out.written());
            const before = try image.residentLayoutUpperBound(a, assembly) orelse continue;
            const after = try image.residentLayoutUpperBound(a, out.written()) orelse continue;
            if (!final.complete or !branchesFit(final) or after > before + 256 or after > o.image.address_limit or !try image.permitsPrivateStackRewrite(a, final, p)) continue;
            return try allocator.dupe(u8, out.written());
        }
    }
    return null;
}
