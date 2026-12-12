const std = @import("std");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const physical = @import("leaf_region_layout.zig");
const byte_values = @import("byte_values.zig");
const Values = byte_values.Values;

pub const Range = struct {
    lo: u8 = 0,
    hi: u8 = 255,
};
pub const Registers = [3]Range; // A, X, Y
pub const Function = struct { name: []const u8, graph: layout.Analysis };
pub const Analysis = struct {
    before: []?Registers,
    steps: usize,
    pub fn deinit(self: *Analysis, a: std.mem.Allocator) void {
        a.free(self.before);
        self.* = undefined;
    }
};
const Compare = struct { reg: usize, byte: u8, memory: ?usize };
const State = struct {
    regs: [3]Values = @splat(.{}),
    origin: [3]?usize = @splat(null),
    compare: ?Compare = null,
    memory: []Values,
    fn copy(self: State, a: std.mem.Allocator) !State {
        var result = self;
        result.memory = try a.dupe(Values, self.memory);
        return result;
    }
};
const Writes = struct { all: bool = false, cells: std.ArrayList(storage.Location) = .empty };
const Query = struct {
    a: std.mem.Allocator,
    model: storage.Model,
    bounds: physical.Bounds,
    functions: []const Function,
    cells: std.ArrayList(storage.Location) = .empty,
    memo: std.StringHashMap(Writes),
    active: std.ArrayList([]const u8) = .empty,
    budget: usize = 20000,
    fn ordinary(self: Query, ref: machine.Symbol) ?storage.Location {
        const loc = self.model.resolveObject(ref, 1) orelse return null;
        const f = self.model.frames.items[loc.frame];
        const span = self.bounds.frames[loc.frame] orelse return null;
        if (!f.valid or !f.ordinary_ram or span.first < 0x200 or span.end >= 0x8000) return null;
        return loc;
    }
    fn cell(self: Query, inst: machine.Instruction) ?usize {
        if (inst.operand != .direct) return null;
        const loc = self.ordinary(inst.operand.direct) orelse return null;
        for (self.cells.items, 0..) |one, i| if (std.meta.eql(one, loc)) return i;
        return null;
    }
    fn directEncoding(self: Query, inst: machine.Instruction, text: []const u8) bool {
        if (inst.operand != .direct or self.ordinary(inst.operand.direct) == null) return true;
        const ref = inst.operand.direct;
        var buf: [512]u8 = undefined;
        const expected = if (ref.offset == 0) ref.name else std.fmt.bufPrint(&buf, "{s}{s}{d}", .{ ref.name, if (ref.offset < 0) "" else "+", ref.offset }) catch return false;
        const split = std.mem.indexOfAny(u8, text, " \t") orelse return false;
        var actual = std.mem.trim(u8, text[split..], " \t");
        if (std.mem.startsWith(u8, actual, "@w ")) actual = actual[3..];
        return std.mem.eql(u8, actual, expected);
    }
    fn writes(self: *Query, name: []const u8) anyerror!Writes {
        if (self.memo.get(name)) |known| return known;
        if (self.active.items.len >= 32) return .{ .all = true };
        for (self.active.items) |n| if (std.mem.eql(u8, n, name)) return .{ .all = true };
        var found: ?Function = null;
        for (self.functions) |one| if (std.mem.eql(u8, one.name, name)) {
            if (found != null) return .{ .all = true };
            found = one;
        };
        const f = found orelse return .{ .all = true };
        if (!f.graph.complete or f.graph.nodes.items.len == 0) return .{ .all = true };
        try self.active.append(self.a, name);
        defer _ = self.active.pop();
        var result: Writes = .{};
        for (f.graph.nodes.items) |node| {
            if (node.zone != .code or node.scope == 0 or node.scope != f.graph.nodes.items[0].scope) return .{ .all = true };
            if (self.budget == 0) return .{ .all = true };
            self.budget -= 1;
            if (layout.label(node.text) != null) continue;
            const inst = machine.Instruction.parse(node.text) orelse return .{ .all = true };
            if (!self.directEncoding(inst, node.text)) return .{ .all = true };
            if (inst.op == .jsr or inst.op == .jmp or layout.conditional(inst.op)) {
                if (inst.operand != .direct or inst.operand.direct.offset != 0) return .{ .all = true };
                const split = std.mem.indexOfAny(u8, node.text, " \t") orelse return .{ .all = true };
                if (!std.mem.eql(u8, std.mem.trim(u8, node.text[split..], " \t"), inst.operand.direct.name)) return .{ .all = true };
            }
            if (inst.op == .jsr) {
                if (inst.operand != .direct or inst.operand.direct.offset != 0) return .{ .all = true };
                const child = try self.writes(inst.operand.direct.name);
                if (child.all) return child;
                try result.cells.appendSlice(self.a, child.cells.items);
                continue;
            }
            if (inst.op == .rts) {
                if (!std.mem.eql(u8, node.text, "rts")) return .{ .all = true };
                continue;
            }
            if (inst.op == .jmp or layout.conditional(inst.op)) {
                if (inst.operand != .direct or inst.operand.direct.offset != 0 or f.graph.target(inst.operand.direct.name) == null) return .{ .all = true };
                continue;
            }
            const effect = inst.effects();
            if (effect.barrier or effect.writes & (machine.d | machine.i | machine.sp) != 0) return .{ .all = true };
            if (effect.memory == .write or effect.memory == .read_write) {
                if (inst.operand != .direct) return .{ .all = true };
                try result.cells.append(self.a, self.ordinary(inst.operand.direct) orelse return .{ .all = true });
            } else if (effect.memory == .stack and inst.op != .pha and inst.op != .pla and inst.op != .php) return .{ .all = true };
        }
        try self.memo.put(name, result);
        return result;
    }
    fn forgetCell(self: Query, state: *State, i: usize) void {
        _ = self;
        state.memory[i] = .{};
        for (&state.origin) |*origin| if (origin.* == i) {
            origin.* = null;
        };
        if (state.compare) |*cmp| if (cmp.memory == i) {
            cmp.memory = null;
        };
    }
    fn forgetMemory(self: Query, state: *State) void {
        for (state.memory, 0..) |_, i| self.forgetCell(state, i);
    }
    fn clobber(self: *Query, state: *State, name: ?[]const u8) !void {
        state.regs = @splat(.{});
        state.origin = @splat(null);
        state.compare = null;
        const changed = if (name) |n| try self.writes(n) else Writes{ .all = true };
        if (changed.all) return self.forgetMemory(state);
        for (changed.cells.items) |loc| for (self.cells.items, 0..) |one, i| {
            if (!self.model.disjoint(loc, 1, one, 1)) self.forgetCell(state, i);
        };
    }
    fn transfer(self: *Query, state: *State, inst: machine.Instruction) !void {
        if (inst.op == .jsr) return self.clobber(state, if (inst.operand == .direct and inst.operand.direct.offset == 0) inst.operand.direct.name else null);
        const effect = inst.effects();
        const cmp_reg: ?usize = switch (inst.op) {
            .cmp => 0,
            .cpx => 1,
            .cpy => 2,
            else => null,
        };
        if (cmp_reg) |reg| {
            const value = if (inst.operand == .immediate) machine.integer(inst.operand.immediate) else null;
            state.compare = if (value != null and value.? <= 255) .{ .reg = reg, .byte = @intCast(value.?), .memory = state.origin[reg] } else null;
            return;
        }
        if (effect.barrier) {
            try self.clobber(state, null);
            return;
        }
        if (effect.writes & (machine.c | machine.nz) != 0) state.compare = null;
        if (effect.memory == .write or effect.memory == .read_write) {
            if (self.cell(inst)) |i| {
                const old = state.memory[i];
                for (self.cells.items, 0..) |one, other| if (!self.model.disjoint(one, 1, self.cells.items[i], 1)) {
                    self.forgetCell(state, other);
                };
                const reg: ?usize = switch (inst.op) {
                    .sta => 0,
                    .stx => 1,
                    .sty => 2,
                    else => null,
                };
                if (reg) |r| {
                    state.memory[i] = state.regs[r];
                    state.origin[r] = i;
                } else if (inst.op == .inc or inst.op == .dec or inst.op == .asl or inst.op == .lsr) {
                    state.memory[i] = old.map(switch (inst.op) {
                        .inc => .increment,
                        .dec => .decrement,
                        .asl => .shift_left,
                        .lsr => .shift_right,
                        else => unreachable,
                    }, 0);
                }
            } else self.forgetMemory(state);
        }
        // Real native induction wraps at 256. The joint byte domain retains
        // sound interval/bit facts, including across exact wrap boundaries.
        // The result no longer denotes a previously loaded memory cell.
        if (inst.op == .inx or inst.op == .iny or inst.op == .dex or inst.op == .dey) {
            const reg: usize = if (inst.op == .inx or inst.op == .dex) 1 else 2;
            const old = state.regs[reg];
            const up = inst.op == .inx or inst.op == .iny;
            state.regs[reg] = old.map(if (up) .increment else .decrement, 0);
            state.origin[reg] = null;
            return;
        }
        if (inst.op == .@"and" or inst.op == .ora or inst.op == .eor) {
            const literal = if (inst.operand == .immediate) machine.integer(inst.operand.immediate) else null;
            if (literal != null and literal.? <= 255) {
                state.regs[0] = state.regs[0].map(switch (inst.op) {
                    .@"and" => .bit_and,
                    .ora => .bit_or,
                    .eor => .bit_xor,
                    else => unreachable,
                }, @intCast(literal.?));
                state.origin[0] = null;
                return;
            }
        }
        if ((inst.op == .asl or inst.op == .lsr) and inst.operand == .none) {
            state.regs[0] = state.regs[0].map(if (inst.op == .asl) .shift_left else .shift_right, 0);
            state.origin[0] = null;
            return;
        }
        const dest: ?usize = switch (inst.op) {
            .lda, .txa, .tya, .pla => 0,
            .ldx, .tax, .tsx => 1,
            .ldy, .tay => 2,
            else => null,
        };
        if (dest) |reg| {
            if (state.compare) |cmp| if (cmp.reg == reg) {
                state.compare = null;
            };
            const from: ?usize = switch (inst.op) {
                .tax, .tay => 0,
                .txa => 1,
                .tya => 2,
                else => null,
            };
            if (from) |source| {
                state.regs[reg] = state.regs[source];
                state.origin[reg] = state.origin[source];
            } else if (inst.op != .pla and inst.op != .tsx and inst.operand == .immediate and (machine.integer(inst.operand.immediate) orelse 256) <= 255) {
                state.regs[reg] = Values.literal(@intCast(machine.integer(inst.operand.immediate).?));
                state.origin[reg] = null;
            } else if ((inst.op == .lda or inst.op == .ldx or inst.op == .ldy) and self.cell(inst) != null) {
                const i = self.cell(inst).?;
                state.regs[reg] = state.memory[i];
                state.origin[reg] = i;
            } else {
                state.regs[reg] = .{};
                state.origin[reg] = null;
            }
        } else {
            for ([_]u16{ machine.a, machine.x, machine.y }, 0..) |mask, i| if (effect.writes & mask != 0) {
                state.regs[i] = .{};
                state.origin[i] = null;
                if (state.compare) |cmp| if (cmp.reg == i) {
                    state.compare = null;
                };
            };
        }
    }
};
fn merge(a: std.mem.Allocator, at: *?State, incoming: State) !bool {
    if (at.* == null) {
        at.* = try incoming.copy(a);
        return true;
    }
    var changed = false;
    const state = &at.*.?;
    for (&state.regs, incoming.regs, &state.origin, incoming.origin) |*range, other, *origin, other_origin| {
        const joined = range.join(other);
        if (!std.meta.eql(range.*, joined)) {
            range.* = joined;
            changed = true;
        }
        if (origin.* != other_origin and origin.* != null) {
            origin.* = null;
            changed = true;
        }
    }
    for (state.memory, incoming.memory) |*range, other| {
        const joined = range.join(other);
        if (!std.meta.eql(range.*, joined)) {
            range.* = joined;
            changed = true;
        }
    }
    if (!std.meta.eql(state.compare, incoming.compare) and state.compare != null) {
        state.compare = null;
        changed = true;
    }
    return changed;
}
fn constrain(state: *State, op: machine.Op, taken: bool) bool {
    const cmp = state.compare orelse return true;
    const relation: Values.Relation = switch (op) {
        .bcc, .bcs => if ((op == .bcc) == taken) .less else .at_least,
        .beq, .bne => if ((op == .beq) == taken) .equal else .unequal,
        else => return true,
    };
    const bounded = state.regs[cmp.reg].filter(relation, cmp.byte) orelse return false;
    state.regs[cmp.reg] = bounded;
    if (cmp.memory) |i| state.memory[i] = bounded;
    return true;
}

/// Finite forward native facts, not source/type/alias/IRQ admission. The caller
/// must certify original controls and exclusive ordinary RAM ownership. Entry
/// registers/memory are unknown. Calls kill registers and every possibly
/// written cell; indirect/unknown writes kill all cells. Only actual CMP/CPX/
/// CPY branches refine values, never an array's declared length. Incomplete or
/// over-budget analysis declines rather than returning partial narrow facts.
pub fn analyze(allocator: std.mem.Allocator, model: storage.Model, bounds: physical.Bounds, functions: []const Function, graph: layout.Analysis) !?Analysis {
    if (!graph.complete or graph.nodes.items.len == 0 or graph.nodes.items.len > 4096) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var q = Query{ .a = a, .model = model, .bounds = bounds, .functions = functions, .memo = .init(a) };
    const ns = graph.nodes.items;
    for (ns) |node| {
        if (node.zone != .code or node.scope != ns[0].scope or node.scope == 0) return null;
        const inst = machine.Instruction.parse(node.text) orelse {
            if (layout.label(node.text) == null) return null;
            continue;
        };
        if (!q.directEncoding(inst, node.text) or inst.op == .brk or inst.op == .rti or (inst.op == .rts and !std.mem.eql(u8, node.text, "rts"))) return null;
        if (inst.op == .jmp or inst.op == .jsr or layout.conditional(inst.op)) {
            if (inst.operand == .direct) {
                const split = std.mem.indexOfAny(u8, node.text, " \t") orelse return null;
                if (inst.operand.direct.offset != 0 or !std.mem.eql(u8, std.mem.trim(u8, node.text[split..], " \t"), inst.operand.direct.name)) return null;
            }
        }
        if (inst.operand == .direct and inst.effects().memory != .none) if (q.ordinary(inst.operand.direct)) |loc| {
            var found = false;
            for (q.cells.items) |one| if (std.meta.eql(one, loc)) {
                found = true;
                break;
            };
            if (!found) try q.cells.append(a, loc);
        };
    }
    if (q.cells.items.len > 1024) return null;
    const states = try a.alloc(?State, ns.len);
    @memset(states, null);
    const memory = try a.alloc(Values, q.cells.items.len);
    @memset(memory, .{});
    states[0] = .{ .memory = memory };
    const queued = try a.alloc(bool, ns.len);
    @memset(queued, false);
    var todo: std.ArrayList(usize) = .empty;
    try todo.append(a, 0);
    queued[0] = true;
    var steps: usize = 0;
    while (todo.pop()) |at| {
        if (q.budget == 0) return null;
        q.budget -= 1;
        steps += 1;
        queued[at] = false;
        var state = try states[at].?.copy(a);
        const inst = machine.Instruction.parse(ns[at].text);
        if (inst) |one| if (one.op == .rts or one.op == .rti or one.op == .brk) continue;
        var targets: [2]usize = .{ at + 1, at + 1 };
        var count: usize = 1;
        if (inst) |one| {
            if (one.op == .jmp or layout.conditional(one.op)) {
                if (one.operand != .direct or one.operand.direct.offset != 0) return null;
                targets[0] = graph.target(one.operand.direct.name) orelse return null;
                count = if (one.op == .jmp) 1 else 2;
            } else try q.transfer(&state, one);
        }
        for (targets[0..count], 0..) |to, edge| {
            if (to >= ns.len) return null;
            var next = try state.copy(a);
            if (inst) |one| if (layout.conditional(one.op) and !constrain(&next, one.op, edge == 0)) continue;
            if (try merge(a, &states[to], next) and !queued[to]) {
                try todo.append(a, to);
                queued[to] = true;
            }
        }
    }
    const result = try allocator.alloc(?Registers, ns.len);
    for (states, result) |state, *out| {
        if (state) |one| {
            var registers: Registers = undefined;
            for (one.regs, &registers) |facts, *range| range.* = .{ .lo = facts.lo, .hi = facts.hi };
            out.* = registers;
        } else out.* = null;
    }
    return .{ .before = result, .steps = steps };
}
