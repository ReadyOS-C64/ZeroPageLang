const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const cfg = @import("cfg_dead_values.zig");
const image = @import("unreachable_code.zig");
const functions = @import("loop_invariants.zig");
const reachability = @import("reachability.zig");
const private = @import("private_stack_memory.zig");
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn sourceCalls(program: ast.Program, value: anytype, target: []const u8) bool {
    const T = @TypeOf(value);
    if (T == ast.Type or T == ast.Value) return false;
    if (T == ast.CallExpr) {
        if (reachability.findFunctionForCall(program, value.target)) |f| if (same(f.name, target)) return true;
    }
    switch (@typeInfo(T)) {
        .@"struct" => |info| inline for (info.fields) |field| {
            if (sourceCalls(program, @field(value, field.name), target)) return true;
        },
        .@"union" => |info| if (info.tag_type) |Tag| inline for (info.fields) |field| {
            if (std.meta.activeTag(value) == @field(Tag, field.name) and sourceCalls(program, @field(value, field.name), target)) return true;
        },
        .pointer => |info| switch (info.size) {
            .one => if (info.child != u8) {
                return sourceCalls(program, value.*, target);
            },
            .slice => if (info.child != u8) {
                for (value) |item| if (sourceCalls(program, item, target)) return true;
            },
            else => {},
        },
        .optional => if (value) |item| return sourceCalls(program, item, target),
        .array => for (value) |item| {
            if (sourceCalls(program, item, target)) return true;
        },
        else => {},
    }
    return false;
}
fn outputs(node: layout.Line) ?u16 {
    if (node.zone != .code or node.runtime) return null;
    const inst = machine.Instruction.parse(node.text) orelse return null;
    switch (inst.op) {
        .lda, .ldx, .ldy => {
            if (inst.operand != .immediate or (machine.integer(inst.operand.immediate) orelse return null) > 255) return null;
        },
        .tax, .tay, .txa, .tya, .inx, .iny, .dex, .dey, .clc, .sec, .clv => {
            if (inst.operand != .none or !same(node.text, @tagName(inst.op))) return null;
        },
        else => return null,
    }
    const effect = inst.effects();
    if (effect.barrier or effect.memory != .none or effect.writes == 0 or effect.writes & (machine.sp | machine.d | machine.i) != 0) return null;
    return effect.writes;
}
const Call = struct { raw: usize, entry: usize, caller: functions.Function, callee: []const u8 };
const Plan = struct { raw: usize, mask: u16, call: ?usize, owner: []const u8 };
fn valid(query: *cfg.OutputQuery, plan: Plan, calls: []const Call) !bool {
    if (plan.call) |index| {
        const call = calls[index];
        // No summaries cross another call, return or unknown boundary. This
        // must reach real retained definitions, not a mutually recursive or
        // subsequently deleted "callee clobbers" assertion.
        return try query.deadAfterLine(call.entry, plan.mask) and
            try query.deadAfterLineBeforeKill(plan.raw, plan.mask, call.raw);
    }
    return query.deadAfterLine(plan.raw, plan.mask);
}

/// Remove pure register definitions whose complete outputs are unread, using
/// the actual private callee's entry only as an explicitly proved kill point.
/// All parameters, source events, reads/writes, frames, guards and JSRs remain.
/// The default CFG call/return barriers and public ABI are never relaxed.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or options.image.load_addr < 0x200 or
        std.mem.indexOf(u8, assembly, "; inline asm") != null or std.mem.indexOf(u8, assembly, "; call input dead value ") != null) return null;
    for (program.functions) |f| if (f.exported and !same(f.name, "main")) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const graph = try layout.parseForSize(a, assembly);
    if (!graph.complete) return null;
    const allowed = if (options.stack != null)
        try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)
    else
        try image.permitsPrivateStackRewrite(a, graph, program);
    if (!allowed) return null;
    if (options.stack != null and (try private.prove(a, program, graph.raw.items)) == null) return null;
    const code = try functions.collectFunctions(a, graph.raw.items);
    var calls: std.ArrayList(Call) = .empty;
    for (graph.nodes.items) |node| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (node.zone != .code or node.runtime or inst.op != .jsr or inst.operand != .direct or inst.operand.direct.offset != 0) continue;
        const callee = program.findFunction(inst.operand.direct.name) orelse continue;
        if (callee.exported) continue;
        const caller = for (code.items) |f| {
            if (node.index >= f.first and node.index < f.end) break f;
        } else continue;
        const source = program.findFunction(caller.name) orelse continue;
        if (!sourceCalls(program, source.body, callee.name)) continue;
        const target = for (code.items) |f| {
            if (same(f.name, callee.name)) break f;
        } else continue;
        // Exact normal source entry, not an interior/private generated entry.
        if (target.first >= graph.raw.items.len or !same(layout.label(trim(graph.raw.items[target.first])) orelse "", callee.name)) continue;
        try calls.append(a, .{ .raw = node.index, .entry = target.first, .caller = caller, .callee = callee.name });
    }
    if (calls.items.len == 0) return null;
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    var plans: std.ArrayList(Plan) = .empty;
    var at = graph.nodes.items.len;
    while (at != 0) {
        at -= 1;
        const node = graph.nodes.items[at];
        const mask = outputs(node) orelse continue;
        const owner = for (code.items) |f| {
            if (node.index >= f.first and node.index < f.end and program.findFunction(f.name) != null) break f.name;
        } else continue;
        var plan = Plan{ .raw = node.index, .mask = mask, .call = null, .owner = owner };
        // Candidate's own effects are unavailable on every backedge and at
        // every callee entry before proving any removal.
        query.markRemoved(plan.raw);
        if (!try valid(&query, plan, calls.items)) {
            var found = false;
            for (calls.items, 0..) |call, index| {
                if (!same(call.caller.name, owner)) continue;
                plan.call = index;
                if (try valid(&query, plan, calls.items)) {
                    found = true;
                    break;
                }
            }
            if (!found) {
                query.restoreLine(plan.raw);
                continue;
            }
        }
        try plans.append(a, plan);
    }
    // Later removal of an entry definition can invalidate an earlier call
    // proof. Recheck against ALL final retained effects; restoring a reader
    // can invalidate another proof, so iterate until stable. No circular
    // interprocedural summary or simultaneous-deletion assumption survives.
    const accepted = try a.alloc(bool, plans.items.len);
    @memset(accepted, true);
    var changed = true;
    while (changed) {
        changed = false;
        for (plans.items, accepted) |plan, *keep| {
            if (!keep.* or try valid(&query, plan, calls.items)) continue;
            keep.* = false;
            query.restoreLine(plan.raw);
            changed = true;
        }
    }
    var count: usize = 0;
    var call_count: usize = 0;
    const removed = try a.alloc(bool, graph.raw.items.len);
    @memset(removed, false);
    for (plans.items, accepted) |plan, keep| if (keep) {
        count += 1;
        if (plan.call != null) call_count += 1;
        removed[plan.raw] = true;
    };
    if (count == 0 or call_count == 0) return null;
    // Deleting bytes in an earlier function can move an unrelated hot loop
    // onto a slower branch page. Anchor every later loop's original entry by
    // returning the accumulated prefix saving to an unreachable edited tail.
    // Definitions still disappear at runtime; only the necessary size saving
    // is deferred. Ordinary image references remain >=0200 or fixed ZP, so
    // deleting these literal/implicit instructions cannot change other widths.
    const padding = try a.alloc(usize, graph.raw.items.len);
    @memset(padding, 0);
    const conditional = try a.alloc(bool, graph.raw.items.len + 1);
    const backward = try a.alloc(bool, graph.raw.items.len + 1);
    const seen = try a.alloc(bool, graph.raw.items.len + 1);
    const anchors = try a.alloc(bool, graph.raw.items.len);
    const tails = try a.alloc(bool, graph.raw.items.len);
    @memset(conditional, false);
    @memset(backward, false);
    @memset(seen, false);
    @memset(anchors, false);
    @memset(tails, false);
    for (graph.nodes.items, 0..) |node, index| {
        if (node.zone != .code or node.scope == 0) continue;
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (layout.conditional(inst.op)) conditional[node.scope] = true;
        if ((inst.op == .jmp or layout.conditional(inst.op)) and inst.operand == .direct) {
            const target = graph.target(inst.operand.direct.name) orelse return null;
            if (target < index and graph.nodes.items[target].scope == node.scope) backward[node.scope] = true;
        }
    }
    for (graph.nodes.items) |node| {
        if (node.zone != .code or node.scope == 0 or seen[node.scope]) continue;
        seen[node.scope] = true;
        // Includes immutable runtime helpers, not merely source functions.
        // A terminal unconditional overflow-trap loop has no page-sensitive
        // conditional branch and requires no such layout anchor.
        anchors[node.index] = conditional[node.scope] and backward[node.scope];
    }
    for (code.items) |f| {
        var edited = false;
        for (plans.items, accepted) |plan, keep| {
            if (keep and plan.raw >= f.first and plan.raw < f.end) edited = true;
        }
        if (!edited) continue;
        var last: ?machine.Instruction = null;
        var last_raw: usize = 0;
        for (graph.nodes.items) |node| {
            if (node.index < f.first or node.index >= f.end or layout.label(node.text) != null) continue;
            last = machine.Instruction.parse(node.text) orelse return null;
            last_raw = node.index;
        }
        if (last == null or (last.?.op != .rts and last.?.op != .jmp)) return null;
        // Return-tail cleanup can retain structural labels after its final
        // RTS. They do not create a path into fill when every actual incoming
        // control reference is absent; code-address observers already decline.
        for (graph.nodes.items) |node| {
            if (node.index <= last_raw or node.index >= f.end) continue;
            const name = layout.label(node.text) orelse return null;
            for (graph.nodes.items) |ref| {
                const inst = machine.Instruction.parse(ref.text) orelse continue;
                if ((inst.op == .jmp or inst.op == .jsr or layout.conditional(inst.op)) and inst.operand == .direct and
                    std.ascii.eqlIgnoreCase(inst.operand.direct.name, name)) return null;
            }
        }
        tails[f.end] = true;
    }
    var shift: usize = 0;
    var last_tail: ?usize = null;
    for (graph.raw.items, 0..) |line, raw| {
        if (anchors[raw] and shift != 0) {
            const tail = last_tail orelse return null;
            padding[tail] += shift;
            shift = 0;
        }
        if (removed[raw]) {
            const inst = machine.Instruction.parse(trim(line)).?;
            shift += if (inst.operand == .immediate) @as(usize, 2) else 1;
        }
        if (tails[raw]) last_tail = raw;
    }
    var out: std.Io.Writer.Allocating = .init(allocator);
    errdefer out.deinit();
    for (graph.raw.items, 0..) |line, raw| {
        if (removed[raw]) {
            const plan = for (plans.items, accepted) |p, keep| {
                if (keep and p.raw == raw) break p;
            } else unreachable;
            try out.writer.print("; call input dead value owner={s} callee={s} outputs={d}\n", .{ plan.owner, if (plan.call) |index| calls.items[index].callee else "local", plan.mask });
        } else {
            try out.writer.writeAll(line);
            if (raw + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
        }
        if (padding[raw] != 0) try out.writer.print("; call input loop layout padding bytes={d}\n    .fill {d},0\n", .{ padding[raw], padding[raw] });
    }
    const result = try out.toOwnedSlice();
    errdefer allocator.free(result);
    const final = try layout.parseForSize(a, result);
    const final_allowed = if (options.stack != null)
        try image.permitsPrivateStackRewriteWithOverflowTrap(a, final, program)
    else
        try image.permitsPrivateStackRewrite(a, final, program);
    if (!final.complete or !final_allowed or !@import("loop_stack_reservation.zig").branchesFit(graph, final)) {
        allocator.free(result);
        return null;
    }
    return result;
}
