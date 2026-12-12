const std = @import("std");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");

pub const Facts = struct {
    reachable: bool = false,
    known: u16 = 0,
    value: u16 = 0,

    pub fn is(self: Facts, mask: u16, expected_set: bool) bool {
        return self.reachable and self.known & mask == mask and self.value & mask == (if (expected_set) mask else @as(u16, 0));
    }

    /// Only remove an exact flag definition, never a flag read or mode change.
    /// All raw CPU outputs already have the instruction's exact result.
    pub fn redundant(self: Facts, inst: machine.Instruction) bool {
        if (inst.operand != .none) return false;
        return switch (inst.op) {
            .clc => self.is(machine.c, false),
            .sec => self.is(machine.c, true),
            .clv => self.is(machine.v, false),
            else => false,
        };
    }

    fn set(self: Facts, mask: u16, value: u16) Facts {
        return .{ .reachable = self.reachable, .known = self.known | mask, .value = (self.value & ~mask) | (value & mask) };
    }
};
pub const Analysis = struct {
    before: []Facts,
    pub fn deinit(self: Analysis, a: std.mem.Allocator) void {
        a.free(self.before);
    }
};
const Edge = struct { mask: u16, taken: bool };
fn branch(op: machine.Op) ?Edge {
    return switch (op) {
        .bcc => .{ .mask = machine.c, .taken = false },
        .bcs => .{ .mask = machine.c, .taken = true },
        .beq => .{ .mask = machine.z, .taken = true },
        .bne => .{ .mask = machine.z, .taken = false },
        .bmi => .{ .mask = machine.n, .taken = true },
        .bpl => .{ .mask = machine.n, .taken = false },
        .bvc => .{ .mask = machine.v, .taken = false },
        .bvs => .{ .mask = machine.v, .taken = true },
        else => null,
    };
}
fn transfer(facts: Facts, inst: machine.Instruction) Facts {
    const effects = inst.effects();
    var out = if (effects.barrier) Facts{ .reachable = true } else Facts{ .reachable = true, .known = facts.known & ~effects.writes, .value = facts.value & ~effects.writes };
    switch (inst.op) {
        .clc => out = out.set(machine.c, 0),
        .sec => out = out.set(machine.c, machine.c),
        .clv => out = out.set(machine.v, 0),
        .cld => out = out.set(machine.d, 0),
        .sed => out = out.set(machine.d, machine.d),
        .cli => out = out.set(machine.i, 0),
        .sei => out = out.set(machine.i, machine.i),
        .lsr => out = out.set(machine.n, 0),
        .lda, .ldx, .ldy => if (inst.operand == .immediate) {
            if (machine.integer(inst.operand.immediate)) |value| if (value <= 255) {
                out = out.set(machine.nz, (if (value == 0) machine.z else @as(u16, 0)) | (if (value & 128 != 0) machine.n else @as(u16, 0)));
            };
        },
        .cmp, .cpx, .cpy => if (inst.operand == .immediate and (machine.integer(inst.operand.immediate) orelse 256) == 0) {
            out = out.set(machine.c, machine.c);
        },
        .@"and", .ora => if (inst.operand == .immediate) {
            const value = machine.integer(inst.operand.immediate) orelse return out;
            if (inst.op == .@"and" and value == 0) out = out.set(machine.nz, machine.z);
            if (inst.op == .ora and value == 255) out = out.set(machine.nz, machine.n);
        },
        else => {},
    }
    return out;
}
fn merge(a: std.mem.Allocator, states: []Facts, queue: *std.ArrayList(usize), at: usize, facts: Facts) !void {
    const old = states[at];
    const known = if (old.reachable) old.known & facts.known & ~(old.value ^ facts.value) else facts.known;
    const value = facts.value & known;
    if (!old.reachable or old.known != known or old.value != value) {
        states[at] = .{ .reachable = true, .known = known, .value = value };
        try queue.append(a, at);
    }
}

/// Forward must-facts, with independent unknown entry state at every code
/// section and every actual internal JSR/cross-section target. Meet only facts
/// shared by all reachable predecessors; refine both conditional edges. Calls,
/// status restores and unknown effects kill knowledge. No return/call summary,
/// D-clear ABI assumption or liveness exemption is introduced.
///
/// The consumer must independently bind the region's complete real entries,
/// named external calls, source/interface/address observations and layout.
/// This analysis grants no permission to rewrite code or assume byte bounds.
pub fn analyze(a: std.mem.Allocator, graph: layout.Analysis) !?Analysis {
    if (!graph.complete) return null;
    const nodes = graph.nodes.items;
    const states = try a.alloc(Facts, nodes.len);
    errdefer a.free(states);
    @memset(states, .{});
    var queue: std.ArrayList(usize) = .empty;
    defer queue.deinit(a);
    var scope: usize = 0;
    for (nodes, 0..) |node, at| {
        if (node.zone != .code or node.scope == 0) continue;
        if (node.scope != scope) {
            try merge(a, states, &queue, at, .{ .reachable = true });
            scope = node.scope;
        }
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (inst.op != .jmp and inst.op != .jsr and branch(inst.op) == null) continue;
        // Reject noncanonical/ambiguous control. Ordinary named external JSRs
        // are opaque barriers; caller admission must bind their real effects.
        if (inst.operand != .direct or inst.operand.direct.offset != 0) {
            a.free(states);
            return null;
        }
        const target = graph.target(inst.operand.direct.name);
        if (inst.op != .jsr and target == null) {
            a.free(states);
            return null;
        }
        if (target) |to| {
            if (nodes[to].zone != .code) {
                a.free(states);
                return null;
            }
            if (inst.op == .jsr or nodes[to].scope != node.scope) try merge(a, states, &queue, to, .{ .reachable = true });
        }
    }
    var cursor: usize = 0;
    while (cursor < queue.items.len) : (cursor += 1) {
        const at = queue.items[cursor];
        const node = nodes[at];
        var facts = states[at];
        if (layout.label(node.text) == null) {
            const inst = machine.Instruction.parse(node.text) orelse {
                facts = .{ .reachable = true };
                if (at + 1 < nodes.len and nodes[at + 1].scope == node.scope) try merge(a, states, &queue, at + 1, facts);
                continue;
            };
            if (inst.op == .rts or inst.op == .rti or inst.op == .brk) continue;
            if (inst.op == .jmp) {
                const to = graph.target(inst.operand.direct.name).?;
                if (nodes[to].scope == node.scope) try merge(a, states, &queue, to, facts);
                continue;
            }
            if (branch(inst.op)) |edge| {
                const to = graph.target(inst.operand.direct.name).?;
                if (!facts.is(edge.mask, !edge.taken) and nodes[to].scope == node.scope)
                    try merge(a, states, &queue, to, facts.set(edge.mask, if (edge.taken) edge.mask else 0));
                if (facts.is(edge.mask, edge.taken)) continue;
                facts = facts.set(edge.mask, if (edge.taken) 0 else edge.mask);
            } else facts = transfer(facts, inst);
        }
        if (at + 1 < nodes.len and nodes[at + 1].zone == .code and nodes[at + 1].scope == node.scope)
            try merge(a, states, &queue, at + 1, facts);
    }
    return .{ .before = states };
}
