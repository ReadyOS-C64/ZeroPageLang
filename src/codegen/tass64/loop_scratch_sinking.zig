const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const loops = @import("loop_invariants.zig");
const finite = @import("finite_loop_control.zig");
const formals = @import("loop_formal_invariants.zig");
const pointer = @import("pointer_add_forwarding.zig");
const predecessors = @import("cfg_predecessors.zig").Graph;
const Value = "zeropage_ptr_value";
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
// Pointer origins can escape their producing function, so retain their whole
// source/native separation. Absolute indexed effects do not escape: EVERY
// actual such access in the delayed interval and its closed callees is checked
// by Calls.disjoint below. Indexed work outside that interval can overlap the
// scratch safely because the complete original word is restored before exit.
// Shared global pointer-origin separation for an interval-only scratch edit.
// Consumers must separately prove EVERY indexed/native effect in the changed
// interval, exclude early observations, and restore the original final bytes.
pub fn pointerOrigins(ctx: regions.Context, target: storage.Location) bool {
    const span = ctx.bounds.frames[target.frame] orelse return false;
    if (span.first < 0x200 or span.end >= 0x8000) return false;
    for (ctx.origin_lines) |raw| {
        if (ctx.bounds.disjointOrigins(ctx.model, &.{raw}, span, ctx.index_bytes)) continue;
        const op = machine.Instruction.parse(trim(raw)) orelse return false;
        if (op.operand != .indexed) return false;
    }
    return true;
}
const Calls = struct {
    a: std.mem.Allocator,
    ctx: regions.Context,
    functions: []const loops.Function,
    scratch: storage.Location,
    active: std.ArrayList([]const u8) = .empty,
    memo: std.StringHashMap(bool),
    budget: usize = 20000,

    fn disjoint(self: Calls, op: machine.Instruction) bool {
        if (op.operand == .direct) {
            const loc = self.ctx.model.resolveObject(op.operand.direct, 1) orelse return false;
            return self.ctx.model.disjoint(self.scratch, 2, loc, 1);
        }
        if (op.operand != .indexed or op.effects().memory != .read) return false;
        const ref = op.operand.indexed.base;
        const loc = self.ctx.model.resolveObject(ref, 1) orelse return false;
        const frame = self.ctx.model.frames.items[loc.frame];
        const span = self.ctx.bounds.frames[loc.frame] orelse return false;
        const target = self.ctx.bounds.frames[self.scratch.frame] orelse return false;
        const first = @as(i64, span.first) + loc.offset - 255;
        const end = @as(i64, span.end) + ref.offset + 255;
        return frame.valid and frame.ordinary_ram and self.ctx.model.indexedReadIsRam(ref) and first >= 0x200 and end <= 0x8000 and (end <= target.first or first >= target.end);
    }
    fn avoids(self: *Calls, name: []const u8) anyerror!bool {
        if (self.memo.get(name)) |v| return v;
        if (self.active.items.len >= 32) return false;
        for (self.active.items) |n| if (same(n, name)) return false;
        const f = for (self.functions) |one| {
            if (same(one.name, name)) break one;
        } else return false;
        const graph = try layout.parseForSize(self.a, try std.mem.join(self.a, "\n", self.ctx.lines[f.first - 1 .. f.end + 1]));
        if (!self.ctx.admits(name, f.first - 1, f.end, graph)) return false;
        try self.active.append(self.a, name);
        defer _ = self.active.pop();
        for (graph.nodes.items) |node| {
            if (self.budget == 0) return false;
            self.budget -= 1;
            if (layout.label(node.text) != null) continue;
            const op = machine.Instruction.parse(node.text) orelse return false;
            if (op.op == .jsr) {
                if (op.operand != .direct or op.operand.direct.offset != 0 or !try self.avoids(op.operand.direct.name)) return false;
                continue;
            }
            if (op.op == .rts or op.op == .jmp or layout.conditional(op.op)) continue;
            const effect = op.effects();
            if (effect.barrier or effect.writes & (machine.d | machine.i) != 0) return false;
            if (op.op == .pha or op.op == .pla or op.op == .php) continue;
            if (effect.memory == .stack or (effect.reads | effect.writes) & machine.sp != 0) return false;
            if (effect.memory != .none and !self.disjoint(op)) return false;
        }
        try self.memo.put(name, true);
        return true;
    }
};

/// Sink unread compiler value-word staging to a positive loop's exit. The
/// complete source/native/physical/IRQ certificate excludes observations;
/// exact actual scratch consumers and transitive call effects are still
/// checked. Source words/parameters, address arithmetic, real calls, full
/// return CPU and final scratch RAM stay intact, including decimal mode.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; loop scratch sinking owner=") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try regions.prepare(a, program, assembly) orelse return null;
    if (!try pointer.permitsStoreSchedulingScratch(a, program, ctx.lines, ctx.model)) return null;
    const scratch = ctx.model.resolveObject(.{ .name = Value }, 2) orelse return null;
    if (!pointerOrigins(ctx, scratch)) return null;
    const functions = try loops.collectFunctions(a, ctx.lines);
    for (functions.items) |caller| {
        const f = program.findFunction(caller.name) orelse continue;
        if (@import("reachability.zig").rootReason(program, f) != null) continue;
        const graph = try layout.parseForSize(a, try std.mem.join(a, "\n", ctx.lines[caller.first - 1 .. caller.end + 1]));
        if (!ctx.admits(caller.name, caller.first - 1, caller.end, graph) or !finite.branchesFit(graph)) continue;
        const ns = graph.nodes.items;
        for (f.body) |stmt| {
            if (stmt != .for_stmt or stmt.for_stmt.body.len == 0 or stmt.for_stmt.body[0] != .var_decl) continue;
            const loop = stmt.for_stmt;
            const decl = loop.body[0].var_decl;
            if (decl.mutable or decl.init != .call) continue;
            const helper = program.findFunction(decl.init.call.target) orelse continue;
            if (helper.return_type != .u16 or helper.exported or same(helper.name, caller.name)) continue;
            const control = try finite.match(a, ctx, graph, caller.name, loop) orelse continue;
            if (control.done + 2 != ns.len or !same(ns[control.done + 1].text, "rts")) continue;
            var prefix_safe = true;
            for (ns[0..control.zero_start]) |node| {
                const op = machine.Instruction.parse(node.text) orelse continue;
                if (op.op == .rts) prefix_safe = false;
                if (op.op == .jmp or layout.conditional(op.op)) {
                    const to = if (op.operand == .direct) graph.target(op.operand.direct.name) else null;
                    if (to == null or to.? > control.zero_start) prefix_safe = false;
                }
            }
            if (!prefix_safe) continue;
            const word = try std.fmt.allocPrint(a, "{s}_{s}", .{ caller.name, decl.name });
            const word_loc = ctx.model.resolveObject(.{ .name = word }, 2) orelse continue;
            if (!same(ctx.model.frames.items[word_loc.frame].owner, caller.name) or !ctx.model.disjoint(word_loc, 2, scratch, 2) or !formals.protectedOrigins(ctx, word_loc)) continue;
            var call_at: ?usize = null;
            var safe = true;
            for (ns[control.body + 1 .. control.next], control.body + 1..) |node, at| {
                const op = machine.Instruction.parse(node.text) orelse continue;
                if (op.op != .jsr) continue;
                if (call_at != null or !finite.direct(node, .jsr, helper.name, 0)) {
                    safe = false;
                    break;
                }
                call_at = at;
            }
            const call = call_at orelse continue;
            if (!safe or call + 2 >= control.next or !finite.direct(ns[call + 1], .sta, word, 0) or !finite.direct(ns[call + 2], .stx, word, 1)) continue;
            for (ns[control.body + 1 .. call]) |node| {
                const op = machine.Instruction.parse(node.text) orelse continue;
                if (op.op == .jmp or layout.conditional(op.op) or op.op == .rts) safe = false;
            }
            if (!safe) continue;
            var calls = Calls{ .a = a, .ctx = ctx, .functions = functions.items, .scratch = scratch, .memo = std.StringHashMap(bool).init(a) };
            const removed = try a.alloc(bool, graph.raw.items.len);
            @memset(removed, false);
            const pair_end = try a.alloc(bool, ns.len);
            @memset(pair_end, false);
            var pairs: usize = 0;
            var first_edit: usize = graph.raw.items.len;
            var branches: usize = 0;
            // No source word writes after its real full-width assignment; X
            // remains that high byte, or reloads the same actual owned byte.
            for (ns[control.body + 1 .. control.next], control.body + 1..) |node, at| {
                const op = machine.Instruction.parse(node.text) orelse continue;
                if (at > call + 2 and op.effects().writes & machine.x != 0 and !finite.direct(node, .ldx, word, 1)) safe = false;
                if (layout.conditional(op.op)) branches += 1;
                const effect = op.effects();
                if (op.operand != .direct and effect.memory != .none and effect.memory != .stack) {
                    // Source-certified indirect writes are checked below.
                    // Every other non-direct access must itself prove it
                    // cannot read or alias the delayed scratch word.
                    if (!(effect.memory == .write and op.operand == .indirect) and !calls.disjoint(op)) safe = false;
                }
            }
            if (!safe) continue;
            for (ns, 0..) |node, at| {
                const op = machine.Instruction.parse(node.text) orelse continue;
                // Before the positive loop and after its final publication,
                // scratch RAM is unchanged. Only the delayed interval and
                // calls reachable within it require the no-observer summary.
                if (at <= control.body or at >= control.next) continue;
                if (op.op == .jsr and (!try calls.avoids(op.operand.direct.name))) {
                    safe = false;
                    break;
                }
                if (op.operand != .direct) continue;
                const loc = ctx.model.resolveObject(op.operand.direct, 1) orelse continue;
                if (ctx.model.disjoint(loc, 1, scratch, 2) or removed[node.index]) continue;
                if (at <= call + 2 or at + 1 >= control.next or at < 1 or !finite.direct(ns[at - 1], .lda, word, 0) or !finite.direct(node, .sta, Value, 0) or !finite.direct(ns[at + 1], .stx, Value, 1) or ns[at].index != ns[at - 1].index + 1 or ns[at + 1].index != ns[at].index + 1) {
                    safe = false;
                    break;
                }
                removed[node.index] = true;
                removed[ns[at + 1].index] = true;
                pair_end[at + 1] = true;
                first_edit = @min(first_edit, node.index);
                pairs += 1;
            }
            if (!safe or pairs * 6 < 16 or !pointer.regionControls(program, graph, ctx.lines, caller.first - 1, caller.end, first_edit, caller.name)) continue;
            const indirect = try a.alloc(bool, ns.len);
            @memset(indirect, false);
            var protected: std.ArrayList(formals.Protected) = .empty;
            try protected.appendSlice(a, &.{ .{ .location = scratch, .width = 2 }, .{ .location = word_loc, .width = 2 }, .{ .location = control.counter_loc, .width = 2 }, .{ .location = control.capture_loc, .width = 2 } });
            for (f.params) |param| if (param.ty == .pointer) {
                const loc = ctx.model.resolveObject(.{ .name = try std.fmt.allocPrint(a, "{s}_{s}", .{ caller.name, param.name }) }, 2) orelse {
                    safe = false;
                    break;
                };
                if (!formals.protectedOrigins(ctx, loc)) {
                    safe = false;
                    break;
                }
                try protected.append(a, .{ .location = loc, .width = 2 });
            };
            for (protected.items, 0..) |one, i| for (protected.items[i + 1 ..]) |two| {
                if (!ctx.model.disjoint(one.location, one.width, two.location, two.width)) safe = false;
            };
            for (ns[control.body + 1 .. control.next], control.body + 1..) |node, at| {
                const op = machine.Instruction.parse(node.text) orelse continue;
                if (op.effects().memory == .write and op.operand == .indirect) {
                    if (!try formals.sourceIndirect(a, ctx, graph, f, loop.body, decl.name, at)) {
                        safe = false;
                        break;
                    }
                    indirect[at] = true;
                }
            }
            var skipped: std.ArrayList(usize) = .empty;
            try skipped.appendSlice(a, &.{ control.body + 1, call + 1, call + 2 });
            for (ns, 0..) |node, at| if (removed[node.index]) {
                try skipped.append(a, at);
            };
            if (!safe or !try formals.writesSafe(a, ctx, graph, functions.items, caller, control.zero_end, control.top, &.{}, protected.items, indirect) or !try formals.writesSafe(a, ctx, graph, functions.items, caller, control.body + 1, control.next, skipped.items, protected.items, indirect)) continue;
            // Exact must-meet over the forward body proves that EVERY path
            // publishes this same complete source word at least once. The
            // positive counted-loop certificate excludes an empty execution.
            const incoming = try predecessors.init(a, graph);
            const minimum = try a.alloc(usize, ns.len);
            @memset(minimum, 0);
            for (control.body + 1..control.next + 1) |at| {
                var edge = incoming.heads[at];
                var n: usize = std.math.maxInt(usize);
                while (edge != predecessors.absent) {
                    const from = incoming.edges.items[edge].from;
                    edge = incoming.edges.items[edge].next;
                    if (from < control.body or from >= at) {
                        n = 0;
                        break;
                    }
                    n = @min(n, minimum[from]);
                }
                minimum[at] = (if (n == std.math.maxInt(usize)) @as(usize, 0) else n) + @intFromBool(pair_end[at]);
            }
            // Worst-case one extra page cycle per conditional body branch;
            // the added LDA/STA/LDA/STA/LDA/CMP packet costs20, in both modes.
            if (@as(usize, control.count) * minimum[control.next] * 8 <= 20 + @as(usize, control.count) * branches) continue;
            const saved = pairs * 6 - 16;
            var fragment: std.Io.Writer.Allocating = .init(a);
            for (graph.raw.items, 0..) |raw, i| {
                if (removed[i]) continue;
                try fragment.writer.print("{s}\n", .{raw});
                if (i == ns[control.done].index) try fragment.writer.print("    lda {s}\n    sta {s}\n    lda {s}+1\n    sta {s}+1\n    lda #{d}\n    cmp #{d}\n", .{ word, Value, word, Value, control.count, control.count });
            }
            const verify = try layout.parseForSize(a, fragment.written());
            if (!ctx.admits(caller.name, caller.first - 1, caller.end, verify) or !finite.branchesFit(verify) or graph.maxBytes(0, ns.len) == null or verify.maxBytes(0, verify.nodes.items.len) == null or graph.maxBytes(0, ns.len).? != verify.maxBytes(0, verify.nodes.items.len).? + saved) continue;
            var out: std.Io.Writer.Allocating = .init(a);
            for (ctx.lines[0 .. caller.first - 1]) |raw| try out.writer.print("{s}\n", .{raw});
            try out.writer.print("{s}\n; loop scratch sinking owner={s} source={s} count={d} pairs={d} bytes={d}\n    .fill {d},0\n", .{ fragment.written(), caller.name, word, control.count, pairs, saved, saved });
            for (ctx.lines[caller.end + 1 ..]) |raw| try out.writer.print("{s}\n", .{raw});
            if (try regions.prepare(a, program, out.written()) == null) continue;
            return try allocator.dupe(u8, out.written());
        }
    }
    return null;
}
