const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const physical = @import("leaf_region_layout.zig");
const regions = @import("regional_control.zig");
const loops = @import("loop_invariants.zig");
const formals = @import("loop_formal_invariants.zig");
const selector = @import("selector_word_add.zig");
const cfg = @import("cfg_dead_values.zig");
const calls = @import("single_call_leaf.zig");
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn direct(n: layout.Line, op: machine.Op, name: []const u8, offset: i32) bool {
    const i = machine.Instruction.parse(n.text) orelse return false;
    if (i.op != op or i.operand != .direct or !same(i.operand.direct.name, name) or i.operand.direct.offset != offset) return false;
    const split = std.mem.indexOfAny(u8, n.text, " \t") orelse return false;
    const actual = trim(n.text[split..]);
    return if (offset == 0) same(actual, name) else offset == 1 and std.mem.startsWith(u8, actual, name) and same(actual[name.len..], "+1");
}
fn imm(n: layout.Line, op: machine.Op, value: u32) bool {
    const i = machine.Instruction.parse(n.text) orelse return false;
    const split = std.mem.indexOfAny(u8, n.text, " \t") orelse return false;
    const actual = trim(n.text[split..]);
    return i.op == op and i.operand == .immediate and actual.len > 1 and actual[0] == '#' and machine.integer(actual[1..]) == value;
}
fn fill(s: []const u8) ?usize {
    const t = trim(s);
    if (!std.mem.startsWith(u8, t, ".fill ") or !std.mem.endsWith(u8, t, ",0")) return null;
    return std.fmt.parseInt(usize, t[6 .. t.len - 2], 10) catch null;
}
fn branchesFit(g: layout.Analysis) bool {
    if (!g.complete) return false;
    for (g.nodes.items, 0..) |node, i| {
        const op = machine.Instruction.parse(node.text) orelse continue;
        if (!layout.conditional(op.op)) continue;
        if (op.operand != .direct) return false;
        const to = g.target(op.operand.direct.name) orelse return false;
        const width = g.maxBytes(if (to > i) i + 1 else to, if (to > i) to else i + 1) orelse return false;
        if (width > (if (to > i) @as(usize, 127) else 128)) return false;
    }
    return true;
}
/// Old compiler padding is unobservable only with the full source certificate
/// AND native origin separation. Following frames' full unsigned indexed
/// accesses cannot reach backwards; ignored ordinary dummy reads are allowed.
fn privateGap(ctx: regions.Context, anchor: usize, bytes: usize) bool {
    const span = ctx.bounds.frames[anchor] orelse return false;
    const gap = physical.Span{ .first = span.first, .end = std.math.add(u32, span.end, @intCast(bytes)) catch return false };
    if (gap.first < 0x200 or gap.end >= 0x8000) return false;
    const owner = ctx.model.frames.items[anchor];
    for (ctx.origin_lines) |raw| {
        if (ctx.bounds.disjointOrigins(ctx.model, &.{raw}, gap, ctx.index_bytes)) continue;
        const op = machine.Instruction.parse(trim(raw)) orelse return false;
        if (op.operand != .indexed) return false;
        const q = op.operand.indexed;
        if (q.base.offset < 0 or (q.register != machine.x and q.register != machine.y)) return false;
        switch (op.op) {
            .lda, .sta, .adc, .sbc, .cmp, .@"and", .ora, .eor => {},
            .ldx => if (q.register != machine.y) return false,
            .ldy, .inc, .dec, .asl, .lsr, .rol, .ror => if (q.register != machine.x) return false,
            else => return false,
        }
        const loc = ctx.model.resolve(q.base, 1) orelse return false;
        const frame = ctx.model.frames.items[loc.frame];
        const actual = ctx.bounds.frames[loc.frame] orelse return false;
        if (loc.frame <= anchor or owner.domain == 0 or frame.domain != owner.domain or !frame.valid or !frame.ordinary_ram or actual.first < 0x200 or @as(u64, actual.end) + 255 > 0x8000) return false;
    }
    return true;
}
/// This fixed opcode packet is a real callable private entry. Incoming D is
/// detected without touching the hardware stack or changing D/I/Y. Decimal
/// execution continues into the exact original helper body. For binary mode,
/// index0 seeds the existing private local; later calls add a proved byte step.
/// C/V are caller-dead facts, not return values. A/X/NZ/SP/DI/Y stay exact.
pub fn emitEntry(a: std.mem.Allocator, p: selector.Recurrence, helper: []const u8, prefix: []const u8) ![]u8 {
    const base = try std.fmt.allocPrint(a, "{s}_{s}", .{ helper, p.base });
    defer a.free(base);
    const index = try std.fmt.allocPrint(a, "{s}_{s}", .{ helper, p.selector });
    defer a.free(index);
    const state = try std.fmt.allocPrint(a, "{s}_{s}", .{ helper, p.state });
    defer a.free(state);
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    try out.writer.print(
        \\; zeropage_section_begin owner=compiler:loop_step_{s} kind=code lifetime=static address=near
        \\{s}entry:
        \\    lda #9
        \\    clc
        \\    adc #1
        \\    cmp #10
        \\    bne {s}slow
        \\    ldx {s}
        \\    beq {s}seed
        \\    lda @w {s}steps,x
        \\    clc
        \\    adc {s}
        \\    sta {s}
        \\    lda {s}+1
        \\    adc #0
        \\    tax
        \\    stx {s}+1
        \\    lda {s}
        \\    rts
        \\{s}seed:
        \\    ldx {s}+1
        \\    lda {s}
        \\    sta {s}
        \\    stx {s}+1
        \\    rts
        \\{s}slow:
        \\    jmp {s}
        \\; zeropage_section_end owner=compiler:loop_step_{s} kind=code
        \\
    , .{ helper, prefix, prefix, index, prefix, prefix, state, state, state, state, state, prefix, base, base, state, state, prefix, helper, helper });
    return out.toOwnedSlice();
}
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; loop word recurrence owner=") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try regions.prepare(a, program, assembly) orelse return null;
    // Byte-forced symbols can denote different physical memory from the
    // ordinary object recognized by the effect parser. In particular a
    // truncated pointer-base read could invalidate the indirect-write/alias
    // certificate protecting the cache between calls. Keep such programs on
    // their original path; @w immutable lookup reads remain supported.
    for (ctx.lines) |raw| {
        const text = trim(raw);
        const inst = machine.Instruction.parse(text) orelse continue;
        _ = inst;
        const split = std.mem.indexOfAny(u8, text, " \t") orelse continue;
        const operand = trim(text[split..]);
        if (operand.len >= 3 and operand[0] == '@' and std.ascii.toLower(operand[1]) == 'b' and std.ascii.isWhitespace(operand[2])) return null;
    }
    const functions = try loops.collectFunctions(a, ctx.lines);
    for (functions.items) |caller| {
        const f = program.findFunction(caller.name) orelse continue;
        const graph = try layout.parseForSize(a, try std.mem.join(a, "\n", ctx.lines[caller.first - 1 .. caller.end + 1]));
        if (!ctx.admits(caller.name, caller.first - 1, caller.end, graph)) continue;
        const ns = graph.nodes.items;
        for (f.body) |stmt| {
            if (stmt != .for_stmt) continue;
            const loop = stmt.for_stmt;
            if (loop.source != .range or loop.source.range != .int or loop.source.range.int < 2 or loop.source.range.int > 32 or loop.item_name == null or loop.body.len == 0 or loop.body[0] != .var_decl or loop.body[0].var_decl.init != .call) continue;
            const first = loop.body[0].var_decl;
            const call = first.init.call;
            const helper = program.findFunction(call.target) orelse continue;
            const count: u8 = @intCast(loop.source.range.int);
            _ = selector.recurrenceProjection(helper, count) orelse continue;
            if (call.args.len != 2 or call.args[0] != .value or call.args[0].value != .ident or call.args[1] != .value or call.args[1].value != .ident or !same(call.args[1].value.ident, loop.item_name.?)) continue;
            const callee = for (functions.items) |one| {
                if (same(one.name, helper.name)) break one;
            } else continue;
            const cg = try layout.parseForSize(a, try std.mem.join(a, "\n", ctx.lines[callee.first - 1 .. callee.end + 1]));
            if (!ctx.admits(callee.name, callee.first - 1, callee.end, cg)) continue;
            var helper_id: ?usize = null;
            for (program.functions, 0..) |one, id| if (same(one.name, helper.name)) {
                helper_id = id;
            };
            const table = try std.fmt.allocPrint(a, "zeropage_selector_add_{d}_table", .{helper_id orelse continue});
            const table_loc = ctx.model.resolveObject(.{ .name = table }, 1) orelse continue;
            const lookup = for (ctx.lookups) |one| {
                if (one.frame == table_loc.frame) break one;
            } else continue;
            const plan = try selector.recurrenceNative(a, helper, count, cg, table) orelse continue;
            const base = try std.fmt.allocPrint(a, "{s}_{s}", .{ helper.name, plan.base });
            const index = try std.fmt.allocPrint(a, "{s}_{s}", .{ helper.name, plan.selector });
            const state = try std.fmt.allocPrint(a, "{s}_{s}", .{ helper.name, plan.state });
            const base_loc = ctx.model.resolveObject(.{ .name = base }, 2) orelse continue;
            const index_loc = ctx.model.resolveObject(.{ .name = index }, 1) orelse continue;
            const state_loc = ctx.model.resolveObject(.{ .name = state }, 2) orelse continue;
            if (!same(ctx.model.frames.items[base_loc.frame].owner, helper.name) or base_loc.frame != index_loc.frame or base_loc.frame != state_loc.frame or !ctx.model.disjoint(base_loc, 2, state_loc, 2) or !ctx.model.disjoint(index_loc, 1, state_loc, 2) or !formals.protectedOrigins(ctx, base_loc) or !formals.protectedOrigins(ctx, state_loc)) continue;
            const top_name = try std.fmt.allocPrint(a, "for_{d}_top", .{loop.id});
            const body_name = try std.fmt.allocPrint(a, "for_{d}_body", .{loop.id});
            const next_name = try std.fmt.allocPrint(a, "for_{d}_next", .{loop.id});
            const done_name = try std.fmt.allocPrint(a, "for_{d}_done", .{loop.id});
            const top = graph.target(top_name) orelse continue;
            const body = graph.target(body_name) orelse continue;
            const next = graph.target(next_name) orelse continue;
            const done = graph.target(done_name) orelse continue;
            if (top < 3 or body <= top or next <= body or done != next + 3) continue;
            const counter_op = machine.Instruction.parse(ns[top + 1].text) orelse continue;
            if (counter_op.op != .lda or counter_op.operand != .direct or counter_op.operand.direct.offset != 0) continue;
            const counter = counter_op.operand.direct.name;
            const counter_loc = ctx.model.resolveObject(.{ .name = counter }, 2) orelse continue;
            const capture = try std.fmt.allocPrint(a, "{s}_{s}", .{ caller.name, loop.item_name.? });
            const capture_loc = ctx.model.resolveObject(.{ .name = capture }, 2) orelse continue;
            if (!direct(ns[top + 1], .lda, counter, 0) or !imm(ns[top + 2], .cmp, count) or !direct(ns[body + 1], .sta, capture, 0) or !direct(ns[next + 1], .inc, counter, 0) or !direct(ns[next + 2], .jmp, top_name, 0) or !same(ctx.model.frames.items[counter_loc.frame].owner, caller.name) or !same(ctx.model.frames.items[capture_loc.frame].owner, caller.name) or !formals.protectedOrigins(ctx, counter_loc) or !formals.protectedOrigins(ctx, capture_loc)) continue;
            if (!((body == top + 4 and direct(ns[top + 3], .bcs, done_name, 0)) or (body == top + 5 and direct(ns[top + 3], .bcc, body_name, 0) and direct(ns[top + 4], .jmp, done_name, 0)))) continue;
            var zero: ?usize = null;
            var zero_end: usize = 0;
            var z = top;
            while (z > 0 and top - z < 256) {
                z -= 1;
                if (!imm(ns[z], .lda, 0)) continue;
                var at = z + 1;
                var low = false;
                var high = false;
                while (at < top) {
                    const op = machine.Instruction.parse(ns[at].text) orelse break;
                    if (op.op != .sta or op.operand != .direct) break;
                    if (direct(ns[at], .sta, counter, 0)) low = true;
                    if (direct(ns[at], .sta, counter, 1)) high = true;
                    at += 1;
                }
                if (low and high) {
                    zero = z;
                    zero_end = at;
                    break;
                }
            }
            const zero_start = zero orelse continue;
            const call_raw = calls.singleDirectCallLine(ctx.lines, helper.name) orelse continue;
            const call_at = for (ns, 0..) |node, at| {
                if (node.index + caller.first - 1 == call_raw) break at;
            } else continue;
            if (call_at <= body + 3 or call_at >= next or !direct(ns[call_at], .jsr, helper.name, 0) or !direct(ns[call_at - 1], .sta, index, 0)) continue;
            var load = call_at - 1;
            while (load > body + 1 and call_at - load < 5) {
                load -= 1;
                const op = machine.Instruction.parse(ns[load].text) orelse break;
                if (op.op == .lda) break;
                if (op.op != .sta) break;
            }
            if (!direct(ns[load], .lda, capture, 0)) continue;
            var safe = true;
            for (ns, 0..) |node, from| {
                const op = machine.Instruction.parse(node.text) orelse continue;
                if (from >= zero_end and from < top and (op.op == .jsr or op.op == .rts)) {
                    safe = false;
                    break;
                }
                if (from > body and from < call_at and (op.op == .jsr or op.op == .jmp or layout.conditional(op.op) or op.op == .rts)) {
                    safe = false;
                    break;
                }
                if (from > body and from < next and op.op == .rts) {
                    safe = false;
                    break;
                }
                if (op.op != .jmp and op.op != .jsr and !layout.conditional(op.op)) continue;
                if (op.operand != .direct or op.operand.direct.offset != 0) {
                    safe = false;
                    break;
                }
                if (op.op == .jsr) continue;
                const to = graph.target(op.operand.direct.name) orelse {
                    safe = false;
                    break;
                };
                if ((to > zero_start and to < zero_end) or (to >= zero_end and to <= top and (from < zero_start or from >= top) and !(from == next + 2 and to == top)) or (to >= body and to < done and (from < top or from >= done)) or (to <= from and !(from == next + 2 and to == top)) or (from > body and from < next and to >= done) or (from >= zero_end and from < top and (to < zero_end or to > top))) {
                    safe = false;
                    break;
                }
            }
            if (!safe) continue;
            var protected: std.ArrayList(formals.Protected) = .empty;
            try protected.appendSlice(a, &.{ .{ .location = base_loc, .width = 2 }, .{ .location = state_loc, .width = 2 }, .{ .location = counter_loc, .width = 2 }, .{ .location = capture_loc, .width = 2 } });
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
            if (!safe) continue;
            const indirect = try a.alloc(bool, ns.len);
            @memset(indirect, false);
            for (ns[body + 1 .. next], body + 1..) |node, at| {
                const op = machine.Instruction.parse(node.text) orelse continue;
                if (op.effects().memory == .write and op.operand == .indirect) {
                    if (!try formals.sourceIndirect(a, ctx, graph, f, loop.body, first.name, at)) {
                        safe = false;
                        break;
                    }
                    indirect[at] = true;
                }
            }
            if (!safe or !try formals.writesSafe(a, ctx, graph, functions.items, caller, zero_end, top, &.{}, protected.items, indirect) or !try formals.writesSafe(a, ctx, graph, functions.items, caller, body + 1, next, &.{ body + 1, call_at }, protected.items, indirect)) continue;
            var demand = try cfg.OutputQuery.initWithSourceConsumers(a, try std.mem.join(a, "\n", graph.raw.items));
            if (!try demand.deadAfterLine(ns[call_at].index, machine.c | machine.v)) continue;
            const prefix = try std.fmt.allocPrint(a, "zeropage_loop_step_{s}_{s}_{d}_", .{ caller.name, helper.name, loop.id });
            var collision = false;
            for (ctx.lines) |line| if (std.mem.indexOf(u8, line, prefix) != null) {
                collision = true;
            };
            if (collision) continue;
            const code = try emitEntry(a, plan, helper.name, prefix);
            const code_graph = try layout.parseForSize(a, try std.mem.concat(a, u8, &.{ try std.mem.join(a, "\n", ctx.lines[callee.first - 1 .. callee.end + 1]), "\n", code }));
            if (!branchesFit(code_graph)) continue;
            var tail_end = lookup.section_end + 1;
            var available: usize = 0;
            while (tail_end < ctx.lines.len) : (tail_end += 1) {
                const t = trim(ctx.lines[tail_end]);
                if (t.len == 0 or (t[0] == ';' and !std.mem.startsWith(u8, t, "; zeropage_"))) continue;
                available += fill(t) orelse break;
            }
            // All emitted direct operands are full owned ordinary words, and
            // @w fixes the indexed lookup at three bytes: exactly53 code bytes.
            const entry_graph = try layout.parseForSize(a, code);
            const entry_bytes = entry_graph.maxBytes(0, entry_graph.nodes.items.len) orelse continue;
            if (entry_bytes != 53) continue;
            const used = entry_bytes + @as(usize, count);
            if (available < used or !privateGap(ctx, lookup.frame, available)) continue;
            var out: std.Io.Writer.Allocating = .init(a);
            for (ctx.lines, 0..) |line, raw| {
                if (raw == call_raw) try out.writer.print("; loop word recurrence owner={s} callee={s} count={d} cache={s} width=2 dead_cv=1\n    jsr {s}entry\n", .{ caller.name, helper.name, count, state, prefix }) else if (raw == lookup.section_end + 1) {
                    try out.writer.writeAll(code);
                    try out.writer.print("; zeropage_section_begin owner=compiler:loop_step_{s} kind=rodata lifetime=static address=near\n{s}steps:\n    .byte 0", .{ helper.name, prefix });
                    for (plan.steps[0 .. count - 1]) |value| try out.writer.print(",{d}", .{value});
                    try out.writer.print("\n; zeropage_section_end owner=compiler:loop_step_{s} kind=rodata\n; fixed-extent loop word recurrence bytes={d}\n    .fill {d},0\n", .{ helper.name, used, available - used });
                } else if (raw > lookup.section_end + 1 and raw < tail_end) {} else try out.writer.print("{s}\n", .{line});
            }
            // Source and all old native/data bytes remain except one3-byte
            // JSR target and exactly the retired literal zero-fill extent.
            // Recollect the actual data model without pretending the generated
            // slow JMP is an ordinary source-level call for a generic analyzer.
            var model = storage.Model.init(a);
            try model.collect(out.written());
            var old_labels = ctx.model.labels.iterator();
            while (old_labels.next()) |label| {
                const old = label.value_ptr.*;
                const now = model.labels.get(label.key_ptr.*) orelse {
                    safe = false;
                    break;
                };
                if (old.offset != now.offset or !same(ctx.model.frames.items[old.frame].owner, model.frames.items[now.frame].owner) or ctx.model.frames.items[old.frame].bytes != model.frames.items[now.frame].bytes or !model.frames.items[now.frame].valid or !model.frames.items[now.frame].ordinary_ram) {
                    safe = false;
                    break;
                }
            }
            const steps = model.resolveObject(.{ .name = try std.fmt.allocPrint(a, "{s}steps", .{prefix}) }, count) orelse continue;
            if (model.frames.items[steps.frame].bytes != count or !model.frames.items[steps.frame].ordinary_ram) safe = false;
            if (!safe) continue;
            return try allocator.dupe(u8, out.written());
        }
    }
    return null;
}
