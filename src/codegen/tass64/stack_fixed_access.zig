const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const loops = @import("loop_invariants.zig");
const private = @import("private_stack_memory.zig");
const pointers = @import("stack_pointer_proof.zig");
const image = @import("unreachable_code.zig");
const cfg = @import("cfg_dead_values.zig");

const Block = struct { first: usize, end: usize, active: bool = false };

fn absoluteAllowed(op: machine.Op) bool {
    return switch (op) {
        .lda, .sta, .adc, .sbc, .@"and", .ora, .eor, .cmp => true,
        else => false,
    };
}

fn ySetup(inst: machine.Instruction) ?i32 {
    if (inst.op == .ldy and inst.operand == .immediate) {
        const value = machine.integer(inst.operand.immediate) orelse return null;
        return if (value <= 255) 2 else null;
    }
    return if ((inst.op == .iny or inst.op == .dey) and inst.operand == .none) 1 else null;
}

fn render(a: std.mem.Allocator, graph: layout.Analysis, blocks: []const Block, owners: []const ?usize, addresses: []const ?u16, removed: ?[]const bool) ![]u8 {
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (graph.raw.items, 0..) |line, raw| {
        if (removed) |drop| if (drop[raw]) continue;
        const enabled = if (owners[raw]) |owner| blocks[owner].active else false;
        if (enabled and addresses[raw] != null) {
            const inst = machine.Instruction.parse(std.mem.trim(u8, line, " \t\r")).?;
            try out.writer.print("    {s} ${x:0>4}", .{ @tagName(inst.op), addresses[raw].? });
        } else try out.writer.writeAll(line);
        if (raw + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "(zeropage_stack_") == null) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    const domain = (try private.prove(a, program, graph.raw.items)) orelse return null;
    if (!try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    var functions = try loops.collectFunctions(a, graph.raw.items);
    defer functions.deinit(a);
    const certificate = (try pointers.prove(a, graph, &model, domain, functions.items)) orelse return null;
    defer certificate.deinit(a);
    const addresses = try a.alloc(?u16, graph.raw.items.len);
    defer a.free(addresses);
    @memset(addresses, null);
    const owners = try a.alloc(?usize, graph.raw.items.len);
    defer a.free(owners);
    @memset(owners, null);
    var blocks: std.ArrayList(Block) = .empty;
    defer blocks.deinit(a);
    var start: ?usize = null;
    for (graph.nodes.items, 0..) |node, index| {
        if (start != null and (node.zone != .code or layout.label(node.text) != null or node.scope != graph.nodes.items[start.?].scope)) {
            try blocks.append(a, .{ .first = start.?, .end = index });
            start = null;
        }
        if (node.zone != .code or layout.label(node.text) != null) continue;
        if (start == null) start = index;
        const inst = machine.Instruction.parse(node.text) orelse return null;
        if (inst.effects().barrier) {
            try blocks.append(a, .{ .first = start.?, .end = index + 1 });
            start = null;
        }
    }
    if (start) |first| try blocks.append(a, .{ .first = first, .end = graph.nodes.items.len });
    var candidates: usize = 0;
    for (blocks.items, 0..) |*block, owner| {
        for (graph.nodes.items[block.first..block.end]) |node| {
            owners[node.index] = owner;
            const inst = machine.Instruction.parse(node.text).?;
            const bound = certificate.access_bounds[node.index];
            if (node.runtime or inst.operand != .indirect or !absoluteAllowed(inst.op) or !certificate.accesses[node.index] or bound != .known or bound.known.minimum != bound.known.maximum) continue;
            addresses[node.index] = bound.known.minimum;
            block.active = true;
            candidates += 1;
        }
    }
    if (candidates == 0) return null;
    const removed = try a.alloc(bool, graph.raw.items.len);
    defer a.free(removed);
    // Rejecting a block restores indirect Y reads. Rebuild demand proofs after
    // each round of block rejection; never reuse an obsolete removed-set proof.
    while (true) {
        const intermediate = try render(a, graph, blocks.items, owners, addresses, null);
        defer a.free(intermediate);
        var query = try cfg.OutputQuery.initWithLiteralIndex(a, intermediate);
        defer query.deinit();
        @memset(removed, false);
        for (blocks.items) |block| {
            if (!block.active) continue;
            for (graph.nodes.items[block.first..block.end]) |node| {
                if (ySetup(machine.Instruction.parse(node.text).?) == null) continue;
                removed[node.index] = true;
                query.markRemoved(node.index);
            }
        }
        // INY/DEY read Y. Restoring one can make an earlier load necessary,
        // unlike restoring a pure load. Iterate until all remaining deletions
        // are proved against the same final instruction set.
        var restored = true;
        while (restored) {
            restored = false;
            // Restore later demanded definitions first. They can kill an
            // earlier candidate's outputs without exposing that candidate.
            var index = graph.nodes.items.len;
            while (index != 0) {
                index -= 1;
                const node = graph.nodes.items[index];
                if (!removed[node.index]) continue;
                if (try query.deadAfterLine(node.index, machine.y | machine.nz)) continue;
                removed[node.index] = false;
                query.restoreLine(node.index);
                restored = true;
            }
        }
        var rejected = false;
        var active = false;
        for (blocks.items) |*block| {
            if (!block.active) continue;
            var delta: i32 = 0;
            for (graph.nodes.items[block.first..block.end]) |node| {
                if (addresses[node.index] != null) delta += 1; // 2-byte (zp),Y -> 3-byte absolute.
                if (removed[node.index]) delta -= ySetup(machine.Instruction.parse(node.text).?).?;
            }
            if (delta > 0) {
                block.active = false;
                rejected = true;
            } else active = true;
        }
        if (!active) return null;
        if (rejected) continue;
        // All spans between labels/control boundaries are non-growing.
        return try render(a, graph, blocks.items, owners, addresses, removed);
    }
}
