const std = @import("std");
const ast = @import("../../ast.zig");
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
pub const Compare = enum { eq, ne, lt, lte, gt, gte };
pub const Operand = union(enum) { literal: u8, parameter: u8 };
pub const Condition = struct {
    parameter: u8,
    operand: Operand,
    op: Compare,
    pub fn matches(self: Condition, values: [3]u8) bool {
        const x = values[self.parameter];
        const y = switch (self.operand) {
            .literal => |v| v,
            .parameter => |p| values[p],
        };
        return switch (self.op) {
            .eq => x == y,
            .ne => x != y,
            .lt => x < y,
            .lte => x <= y,
            .gt => x > y,
            .gte => x >= y,
        };
    }
};
pub const Node = union(enum) {
    literal: u16,
    select: struct { condition: Condition, yes: *const Node, no: *const Node },
    pub fn mask(self: Node, values: [3]u8) u16 {
        return switch (self) {
            .literal => |v| v,
            .select => |s| if (s.condition.matches(values)) s.yes.mask(values) else s.no.mask(values),
        };
    }
};
pub const Plan = struct { function: ast.Function, induction: u8, count: u8, root: *const Node };
fn param(f: ast.Function, name: []const u8) ?u8 {
    for (f.params, 0..) |p, i| if (same(p.name, name)) return @intCast(i);
    return null;
}
fn byteType(p: ast.Program, t: ast.Type) bool {
    return t == .u8 or t == .bool or (t == .custom and p.findEnum(t.custom) != null);
}
fn constant(p: ast.Program, v: ast.Value) ?u8 {
    return switch (v) {
        .int => |n| std.math.cast(u8, n),
        .char => |n| n,
        .bool => |b| @intFromBool(b),
        .field => |field| blk: {
            const decl = p.findEnum(field.base) orelse return null;
            for (decl.tags) |tag| if (same(tag.name, field.field)) break :blk tag.value;
            break :blk null;
        },
        .enum_literal => |e| blk: {
            const d = p.findEnum(e.enum_name orelse return null) orelse return null;
            for (d.tags) |tag| if (same(tag.name, e.tag)) break :blk tag.value;
            break :blk null;
        },
        else => null,
    };
}
fn operand(p: ast.Program, f: ast.Function, e: ast.Expr) ?Operand {
    if (e != .value) return null;
    if (e.value == .ident) return .{ .parameter = param(f, e.value.ident) orelse return null };
    return .{ .literal = constant(p, e.value) orelse return null };
}
fn eval(p: ast.Program, f: ast.Function, e: ast.Expr, values: [3]u8, depth: usize) ?u8 {
    if (depth > 64) return null;
    if (e == .value) {
        const o = operand(p, f, e) orelse return null;
        return switch (o) {
            .literal => |n| n,
            .parameter => |i| values[i],
        };
    }
    if (e == .not) return @intFromBool((eval(p, f, e.not.*, values, depth + 1) orelse return null) == 0);
    const pair: ast.BinaryExpr = switch (e) {
        .eq => |x| x,
        .ne => |x| x,
        .lt => |x| x,
        .lte => |x| x,
        .gt => |x| x,
        .gte => |x| x,
        .bool_and => |x| x,
        .bool_or => |x| x,
        .bit_and => |x| x,
        .bit_or => |x| x,
        .bit_xor => |x| x,
        else => return null,
    };
    const x = eval(p, f, pair.lhs.*, values, depth + 1) orelse return null;
    const y = eval(p, f, pair.rhs.*, values, depth + 1) orelse return null;
    return switch (e) {
        .eq => @intFromBool(x == y),
        .ne => @intFromBool(x != y),
        .lt => @intFromBool(x < y),
        .lte => @intFromBool(x <= y),
        .gt => @intFromBool(x > y),
        .gte => @intFromBool(x >= y),
        .bool_and => @intFromBool(x != 0 and y != 0),
        .bool_or => @intFromBool(x != 0 or y != 0),
        .bit_and => x & y,
        .bit_or => x | y,
        .bit_xor => x ^ y,
        else => unreachable,
    };
}
fn dependencies(p: ast.Program, f: ast.Function, e: ast.Expr, depth: usize) ?u8 {
    if (depth > 64) return null;
    if (e == .value) {
        const o = operand(p, f, e) orelse return null;
        return switch (o) {
            .literal => 0,
            .parameter => |i| @as(u8, 1) << @intCast(i),
        };
    }
    if (e == .not) return dependencies(p, f, e.not.*, depth + 1);
    const pair: ast.BinaryExpr = switch (e) {
        .eq => |x| x,
        .ne => |x| x,
        .lt => |x| x,
        .lte => |x| x,
        .gt => |x| x,
        .gte => |x| x,
        .bool_and => |x| x,
        .bool_or => |x| x,
        .bit_and => |x| x,
        .bit_or => |x| x,
        .bit_xor => |x| x,
        else => return null,
    };
    return (dependencies(p, f, pair.lhs.*, depth + 1) orelse return null) | (dependencies(p, f, pair.rhs.*, depth + 1) orelse return null);
}
fn condition(p: ast.Program, f: ast.Function, e: ast.Expr, induction: u8) ?Condition {
    if (e == .value) {
        const o = operand(p, f, e) orelse return null;
        if (o != .parameter or o.parameter == induction) return null;
        return .{ .parameter = o.parameter, .operand = .{ .literal = 0 }, .op = .ne };
    }
    if (e == .not) {
        var c = condition(p, f, e.not.*, induction) orelse return null;
        c.op = switch (c.op) {
            .eq => .ne,
            .ne => .eq,
            .lt => .gte,
            .lte => .gt,
            .gt => .lte,
            .gte => .lt,
        };
        return c;
    }
    const pair: ast.BinaryExpr = switch (e) {
        .eq => |x| x,
        .ne => |x| x,
        .lt => |x| x,
        .lte => |x| x,
        .gt => |x| x,
        .gte => |x| x,
        else => return null,
    };
    const x = operand(p, f, pair.lhs.*) orelse return null;
    const y = operand(p, f, pair.rhs.*) orelse return null;
    if (x != .parameter or x.parameter == induction or (y == .parameter and y.parameter == induction)) return null;
    return .{ .parameter = x.parameter, .operand = y, .op = switch (e) {
        .eq => .eq,
        .ne => .ne,
        .lt => .lt,
        .lte => .lte,
        .gt => .gt,
        .gte => .gte,
        else => unreachable,
    } };
}
fn leaf(a: std.mem.Allocator, value: u16) !*const Node {
    const n = try a.create(Node);
    n.* = .{ .literal = value };
    return n;
}
fn choose(a: std.mem.Allocator, c: Condition, yes: *const Node, no: *const Node) !*const Node {
    if (yes.* == .literal and no.* == .literal and yes.literal == no.literal) return yes;
    const n = try a.create(Node);
    n.* = .{ .select = .{ .condition = c, .yes = yes, .no = no } };
    return n;
}
fn result(a: std.mem.Allocator, p: ast.Program, f: ast.Function, e: ast.Expr, induction: u8, count: u8) !?*const Node {
    const deps = dependencies(p, f, e, 0) orelse return null;
    const bit = @as(u8, 1) << @intCast(induction);
    if (deps & ~bit == 0) {
        var mask: u16 = 0;
        for (0..count) |i| {
            var values: [3]u8 = @splat(0);
            values[induction] = @intCast(i);
            if ((eval(p, f, e, values, 0) orelse return null) != 0) mask |= @as(u16, 1) << @intCast(i);
        }
        return try leaf(a, mask);
    }
    if (deps & bit == 0) {
        const c = condition(p, f, e, induction) orelse return null;
        return try choose(a, c, try leaf(a, @intCast((@as(u32, 1) << @intCast(count)) - 1)), try leaf(a, 0));
    }
    return null;
}
fn body(a: std.mem.Allocator, p: ast.Program, f: ast.Function, statements: []const ast.Stmt, induction: u8, count: u8, depth: usize) anyerror!?*const Node {
    if (depth > 32 or statements.len == 0) return null;
    switch (statements[0]) {
        .return_expr => |e| return if (statements.len == 1) try result(a, p, f, e, induction, count) else null,
        .if_stmt => |b| {
            if (b.payload_name != null) return null;
            const c = condition(p, f, b.condition, induction) orelse return null;
            const yes = try body(a, p, f, b.then_body, induction, count, depth + 1) orelse return null;
            const tail = if (b.else_body.len == 0) statements[1..] else if (statements.len == 1) b.else_body else return null;
            const no = try body(a, p, f, tail, induction, count, depth + 1) orelse return null;
            return try choose(a, c, yes, no);
        },
        else => return null,
    }
}
/// Typed pure finite predicates only. Ordinary byte parameters retain their
/// complete 0..255 physical domains, including enum and bool inputs. The
/// consumer separately proves the induction domain and every native effect.
pub fn plan(a: std.mem.Allocator, p: ast.Program, f: ast.Function, count: u8) !?Plan {
    if (f.exported or f.return_type != .bool or f.params.len < 2 or f.params.len > 3 or count < 2 or count > 16) return null;
    for (f.params) |q| if (!byteType(p, q.ty)) return null;
    const induction: u8 = @intCast(f.params.len - 1);
    return .{ .function = f, .induction = induction, .count = count, .root = try body(a, p, f, f.body, induction, count, 0) orelse return null };
}
/// Independent source execution for tests/proof: no mask-tree assumptions.
pub fn sourceTruth(p: ast.Program, f: ast.Function, values: [3]u8) ?bool {
    return truthBody(p, f, f.body, values, 0);
}
fn truthBody(p: ast.Program, f: ast.Function, statements: []const ast.Stmt, values: [3]u8, depth: usize) ?bool {
    if (depth > 32) return null;
    for (statements) |s| switch (s) {
        .return_expr => |e| return (eval(p, f, e, values, 0) orelse return null) != 0,
        .if_stmt => |b| {
            const branch = if ((eval(p, f, b.condition, values, 0) orelse return null) != 0) b.then_body else b.else_body;
            if (truthBody(p, f, branch, values, depth + 1)) |v| return v;
        },
        else => return null,
    };
    return null;
}
