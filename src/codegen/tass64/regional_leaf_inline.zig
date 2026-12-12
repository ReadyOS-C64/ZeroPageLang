const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const calls = @import("single_call_leaf.zig");
const roots = @import("reachability.zig");
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
const Region = struct { name: []const u8, first: usize, end: usize, graph: layout.Analysis };
const Body = struct { live: []bool, last: usize };

// Read-only, ordinary, non-SP native leaf. Both mode flags stay unchanged.
// Match the exact encoded operand spelling: an effect parser may strip @b.
fn width(context: regions.Context, node: layout.Line) ?usize {
    if (layout.label(node.text) != null) return 0;
    const inst = machine.Instruction.parse(node.text) orelse return null;
    if (inst.op == .rts) return if (same(node.text, "rts")) 1 else null;
    if (inst.op == .jmp or layout.conditional(inst.op)) return if (inst.operand == .direct and inst.operand.direct.offset == 0) (if (inst.op == .jmp) @as(usize, 3) else 2) else null;
    const effect = inst.effects();
    if (effect.barrier or (effect.reads | effect.writes) & machine.sp != 0 or effect.writes & (machine.d | machine.i) != 0 or
        (effect.memory != .none and effect.memory != .read)) return null;
    switch (inst.operand) {
        .none => return if (same(node.text, @tagName(inst.op))) 1 else null,
        .immediate => |value| return if ((machine.integer(value) orelse return null) <= 255) 2 else null,
        .direct => |ref| {
            if (ref.offset < 0) return null;
            const loc = context.model.resolveObject(ref, 1) orelse return null;
            const f = context.model.frames.items[loc.frame];
            const span = context.bounds.frames[loc.frame] orelse return null;
            if (!f.valid or !f.ordinary_ram or span.first < 0x200 or span.end >= 0x8000) return null;
            var buffer: [512]u8 = undefined;
            const operand = if (ref.offset == 0) ref.name else std.fmt.bufPrint(&buffer, "{s}+{d}", .{ ref.name, ref.offset }) catch return null;
            const split = std.mem.indexOfAny(u8, node.text, " \t") orelse return null;
            return if (same(trim(node.text[split..]), operand)) 3 else null;
        },
        else => return null,
    }
}

fn body(a: std.mem.Allocator, context: regions.Context, r: Region) !?Body {
    const ns = r.graph.nodes.items;
    if (ns.len < 2 or ns.len > 4096 or !same(layout.label(ns[0].text) orelse return null, r.name)) return null;
    for (r.graph.raw.items[1 .. r.graph.raw.items.len - 1]) |raw| {
        const text = trim(raw);
        if (std.mem.startsWith(u8, text, "; zeropage_") and !std.mem.startsWith(u8, text, "; zeropage_section_")) return null;
    }
    // Validate even unreachable code: nothing opaque or SP-sensitive is hidden
    // by pruning. Every actual control stays forward and within the leaf.
    for (ns, 0..) |n, i| {
        _ = width(context, n) orelse return null;
        const inst = machine.Instruction.parse(n.text) orelse continue;
        if (inst.op == .jmp or layout.conditional(inst.op)) {
            const target = r.graph.target(inst.operand.direct.name) orelse return null;
            if (target <= i) return null;
        }
    }
    const live = try a.alloc(bool, ns.len);
    @memset(live, false);
    var todo: std.ArrayList(usize) = .empty;
    try todo.append(a, 0);
    var last: usize = 0;
    while (todo.pop()) |at| {
        if (at >= ns.len) return null;
        if (live[at]) continue;
        live[at] = true;
        last = @max(last, at);
        if (machine.Instruction.parse(ns[at].text)) |inst| {
            if (inst.op == .rts) continue;
            if (inst.op == .jmp or layout.conditional(inst.op)) {
                try todo.append(a, r.graph.target(inst.operand.direct.name) orelse return null);
                if (inst.op == .jmp) continue;
            }
        }
        try todo.append(a, at + 1);
    }
    if (!same(ns[last].text, "rts")) return null;
    return .{ .live = live, .last = last };
}

fn branchesFit(graph: layout.Analysis) bool {
    if (!graph.complete) return false;
    for (graph.nodes.items, 0..) |node, at| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (!layout.conditional(inst.op) or inst.operand != .direct) continue;
        const to = graph.target(inst.operand.direct.name) orelse return false;
        const span = graph.maxBytes(if (to > at) at + 1 else to, if (to > at) to else at + 1) orelse return false;
        if (span > (if (to > at) @as(usize, 127) else 128)) return false;
    }
    return true;
}
fn fill(raw: []const u8) ?usize {
    const text = trim(raw);
    if (!std.mem.startsWith(u8, text, ".fill ") or !std.mem.endsWith(u8, text, ",0")) return null;
    const value = std.fmt.parseInt(usize, text[6 .. text.len - 2], 10) catch return null;
    return if (value <= 65536) value else null;
}

/// One bounded private leaf clone into a unique caller's retired tail padding.
/// Keep the original callable code/full frame, every following address and all
/// other JSR PCs. No memory write, call, stack/SP/mode operation is duplicated.
/// Logical inline cuts require explicit actual pre-call/AXYP/SP/HW accounting;
/// an inlined call is never claimed as a physical JSR or original entry PC.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; regional leaf inline owner=") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const context = try regions.prepare(a, program, assembly) orelse return null;
    var candidates: std.ArrayList(Region) = .empty;
    var cursor: usize = 0;
    while (cursor < context.lines.len) : (cursor += 1) {
        const name = storage.sectionOwner(trim(context.lines[cursor]), "code") orelse continue;
        var end = cursor + 1;
        while (end < context.lines.len and !std.mem.startsWith(u8, trim(context.lines[end]), "; zeropage_section_end ")) : (end += 1) {}
        if (end == context.lines.len) return null;
        const graph = try layout.parseForSize(a, try std.mem.join(a, "\n", context.lines[cursor .. end + 1]));
        if (context.admits(name, cursor, end, graph)) try candidates.append(a, .{ .name = name, .first = cursor, .end = end, .graph = graph });
        cursor = end;
    }
    for (candidates.items) |callee| {
        const f = program.findFunction(callee.name) orelse continue;
        if (roots.rootReason(program, f) != null) continue;
        const raw_call = calls.singleDirectCallLine(context.lines, callee.name) orelse continue;
        const caller = for (candidates.items) |r| {
            if (r.first < raw_call and raw_call < r.end and !same(r.name, callee.name)) break r;
        } else continue;
        var moved_call = false;
        for (caller.graph.nodes.items) |node| {
            if (node.index + caller.first <= raw_call) continue;
            const inst = machine.Instruction.parse(node.text) orelse continue;
            if (inst.op == .jsr) moved_call = true;
        }
        if (moved_call) continue;
        const selected = try body(a, context, callee) orelse continue;
        const prefix = try std.fmt.allocPrint(a, "zeropage_regional_inline_{s}_{s}_", .{ caller.name, callee.name });
        var collision = false;
        for (context.lines) |line| if (layout.label(trim(line))) |label| {
            if (std.mem.startsWith(u8, label, prefix)) collision = true;
        };
        if (collision) continue;
        var inserted: std.Io.Writer.Allocating = .init(a);
        try inserted.writer.print("; regional leaf inline owner={s} callee={s}\n{s}entry:\n", .{ caller.name, callee.name, prefix });
        var bytes: usize = 0;
        for (callee.graph.nodes.items, selected.live, 0..) |node, live, at| {
            if (!live or at == 0) continue;
            if (layout.label(node.text)) |label| {
                try inserted.writer.print("{s}{s}:\n", .{ prefix, label });
                continue;
            }
            const inst = machine.Instruction.parse(node.text).?;
            if (inst.op == .rts) {
                if (at != selected.last) {
                    try inserted.writer.print("    jmp {s}done\n", .{prefix});
                    bytes += 3;
                }
            } else if (inst.op == .jmp or layout.conditional(inst.op)) {
                try inserted.writer.print("    {s} {s}{s}\n", .{ @tagName(inst.op), prefix, inst.operand.direct.name });
                bytes += width(context, node).?;
            } else {
                try inserted.writer.print("    {s}\n", .{node.text});
                bytes += width(context, node).?;
            }
        }
        try inserted.writer.print("{s}done:\n", .{prefix});
        if (bytes <= 3 or bytes > 259) continue;
        const growth = bytes - 3;
        var tail_end = caller.end + 1;
        var available: usize = 0;
        while (tail_end < context.lines.len) : (tail_end += 1) {
            const text = trim(context.lines[tail_end]);
            if (text.len == 0 or (text[0] == ';' and !std.mem.startsWith(u8, text, "; zeropage_"))) continue;
            available += fill(text) orelse break;
        }
        if (available < growth) continue;
        var out: std.Io.Writer.Allocating = .init(a);
        var remaining = growth;
        for (context.lines, 0..) |raw, i| {
            if (i == raw_call) try out.writer.writeAll(inserted.written()) else if (i > caller.end and i < tail_end and remaining != 0 and fill(raw) != null) {
                const original = fill(raw).?;
                const taken = @min(original, remaining);
                remaining -= taken;
                try out.writer.print("; inline padding original={d} consumed={d} remaining={d}\n    .fill {d},0\n", .{ original, taken, original - taken, original - taken });
            } else try out.writer.print("{s}\n", .{raw});
        }
        if (remaining != 0) continue;
        const verified = try regions.prepare(a, program, out.written()) orelse continue;
        var first: ?usize = null;
        var end: ?usize = null;
        for (verified.lines, 0..) |raw, i| {
            if (storage.sectionOwner(trim(raw), "code")) |owner| if (same(owner, caller.name)) {
                first = i;
            };
            if (first != null and end == null and i > first.? and std.mem.startsWith(u8, trim(raw), "; zeropage_section_end ")) end = i;
        }
        if (first == null or end == null) continue;
        const final_graph = try layout.parseForSize(a, try std.mem.join(a, "\n", verified.lines[first.? .. end.? + 1]));
        if (!branchesFit(final_graph) or !verified.admits(caller.name, first.?, end.?, final_graph)) continue;
        return try allocator.dupe(u8, out.written());
    }
    return null;
}
