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

const Plan = struct { first: usize, ok: usize, required: u32 };

fn symbol(node: layout.Line, op: machine.Op, name: []const u8, offset: i32) bool {
    const inst = machine.Instruction.parse(node.text) orelse return false;
    return inst.op == op and inst.operand == .direct and inst.operand.direct.offset == offset and std.mem.eql(u8, inst.operand.direct.name, name);
}

fn literal(node: layout.Line, op: machine.Op) ?u32 {
    const inst = machine.Instruction.parse(node.text) orelse return null;
    if (inst.op != op or inst.operand != .immediate) return null;
    const value = machine.integer(inst.operand.immediate) orelse return null;
    return if (value <= 255) value else null;
}

fn match(graph: layout.Analysis, first: usize, domain: private.Domain) ?Plan {
    const nodes = graph.nodes.items;
    const ok_offset: usize = if (domain.end & 255 == 0) 13 else 14;
    const overflow_offset = ok_offset - 2;
    if (first + ok_offset >= nodes.len) return null;
    const part = nodes[first..][0 .. ok_offset + 1];
    if (!symbol(part[0], .lda, "zeropage_stack_sp", 0) or !std.mem.eql(u8, part[1].text, "clc") or
        !std.mem.eql(u8, part[3].text, "tax") or !symbol(part[4], .lda, "zeropage_stack_sp", 1)) return null;
    const low = literal(part[2], .adc) orelse return null;
    const high = literal(part[5], .adc) orelse return null;
    if (literal(part[6], .cmp) != domain.end >> 8 or literal(part[9], .cpx) != domain.end & 255) return null;
    const overflow = layout.label(part[overflow_offset].text) orelse return null;
    const ok = layout.label(part[ok_offset].text) orelse return null;
    const prefix = "zeropage_stack_guard_";
    if (ok.len < prefix.len + 4 or !std.mem.startsWith(u8, ok, prefix) or !std.mem.endsWith(u8, ok, "_ok")) return null;
    const stem = ok[0 .. ok.len - 2];
    for (ok[prefix.len .. ok.len - 3]) |digit| if (!std.ascii.isDigit(digit)) return null;
    if (overflow.len != stem.len + "overflow".len or !std.mem.startsWith(u8, overflow, stem) or !std.mem.endsWith(u8, overflow, "overflow")) return null;
    if (!symbol(part[7], .bcc, ok, 0) or !symbol(part[8], .bne, overflow, 0) or
        !symbol(part[10], .beq, ok, 0) or !symbol(part[overflow_offset + 1], .jmp, "zeropage_stack_overflow_trap", 0)) return null;
    // A nonzero low limit must admit both equality and lower low bytes.
    // Without this BCC the original packet can trap even though the sum fits.
    if (ok_offset == 14 and !symbol(part[11], .bcc, ok, 0)) return null;
    for (part) |node| if (node.zone != .code or node.scope != part[0].scope or node.runtime) return null;
    // The only entries into the removed interior are its own three branches.
    // The retained ok label may have unrelated incoming edges.
    for (nodes, 0..) |node, from| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (inst.op != .jsr and inst.op != .jmp and !layout.conditional(inst.op)) continue;
        if (inst.operand != .direct or inst.operand.direct.offset != 0) return null;
        const target = graph.target(inst.operand.direct.name) orelse return null;
        if (target <= first or target >= first + ok_offset) continue;
        if (target == first + overflow_offset and from == first + 8) continue;
        return null;
    }
    return .{ .first = first, .ok = first + ok_offset, .required = low | (high << 8) };
}

pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "zeropage_stack_guard_") == null) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    const domain = (try private.prove(a, program, graph.raw.items)) orelse return null;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    var functions = try loops.collectFunctions(a, graph.raw.items);
    defer functions.deinit(a);
    const certificate = (try pointers.prove(a, graph, &model, domain, functions.items)) orelse return null;
    defer certificate.deinit(a);
    if (!certificate.overflow_trap) return null;
    var plans: std.ArrayList(Plan) = .empty;
    defer plans.deinit(a);
    for (graph.nodes.items, 0..) |_, index| {
        const plan = match(graph, index, domain) orelse continue;
        const bounds = certificate.stack_pointer_bounds[graph.nodes.items[index].index];
        if (bounds != .known or bounds.known.minimum < domain.start or @as(u32, bounds.known.maximum) + plan.required > domain.end) continue;
        try plans.append(a, plan);
    }
    if (plans.items.len == 0 or !try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    var query = try cfg.OutputQuery.initWithLiteralIndex(a, assembly);
    defer query.deinit();
    for (plans.items) |plan| for (graph.nodes.items[plan.first..plan.ok]) |node| {
        if (machine.Instruction.parse(node.text) != null) query.markRemoved(node.index);
    };
    const removed = try a.alloc(bool, graph.raw.items.len);
    defer a.free(removed);
    @memset(removed, false);
    var changed = false;
    for (plans.items) |plan| {
        if (!try query.deadAfterLine(graph.nodes.items[plan.ok].index, machine.a | machine.x | machine.c | machine.nz | machine.v)) continue;
        for (graph.nodes.items[plan.first..plan.ok]) |node| if (machine.Instruction.parse(node.text) != null) {
            removed[node.index] = true;
        };
        changed = true;
    }
    if (!changed) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (graph.raw.items, 0..) |line, index| {
        if (removed[index]) continue;
        try out.writer.writeAll(line);
        if (index + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}
