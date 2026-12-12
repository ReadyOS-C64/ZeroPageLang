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
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
pub const Plan = struct { load: usize, store: usize, zero: usize, source: []const u8, target: []const u8 };

/// Consumer already proves the complete original word recurrence, loop/capture
/// and every indirect source store. This additional proof moves one original
/// LDX/STX high-component packet, retaining the full u16 argument and all calls.
/// It uses the original actual source callee, before the generated continuation
/// exists. No source-call, region, index or physical-observer gate is relaxed.
pub fn plan(a: std.mem.Allocator, ctx: regions.Context, functions: []const loops.Function, caller: loops.Function, graph: layout.Analysis, loop: ast.ForStmt, control: finite.Plan, call_at: usize, indirect: []const bool) !?Plan {
    const ns = graph.nodes.items;
    if (loop.body.len == 0 or loop.body[0] != .var_decl or loop.body[0].var_decl.init != .call or control.count < 2 or
        std.mem.indexOf(u8, try std.mem.join(a, "\n", ctx.lines), "; loop word high argument owner=") != null) return null;
    const call = loop.body[0].var_decl.init.call;
    const helper = ctx.program.findFunction(call.target) orelse return null;
    if (helper.exported or helper.params.len != 2 or helper.params[0].ty != .u16 or call.args.len != 2 or call.args[0] != .value or call.args[0].value != .ident or
        !finite.direct(ns[call_at], .jsr, helper.name, 0) or call_at <= control.body or call_at >= control.next) return null;
    const callee = for (functions) |f| {
        if (same(f.name, helper.name)) break f;
    } else return null;
    const callee_text = try std.mem.join(a, "\n", ctx.lines[callee.first - 1 .. callee.end + 1]);
    const cg = try layout.parseForSize(a, callee_text);
    if (!ctx.admits(helper.name, callee.first - 1, callee.end, cg)) return null;
    var callee_demand = try cfg.OutputQuery.initWithSourceConsumers(a, callee_text);
    // The actual original callee kills incoming X/NZ before any native/source
    // observation, on every path. Real JSR observes SP/return PC, not X/NZ.
    if (cg.nodes.items.len == 0 or !try callee_demand.deadAfterLine(cg.nodes.items[0].index, machine.x | machine.nz)) return null;
    const source_name = try std.fmt.allocPrint(a, "{s}_{s}", .{ caller.name, call.args[0].value.ident });
    const target_name = "zeropage_call_arg_0";
    const source_word = ctx.model.resolveObject(.{ .name = source_name }, 2) orelse return null;
    const target_word = ctx.model.resolveObject(.{ .name = target_name }, 2) orelse return null;
    const source = ctx.model.resolveObject(.{ .name = source_name, .offset = 1 }, 1) orelse return null;
    const target = ctx.model.resolveObject(.{ .name = target_name, .offset = 1 }, 1) orelse return null;
    if (!same(ctx.model.frames.items[source.frame].owner, caller.name) or !same(ctx.model.frames.items[target.frame].owner, "compiler:scratch") or
        source.frame != source_word.frame or source.offset != source_word.offset + 1 or target.frame != target_word.frame or target.offset != target_word.offset + 1 or
        !ctx.model.disjoint(source_word, 2, target_word, 2) or !formals.protectedOrigins(ctx, source) or
        !@import("loop_scratch_sinking.zig").pointerOrigins(ctx, target)) return null;
    for (ctx.lines) |raw| {
        const t = trim(raw);
        if ((std.mem.startsWith(u8, t, "; zeropage_readonly_parameter_") or (t.len != 0 and t[0] != ';' and std.mem.indexOfScalar(u8, t, '=') != null)) and layout.tokenPresent(t, target_name)) return null;
    }
    var load: ?usize = null;
    var store: ?usize = null;
    for (control.body + 1..call_at) |at| {
        if (finite.direct(ns[at], .ldx, source_name, 1)) {
            if (load != null) return null;
            load = at;
        }
        if (finite.direct(ns[at], .stx, target_name, 1)) {
            if (store != null) return null;
            store = at;
        }
    }
    const lo = load orelse return null;
    const st = store orelse return null;
    if (lo >= st) return null;
    // A straight-line mandatory first call binds this publication to the
    // positive first iteration; no conditional path can bypass the packet.
    for (ns[control.body + 1 .. call_at]) |node| if (machine.Instruction.parse(node.text)) |op| {
        if (op.op == .jsr or op.op == .jmp or op.op == .rts or layout.conditional(op.op)) return null;
    };
    const stable = [_]formals.Protected{ .{ .location = source, .width = 1 }, .{ .location = target, .width = 1 } };
    if (!try formals.writesSafe(a, ctx, graph, functions, caller, control.zero_start, control.top, &.{}, &stable, indirect) or
        !try formals.writesSafe(a, ctx, graph, functions, caller, control.body + 1, control.next, &.{st}, &stable, indirect)) return null;
    var prefix = bytes.Prefix{ .a = a, .context = ctx, .functions = functions, .targets = &.{target} };
    for (ns[control.zero_start..st], control.zero_start..) |node, at| {
        if (layout.label(node.text) != null) continue;
        const op = machine.Instruction.parse(node.text) orelse return null;
        if (!try prefix.instruction(op, caller.first - 1 + ns[at].index)) return null;
    }
    var demand = try cfg.OutputQuery.initWithSourceConsumers(a, try std.mem.join(a, "\n", graph.raw.items));
    demand.markRemoved(ns[lo].index);
    demand.markRemoved(ns[st].index);
    if (!try demand.deadAfterLineBeforeKill(ns[lo].index, machine.x | machine.nz, ns[call_at].index)) return null;
    // First-entry-only projection: finite.match proves zero<count and sole
    // guarded entry. The mandatory call is reached before any backedge. This
    // removes only the impossible first exit from the liveness proof, never
    // from emitted code or a later-iteration proof. All source notes remain.
    demand.markRemoved(ns[control.top + 3].index);
    if (control.body == control.top + 5) demand.markRemoved(ns[control.top + 4].index);
    if (!finite.immediate(ns[control.zero_start], .lda, 0) or !try demand.deadAfterLineBeforeKill(ns[control.zero_start].index, machine.x, ns[call_at].index)) return null;
    var branches: usize = 0;
    for (ns, 0..) |node, at| if (machine.Instruction.parse(node.text)) |op| {
        if (!layout.conditional(op.op)) continue;
        if (op.operand != .direct) return null;
        const to = graph.target(op.operand.direct.name) orelse return null;
        // Moving six bytes into the preheader changes PCs only from the
        // zero initializer through the original high publication. A branch
        // with both opcode and target outside this span keeps its exact PC,
        // target and displacement, including every later predicate branch.
        const affected = (at >= control.zero_start and at <= st) or (to >= control.zero_start and to <= st);
        if (affected) branches += if (at >= control.top and at < control.next) @as(usize, control.count) + 1 else 1;
    };
    // Both locations are ordinary RAM >=$0200 with canonical direct operands:
    // LDX abs + STX abs cost exactly eight cycles. Charge every affected
    // caller branch its maximum one-cycle alignment penalty.
    if (8 * (@as(usize, control.count) - 1) <= branches) return null;
    // Keep all physical function/data addresses and every JSR PC fixed.
    // A moved packet must never trigger or remove assembler long-branch
    // expansion. Prove both complete caller layouts, not just the net six
    // instruction bytes or the branches charged by the cycle estimate.
    var relocated: std.Io.Writer.Allocating = .init(a);
    for (graph.raw.items, 0..) |line, raw| {
        if (raw == ns[control.zero_start].index) try relocated.writer.print("{s}\n{s}\n", .{ graph.raw.items[ns[lo].index], graph.raw.items[ns[st].index] });
        if (raw != ns[lo].index and raw != ns[st].index) try relocated.writer.print("{s}\n", .{line});
    }
    const changed = try layout.parseForSize(a, relocated.written());
    if (!finite.branchesFit(graph) or !finite.branchesFit(changed) or !ctx.admits(caller.name, caller.first - 1, caller.end, changed) or
        graph.maxBytes(0, ns.len) == null or graph.maxBytes(0, ns.len).? != (changed.maxBytes(0, changed.nodes.items.len) orelse return null)) return null;
    return .{ .load = ns[lo].index, .store = ns[st].index, .zero = ns[control.zero_start].index, .source = source_name, .target = target_name };
}
