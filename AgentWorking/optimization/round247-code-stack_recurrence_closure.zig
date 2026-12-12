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
const Bits = std.StaticBitSet(4096);
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn singleton(b: pointers.PointerBounds) ?u16 {
    return if (b == .known and b.known.minimum == b.known.maximum) b.known.minimum else null;
}
const Result = struct { defined: Bits, written: Bits };
const Engine = struct {
    a: std.mem.Allocator,
    program: ast.Program,
    shape: recurrence.Shape,
    graph: layout.Analysis,
    query: *cfg.OutputQuery,
    model: storage.Model,
    proof: pointers.Certificate,
    offsets: []const ?u16,
    domain: private.Domain,
    allowed: Bits,
    steps: usize = 0,
    fn helper(self: *Engine, name: []const u8, initial: Bits, active: []const []const u8) anyerror!?Result {
        if (active.len >= 32) return null;
        for (active) |n| if (same(n, name)) return null;
        var found = false;
        for (self.shape.helpers[0..self.shape.helper_count]) |n| if (same(n.?, name)) {
            found = true;
        };
        if (!found) return null;
        const f = self.program.findFunction(name) orelse return null;
        const fi = for (self.program.functions, 0..) |one, i| {
            if (same(one.name, name)) break i;
        } else return null;
        if (frames.effectivePolicy(self.program, name) != .stack) return null;
        const offset = self.offsets[fi] orelse return null;
        const plan = try frames.planFunction(self.a, self.program, f, .stack);
        const fp = self.domain.start + offset;
        const entry = self.graph.target(name) orelse return null;
        const ns = self.graph.nodes.items;
        const scope = ns[entry].scope;
        if (singleton(self.proof.frame_pointer_bounds[ns[entry].index]) != @as(u16, @intCast(fp)) or singleton(self.proof.stack_pointer_bounds[ns[entry].index]) != @as(u16, @intCast(fp + plan.byte_size))) return null;
        for (plan.slots) |slot| if (slot.kind == .param) {
            for (0..slot.size) |j| if (!initial.isSet(@intCast(offset + slot.offset + j))) return null;
        };
        var end = entry + 1;
        while (end < ns.len and ns[end].scope == scope) : (end += 1) {}
        for (self.query.analysis.nodes.items[ns[entry].index .. ns[end - 1].index + 1]) |n| if (n.boundary) return null;
        // An interior label may only have a same-function direct control edge.
        // A separately callable interior entry would bypass must-definitions.
        for (ns[entry + 1 .. end]) |n| if (layout.label(n.text)) |label| {
            for (ns) |other| {
                if (other.index == n.index or !layout.tokenPresent(other.text, label)) continue;
                const op = machine.Instruction.parse(other.text) orelse return null;
                if (other.scope != scope or (op.op != .jmp and !layout.conditional(op.op)) or op.operand != .direct or op.operand.direct.offset != 0 or !same(op.operand.direct.name, label)) return null;
            }
        };
        const chain = try self.a.alloc([]const u8, active.len + 1);
        @memcpy(chain[0..active.len], active);
        chain[active.len] = name;
        const incoming = try self.a.alloc(?Bits, end - entry);
        @memset(incoming, null);
        incoming[0] = initial;
        var writes = Bits.initEmpty();
        var exit: ?Bits = null;
        for (entry..end) |i| {
            self.steps += 1;
            if (self.steps > 16384) return null;
            var defs = incoming[i - entry] orelse continue;
            const node = ns[i];
            if (layout.label(node.text) == null) {
                const inst = machine.Instruction.parse(node.text) orelse return null;
                if (inst.op == .rts) {
                    if (exit) |*old| old.setIntersection(defs) else exit = defs;
                    continue;
                }
                if (inst.op == .jsr) {
                    if (inst.operand != .direct or inst.operand.direct.offset != 0) return null;
                    const child = try self.helper(inst.operand.direct.name, defs, chain) orelse return null;
                    defs = child.defined;
                    writes.setUnion(child.written);
                } else if (inst.op == .jmp or layout.conditional(inst.op)) {
                    if (inst.operand != .direct or inst.operand.direct.offset != 0) return null;
                    const to = self.graph.target(inst.operand.direct.name) orelse return null;
                    if (to <= i or to >= end) return null;
                    if (incoming[to - entry]) |*old| old.setIntersection(defs) else incoming[to - entry] = defs;
                    if (inst.op == .jmp) continue;
                } else {
                    const effect = inst.effects();
                    if (effect.barrier or effect.memory == .stack or (effect.reads | effect.writes) & machine.sp != 0 or effect.writes & (machine.d | machine.i) != 0) return null;
                    if (effect.memory != .none) {
                        // Control bytes may be written by the original complete
                        // call protocol. No read of inherited control is admitted.
                        const control = inst.operand == .direct and inst.operand.direct.offset >= 0 and inst.operand.direct.offset < 2 and (same(inst.operand.direct.name, "zeropage_stack_sp") or same(inst.operand.direct.name, "zeropage_stack_fp"));
                        if (control) {
                            if (effect.memory != .write or (inst.op != .sta and inst.op != .stx and inst.op != .sty)) return null;
                        } else {
                            const at: u16 = if (inst.operand == .address) inst.operand.address else singleton(self.proof.access_bounds[node.index]) orelse return null;
                            if (at < self.domain.start or at >= self.domain.end) return null;
                            const bit: usize = @intCast(at - self.domain.start);
                            if (!self.allowed.isSet(bit)) return null;
                            if ((effect.memory == .read or effect.memory == .read_write) and !defs.isSet(bit)) return null;
                            if (effect.memory == .write or effect.memory == .read_write) {
                                defs.set(bit);
                                writes.set(bit);
                            }
                        }
                    }
                }
            }
            if (i + 1 == end) return null;
            if (incoming[i + 1 - entry]) |*old| old.setIntersection(defs) else incoming[i + 1 - entry] = defs;
        }
        const defined = exit orelse return null;
        // Every possibly written byte must be overwritten on EVERY return.
        // Otherwise removed iterations could leave a visible final local value.
        var missing = writes;
        missing.setIntersection(defined.complement());
        if (missing.count() != 0) return null;
        return .{ .defined = defined, .written = writes };
    }
};

/// Prove a complete acyclic stack-helper tree reads only freshly defined
/// source frame bytes and unconditionally replaces all bytes it might write.
/// The original last call tree remains, including its full software protocol.
pub fn prove(a: std.mem.Allocator, program: ast.Program, shape: recurrence.Shape, graph: layout.Analysis, query: *cfg.OutputQuery, model: storage.Model, proof: pointers.Certificate, offsets: []const ?u16, domain: private.Domain, entry_name: []const u8, params: []const u16) !bool {
    var allowed = Bits.initEmpty();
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
    }
    var initial = Bits.initEmpty();
    for (params) |at| {
        if (at < domain.start or at >= domain.end) return false;
        initial.set(@intCast(at - domain.start));
    }
    var engine: Engine = .{ .a = a, .program = program, .shape = shape, .graph = graph, .query = query, .model = model, .proof = proof, .offsets = offsets, .domain = domain, .allowed = allowed };
    return try engine.helper(entry_name, initial, &.{}) != null;
}
