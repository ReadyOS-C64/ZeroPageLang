// Schedule a counted loop's private static call without moving any formal
// write across a possibly aliasing indexed or indirect argument read.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const loops = @import("loop_invariants.zig");
const finite = @import("finite_loop_control.zig");
const literals = @import("literal_formal_values.zig");
const roots = @import("reachability.zig");

fn same(x: []const u8, y: []const u8) bool {
    return std.mem.eql(u8, x, y);
}

const Slot = struct {
    name: []const u8,
    scratch: []const u8,
    formal: storage.Location,
    temp: storage.Location,
    literal: ?u16,
    width: u32,
};

fn owned(ctx: regions.Context, owner: []const u8, name: []const u8, width: u32) ?storage.Location {
    const loc = ctx.model.resolveObject(.{ .name = name }, width) orelse return null;
    const span = ctx.bounds.frames[loc.frame] orelse return null;
    if (span.first < 0x200 or span.end >= 0x8000 or !same(ctx.model.frames.items[loc.frame].owner, owner)) return null;
    return loc;
}

fn potential(p: ast.Program, f: ast.Function, loop: ast.ForStmt) ?ast.Function {
    if (roots.rootReason(p, f) != null or loop.body.len != 1 or loop.body[0] != .call or
        loop.source != .range or loop.source.range != .int or loop.source.range.int < 2 or loop.item_name == null) return null;
    const call = loop.body[0].call;
    const g = p.findFunction(call.target) orelse return null;
    if (same(f.name, g.name) or roots.rootReason(p, g) != null or g.params.len != call.args.len or
        g.params.len < 3 or g.params[0].ty != .pointer) return null;
    return g;
}

pub const Plan = struct {
    original: []const u8,
    replacement: []const u8,
    label: []const u8,

    // The recurrence and inlining stages reprove the original publication
    // sequence. Only commit after those fixed-extent stages, and only if the
    // complete caller section including all its control is still identical.
    pub fn apply(self: Plan, a: std.mem.Allocator, assembly: []const u8) !?[]u8 {
        if (std.mem.count(u8, assembly, self.original) != 1 or
            std.ascii.indexOfIgnoreCase(assembly, self.label) != null) return null;
        return try std.mem.replaceOwned(u8, a, assembly, self.original, self.replacement);
    }
};

fn schedule(a: std.mem.Allocator, ctx: regions.Context, facts: []const literals.Value, f: loops.Function, loop: ast.ForStmt, g: ast.Function) !?Plan {
    const original = try std.mem.join(a, "\n", ctx.lines[f.first - 1 .. f.end + 1]);
    const graph = try layout.parseForSize(a, original);
    if (!ctx.admits(f.name, f.first - 1, f.end, graph) or !finite.branchesFit(graph)) return null;
    const ns = graph.nodes.items;
    const body = graph.target(try std.fmt.allocPrint(a, "for_{d}_body", .{loop.id})) orelse return null;
    const next = graph.target(try std.fmt.allocPrint(a, "for_{d}_next", .{loop.id})) orelse return null;
    if (next <= body + 2 or !finite.direct(ns[next - 1], .jsr, g.name, 0)) return null;
    const jsr = next - 1;
    const raw = @import("single_call_leaf.zig").singleDirectCallLine(ctx.lines, g.name) orelse return null;
    if (raw != f.first - 1 + ns[jsr].index) return null;
    const slots = try a.alloc(Slot, g.params.len);
    var words: usize = 0;
    var bytes: usize = 0;
    for (g.params, 0..) |param, i| {
        const name = try std.fmt.allocPrint(a, "{s}_{s}", .{ g.name, param.name });
        const scratch = try std.fmt.allocPrint(a, "zeropage_call_arg_{d}", .{i});
        const width: u32 = switch (param.ty) {
            .pointer => 2,
            .u8, .i8, .bool => 1,
            .custom => |n| if (ctx.program.findEnum(n) != null) 1 else return null,
            else => return null,
        };
        const target = owned(ctx, g.name, name, width) orelse return null;
        const temp = owned(ctx, "compiler:scratch", scratch, 2) orelse return null;
        if (!ctx.model.disjoint(target, width, temp, 2)) return null;
        for (slots[0..i]) |s| {
            if (!ctx.model.disjoint(s.formal, s.width, target, width) or !ctx.model.disjoint(s.temp, 2, temp, 2) or
                !ctx.model.disjoint(s.formal, s.width, temp, 2) or !ctx.model.disjoint(s.temp, 2, target, width)) return null;
        }
        var value: ?u16 = null;
        if (width == 2) {
            if (words != i) return null;
            const lo = literals.byte(facts, ctx, g.name, .{ .name = name }) orelse return null;
            const hi = literals.byte(facts, ctx, g.name, .{ .name = name, .offset = 1 }) orelse return null;
            value = @as(u16, hi) << 8 | lo;
            words += 1;
        }
        slots[i] = .{ .name = name, .scratch = scratch, .formal = target, .temp = temp, .literal = value, .width = width };
        bytes += width;
    }
    if (words == 0 or words + 2 > slots.len or jsr <= body + 2 * bytes) return null;
    const copy = jsr - 2 * bytes;
    var at = copy;
    for (slots) |s| {
        for (0..s.width) |offset| {
            if (!finite.direct(ns[at], .lda, s.scratch, @intCast(offset)) or !finite.direct(ns[at + 1], .sta, s.name, @intCast(offset))) return null;
            at += 2;
        }
    }
    // The final input is an ordinary byte load. Between the first scalar
    // capture and JSR the only other reads must be separate caller bytes.
    const suffix = slots[words..];
    if (copy <= body + 2 * suffix.len - 1) return null;
    const start = copy - (2 * suffix.len - 1);
    if (ns[jsr].index - ns[start].index != jsr - start) return null;
    for (suffix, 0..) |s, i| {
        const store = start + 2 * i;
        if (!finite.direct(ns[store], .sta, s.scratch, 0)) return null;
        if (i == 0) continue;
        const op = machine.Instruction.parse(ns[store - 1].text) orelse return null;
        if (op.operand != .direct or !finite.direct(ns[store - 1], .lda, op.operand.direct.name, 0)) return null;
        const loc = owned(ctx, f.name, op.operand.direct.name, 1) orelse return null;
        for (slots) |other| if (!ctx.model.disjoint(loc, 1, other.formal, other.width) or !ctx.model.disjoint(loc, 1, other.temp, 2)) return null;
    }
    // Bind every source load and actual scratch store to the same pointer
    // facts used by the callee. Keep the scratch writes ahead of every
    // indexed or indirect read, even if it can observe the scratch itself.
    var prefix: ?usize = null;
    for (ns[body + 1 .. start], body + 1..) |node, i| {
        const op = machine.Instruction.parse(node.text) orelse return null;
        if (op.effects().barrier) return null;
        if (finite.direct(node, .sta, slots[0].scratch, 0)) {
            if (prefix != null or i < body + 3) return null;
            prefix = i - 2;
        }
    }
    const first = prefix orelse return null;
    const after_words = first + 4 * words;
    if (after_words > start) return null;
    for (slots[0..words], 0..) |s, i| {
        const arg = loop.body[0].call.args[i];
        if (arg != .value or arg.value != .ident) return null;
        const source = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, arg.value.ident });
        const loc = owned(ctx, f.name, source, 2) orelse return null;
        if (!ctx.model.disjoint(loc, 2, s.temp, 2)) return null;
        const n = first + 4 * i;
        if (!finite.direct(ns[n], .ldx, source, 1) or !finite.direct(ns[n + 1], .lda, source, 0) or
            !finite.direct(ns[n + 2], .sta, s.scratch, 0) or !finite.direct(ns[n + 3], .stx, s.scratch, 1)) return null;
    }
    // No foreign entry, status consumer or write through an unknown
    // carrier can change the argument words. X holds the last high byte.
    for (ns[after_words..start]) |node| {
        const op = machine.Instruction.parse(node.text) orelse return null;
        switch (op.op) {
            .tay => if (!same(node.text, "tay")) return null,
            .lda => switch (op.operand) {
                .direct => |ref| {
                    if (!finite.direct(node, .lda, ref.name, ref.offset)) return null;
                    const loc = ctx.model.resolveObject(ref, 1) orelse return null;
                    if (!same(ctx.model.frames.items[loc.frame].owner, f.name)) return null;
                },
                .indexed => |ref| {
                    if (ref.base.offset != 0 or ref.register != machine.y or
                        !same(node.text, try std.fmt.allocPrint(a, "lda {s},y", .{ref.base.name}))) return null;
                    _ = owned(ctx, f.name, ref.base.name, 1) orelse return null;
                },
                .indirect => if (!same(node.text, "lda (zeropage_ptr_tmp),y")) return null,
                else => return null,
            },
            .sta => if (!finite.direct(node, .sta, "zeropage_ptr_tmp", 0) and !finite.direct(node, .sta, "zeropage_ptr_tmp", 1)) return null,
            else => return null,
        }
    }
    for (ns[first..start], first..) |node, i| {
        if (ns[i + 1].index == node.index + 1) continue;
        if (i < after_words or ns[i + 1].index != node.index + 2 or
            !std.mem.startsWith(u8, std.mem.trim(u8, graph.raw.items[node.index + 1], " \t"), "; zeropage_pointer_read ")) return null;
    }
    // A repeated low byte may survive LDX. Only drop the last NZ
    // definition if the next load immediately replaces it. A capture
    // loaded into Y can also feed the later scratch and formal writes.
    const first_read = machine.Instruction.parse(ns[after_words].text) orelse return null;
    const reload = machine.Instruction.parse(ns[start + 1].text) orelse return null;
    const index_in_y = suffix.len >= 3 and after_words + 2 < start and first_read.operand == .direct and
        reload.operand == .direct and finite.direct(ns[after_words], .lda, reload.operand.direct.name, 0) and
        same(ns[after_words + 1].text, "tay") and blk: {
        for (ns[after_words + 2 .. start]) |node| {
            const op = machine.Instruction.parse(node.text) orelse break :blk false;
            if (op.effects().writes & machine.y != 0) break :blk false;
        }
        break :blk true;
    };
    const label = try std.fmt.allocPrint(a, "zeropage_scheduled_call_{s}_{d}", .{ f.name, loop.id });
    var out: std.Io.Writer.Allocating = .init(a);
    const w = &out.writer;
    for (graph.raw.items[0..ns[first].index]) |line| try w.print("{s}\n", .{line});
    try w.print("; loop call scheduling owner={s} callee={s} bytes={d}\n", .{ f.name, g.name, bytes });
    // The loop capture may have already loaded the first low byte.
    // Only reuse A across an adjacent, flag-neutral store.
    const previous = machine.Instruction.parse(ns[first - 1].text) orelse return null;
    const capture_low = ns[first].index == ns[first - 2].index + 2 and previous.op == .sta and
        finite.immediate(ns[first - 2], .lda, slots[0].literal.? & 255);
    var saved: usize = 0;
    for (slots[0..words], 0..) |s, i| {
        const value = s.literal.?;
        try w.print("    ldx #{d}\n", .{value >> 8});
        saved += 1;
        const same_low = if (i == 0) capture_low else (slots[i - 1].literal.? & 255) == (value & 255);
        if (same_low and (i + 1 != words or (after_words < start and first_read.op == .lda))) {
            saved += 3;
        } else {
            try w.print("    lda #{d}\n", .{value & 255});
            saved += 1;
        }
        try w.print("    sta {s}\n    stx {s}+1\n", .{ s.scratch, s.scratch });
    }
    for (graph.raw.items[ns[after_words].index..ns[start].index]) |line| try w.print("{s}\n", .{line});
    for (suffix[0 .. suffix.len - 1], 0..) |s, i| {
        if (i == 1 and index_in_y) {
            try w.print("    sty {s}\n    sty {s}\n", .{ s.scratch, s.name });
            saved += 3;
            continue;
        }
        if (i != 0) try w.print("    {s}\n", .{ns[start + 2 * i - 1].text});
        try w.print("    sta {s}\n    sta {s}\n", .{ s.scratch, s.name });
    }
    // Group equal literal bytes in A. The final high byte is still in X.
    // The last scalar LDA below restores the exact incoming A/N/Z at JSR.
    var immediate_count: usize = 0;
    const done = try a.alloc(bool, 2 * words);
    @memset(done, false);
    done[done.len - 1] = true;
    for (done, 0..) |seen, i| {
        if (seen) continue;
        const value = literalByte(slots, i);
        try w.print("    lda #{d}\n", .{value});
        immediate_count += 1;
        for (i..done.len) |j| {
            if (done[j] or literalByte(slots, j) != value) continue;
            done[j] = true;
            try w.print("    sta {s}{s}\n", .{ slots[j / 2].name, if (j % 2 == 1) "+1" else "" });
        }
    }
    const last = slots[slots.len - 1];
    try w.print("    stx {s}+1\n    {s}\n    sta {s}\n    sta {s}\n", .{ slots[words - 1].name, ns[copy - 2].text, last.scratch, last.name });
    const padding = saved + 3 * bytes - 2 * immediate_count - 3;
    try w.print("    jmp {s}\n", .{label});
    for (0..padding) |_| try w.writeAll("    nop\n");
    try w.print("{s}:\n", .{label});
    try w.writeAll(try std.mem.join(a, "\n", graph.raw.items[ns[jsr].index..]));
    const final = try layout.parseForSize(a, out.written());
    if (!finite.branchesFit(final)) return null;
    // The added jump must resolve in the proposed image. The old label
    // inventory cannot validate a new entry, even for a one-way skip.
    const lines = try std.mem.concat(a, []const u8, &.{ ctx.lines[0 .. f.first - 1], final.raw.items, ctx.lines[f.end + 1 ..] });
    const rebound = try regions.prepareSourceApplication(a, ctx.program, try std.mem.join(a, "\n", lines)) orelse return null;
    if (!rebound.admits(f.name, f.first - 1, f.first - 1 + final.raw.items.len - 1, final)) return null;
    const target = final.target(label) orelse return null;
    if (graph.maxBytes(0, jsr) != final.maxBytes(0, target)) return null;
    return .{ .original = original, .replacement = out.written(), .label = label };
}

fn literalByte(slots: []const Slot, i: usize) u8 {
    return @truncate(slots[i / 2].literal.? >> @as(u4, @intCast(8 * (i % 2))));
}

pub fn plan(a: std.mem.Allocator, p: ast.Program, assembly: []const u8) !?Plan {
    if (std.mem.indexOf(u8, assembly, "zeropage_call_arg_2") == null) return null;
    for (p.functions) |f| {
        for (f.body) |stmt| {
            if (stmt == .for_stmt and potential(p, f, stmt.for_stmt) != null) break;
        } else continue;
        break;
    } else return null;
    const ctx = try regions.prepareSourceApplication(a, p, assembly) orelse return null;
    const facts = try literals.collect(a, ctx);
    if (facts.len == 0) return null;
    const functions = try loops.collectFunctions(a, ctx.lines);
    for (functions.items) |f| {
        const owner = p.findFunction(f.name) orelse continue;
        for (owner.body) |stmt| {
            if (stmt != .for_stmt) continue;
            const callee = potential(p, owner, stmt.for_stmt) orelse continue;
            if (try schedule(a, ctx, facts, f, stmt.for_stmt, callee)) |result| return result;
        }
    }
    return null;
}
