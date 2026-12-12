const std = @import("std");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
const Operand = union(enum) { literal: u8, parameter: u8 };
const Branch = struct { op: machine.Op, to: usize };
const Code = union(enum) { label, load: Operand, compare: Operand, logic: struct { op: machine.Op, value: u8 }, carry: bool, jump: usize, branch: Branch, store: u1, ret, nop };
pub const Result = struct { truth: bool, mask: ?u16, cycles: u32 };
pub const Machine = struct {
    code: []Code,
    setup: bool,
    pub fn run(self: Machine, values: [3]u8) ?Result {
        var acc: ?u8 = if (self.setup) 0 else null;
        var carry: ?bool = null;
        var zero: ?bool = null;
        var negative: ?bool = null;
        var cells: [2]?u8 = .{ null, null };
        var pc: usize = 0;
        var steps: usize = 0;
        var cycles: u32 = 0;
        while (pc < self.code.len and steps < 512) : (steps += 1) {
            const op = self.code[pc];
            pc += 1;
            switch (op) {
                .label => {},
                .nop => cycles += 2,
                .load => |o| {
                    acc = switch (o) {
                        .literal => |v| v,
                        .parameter => |i| values[i],
                    };
                    zero = acc.? == 0;
                    negative = acc.? & 128 != 0;
                    cycles += if (o == .literal) @as(u32, 2) else 4;
                },
                .compare => |o| {
                    const x = acc orelse return null;
                    const y = switch (o) {
                        .literal => |v| v,
                        .parameter => |i| values[i],
                    };
                    carry = x >= y;
                    zero = x == y;
                    negative = (x -% y) & 128 != 0;
                    cycles += if (o == .literal) @as(u32, 2) else 4;
                },
                .logic => |x| {
                    const v = acc orelse return null;
                    acc = switch (x.op) {
                        .@"and" => v & x.value,
                        .ora => v | x.value,
                        .eor => v ^ x.value,
                        else => return null,
                    };
                    zero = acc.? == 0;
                    negative = acc.? & 128 != 0;
                    cycles += 2;
                },
                .carry => |c| {
                    carry = c;
                    cycles += 2;
                },
                .jump => |to| {
                    pc = to;
                    cycles += 3;
                },
                .branch => |b| {
                    const taken = switch (b.op) {
                        .beq => zero orelse return null,
                        .bne => !(zero orelse return null),
                        .bcc => !(carry orelse return null),
                        .bcs => carry orelse return null,
                        .bmi => negative orelse return null,
                        .bpl => !(negative orelse return null),
                        else => return null,
                    };
                    cycles += if (taken) (if (self.setup) @as(u32, 4) else 3) else 2;
                    if (taken) pc = b.to;
                },
                .store => |i| {
                    cells[i] = acc orelse return null;
                    cycles += 4;
                },
                .ret => return .{ .truth = (acc orelse return null) != 0, .mask = if (self.setup) @as(u16, cells[0] orelse return null) | (@as(u16, cells[1] orelse return null) << 8) else null, .cycles = cycles },
            }
        }
        return null;
    }
};
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn operand(inst: machine.Instruction, text: []const u8, names: []const []const u8, setup: bool) ?Operand {
    const split = std.mem.indexOfAny(u8, text, " \t") orelse return null;
    const actual = trim(text[split..]);
    switch (inst.operand) {
        .immediate => |v| {
            const n = machine.integer(v) orelse return null;
            if (n > 255 or actual.len < 2 or actual[0] != '#' or !same(actual[1..], v)) return null;
            return .{ .literal = @intCast(n) };
        },
        .direct => |ref| {
            if (ref.offset != 0 or !same(actual, ref.name)) return null;
            for (names, 0..) |name, i| if (same(ref.name, name)) {
                if (setup and i + 1 == names.len) return null;
                return .{ .parameter = @intCast(i) };
            };
            return null;
        },
        else => return null,
    }
}
/// Decode exact canonical ordinary-byte predicate operations only. All native
/// control stays forward, memory reads are actual formals, incoming A/flags are
/// unknown (setup alone has the separately proved A=0), and every needed flag
/// must really be defined before use. V/D/I/X/Y/SP cannot be observed/changed.
/// Returned code borrows no text; allocate into the consumer's short-lived arena.
pub fn decode(a: std.mem.Allocator, graph: layout.Analysis, names: []const []const u8, mask_names: ?[2][]const u8) !?Machine {
    if (!graph.complete or graph.nodes.items.len == 0 or graph.nodes.items.len > 512 or names.len < 2 or names.len > 3) return null;
    const ns = graph.nodes.items;
    const code = try a.alloc(Code, ns.len);
    var success = false;
    defer if (!success) a.free(code);
    for (ns, 0..) |node, i| {
        if (node.zone != .code or node.scope == 0 or node.scope != ns[0].scope) return null;
        if (layout.label(node.text) != null) {
            code[i] = .label;
            continue;
        }
        const inst = machine.Instruction.parse(node.text) orelse return null;
        switch (inst.op) {
            .lda => code[i] = .{ .load = operand(inst, node.text, names, mask_names != null) orelse return null },
            .cmp => code[i] = .{ .compare = operand(inst, node.text, names, mask_names != null) orelse return null },
            .@"and", .ora, .eor => {
                const o = operand(inst, node.text, names, mask_names != null) orelse return null;
                if (o != .literal) return null;
                code[i] = .{ .logic = .{ .op = inst.op, .value = o.literal } };
            },
            .clc, .sec, .nop, .rts => {
                if (!same(node.text, @tagName(inst.op))) return null;
                code[i] = switch (inst.op) {
                    .clc => .{ .carry = false },
                    .sec => .{ .carry = true },
                    .nop => .nop,
                    .rts => .ret,
                    else => unreachable,
                };
            },
            .jmp, .beq, .bne, .bcc, .bcs, .bmi, .bpl => {
                if (inst.operand != .direct or inst.operand.direct.offset != 0) return null;
                const split = std.mem.indexOfAny(u8, node.text, " \t") orelse return null;
                if (!same(trim(node.text[split..]), inst.operand.direct.name)) return null;
                const to = graph.target(inst.operand.direct.name) orelse return null;
                if (to <= i) return null;
                code[i] = if (inst.op == .jmp) .{ .jump = to } else .{ .branch = .{ .op = inst.op, .to = to } };
            },
            .sta => {
                const masks = mask_names orelse return null;
                if (inst.operand != .direct or inst.operand.direct.offset != 0 or !same(trim(node.text[3..]), inst.operand.direct.name)) return null;
                const target: u1 = if (same(inst.operand.direct.name, masks[0])) 0 else if (same(inst.operand.direct.name, masks[1])) 1 else return null;
                code[i] = .{ .store = target };
            },
            else => return null,
        }
    }
    success = true;
    return .{ .code = code, .setup = mask_names != null };
}
