const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const frames = @import("frame_layout.zig");
const pointers = @import("stack_pointer_proof.zig");
const recurrence = @import("loop_recurrence.zig");
const cfg = @import("cfg_dead_values.zig");
const private = @import("private_stack_memory.zig");
const tree = @import("fresh_call_tree.zig");
const Bits = tree.Bits;
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn singleton(b: pointers.PointerBounds) ?u16 {
    return if (b == .known and b.known.minimum == b.known.maximum) b.known.minimum else null;
}
/// Prove a complete acyclic stack-helper tree reads only freshly defined
/// source frame bytes and unconditionally replaces all bytes it might write.
/// The original last call tree remains, including its full software protocol.
pub fn prove(a: std.mem.Allocator, program: ast.Program, shape: recurrence.Shape, graph: layout.Analysis, query: *cfg.OutputQuery, model: storage.Model, proof: pointers.Certificate, offsets: []const ?u16, domain: private.Domain, entry_name: []const u8, params: []const u16) !bool {
    _ = model;
    var allowed = Bits.initEmpty();
    var functions: std.ArrayList(tree.Function) = .empty;
    for (shape.helpers[0..shape.helper_count]) |name| {
        const f = program.findFunction(name.?) orelse return false;
        const i = for (program.functions, 0..) |one, j| {
            if (same(one.name, name.?)) break j;
        } else return false;
        const offset = offsets[i] orelse return false;
        if (frames.effectivePolicy(program, name.?) != .stack) return false;
        const plan = try frames.planFunction(a, program, f, .stack);
        if (domain.start + offset + plan.byte_size > domain.end) return false;
        for (offset..offset + plan.byte_size) |bit| {
            if (allowed.isSet(bit)) return false;
            allowed.set(bit);
        }
        const ns = graph.nodes.items;
        const entry = graph.target(f.name) orelse return false;
        const fp = domain.start + offset;
        if (singleton(proof.frame_pointer_bounds[ns[entry].index]) != @as(u16, @intCast(fp)) or singleton(proof.stack_pointer_bounds[ns[entry].index]) != @as(u16, @intCast(fp + plan.byte_size))) return false;
        var end = entry + 1;
        while (end < ns.len and ns[end].scope == ns[entry].scope) : (end += 1) {}
        var required = Bits.initEmpty();
        for (plan.slots) |slot| if (slot.kind == .param) {
            for (0..slot.size) |j| required.set(@intCast(offset + slot.offset + j));
        };
        try functions.append(a, .{ .name = f.name, .first = entry, .end = end, .params = required });
    }
    var initial = Bits.initEmpty();
    for (params) |at| {
        if (at < domain.start or at >= domain.end) return false;
        initial.set(@intCast(at - domain.start));
    }
    const accesses = try a.alloc(?tree.Access, graph.nodes.items.len);
    @memset(accesses, null);
    for (graph.nodes.items, 0..) |node, i| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (inst.effects().memory == .none or inst.effects().memory == .stack) continue;
        if (inst.operand == .direct and inst.operand.direct.offset >= 0 and inst.operand.direct.offset < 2 and (same(inst.operand.direct.name, "zeropage_stack_sp") or same(inst.operand.direct.name, "zeropage_stack_fp"))) {
            accesses[i] = .control;
            continue;
        }
        const at: u16 = if (inst.operand == .address) inst.operand.address else singleton(proof.access_bounds[node.index]) orelse continue;
        if (at < domain.start or at >= domain.end) continue;
        const bit: usize = @intCast(at - domain.start);
        if (allowed.isSet(bit)) accesses[i] = .{ .byte = bit };
    }
    const entry = for (functions.items, 0..) |f, i| {
        if (same(f.name, entry_name)) break i;
    } else return false;
    var engine: tree.Engine = .{ .a = a, .graph = graph, .query = query, .functions = functions.items, .accesses = accesses };
    return try engine.analyze(entry, initial) != null;
}
