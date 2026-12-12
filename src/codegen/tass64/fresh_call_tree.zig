const std = @import("std");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const cfg = @import("cfg_dead_values.zig");
pub const Bits = std.StaticBitSet(4096);
pub const Access = union(enum) { byte: usize, control };
pub const Function = struct { name: []const u8, first: usize, end: usize, params: Bits, callable: bool = true, must_call: ?[]const u8 = null };
pub const Result = struct { defined: Bits, written: Bits };
const Flow = struct { defined: Bits, depth: u8, called: bool = false };
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn meet(slot: *?Flow, value: Flow) bool {
    if (slot.*) |*old| {
        if (old.depth != value.depth) return false;
        old.defined.setIntersection(value.defined);
        old.called = old.called and value.called;
    } else slot.* = value;
    return true;
}
/// Callers provide exact source/native storage identities, complete typed
/// parameters and a closed list of real call entries. This core supplies
/// all-path freshness, final-write and balanced-spill proofs, not ABI admission.
pub const Engine = struct {
    a: std.mem.Allocator,
    graph: layout.Analysis,
    query: *cfg.OutputQuery,
    functions: []const Function,
    accesses: []const ?Access,
    allow_spills: bool = false,
    steps: usize = 0,
    pub fn analyze(self: *Engine, fi: usize, initial: Bits) !?Result {
        return self.window(fi, initial, &.{});
    }
    fn window(self: *Engine, fi: usize, initial: Bits, active: []const usize) anyerror!?Result {
        if (active.len >= 32) return null;
        for (active) |i| if (i == fi) return null;
        const f = self.functions[fi];
        const ns = self.graph.nodes.items;
        const first = f.first;
        const end = f.end;
        if (first >= end or end > ns.len) return null;
        var missing = f.params;
        missing.setIntersection(initial.complement());
        if (missing.count() != 0) return null;
        const scope = ns[first].scope;
        for (self.query.analysis.nodes.items[ns[first].index .. ns[end - 1].index + 1]) |n| if (n.boundary) return null;
        for (ns[first + 1 .. end]) |n| if (layout.label(n.text)) |label| {
            for (ns) |other| {
                if (other.index == n.index or !layout.tokenPresent(other.text, label)) continue;
                const op = machine.Instruction.parse(other.text) orelse return null;
                if (other.scope != scope or (op.op != .jmp and !layout.conditional(op.op)) or op.operand != .direct or op.operand.direct.offset != 0 or !same(op.operand.direct.name, label)) return null;
            }
        };
        const chain = try self.a.alloc(usize, active.len + 1);
        @memcpy(chain[0..active.len], active);
        chain[active.len] = fi;
        const incoming = try self.a.alloc(?Flow, end - first);
        @memset(incoming, null);
        incoming[0] = .{ .defined = initial, .depth = 0 };
        var writes = Bits.initEmpty();
        var exit: ?Flow = null;
        for (first..end) |i| {
            self.steps += 1;
            if (self.steps > 16384) return null;
            var flow = incoming[i - first] orelse continue;
            const node = ns[i];
            if (layout.label(node.text) == null) {
                const inst = machine.Instruction.parse(node.text) orelse return null;
                if (inst.op == .rts) {
                    if (f.must_call != null and !flow.called) return null;
                    if (!f.callable or flow.depth != 0 or !meet(&exit, flow)) return null;
                    continue;
                }
                if (inst.op == .jsr) {
                    if (inst.operand != .direct or inst.operand.direct.offset != 0) return null;
                    const child = for (self.functions, 0..) |one, j| {
                        if (one.callable and same(one.name, inst.operand.direct.name)) break j;
                    } else return null;
                    if (self.graph.target(inst.operand.direct.name) != self.functions[child].first) return null;
                    const result = try self.window(child, flow.defined, chain) orelse return null;
                    if (f.must_call) |name| if (same(name, self.functions[child].name)) {
                        flow.called = true;
                    };
                    flow.defined = result.defined;
                    writes.setUnion(result.written);
                } else if (inst.op == .jmp or layout.conditional(inst.op)) {
                    if (inst.operand != .direct or inst.operand.direct.offset != 0) return null;
                    const to = self.graph.target(inst.operand.direct.name) orelse return null;
                    if (to <= i or to >= end or !meet(&incoming[to - first], flow)) return null;
                    if (inst.op == .jmp) continue;
                } else if (self.allow_spills and (inst.op == .pha or inst.op == .pla)) {
                    if (inst.operand != .none) return null;
                    if (inst.op == .pha) {
                        if (flow.depth >= 16) return null;
                        flow.depth += 1;
                    } else {
                        if (flow.depth == 0) return null;
                        flow.depth -= 1;
                    }
                } else {
                    const effect = inst.effects();
                    if (effect.barrier or effect.memory == .stack or (effect.reads | effect.writes) & machine.sp != 0 or effect.writes & (machine.d | machine.i) != 0) return null;
                    if (effect.memory != .none) switch (self.accesses[i] orelse return null) {
                        .control => {
                            if (effect.memory != .write or (inst.op != .sta and inst.op != .stx and inst.op != .sty)) return null;
                        },
                        .byte => |bit| {
                            if ((effect.memory == .read or effect.memory == .read_write) and !flow.defined.isSet(bit)) return null;
                            if (effect.memory == .write or effect.memory == .read_write) {
                                flow.defined.set(bit);
                                writes.set(bit);
                            }
                        },
                    };
                }
            }
            if (i + 1 == end) {
                if (f.must_call != null and !flow.called) return null;
                if (f.callable or flow.depth != 0 or !meet(&exit, flow)) return null;
            } else if (!meet(&incoming[i + 1 - first], flow)) return null;
        }
        const defined = (exit orelse return null).defined;
        missing = writes;
        missing.setIntersection(defined.complement());
        if (missing.count() != 0) return null;
        return .{ .defined = defined, .written = writes };
    }
};
