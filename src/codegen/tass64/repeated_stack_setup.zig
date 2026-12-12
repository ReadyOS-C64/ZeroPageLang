// The return from a private call can leave the next call's entire link and
// pointer setup in place. Check values at the particular outgoing JSR even
// when the callee itself has no single global FP or SP.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const functions = @import("loop_invariants.zig");
const frames = @import("frame_layout.zig");
const states = @import("stack_states.zig");
const links = @import("saved_frame_links.zig");
const pointers = @import("stack_pointer_proof.zig");
const private = @import("private_stack_memory.zig");
const image = @import("unreachable_code.zig");
const cfg = @import("cfg_dead_values.zig");
fn same(x: []const u8, y: []const u8) bool {
    return std.mem.eql(u8, x, y);
}

const forwarding = @import("stack_argument_forward.zig");
pub const Context = struct {
    model: storage.Model,
    graph: layout.Analysis,
    domain: private.Domain,
    proof: pointers.Certificate,
    code: []const functions.Function,

    pub fn build(a: std.mem.Allocator, program: ast.Program, text: []const u8) !?Context {
        return buildForMode(a, program, text, false);
    }

    pub fn buildForMode(a: std.mem.Allocator, program: ast.Program, text: []const u8, indexed: bool) !?Context {
        const graph = try layout.parseForSize(a, text);
        if (!graph.complete or !try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
        const domain = try private.prove(a, program, graph.raw.items) orelse return null;
        const end = try image.residentLayoutUpperBound(a, text) orelse return null;
        if (end > program.zeropage_options.image.address_limit or end > domain.start) return null;
        var model = storage.Model.init(a);
        try model.collectWithPromotedParameters(text, graph.raw.items);
        const code = try functions.collectFunctions(a, graph.raw.items);
        const proof = (if (indexed) try pointers.proveAllDecimalModes(a, graph, &model, domain, code.items) else try pointers.proveWithStoredValues(a, graph, &model, domain, code.items)) orelse return null;
        return .{ .model = model, .graph = graph, .domain = domain, .proof = proof, .code = code.items };
    }
};

const Removal = struct {
    loads: [4]usize,
    stores: [4]usize,
    entry: usize,
    call: usize,

    fn valid(self: Removal, query: *cfg.OutputQuery) !bool {
        const mask = machine.a | machine.nz;
        if (!try query.deadAfterLine(self.entry, mask)) return false;
        for (self.loads) |raw| if (!try query.deadAfterLineBeforeKill(raw, mask, self.call)) return false;
        return true;
    }
};

fn candidate(a: std.mem.Allocator, program: ast.Program, ctx: Context, offsets: []const ?u16, at: usize) !?Removal {
    const ns = ctx.graph.nodes.items;
    const start = ns[at];
    const pair = links.link(ctx.graph, at, ctx.proof, false) orelse return null;
    const owner = for (ctx.code) |f| {
        if (start.index >= f.first and start.index < f.end) break f;
    } else return null;
    const caller_index = links.functionIndex(program, owner.name) orelse return null;
    const caller = program.functions[caller_index];
    const base = ctx.domain.start + (offsets[caller_index] orelse return null);
    const frame = try frames.planFunction(a, program, caller, .stack);
    const child = base + frame.byte_size + 2;
    if (child > ctx.domain.end or pair.address != child - 2 or
        base != @as(u32, pair.low) + 256 * @as(u32, pair.high)) return null;

    // Only a straight-line call packet. There must be exactly one literal
    // low-byte FP and SP assignment. No other parameter stores are selected.
    var stores = [4]usize{ pair.first_store, pair.last_store, 0, 0 };
    var pos = pair.last_store + 1;
    while (pos < ns.len) : (pos += 1) {
        const n = ns[pos];
        if (n.scope != start.scope or n.index >= owner.end) return null;
        const inst = machine.Instruction.parse(n.text) orelse return null;
        if (inst.op == .jsr) break;
        if (inst.effects().barrier) return null;
        if (inst.op != .sta or inst.operand != .direct or inst.operand.direct.offset != 0) continue;
        const name = inst.operand.direct.name;
        const field: usize = if (same(name, "zeropage_stack_fp")) 2 else if (same(name, "zeropage_stack_sp")) 3 else continue;
        if (stores[field] != 0 or links.immediate(ns[pos - 1]) == null) return null;
        stores[field] = pos;
    }
    if (pos == ns.len or stores[2] <= pair.last_store or stores[3] <= stores[2]) return null;
    const call = ns[pos];
    const target = machine.Instruction.parse(call.text).?.operand.direct.name;
    const callee = program.findFunction(target) orelse return null;
    if (callee.exported or frames.effectivePolicy(program, target) != .stack or !links.calls(program, caller.body, target)) return null;
    const entry = ns[ctx.graph.target(target) orelse return null].index;
    for (ctx.code) |f| {
        if (f.first == entry and same(f.name, target)) break;
    } else return null;
    const child_frame = try frames.planFunction(a, program, callee, .stack);
    const top = child + child_frame.byte_size;
    if (top > ctx.domain.end) return null;
    var result = Removal{ .loads = undefined, .stores = undefined, .entry = entry, .call = call.index };
    for (stores, 0..) |i, k| {
        const store = ns[i];
        const load = ns[i - 1];
        if (load.scope != start.scope or store.scope != start.scope or load.index + 1 != store.index) return null;
        const raw = store.index;
        if (ctx.proof.stored_values[raw].equality != .equal) return null;
        result.loads[k] = load.index;
        result.stores[k] = raw;
    }
    // Transient restoration may have vanished. FP/SP now describe the
    // callee even at the guard. The saved link still names the caller.
    for ([_]usize{ start.index, call.index }) |raw| {
        if ((links.singleton(ctx.proof.frame_pointer_bounds[raw]) orelse return null) != child or
            (links.singleton(ctx.proof.stack_pointer_bounds[raw]) orelse return null) != top) return null;
    }
    return result;
}

fn crosses(next: u32, target: u32) bool {
    return next >> 8 != target >> 8;
}

// Reclaim only compiler padding immediately after a closed function tail.
// Try the smallest fill that keeps every originally same-page branch fast.
fn selectFill(graph: layout.Analysis, pcs: []const u32, shift: []const i64, gap: usize, max: u32) ?u32 {
    var fill: u32 = 0;
    outer: while (fill <= max) : (fill += 1) {
        for (graph.nodes.items, 0..) |node, i| {
            const inst = machine.Instruction.parse(node.text) orelse continue;
            if (!layout.conditional(inst.op)) continue;
            const to = graph.target(inst.operand.direct.name) orelse return null;
            const next: u32 = @intCast(@as(i64, pcs[i]) + 2 - shift[i] + (if (i > gap) fill else 0));
            const target: u32 = @intCast(@as(i64, pcs[to]) - shift[to] + (if (to > gap) fill else 0));
            const distance = @as(i64, target) - next;
            if (distance < -128 or distance > 127 or
                (!crosses(pcs[i] + 2, pcs[to]) and crosses(next, target))) continue :outer;
        }
        return fill;
    }
    return null;
}

pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (program.zeropage_options.stack == null or program.zeropage_options.zero_page.declared or
        std.mem.indexOf(u8, assembly, "zeropage_stack_guard_") == null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try Context.build(a, program, assembly) orelse return null;
    const graph = ctx.graph;
    const ns = graph.nodes.items;
    const offsets = try states.knownFrameOffsets(a, program);
    var plans: std.ArrayList(Removal) = .empty;
    for (ns, 0..) |n, i| {
        if (n.zone != .code or n.runtime or !links.guard(n.text)) continue;
        if (try candidate(a, program, ctx, offsets, i)) |plan| try plans.append(a, plan);
    }
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    // Replay one proof at a time. Link removal keeps its original priority.
    var forward: ?forwarding.Forward = null;
    if (plans.items.len == 0) {
        for (ns, 0..) |n, i| {
            if (n.zone != .code or n.runtime or !links.guard(n.text)) continue;
            forward = try forwarding.find(a, program, ctx, &query, i) orelse continue;
            break;
        }
        const word = forward orelse return null;
        for (word.local) |raw| query.markRemoved(raw);
        query.markRemoved(word.transfer);
    }
    for (plans.items) |plan| {
        for (plan.loads) |raw| query.markRemoved(raw);
        for (plan.stores) |raw| query.markRemoved(raw);
    }
    // No simultaneous deletion can hide a live argument or callee input.
    for (plans.items) |plan| if (!try plan.valid(&query)) return null;

    return apply(allocator, a, program, ctx, &query, forward, null);
}

pub fn forwardEntries(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (program.zeropage_options.stack == null or program.zeropage_options.zero_page.declared or
        std.mem.indexOf(u8, assembly, "    lda $") == null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    if (!try frames.canElideLiteralMathScratch(a, program)) return null;
    const ctx = try Context.build(a, program, assembly) orelse return null;
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    var changed = false;
    for (ctx.code) |f| {
        if (try @import("stack_entry.zig").mark(a, program, ctx, &query, f)) changed = true;
    }
    if (!changed) return null;
    return apply(allocator, a, program, ctx, &query, null, null);
}

pub const Edits = struct {
    indexed: bool = false,
    replace: []?[]const u8,
    restore_y: []?[]const u8,

    pub fn init(a: std.mem.Allocator, len: usize) !Edits {
        const edits = Edits{ .replace = try a.alloc(?[]const u8, len), .restore_y = try a.alloc(?[]const u8, len) };
        @memset(edits.replace, null);
        @memset(edits.restore_y, null);
        return edits;
    }
};

const returns = @import("stack_word_returns.zig");

pub fn forwardReturns(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (program.zeropage_options.stack == null or program.zeropage_options.zero_page.declared or
        program.module_bindings.len != 0 or std.mem.indexOf(u8, assembly, "    stx $") == null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try Context.build(a, program, assembly) orelse return null;
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    const edits = try returns.collect(a, program, ctx, &query) orelse return null;
    return apply(allocator, a, program, ctx, &query, null, edits);
}

pub fn indexFrames(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (program.zeropage_options.stack == null or program.zeropage_options.zero_page.declared or
        program.module_bindings.len != 0 or std.mem.count(u8, assembly, "(zeropage_stack_fp),y") < 2) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try Context.buildForMode(a, program, assembly, true) orelse return null;
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    const edits = try @import("indexed_stack_frames.zig").collect(a, program, ctx, &query) orelse return null;
    return apply(allocator, a, program, ctx, &query, null, edits);
}

fn apply(allocator: std.mem.Allocator, a: std.mem.Allocator, program: ast.Program, ctx: Context, query: *cfg.OutputQuery, forward: ?forwarding.Forward, edits: ?Edits) !?[]u8 {
    const graph = ctx.graph;
    const ns = graph.nodes.items;
    const pcs = try image.instructionPCs(a, graph) orelse return null;
    const shift = try a.alloc(i64, ns.len);
    var saved: i64 = 0;
    var gap: usize = ns.len;
    var budget: u32 = 0;
    const prefix = if (edits != null) "; stack setup branch padding bytes=" else "; call input loop layout padding bytes=";
    for (ns, 0..) |n, i| {
        shift[i] = saved;
        if (query.removed[n.index]) {
            if (i + 1 == ns.len) return null;
            saved += pcs[i + 1] - pcs[i];
        }
        if (edits) |e| {
            if (e.restore_y[n.index] != null) saved -= 2;
            if (e.replace[n.index]) |text| {
                // Indexed absolute operands grow by a byte. An index
                // restoration may also replace a one-byte INY or DEY.
                if (e.indexed) {
                    if (i + 1 == ns.len) return null;
                    const width: i64 = if (layout.literalIndex(std.mem.trim(u8, text, " ")) != null) 3 else 2;
                    saved += @as(i64, pcs[i + 1]) - pcs[i] - width;
                }
            }
        }
        if (i == 0 or n.index == 0 or n.zone != .unsectioned or saved <= 0 or gap != ns.len or !same(ns[i - 1].text, "rts")) continue;
        const note = graph.raw.items[n.index - 1];
        if (!std.mem.startsWith(u8, note, prefix)) continue;
        const amount = machine.integer(note[prefix.len..]) orelse return null;
        if (amount > 255 or !same(n.text, try std.fmt.allocPrint(a, ".fill {d},0", .{amount}))) return null;
        gap = i;
        saved += amount;
        budget = @intCast(saved);
    }
    if (saved < 0) return null;
    const fill = selectFill(graph, pcs, shift, gap, @min(budget, @as(u32, @intCast(saved)))) orelse return null;
    var out: std.Io.Writer.Allocating = .init(a);
    for (graph.raw.items, 0..) |line, i| {
        if (forward) |word| {
            for (word.local, 0..) |raw, k| if (i == raw) try out.writer.print("{s}\n", .{word.markers[k]});
        }
        if (query.removed[i]) continue;
        if (gap != ns.len) {
            if (i + 1 == ns[gap].index) continue;
            if (i == ns[gap].index) {
                if (fill != 0) try out.writer.print("; stack setup branch padding bytes={d}\n    .fill {d},0\n", .{ fill, fill });
                continue;
            }
        }
        const replacement = if (forward) |word| try word.replacement(a, i) else if (edits) |e| e.replace[i] else null;
        try out.writer.writeAll(replacement orelse line);
        if (edits) |e| {
            if (e.restore_y[i]) |line_y| try out.writer.print("\n{s}", .{line_y});
        }
        if (i + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    const proposed = out.written();
    const final = try Context.buildForMode(a, program, proposed, edits != null and edits.?.indexed) orelse return null;
    const actual = try image.instructionPCs(a, final.graph) orelse return null;
    var j: usize = 0;
    for (ns, 0..) |n, i| {
        if (query.removed[n.index] or (i == gap and fill == 0)) continue;
        if (j >= actual.len or actual[j] != @as(i64, pcs[i]) - shift[i] + (if (i > gap) fill else 0)) return null;
        const retained = final.graph.nodes.items[j];
        const replacement = if (forward) |word| try word.replacement(a, n.index) else if (edits) |e| e.replace[n.index] else null;
        if (i != gap and !same(retained.text, if (replacement) |text| std.mem.trim(u8, text, " ") else n.text)) return null;
        const expected = if (forward) |word| word.access(n.index) else null;
        if (replacement != null and same(replacement.?, "    ldy zeropage_stack_fp")) {
            if (links.singleton(final.proof.access_bounds[retained.index]) != program.zeropage_options.stack.?.zp.fp) return null;
        } else if (expected) |address| {
            if (links.singleton(final.proof.access_bounds[retained.index]) != address) return null;
        } else if (!std.meta.eql(ctx.proof.access_bounds[n.index], final.proof.access_bounds[retained.index])) return null;
        if (!std.meta.eql(ctx.proof.frame_pointer_bounds[n.index], final.proof.frame_pointer_bounds[retained.index]) or
            !std.meta.eql(ctx.proof.stack_pointer_bounds[n.index], final.proof.stack_pointer_bounds[retained.index])) return null;
        j += 1;
        if (edits) |e| {
            if (e.restore_y[n.index]) |line_y| {
                if (j >= actual.len or actual[j] != actual[j - 1] + 3 or
                    !same(final.graph.nodes.items[j].text, std.mem.trim(u8, line_y, " "))) return null;
                j += 1;
            }
        }
    }
    if (j != actual.len) return null;
    return try allocator.dupe(u8, proposed);
}
