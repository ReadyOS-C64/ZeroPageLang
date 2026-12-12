const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const private = @import("private_stack_memory.zig");
const image = @import("unreachable_code.zig");
const loops = @import("loop_invariants.zig");
const storage = @import("storage_model.zig");
const physical = @import("leaf_region_layout.zig");

fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn immediate(node: layout.Line, op: machine.Op) ?u32 {
    const inst = machine.Instruction.parse(node.text) orelse return null;
    if (inst.op != op or inst.operand != .immediate) return null;
    const value = machine.integer(inst.operand.immediate) orelse return null;
    return if (value <= 255) value else null;
}
fn target(node: layout.Line, op: machine.Op, name: []const u8) bool {
    const inst = machine.Instruction.parse(node.text) orelse return false;
    return inst.op == op and inst.operand == .direct and inst.operand.direct.offset == 0 and same(inst.operand.direct.name, name);
}
pub const Packet = struct { first: usize, overflow: usize, ok: usize, result: u16, low_compare: bool, limit: u16 };

/// The source arithmetic/address ABI is D clear. Unlike dead-guard removal,
/// selection preserves all CPU results, including X and the final CMP flags.
/// This is not a permission to elide a dynamic/overflowing capacity check.
pub fn match(graph: layout.Analysis, first: usize, domain: private.Domain) ?Packet {
    const overflow: usize = if (domain.end & 255 == 0) 11 else 12;
    if (first + overflow + 3 > graph.nodes.items.len) return null;
    const p = graph.nodes.items[first..][0 .. overflow + 3];
    const low = immediate(p[0], .lda) orelse return null;
    const addlow = immediate(p[2], .adc) orelse return null;
    const high = immediate(p[4], .lda) orelse return null;
    const addhigh = immediate(p[5], .adc) orelse return null;
    if (!same(p[1].text, "clc") or !same(p[3].text, "tax") or
        immediate(p[6], .cmp) != domain.end >> 8 or immediate(p[9], .cpx) != domain.end & 255) return null;
    const ok = layout.label(p[overflow + 2].text) orelse return null;
    const fail = layout.label(p[overflow].text) orelse return null;
    const prefix = "zeropage_stack_guard_";
    if (!std.mem.startsWith(u8, ok, prefix) or !std.mem.endsWith(u8, ok, "_ok") or ok.len <= prefix.len + 3) return null;
    for (ok[prefix.len .. ok.len - 3]) |c| if (!std.ascii.isDigit(c)) return null;
    if (fail.len != ok.len + 6 or !std.mem.startsWith(u8, fail, ok[0 .. ok.len - 2]) or !std.mem.endsWith(u8, fail, "overflow")) return null;
    if (!target(p[7], .bcc, ok) or !target(p[8], .bne, fail) or !target(p[10], .beq, ok) or
        !target(p[overflow + 1], .jmp, "zeropage_stack_overflow_trap")) return null;
    if (overflow == 12 and !target(p[11], .bcc, ok)) return null;
    for (p, 0..) |node, i| if (node.zone != .code or node.scope != p[0].scope or node.runtime or node.index != p[0].index + i) return null;
    const input = low | (high << 8);
    const result = input + addlow + (addhigh << 8);
    if (input < domain.start or input > domain.end or result > domain.end or result > 65535) return null;
    // Resident C000-D000 arenas and in-bounds unsigned additions have V clear.
    // Still derive and check it, rather than assuming it from the guard name.
    if ((~(high ^ addhigh) & (high ^ (result >> 8)) & 128) != 0) return null;
    return .{ .first = first, .overflow = first + overflow, .ok = first + overflow + 2, .result = @intCast(result), .low_compare = result >> 8 == domain.end >> 8, .limit = @intCast(domain.end) };
}

pub fn selected(a: std.mem.Allocator, packet: Packet, ok: []const u8, padding: usize) ![]u8 {
    return std.fmt.allocPrint(a,
        \\    lda #{d}
        \\    ldx #{d}
        \\    clv
        \\    {s} #{d}
        \\    jmp {s}
        \\    .fill {d},0
        \\
    , .{ packet.result >> 8, packet.result & 255, if (packet.low_compare) "cpx" else "cmp", if (packet.low_compare) packet.limit & 255 else packet.limit >> 8, ok, padding });
}

const Edit = struct { first: usize, end: usize, text: []const u8 };
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; constant stack guard ") != null or std.mem.indexOf(u8, assembly, "zeropage_stack_guard_") == null or
        program.zeropage_options.zero_page.declared) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const graph = try layout.parseForSize(a, assembly);
    if (!graph.complete) return null;
    const domain = try private.prove(a, program, graph.raw.items) orelse return null;
    var packets: std.ArrayList(Packet) = .empty;
    for (graph.nodes.items, 0..) |node, i| {
        if (machine.Instruction.parse(node.text)) |inst| if (inst.op == .sed) return null;
        if (match(graph, i, domain)) |packet| try packets.append(a, packet);
    }
    if (packets.items.len == 0 or !try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    var model = storage.Model.init(a);
    try model.collect(assembly);
    const bounds = try physical.collect(a, graph.raw.items, model) orelse return null;
    const functions = try loops.collectFunctions(a, graph.raw.items);
    var edits: std.ArrayList(Edit) = .empty;
    for (packets.items) |packet| {
        const first = graph.nodes.items[packet.first].index;
        const end = graph.nodes.items[packet.overflow].index;
        const owner = for (functions.items) |f| {
            if (first >= f.first and end < f.end and program.findFunction(f.name) != null) break f.name;
        } else continue;
        // All old labelled entries survive. The source/native control proof
        // excludes numeric, computed and data-observed code entries.
        const bytes = graph.maxBytes(packet.first, packet.overflow) orelse continue;
        if (bytes != (if (domain.end & 255 == 0) @as(usize, 20) else 22)) continue;
        const ok = layout.label(graph.nodes.items[packet.ok].text).?;
        const replacement = try selected(a, packet, ok, bytes - 10);
        const text = try std.fmt.allocPrint(a, "; constant stack guard owner={s} result={d} extent={d}\n{s}", .{ owner, packet.result, bytes, replacement });
        try edits.append(a, .{ .first = first, .end = end, .text = text });
    }
    if (edits.items.len == 0) return null;
    var output: std.Io.Writer.Allocating = .init(a);
    var copied: usize = 0;
    for (edits.items) |edit| {
        for (graph.raw.items[copied..edit.first]) |raw| try output.writer.print("{s}\n", .{raw});
        try output.writer.writeAll(edit.text);
        copied = edit.end;
    }
    for (graph.raw.items[copied..]) |raw| try output.writer.print("{s}\n", .{raw});
    var checked = storage.Model.init(a);
    try checked.collect(output.written());
    // The size/control parser deliberately rejects data directives in code.
    // Our exact 10-byte recipe jumps over its one literal fill to an existing
    // unique target; all original labelled entries and trap bytes survive.
    // Recollect the FULL output physical text, including every fill byte.
    // No original control/observer proof is run on stripped input.
    var after_lines: std.ArrayList([]const u8) = .empty;
    var split = std.mem.splitScalar(u8, output.written(), '\n');
    while (split.next()) |raw| try after_lines.append(a, raw);
    const spans = try physical.collect(a, after_lines.items, checked) orelse return null;
    if (bounds.frames.len != spans.frames.len or bounds.code.items.len != spans.code.items.len) return null;
    for (bounds.frames, spans.frames) |old, new| if (!std.meta.eql(old, new)) return null;
    for (bounds.code.items, spans.code.items) |old, new| if (!same(old.owner, new.owner) or !std.meta.eql(old.span, new.span)) return null;
    return try allocator.dupe(u8, output.written());
}
