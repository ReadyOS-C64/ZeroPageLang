const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const loops = @import("loop_invariants.zig");
const formals = @import("loop_formal_invariants.zig");
const cfg = @import("cfg_dead_values.zig");
const finite = @import("finite_predicate.zig");
const native = @import("finite_predicate_native.zig");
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
    if (i.op != op or i.operand != .immediate or machine.integer(i.operand.immediate) != value) return false;
    const split = std.mem.indexOfAny(u8, n.text, " \t") orelse return false;
    const actual = trim(n.text[split..]);
    return actual.len > 1 and actual[0] == '#' and machine.integer(actual[1..]) == value;
}
fn fill(raw: []const u8) ?usize {
    const s = trim(raw);
    if (!std.mem.startsWith(u8, s, ".fill ") or !std.mem.endsWith(u8, s, ",0")) return null;
    return std.fmt.parseInt(usize, s[6 .. s.len - 2], 10) catch null;
}
const Held = struct { parameter: ?u8 = null, nz: bool = false, zero: bool = false };
const Setup = struct {
    a: std.mem.Allocator,
    out: std.Io.Writer.Allocating,
    prefix: []const u8,
    names: []const []const u8,
    masks: [2][]const u8,
    counter: usize = 0,
    fn label(self: *Setup, kind: []const u8) ![]const u8 {
        const id = self.counter;
        self.counter += 1;
        return std.fmt.allocPrint(self.a, "{s}{s}_{d}", .{ self.prefix, kind, id });
    }
    fn condition(self: *Setup, c: finite.Condition, prior: Held, no: []const u8) !Held {
        var h = prior;
        if (h.parameter != c.parameter) {
            try self.out.writer.print("    lda {s}\n", .{self.names[c.parameter]});
            h = .{ .parameter = c.parameter, .nz = true };
        }
        const zero_compare = c.operand == .literal and c.operand.literal == 0;
        if (!zero_compare or !h.nz or (c.op != .eq and c.op != .ne)) {
            switch (c.operand) {
                .literal => |v| try self.out.writer.print("    cmp #{d}\n", .{v}),
                .parameter => |p| try self.out.writer.print("    cmp {s}\n", .{self.names[p]}),
            }
            h.nz = zero_compare;
        }
        switch (c.op) {
            .eq => try self.out.writer.print("    bne {s}\n", .{no}),
            .ne => try self.out.writer.print("    beq {s}\n", .{no}),
            .lt => try self.out.writer.print("    bcs {s}\n", .{no}),
            .gte => try self.out.writer.print("    bcc {s}\n", .{no}),
            .gt => try self.out.writer.print("    beq {s}\n    bcc {s}\n", .{ no, no }),
            .lte => {
                const yes = try self.label("yes");
                try self.out.writer.print("    bcc {s}\n    bne {s}\n{s}:\n", .{ yes, no, yes });
            },
        }
        return h;
    }
    fn tree(self: *Setup, node: finite.Node, held: Held, last: bool) !void {
        const done = try std.fmt.allocPrint(self.a, "{s}ready", .{self.prefix});
        switch (node) {
            .literal => |word| {
                const low: u8 = @truncate(word);
                const high: u8 = @truncate(word >> 8);
                if (low != 0 or !held.zero) try self.out.writer.print("    lda #{d}\n", .{low});
                try self.out.writer.print("    sta {s}\n", .{self.masks[0]});
                if (high != 0) try self.out.writer.print("    lda #{d}\n    sta {s}\n", .{ high, self.masks[1] });
                if (!last) try self.out.writer.print("    jmp {s}\n", .{done});
            },
            .select => |s| {
                const no = try self.label("else");
                const h = try self.condition(s.condition, held, no);
                var yes_h = h;
                var no_h = h;
                if (s.condition.operand == .literal and s.condition.operand.literal == 0) {
                    if (s.condition.op == .eq) yes_h.zero = true;
                    if (s.condition.op == .ne) no_h.zero = true;
                }
                try self.tree(s.yes.*, yes_h, false);
                try self.out.writer.print("{s}:\n", .{no});
                try self.tree(s.no.*, no_h, last);
            },
        }
    }
};
pub fn setupForProof(a: std.mem.Allocator, p: finite.Plan, names: []const []const u8, prefix: []const u8, masks: [2][]const u8) ![]u8 {
    var g = Setup{ .a = a, .out = .init(a), .prefix = prefix, .names = names, .masks = masks };
    errdefer g.out.deinit();
    // The caller proves the actual immediately preceding zero-counter packet.
    try g.out.writer.print("{s}initialize:\n    sta {s}\n", .{ prefix, masks[1] });
    try g.tree(p.root.*, .{ .zero = true }, true);
    try g.out.writer.print("{s}ready:\n", .{prefix});
    return g.out.toOwnedSlice();
}
fn vmGraph(a: std.mem.Allocator, text: []const u8) !layout.Analysis {
    return layout.parseForSize(a, try std.fmt.allocPrint(a, "; zeropage_section_begin owner=function:proof kind=code\n{s}\n    rts\n; zeropage_section_end owner=function:proof kind=code\n", .{text}));
}
fn branchesFit(g: layout.Analysis) bool {
    if (!g.complete) return false;
    for (g.nodes.items, 0..) |n, i| {
        const op = machine.Instruction.parse(n.text) orelse continue;
        if (!layout.conditional(op.op)) continue;
        if (op.operand != .direct) return false;
        const to = g.target(op.operand.direct.name) orelse return false;
        const width = g.maxBytes(if (to > i) i + 1 else to, if (to > i) to else i + 1) orelse return false;
        if (width > (if (to > i) @as(usize, 127) else 128)) return false;
    }
    return true;
}
/// Exact finite native/source mask certificate over ALL physical invariant
/// bytes. No bool/enum narrowing. Incoming predicate A/flags remain unknown;
/// setup's A=0 is separately proved at the actual loop preheader.
pub fn proveMasks(p: finite.Plan, old: native.Machine, setup: native.Machine, extra_branches: usize) bool {
    for (0..256) |x| for (0..(if (p.induction == 2) @as(usize, 256) else 1)) |y| {
        var values = [3]u8{ @intCast(x), @intCast(y), 0 };
        if (p.induction == 1) values[1] = 0;
        const mask = p.root.mask(values);
        const built = setup.run(values) orelse return false;
        if (built.mask != mask) return false;
        var before: u32 = 0;
        var after: u32 = built.cycles;
        for (0..p.count) |i| {
            values[p.induction] = @intCast(i);
            const r = old.run(values) orelse return false;
            const truth = mask & (@as(u16, 1) << @intCast(i)) != 0;
            if (r.truth != truth) return false;
            before += r.cycles + 2 + (if (truth) @as(u32, 2) else 3);
            // Absolute RMW pair, real predicate branch, plus conservative
            // page-crossing allowance for header/other retained branches.
            after += 12 + (if (truth) @as(u32, 2) else 4) + @as(u32, @intCast(1 + extra_branches));
        }
        if (after > before) return false;
    };
    return true;
}
fn privateFrame(ctx: regions.Context, loc: storage.Location) bool {
    const f = ctx.model.frames.items[loc.frame];
    const span = ctx.bounds.frames[loc.frame] orelse return false;
    if (!f.valid or !f.ordinary_ram or span.first < 0x200 or span.end >= 0x8000) return false;
    for (ctx.origin_lines) |raw| {
        if (ctx.bounds.disjointOrigins(ctx.model, &.{raw}, span, ctx.index_bytes)) continue;
        const i = machine.Instruction.parse(trim(raw)) orelse return false;
        if (i.operand != .indexed) return false;
        const q = i.operand.indexed;
        if (q.base.offset < 0 or (q.register != machine.x and q.register != machine.y)) return false;
        switch (i.op) {
            .lda, .sta, .adc, .sbc, .cmp, .@"and", .ora, .eor => {},
            .ldx => if (q.register != machine.y) return false,
            .ldy, .asl, .lsr, .rol, .ror, .inc, .dec => if (q.register != machine.x) return false,
            else => return false,
        }
        const other = ctx.model.resolve(q.base, 1) orelse return false;
        const frame = ctx.model.frames.items[other.frame];
        const physical = ctx.bounds.frames[other.frame] orelse return false;
        // Full unsigned indexed accesses to following frames cannot reach
        // backwards. Ignored ordinary NMOS dummy reads are not observations
        // under the original complete source/IRQ/bus observer certificate.
        if (other.frame <= loc.frame or f.domain == 0 or f.domain != frame.domain or !frame.valid or !frame.ordinary_ram or physical.first < 0x200 or @as(u64, physical.end) + 255 > 0x8000) return false;
    }
    return true;
}
/// Replace one admitted private inline finite predicate in a fixed loop with
/// a two-byte loop-carried mask. All original formal stores remain. Added
/// state occupies existing unobservable tail fill, preserving loaded extent
/// and every following source object/function; it is two new mutable bytes.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; loop predicate mask owner=") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try regions.prepare(a, program, assembly) orelse return null;
    const functions = try loops.collectFunctions(a, ctx.lines);
    var cursor: usize = 0;
    while (cursor < ctx.lines.len) : (cursor += 1) {
        const owner = storage.sectionOwner(trim(ctx.lines[cursor]), "code") orelse continue;
        const f = program.findFunction(owner) orelse continue;
        var end = cursor + 1;
        while (end < ctx.lines.len and !std.mem.startsWith(u8, trim(ctx.lines[end]), "; zeropage_section_end ")) : (end += 1) {}
        if (end == ctx.lines.len) return null;
        const graph = try layout.parseForSize(a, try std.mem.join(a, "\n", ctx.lines[cursor .. end + 1]));
        if (!ctx.admits(owner, cursor, end, graph)) continue;
        const ns = graph.nodes.items;
        const function = for (functions.items) |q| {
            if (same(q.name, owner)) break q;
        } else continue;
        for (f.body) |stmt| {
            if (stmt != .for_stmt) continue;
            const loop = stmt.for_stmt;
            if (loop.source != .range or loop.source.range != .int or loop.source.range.int < 2 or loop.source.range.int > 16 or loop.body.len != 2 or loop.body[0] != .var_decl or loop.body[1] != .if_stmt or loop.item_name == null) continue;
            const first = loop.body[0].var_decl;
            const condition = loop.body[1].if_stmt;
            if (first.init != .call or condition.condition != .call or condition.payload_name != null) continue;
            const call = condition.condition.call;
            const helper = program.findFunction(call.target) orelse continue;
            const plan = try finite.plan(a, program, helper, @intCast(loop.source.range.int)) orelse continue;
            if (call.args.len != helper.params.len or call.args[plan.induction] != .value or call.args[plan.induction].value != .ident or !same(call.args[plan.induction].value.ident, loop.item_name.?)) continue;
            var formal_names: std.ArrayList([]const u8) = .empty;
            var protected: std.ArrayList(formals.Protected) = .empty;
            var safe = true;
            for (helper.params, 0..) |param, j| {
                const name = try std.fmt.allocPrint(a, "{s}_{s}", .{ helper.name, param.name });
                try formal_names.append(a, name);
                const loc = ctx.model.resolveObject(.{ .name = name }, 1) orelse {
                    safe = false;
                    break;
                };
                if (!same(ctx.model.frames.items[loc.frame].owner, helper.name) or !formals.protectedOrigins(ctx, loc)) {
                    safe = false;
                    break;
                }
                if (j != plan.induction) try protected.append(a, .{ .location = loc, .width = 1 });
            }
            if (!safe) continue;
            const top_name = try std.fmt.allocPrint(a, "for_{d}_top", .{loop.id});
            const body_name = try std.fmt.allocPrint(a, "for_{d}_body", .{loop.id});
            const next_name = try std.fmt.allocPrint(a, "for_{d}_next", .{loop.id});
            const done_name = try std.fmt.allocPrint(a, "for_{d}_done", .{loop.id});
            const top = graph.target(top_name) orelse continue;
            const body_at = graph.target(body_name) orelse continue;
            const next = graph.target(next_name) orelse continue;
            const done = graph.target(done_name) orelse continue;
            if (top < 3 or body_at <= top or next <= body_at or done != next + 3) continue;
            const counter_op = machine.Instruction.parse(ns[top + 1].text) orelse continue;
            if (counter_op.op != .lda or counter_op.operand != .direct or counter_op.operand.direct.offset != 0) continue;
            const counter = counter_op.operand.direct.name;
            const counter_loc = ctx.model.resolveObject(.{ .name = counter }, 2) orelse continue;
            const capture = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, loop.item_name.? });
            const capture_loc = ctx.model.resolveObject(.{ .name = capture }, 2) orelse continue;
            if (!same(ctx.model.frames.items[counter_loc.frame].owner, owner) or !same(ctx.model.frames.items[capture_loc.frame].owner, owner) or !formals.protectedOrigins(ctx, counter_loc) or !formals.protectedOrigins(ctx, capture_loc) or !direct(ns[body_at + 1], .sta, capture, 0) or !imm(ns[top + 2], .cmp, plan.count) or !direct(ns[next + 1], .inc, counter, 0) or !direct(ns[next + 2], .jmp, top_name, 0)) continue;
            if (!((body_at == top + 4 and direct(ns[top + 3], .bcs, done_name, 0)) or (body_at == top + 5 and direct(ns[top + 3], .bcc, body_name, 0) and direct(ns[top + 4], .jmp, done_name, 0)))) continue;
            var zero_start = top;
            while (zero_start > 0 and top - zero_start < 8) {
                zero_start -= 1;
                if (imm(ns[zero_start], .lda, 0)) break;
            }
            if (!imm(ns[zero_start], .lda, 0)) continue;
            var lo_zero = false;
            var hi_zero = false;
            for (ns[zero_start + 1 .. top]) |node| {
                const op = machine.Instruction.parse(node.text) orelse {
                    safe = false;
                    break;
                };
                if (op.op != .sta or op.operand != .direct) {
                    safe = false;
                    break;
                }
                if (direct(node, .sta, counter, 0)) lo_zero = true;
                if (direct(node, .sta, counter, 1)) hi_zero = true;
            }
            if (!safe or !lo_zero or !hi_zero) continue;
            const inline_prefix = try std.fmt.allocPrint(a, "zeropage_regional_inline_{s}_{s}_", .{ owner, helper.name });
            const entry = graph.target(try std.fmt.allocPrint(a, "{s}entry", .{inline_prefix})) orelse continue;
            const join = graph.target(try std.fmt.allocPrint(a, "{s}done", .{inline_prefix})) orelse continue;
            if (entry < body_at + 4 or join <= entry or join + 2 >= next or !imm(ns[join + 1], .cmp, 0)) continue;
            const branch = machine.Instruction.parse(ns[join + 2].text) orelse continue;
            if (branch.op != .beq or branch.operand != .direct or branch.operand.direct.offset != 0) continue;
            const false_at = graph.target(branch.operand.direct.name) orelse continue;
            if (false_at <= join + 2 or false_at >= next or !direct(ns[entry - 1], .sta, formal_names.items[plan.induction], 0)) continue;
            var variable_load = entry - 1;
            while (variable_load > body_at + 1 and entry - variable_load < 5) {
                variable_load -= 1;
                const op = machine.Instruction.parse(ns[variable_load].text) orelse break;
                if (op.op == .lda) break;
                if (op.op != .sta) {
                    safe = false;
                    break;
                }
            }
            if (!safe or !direct(ns[variable_load], .lda, capture, 0)) continue;
            var extra_branches: usize = 0;
            for (ns, 0..) |node, from| {
                const op = machine.Instruction.parse(node.text) orelse continue;
                if (from > body_at and from < next and op.op == .rts) {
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
                if ((to > zero_start and to < top) or (to >= top and to < done and (from < top or from >= done)) or (to <= from and !(from == next + 2 and to == top)) or (from > body_at and from < next and to >= done) or (to >= entry and to <= join and (from < entry or from > join))) {
                    safe = false;
                    break;
                }
                if (from > body_at and from < next and (from < entry or from > join + 2) and layout.conditional(op.op)) extra_branches += 1;
            }
            if (!safe) continue;
            // Every executed iteration must fall through its exact parameter
            // load/store packet to the single inline entry, with no bypass.
            for (ns[body_at + 2 .. entry]) |node| {
                const op = machine.Instruction.parse(node.text) orelse {
                    safe = false;
                    break;
                };
                if (op.op == .jmp or layout.conditional(op.op) or op.op == .rts) {
                    safe = false;
                    break;
                }
            }
            if (!safe) continue;
            try protected.append(a, .{ .location = counter_loc, .width = 2 });
            try protected.append(a, .{ .location = capture_loc, .width = 2 });
            for (f.params) |param| if (param.ty == .pointer) {
                const loc = ctx.model.resolveObject(.{ .name = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, param.name }) }, 2) orelse {
                    safe = false;
                    break;
                };
                if (!formals.protectedOrigins(ctx, loc)) {
                    safe = false;
                    break;
                }
                try protected.append(a, .{ .location = loc, .width = 2 });
            };
            const indirect = try a.alloc(bool, ns.len);
            @memset(indirect, false);
            for (ns[body_at + 1 .. next], body_at + 1..) |node, at| {
                const op = machine.Instruction.parse(node.text) orelse continue;
                if (op.effects().memory == .write and op.operand == .indirect) {
                    if (!try formals.sourceIndirect(a, ctx, graph, f, loop.body, first.name, at)) {
                        safe = false;
                        break;
                    }
                    indirect[at] = true;
                }
            }
            if (!safe or !try formals.writesSafe(a, ctx, graph, functions.items, function, body_at + 1, next, &.{body_at + 1}, protected.items, indirect)) continue;
            var demand = try cfg.OutputQuery.initWithSourceConsumers(a, try std.mem.join(a, "\n", graph.raw.items));
            const killed = machine.a | machine.nz | machine.c;
            if (!try demand.deadAfterLine(ns[top].index, killed) or !try demand.deadAfterLine(ns[join + 2].index, killed) or !try demand.deadAfterLine(ns[false_at].index, killed)) continue;
            const prefix = try std.fmt.allocPrint(a, "zeropage_loop_mask_{s}_{d}_", .{ owner, loop.id });
            var collision = false;
            for (ctx.lines) |line| if (std.mem.indexOf(u8, line, prefix) != null) {
                collision = true;
            };
            if (collision) continue;
            const masks = [2][]const u8{ try std.fmt.allocPrint(a, "{s}low", .{prefix}), try std.fmt.allocPrint(a, "{s}high", .{prefix}) };
            const setup = try setupForProof(a, plan, formal_names.items, prefix, masks);
            const setup_graph = try vmGraph(a, setup);
            if (!branchesFit(setup_graph)) continue;
            const old_text = try std.mem.join(a, "\n", graph.raw.items[ns[entry].index .. ns[join].index + 1]);
            const old_graph = try vmGraph(a, old_text);
            const old_vm = try native.decode(a, old_graph, formal_names.items, null) orelse continue;
            const setup_vm = try native.decode(a, setup_graph, formal_names.items, masks) orelse continue;
            if (!proveMasks(plan, old_vm, setup_vm, extra_branches)) continue;
            var part: std.Io.Writer.Allocating = .init(a);
            for (graph.raw.items, 0..) |raw, i| {
                if (i == ns[top].index) try part.writer.print("; loop predicate mask owner={s} callee={s} count={d} words=1\n{s}", .{ owner, helper.name, plan.count, setup });
                if (i == ns[entry].index) try part.writer.print("{s}\n    lsr {s}\n    ror {s}\n", .{ raw, masks[1], masks[0] }) else if (i > ns[entry].index and i < ns[join].index) {
                    if (layout.label(trim(raw)) != null) try part.writer.print("{s}\n", .{raw});
                } else if (i == ns[join + 1].index) {} else if (i == ns[join + 2].index) try part.writer.print("    bcc {s}\n", .{branch.operand.direct.name}) else try part.writer.print("{s}\n", .{raw});
            }
            const next_graph = try layout.parseForSize(a, part.written());
            if (!branchesFit(next_graph)) continue;
            const old_size = graph.maxBytes(0, ns.len) orelse continue;
            const new_size = next_graph.maxBytes(0, next_graph.nodes.items.len) orelse continue;
            var tail_end = end + 1;
            var available: usize = 0;
            while (tail_end < ctx.lines.len) : (tail_end += 1) {
                const line = trim(ctx.lines[tail_end]);
                if (line.len == 0 or (line[0] == ';' and !std.mem.startsWith(u8, line, "; zeropage_"))) continue;
                available += fill(line) orelse break;
            }
            const budget = @as(i64, @intCast(available)) + @as(i64, @intCast(old_size)) - @as(i64, @intCast(new_size)) - 2;
            if (budget < 0 or budget > 65535) continue;
            var out: std.Io.Writer.Allocating = .init(a);
            for (ctx.lines[0..cursor]) |line| try out.writer.print("{s}\n", .{line});
            try out.writer.writeAll(part.written());
            for (ctx.lines[end + 1 .. tail_end]) |line| if (fill(line) == null) try out.writer.print("{s}\n", .{line});
            try out.writer.print("; fixed-extent loop predicate mask padding owner={s} bytes={d}\n    .fill {d},0\n; zeropage_section_begin owner=compiler kind=scratch lifetime=static address=near\n{s}:\n    .byte 0\n{s}:\n    .byte 0\n; zeropage_section_end owner=compiler kind=scratch\n", .{ owner, budget, budget, masks[0], masks[1] });
            for (ctx.lines[tail_end..]) |line| try out.writer.print("{s}\n", .{line});
            const verified = try regions.prepare(a, program, out.written()) orelse continue;
            const mask_loc = verified.model.resolveObject(.{ .name = masks[0] }, 1) orelse continue;
            const high_loc = verified.model.resolveObject(.{ .name = masks[1] }, 1) orelse continue;
            const mask_frame = verified.model.frames.items[mask_loc.frame];
            if (mask_loc.offset != 0 or high_loc.frame != mask_loc.frame or high_loc.offset != 1 or mask_frame.bytes != 2 or
                !same(mask_frame.owner, "compiler:scratch") or !privateFrame(verified, mask_loc)) continue;
            // Recheck the actual final code region and all original storage
            // locations after insertion. Bounds are conservative intervals,
            // so equality preserves both sides without guessing assembly size.
            var new_first: ?usize = null;
            var new_end: ?usize = null;
            for (verified.lines, 0..) |line, raw| {
                if (storage.sectionOwner(trim(line), "code")) |name| {
                    if (same(name, owner)) new_first = raw;
                }
                if (new_first != null and std.mem.startsWith(u8, trim(line), "; zeropage_section_end ")) {
                    new_end = raw;
                    break;
                }
            }
            if (!verified.admits(owner, new_first orelse continue, new_end orelse continue, next_graph)) continue;
            var old_labels = ctx.model.labels.iterator();
            while (old_labels.next()) |label| {
                const original_loc = label.value_ptr.*;
                const new_loc = verified.model.labels.get(label.key_ptr.*) orelse {
                    safe = false;
                    break;
                };
                const old_span = ctx.bounds.frames[original_loc.frame] orelse {
                    safe = false;
                    break;
                };
                const new_span = verified.bounds.frames[new_loc.frame] orelse {
                    safe = false;
                    break;
                };
                if (original_loc.offset != new_loc.offset or old_span.first != new_span.first or old_span.end != new_span.end or
                    !same(ctx.model.frames.items[original_loc.frame].owner, verified.model.frames.items[new_loc.frame].owner))
                {
                    safe = false;
                    break;
                }
            }
            if (!safe) continue;
            return try allocator.dupe(u8, out.written());
        }
        cursor = end;
    }
    return null;
}
