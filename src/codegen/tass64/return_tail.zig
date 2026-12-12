const std = @import("std");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");

pub const Result = struct { assembly: []u8, folds: usize = 0, bypassed_jumps: usize = 0 };
const Tail = struct { instructions: [3][]const u8 = undefined, len: usize = 0, bytes: usize = 0, jumps: usize = 0 };

fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn noteBetween(graph: layout.Analysis, first: usize, end: usize) bool {
    for (graph.raw.items[first..end]) |raw| {
        if (std.mem.startsWith(u8, std.mem.trim(u8, raw, " \t\r"), "; zeropage_")) return true;
    }
    return false;
}
fn entryAlias(ns: []const layout.Line, at: usize) bool {
    var previous = at;
    while (previous != 0 and ns[previous - 1].scope == ns[at].scope) {
        previous -= 1;
        if (layout.label(ns[previous].text) == null) return false;
    }
    return true;
}
// No memory read, call, status-mode change, stack manipulation, conditional
// control or source-consumer marker can be duplicated. A literal suffix plus
// RTS must fit the original absolute JMP's three bytes. All physical addresses
// stay fixed, including every original RTS, label and actual JSR return PC.
fn tail(graph: layout.Analysis, from: usize) ?Tail {
    const ns = graph.nodes.items;
    const jump = machine.Instruction.parse(ns[from].text) orelse return null;
    if (jump.op != .jmp or jump.operand != .direct or jump.operand.direct.offset != 0) return null;
    var at = graph.target(jump.operand.direct.name) orelse return null;
    var result: Tail = .{ .jumps = 1 };
    var steps: usize = 0;
    while (at < ns.len and steps < 32) : (steps += 1) {
        if (at == from or ns[at].scope != ns[from].scope or ns[at].zone != .code or entryAlias(ns, at)) return null;
        const node = ns[at];
        if (layout.label(node.text) != null) {
            if (at + 1 >= ns.len or noteBetween(graph, node.index + 1, ns[at + 1].index)) return null;
            at += 1;
            continue;
        }
        const inst = machine.Instruction.parse(node.text) orelse return null;
        if (inst.op == .jmp) {
            if (inst.operand != .direct or inst.operand.direct.offset != 0) return null;
            at = graph.target(inst.operand.direct.name) orelse return null;
            result.jumps += 1;
            continue;
        }
        const bytes: usize = switch (inst.op) {
            .rts, .sec, .clc => if (inst.operand == .none) 1 else return null,
            .lda, .ldx, .ldy => if (inst.operand == .immediate and (machine.integer(inst.operand.immediate) orelse return null) <= 255) 2 else return null,
            else => return null,
        };
        if (result.bytes + bytes > 3 or result.len == result.instructions.len) return null;
        result.instructions[result.len] = node.text;
        result.len += 1;
        result.bytes += bytes;
        if (inst.op == .rts) return result;
        if (at + 1 >= ns.len or noteBetween(graph, node.index + 1, ns[at + 1].index)) return null;
        at += 1;
    }
    return null;
}

/// A size-only parse is NOT admission: the caller must separately certify all
/// original controls, origins and physical observers for this private region.
/// Every replacement has exactly three encoded bytes; no layout pass needed.
pub fn rewriteProvedRegion(a: std.mem.Allocator, graph: layout.Analysis) !Result {
    if (!graph.complete) return error.UnprovenRegion;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    var result: Result = .{ .assembly = undefined };
    var copied: usize = 0;
    for (graph.nodes.items, 0..) |node, from| {
        if (node.zone != .code) continue;
        const replacement = tail(graph, from) orelse continue;
        for (graph.raw.items[copied..node.index]) |raw| try out.writer.print("{s}\n", .{raw});
        try out.writer.print("; fixed-width return tail jumps={d} bytes=3\n", .{replacement.jumps});
        for (replacement.instructions[0..replacement.len]) |inst| try out.writer.print("    {s}\n", .{inst});
        for (replacement.bytes..3) |_| try out.writer.writeAll("    nop\n");
        copied = node.index + 1;
        result.folds += 1;
        result.bypassed_jumps += replacement.jumps;
    }
    for (graph.raw.items[copied..], copied..) |raw, i| {
        try out.writer.writeAll(raw);
        if (i + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    result.assembly = try out.toOwnedSlice();
    return result;
}

test "fixed-width return tails preserve literal flags widths and original anchors" {
    const a = std.testing.allocator;
    const text = "; zeropage_section_begin owner=function:f kind=code\nf:\n    jmp literal\n    jmp flag\n    jmp done\nliteral:\n    lda #1\n    jmp done\nflag:\n    sec\n    clc\ndone:\n    rts\n; zeropage_section_end owner=function:f kind=code\n";
    var graph = try layout.parseForSize(a, text);
    defer graph.deinit(a);
    const result = try rewriteProvedRegion(a, graph);
    defer a.free(result.assembly);
    try std.testing.expectEqual(@as(usize, 4), result.folds);
    try std.testing.expectEqual(@as(usize, 5), result.bypassed_jumps);
    try std.testing.expect(std.mem.indexOf(u8, result.assembly, "    lda #1\n    rts\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, result.assembly, "    sec\n    clc\n    rts\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, result.assembly, "    rts\n    nop\n    nop\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, result.assembly, "literal:\n    lda #1\n") != null);
    var after = try layout.parseForSize(a, result.assembly);
    defer after.deinit(a);
    try std.testing.expectEqual(graph.maxBytes(0, graph.nodes.items.len) orelse return error.BadWidth, after.maxBytes(0, after.nodes.items.len) orelse return error.BadWidth);
}

test "fixed-width return tails reject reads modes calls cycles oversized suffixes and source consumers" {
    const a = std.testing.allocator;
    for ([_][]const u8{ "    lda value\n    rts\n", "    sed\n    rts\n", "    jsr side\n    rts\n", "    lda #1\n    sec\n    rts\n", "    jmp target\n", "; zeropage_loop_capture source=f_value\n    rts\n", "    pha\n    rts\n", "    rti\n", "    lda #256\n    rts\n" }) |suffix| {
        const text = try std.fmt.allocPrint(a, "; zeropage_section_begin owner=function:f kind=code\nf:\n    jmp target\ntarget:\n{s}; zeropage_section_end owner=function:f kind=code\n", .{suffix});
        defer a.free(text);
        var graph = try layout.parseForSize(a, text);
        defer graph.deinit(a);
        const result = try rewriteProvedRegion(a, graph);
        defer a.free(result.assembly);
        try std.testing.expectEqual(@as(usize, 0), result.folds);
        try std.testing.expectEqualStrings(text, result.assembly);
    }
    try std.testing.expectError(error.UnprovenRegion, rewriteProvedRegion(a, .{}));
}

test "fixed-width return tails keep source function entry and all same-address aliases" {
    const a = std.testing.allocator;
    const text = "; zeropage_section_begin owner=function:f kind=code\nf:\nentry_alias:\n    lda #1\n    rts\n    jmp entry_alias\n    jmp f\n; zeropage_section_end owner=function:f kind=code\n";
    var graph = try layout.parseForSize(a, text);
    defer graph.deinit(a);
    const result = try rewriteProvedRegion(a, graph);
    defer a.free(result.assembly);
    try std.testing.expectEqual(@as(usize, 0), result.folds);
    try std.testing.expectEqualStrings(text, result.assembly);
}
