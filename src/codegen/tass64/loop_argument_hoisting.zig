const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const loops = @import("loop_invariants.zig");
const finite = @import("finite_loop_control.zig");
const formals = @import("loop_formal_invariants.zig");
const bytes = @import("loop_formal_bytes.zig");
const cfg = @import("cfg_dead_values.zig");
const predecessors = @import("cfg_predecessors.zig").Graph;
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn byteType(p: ast.Program, ty: ast.Type) bool {
    return ty == .u8 or ty == .bool or (ty == .custom and p.findEnum(ty.custom) != null);
}
// Bind an ordinary original source argument, not a volatile dereference or an
// arbitrary native operand that happens to name storage of the right size.
fn sourceArgument(p: ast.Program, loop: ast.ForStmt, name: []const u8, arg: usize) bool {
    for (loop.body) |stmt| {
        const call = switch (stmt) {
            .var_decl => |v| if (v.init == .call) v.init.call else continue,
            .if_stmt => |v| if (v.condition == .call) v.condition.call else continue,
            else => continue,
        };
        const callee = p.findFunction(call.target) orelse continue;
        if (callee.exported or call.args.len != callee.params.len or arg >= call.args.len or !byteType(p, callee.params[arg].ty)) continue;
        if (call.args[arg] == .value and call.args[arg].value == .ident and same(call.args[arg].value.ident, name)) return true;
    }
    return false;
}
const Pair = struct { load: usize, store: usize, source: storage.Location, target: storage.Location };

/// Hoist invariant ordinary byte-to-compiler-argument packets from a positive
/// counted loop. Full source formals/calls and their publications stay. The
/// same six instruction bytes move to the dominating zero initializer; final
/// object layout stays fixed. No symbolic pointer facts or array-size bounds.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; loop argument hoisting owner=") != null or
        std.mem.indexOf(u8, assembly, "; regional leaf inline owner=") == null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try regions.prepare(a, program, assembly) orelse return null;
    if (!try @import("pointer_add_forwarding.zig").permitsStoreSchedulingScratch(a, program, ctx.lines, ctx.model)) return null;
    const functions = try loops.collectFunctions(a, ctx.lines);
    for (functions.items) |caller| {
        const f = program.findFunction(caller.name) orelse continue;
        if (@import("reachability.zig").rootReason(program, f) != null) continue;
        var potential = false;
        for (f.body) |stmt| if (stmt == .for_stmt and stmt.for_stmt.body.len > 1 and stmt.for_stmt.body[0] == .var_decl and stmt.for_stmt.body[1] == .if_stmt and stmt.for_stmt.body[1].if_stmt.condition == .call) {
            potential = true;
        };
        if (!potential) continue;
        const graph = try layout.parseForSize(a, try std.mem.join(a, "\n", ctx.lines[caller.first - 1 .. caller.end + 1]));
        if (!ctx.admits(caller.name, caller.first - 1, caller.end, graph) or !finite.branchesFit(graph)) continue;
        const ns = graph.nodes.items;
        for (f.body) |stmt| {
            if (stmt != .for_stmt or stmt.for_stmt.body.len == 0 or stmt.for_stmt.body[0] != .var_decl) continue;
            const loop = stmt.for_stmt;
            const first = loop.body[0].var_decl;
            const control = try finite.match(a, ctx, graph, caller.name, loop) orelse continue;
            if (control.count < 2) continue;
            const indirect = try a.alloc(bool, ns.len);
            @memset(indirect, false);
            var protected: std.ArrayList(formals.Protected) = .empty;
            try protected.appendSlice(a, &.{ .{ .location = control.counter_loc, .width = 2 }, .{ .location = control.capture_loc, .width = 2 } });
            var safe = true;
            for (f.params) |param| if (param.ty == .pointer) {
                const loc = ctx.model.resolveObject(.{ .name = try std.fmt.allocPrint(a, "{s}_{s}", .{ caller.name, param.name }) }, 2) orelse {
                    safe = false;
                    break;
                };
                if (!formals.protectedOrigins(ctx, loc)) safe = false;
                try protected.append(a, .{ .location = loc, .width = 2 });
            };
            for (ns[control.body + 1 .. control.next], control.body + 1..) |node, at| {
                const op = machine.Instruction.parse(node.text) orelse continue;
                if (op.effects().memory == .write and op.operand == .indirect) {
                    if (!try formals.sourceIndirect(a, ctx, graph, f, loop.body, first.name, at)) safe = false else indirect[at] = true;
                }
            }
            if (!safe or !try formals.writesSafe(a, ctx, graph, functions.items, caller, control.zero_end, control.top, &.{}, protected.items, indirect) or
                !try formals.writesSafe(a, ctx, graph, functions.items, caller, control.body + 1, control.next, &.{control.body + 1}, protected.items, indirect)) continue;
            const incoming = try predecessors.init(a, graph);
            const must = try a.alloc(bool, ns.len);
            var pairs: std.ArrayList(Pair) = .empty;
            var demand = try cfg.OutputQuery.initWithSourceConsumers(a, try std.mem.join(a, "\n", graph.raw.items));
            for (control.body + 2..control.next) |at| {
                const load = machine.Instruction.parse(ns[at - 1].text) orelse continue;
                const store = machine.Instruction.parse(ns[at].text) orelse continue;
                if (load.op != .lda or store.op != .sta or load.operand != .direct or store.operand != .direct or load.operand.direct.offset != 0 or store.operand.direct.offset != 0 or
                    !finite.direct(ns[at - 1], .lda, load.operand.direct.name, 0) or !finite.direct(ns[at], .sta, store.operand.direct.name, 0) or ns[at].index != ns[at - 1].index + 1) continue;
                const prefix = "zeropage_call_arg_";
                const target_name = store.operand.direct.name;
                if (!std.mem.startsWith(u8, target_name, prefix)) continue;
                const arg = std.fmt.parseInt(u8, target_name[prefix.len..], 10) catch continue;
                if (arg >= 32) continue;
                const source_prefix = try std.fmt.allocPrint(a, "{s}_", .{caller.name});
                const source_name = load.operand.direct.name;
                if (!std.mem.startsWith(u8, source_name, source_prefix) or !sourceArgument(program, loop, source_name[source_prefix.len..], arg)) continue;
                const source = ctx.model.resolveObject(load.operand.direct, 1) orelse continue;
                const target = ctx.model.resolveObject(store.operand.direct, 1) orelse continue;
                if (!same(ctx.model.frames.items[source.frame].owner, caller.name) or !same(ctx.model.frames.items[target.frame].owner, "compiler:scratch") or
                    !ctx.model.disjoint(source, 1, target, 1) or !formals.protectedOrigins(ctx, source) or !@import("loop_scratch_sinking.zig").pointerOrigins(ctx, target)) continue;
                // Equates and readonly parameter aliases publish the scratch
                // address even when no actual native load appears here.
                var aliased = false;
                for (ctx.lines) |raw| {
                    const t = trim(raw);
                    if ((std.mem.startsWith(u8, t, "; zeropage_readonly_parameter_") or (t.len != 0 and t[0] != ';' and std.mem.indexOfScalar(u8, t, '=') != null)) and layout.tokenPresent(t, target_name)) aliased = true;
                }
                if (aliased) continue;
                // Every forward predecessor to the latch must have executed
                // this actual packet in the first (also positive) iteration.
                @memset(must, false);
                for (control.body + 1..control.next + 1) |node| {
                    var edge = incoming.heads[node];
                    var all = edge != predecessors.absent;
                    while (edge != predecessors.absent) {
                        const from = incoming.edges.items[edge].from;
                        edge = incoming.edges.items[edge].next;
                        if (from < control.body or from >= node or !must[from]) all = false;
                    }
                    must[node] = node == at or all;
                }
                if (!must[control.next]) continue;
                const stable = [_]formals.Protected{ .{ .location = source, .width = 1 }, .{ .location = target, .width = 1 } };
                if (!try formals.writesSafe(a, ctx, graph, functions.items, caller, control.zero_start, control.top, &.{}, &stable, indirect) or
                    !try formals.writesSafe(a, ctx, graph, functions.items, caller, control.body + 1, control.next, &.{at}, &stable, indirect)) continue;
                // Indexed effects outside this interval may touch scratch:
                // its original final value is retained. Inside it, the shared
                // prefix scan excludes reads and writesSafe checks all writes.
                var early = bytes.Prefix{ .a = a, .context = ctx, .functions = functions.items, .targets = &.{target} };
                var early_safe = true;
                for (ns[control.zero_start..at], control.zero_start..) |node, i| {
                    if (layout.label(node.text) != null) continue;
                    const op = machine.Instruction.parse(node.text) orelse {
                        early_safe = false;
                        break;
                    };
                    if (!try early.instruction(op, caller.first - 1 + ns[i].index)) {
                        early_safe = false;
                        break;
                    }
                }
                if (!early_safe) continue;
                demand.markRemoved(ns[at].index);
                demand.markRemoved(ns[at - 1].index);
                if (!try demand.deadAfterLine(ns[at - 1].index, machine.a | machine.nz)) {
                    demand.restoreLine(ns[at].index);
                    demand.restoreLine(ns[at - 1].index);
                    continue;
                }
                try pairs.append(a, .{ .load = at - 1, .store = at, .source = source, .target = target });
            }
            if (pairs.items.len == 0) continue;
            var branches: usize = 0;
            for (ns, 0..) |node, i| {
                const op = machine.Instruction.parse(node.text) orelse continue;
                if (layout.conditional(op.op)) branches += if (i >= control.top and i < control.next) @as(usize, control.count) + 1 else 1;
            }
            if (7 * (@as(usize, control.count) - 1) * pairs.items.len <= branches) continue;
            var fragment: std.Io.Writer.Allocating = .init(a);
            for (graph.raw.items, 0..) |raw, i| {
                if (i == ns[control.zero_start].index) for (pairs.items) |pair| {
                    try fragment.writer.print("{s}\n{s}\n", .{ graph.raw.items[ns[pair.load].index], graph.raw.items[ns[pair.store].index] });
                };
                var removed = false;
                for (pairs.items) |pair| if (i == ns[pair.load].index or i == ns[pair.store].index) {
                    removed = true;
                };
                if (!removed) try fragment.writer.print("{s}\n", .{raw});
            }
            const verified = try layout.parseForSize(a, fragment.written());
            if (!ctx.admits(caller.name, caller.first - 1, caller.end, verified) or !finite.branchesFit(verified) or graph.maxBytes(0, ns.len) == null or
                graph.maxBytes(0, ns.len).? != (verified.maxBytes(0, verified.nodes.items.len) orelse continue)) continue;
            var out: std.Io.Writer.Allocating = .init(a);
            for (ctx.lines[0 .. caller.first - 1]) |raw| try out.writer.print("{s}\n", .{raw});
            try out.writer.print("{s}\n; loop argument hoisting owner={s} count={d} pairs={d} bytes=0\n", .{ fragment.written(), caller.name, control.count, pairs.items.len });
            for (ctx.lines[caller.end + 1 ..]) |raw| try out.writer.print("{s}\n", .{raw});
            if (try regions.prepare(a, program, out.written()) == null) continue;
            return try allocator.dupe(u8, out.written());
        }
    }
    return null;
}
