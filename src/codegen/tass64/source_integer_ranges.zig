const std = @import("std");
const ast = @import("../../ast.zig");
const reachability = @import("reachability.zig");
const runtime = @import("runtime.zig");

/// Unsigned source value enclosure, not a native pointer/alias or image proof.
/// Arithmetic bounds include byte/word modular results; original types stay.
pub const Range = struct {
    minimum: u16,
    maximum: u16,

    pub fn literal(n: u16) Range {
        return .{ .minimum = n, .maximum = n };
    }
    pub fn contains(self: Range, n: u16) bool {
        return self.minimum <= n and n <= self.maximum;
    }
    fn join(self: Range, other: Range) Range {
        return .{ .minimum = @min(self.minimum, other.minimum), .maximum = @max(self.maximum, other.maximum) };
    }
};

pub const Summary = struct {
    result: Range,
    visited_nodes: usize,
    function_evaluations: usize,
};
const Binding = struct { range: Range, maximum: u16, mutable: bool };
const Env = std.StringHashMap(Binding);
const Flow = struct { returned: ?Range = null, falls: bool = true };
const Op = enum { add, sub, mul, bit_and, bit_or, bit_xor, shl, shr };
const Error = std.mem.Allocator.Error || error{Unproven};

fn maximum(ty: ast.Type) ?u16 {
    return switch (ty) {
        .u8 => 255,
        .u16, .usize => 65535,
        .bool => 1,
        else => null,
    };
}
fn optionalJoin(a: ?Range, b: ?Range) ?Range {
    return if (a) |x| (if (b) |y| x.join(y) else x) else b;
}
fn coerce(value: Range, limit: u16) Error!Range {
    if (value.maximum <= limit) return value;
    if (limit == 1) return error.Unproven;
    return .{ .minimum = 0, .maximum = limit };
}
fn upper(n: u32) Range {
    return .{ .minimum = 0, .maximum = @intCast(@min(n, 65535)) };
}
fn binary(op: Op, lhs: Range, rhs: Range) Range {
    // A zero lower bound deliberately includes narrower intermediate wraps;
    // do not infer nonwrapping Zig arithmetic from a wider result context.
    return switch (op) {
        .add => upper(@as(u32, lhs.maximum) + rhs.maximum),
        .sub => if (lhs.minimum >= rhs.maximum) upper(lhs.maximum - rhs.minimum) else upper(65535),
        .mul => upper(@as(u32, lhs.maximum) * rhs.maximum),
        .bit_and => upper(@min(lhs.maximum, rhs.maximum)),
        .bit_or, .bit_xor => blk: {
            var mask: u32 = @as(u32, lhs.maximum) | rhs.maximum;
            mask |= mask >> 1;
            mask |= mask >> 2;
            mask |= mask >> 4;
            mask |= mask >> 8;
            break :blk upper(mask);
        },
        .shl => if (rhs.maximum < 16) upper(@as(u32, lhs.maximum) << @as(u5, @intCast(rhs.maximum))) else upper(65535),
        .shr => if (rhs.maximum < 16) upper(lhs.maximum >> @as(u4, @intCast(rhs.minimum))) else upper(65535),
    };
}

const Engine = struct {
    a: std.mem.Allocator,
    program: ast.Program,
    active: std.ArrayList([]const u8) = .empty,
    budget: usize = 16384,
    visited: usize = 0,
    evaluations: usize = 0,

    fn tick(self: *Engine) Error!void {
        if (self.budget == 0) return error.Unproven;
        self.budget -= 1;
        self.visited += 1;
    }
    fn copy(self: *Engine, source: Env) Error!Env {
        var env = Env.init(self.a);
        errdefer env.deinit();
        var it = source.iterator();
        while (it.next()) |item| try env.put(item.key_ptr.*, item.value_ptr.*);
        return env;
    }
    fn merge(_: *Engine, outer: *Env, left: Env, right: Env, left_falls: bool, right_falls: bool) Error!void {
        var it = outer.iterator();
        while (it.next()) |item| {
            const x = left.get(item.key_ptr.*) orelse return error.Unproven;
            const y = right.get(item.key_ptr.*) orelse return error.Unproven;
            if (x.maximum != item.value_ptr.maximum or y.maximum != x.maximum or x.mutable != y.mutable) return error.Unproven;
            if (left_falls and right_falls) item.value_ptr.range = x.range.join(y.range) else if (left_falls) item.value_ptr.range = x.range else if (right_falls) item.value_ptr.range = y.range;
        }
    }
    fn literalValue(value: ast.Value) Error!u16 {
        return switch (value) {
            .int => |n| n,
            .char => |n| n,
            .bool => |b| @intFromBool(b),
            else => error.Unproven,
        };
    }
    fn selectors(values: []const ast.SwitchSelector) Error!bool {
        if (values.len == 0) return error.Unproven;
        var has_else = false;
        for (values) |value| switch (value) {
            .scalar => |v| _ = try literalValue(v),
            .range => |r| if (try literalValue(r.first) > try literalValue(r.last)) {
                return error.Unproven;
            },
            .else_prong => has_else = true,
        };
        return has_else;
    }
    fn expression(self: *Engine, env: *Env, expr: ast.Expr) Error!Range {
        try self.tick();
        return switch (expr) {
            .value => |v| if (v == .ident)
                (env.get(v.ident) orelse return error.Unproven).range
            else if (v == .char)
                // Current literal paths include raw stack bytes and static
                // screen-code conversion. A source-only query cannot choose
                // a narrower representation without its native call context.
                Range.literal(v.char).join(Range.literal(runtime.screenCode(v.char)))
            else
                Range.literal(try literalValue(v)),
            inline .add, .sub, .mul, .bit_and, .bit_or, .bit_xor, .shl, .shr => |v, tag| binary(@field(Op, @tagName(tag)), try self.expression(env, v.lhs.*), try self.expression(env, v.rhs.*)),
            inline .eq, .ne, .lt, .lte, .gt, .gte, .bool_and, .bool_or => |v| blk: {
                _ = try self.expression(env, v.lhs.*);
                _ = try self.expression(env, v.rhs.*);
                break :blk upper(1);
            },
            .not => |v| blk: {
                _ = try self.expression(env, v.*);
                break :blk upper(1);
            },
            .bit_not => |v| blk: {
                _ = try self.expression(env, v.*);
                break :blk upper(65535);
            },
            .as_cast => |v| try coerce(try self.expression(env, v.expr.*), maximum(v.ty) orelse return error.Unproven),
            .if_expr => |v| blk: {
                if (v.payload_name != null) return error.Unproven;
                _ = try self.expression(env, v.condition.*);
                break :blk (try self.expression(env, v.then_expr.*)).join(try self.expression(env, v.else_expr.*));
            },
            .switch_expr => |v| blk: {
                _ = try self.expression(env, v.operand.*);
                var all: ?Range = null;
                var has_else = false;
                for (v.prongs) |prong| {
                    if (prong.payload_name != null) return error.Unproven;
                    has_else = try selectors(prong.selectors) or has_else;
                    all = optionalJoin(all, try self.expression(env, prong.value));
                }
                if (!has_else) return error.Unproven;
                break :blk all orelse return error.Unproven;
            },
            .call => |call| blk: {
                const f = reachability.findFunctionForCall(self.program, call.target) orelse return error.Unproven;
                if (call.args.len != f.params.len) return error.Unproven;
                const args = try self.a.alloc(Range, call.args.len);
                defer self.a.free(args);
                for (call.args, 0..) |arg, i| args[i] = try self.expression(env, arg);
                break :blk try self.function(f, args);
            },
            // Pointer/global/foreign reads and effects need an independent
            // origin/alias/effect contract. Never turn them into type-only facts.
            else => error.Unproven,
        };
    }
    fn statements(self: *Engine, env: *Env, body: []const ast.Stmt, result_max: u16) Error!Flow {
        var flow: Flow = .{};
        for (body) |stmt| {
            try self.tick();
            // Still validate unreachable source instead of hiding foreign or
            // unsupported effects behind an earlier return or zero-trip loop.
            if (!flow.falls) return error.Unproven;
            switch (stmt) {
                .var_decl => |v| {
                    if (env.contains(v.name)) return error.Unproven;
                    const limit = if (v.ty) |ty| maximum(ty) orelse return error.Unproven else @as(u16, 65535);
                    try env.put(v.name, .{ .range = try coerce(try self.expression(env, v.init), limit), .maximum = limit, .mutable = v.mutable });
                },
                .assign => |v| {
                    const old = env.get(v.name) orelse return error.Unproven;
                    if (!old.mutable) return error.Unproven;
                    const value = try coerce(try self.expression(env, v.value), old.maximum);
                    env.getPtr(v.name).?.range = value;
                },
                inline .add_assign, .sub_assign, .mul_assign, .bit_and_assign, .bit_or_assign, .bit_xor_assign, .shl_assign, .shr_assign => |v, tag| {
                    const old = env.get(v.name) orelse return error.Unproven;
                    if (!old.mutable) return error.Unproven;
                    const name = @tagName(tag);
                    const op = std.meta.stringToEnum(Op, name[0 .. name.len - "_assign".len]).?;
                    const value = try coerce(binary(op, old.range, try self.expression(env, v.value)), old.maximum);
                    env.getPtr(v.name).?.range = value;
                },
                .return_expr => |v| {
                    flow.returned = optionalJoin(flow.returned, try coerce(try self.expression(env, v), result_max));
                    flow.falls = false;
                },
                .if_stmt => |v| {
                    if (v.payload_name != null) return error.Unproven;
                    _ = try self.expression(env, v.condition);
                    var left = try self.copy(env.*);
                    defer left.deinit();
                    var right = try self.copy(env.*);
                    defer right.deinit();
                    const l = try self.statements(&left, v.then_body, result_max);
                    const r = try self.statements(&right, v.else_body, result_max);
                    try self.merge(env, left, right, l.falls, r.falls);
                    flow.returned = optionalJoin(flow.returned, optionalJoin(l.returned, r.returned));
                    flow.falls = l.falls or r.falls;
                },
                .for_stmt => |v| {
                    if (v.source != .range or v.source.range != .int or v.source.range.int > 255 or v.index_name != null) return error.Unproven;
                    const n = v.source.range.int;
                    var running = true;
                    for (0..@max(n, 1)) |i| {
                        if (!running) return error.Unproven;
                        var local = try self.copy(env.*);
                        defer local.deinit();
                        if (v.item_name) |name| {
                            if (local.contains(name)) return error.Unproven;
                            try local.put(name, .{ .range = Range.literal(@intCast(i)), .maximum = 65535, .mutable = false });
                        }
                        const part = try self.statements(&local, v.body, result_max);
                        if (n == 0) continue;
                        // Copy only original outer bindings: loop-local names
                        // are scoped per iteration, including the induction.
                        try self.merge(env, local, local, part.falls, part.falls);
                        flow.returned = optionalJoin(flow.returned, part.returned);
                        running = part.falls;
                    }
                    if (n != 0) flow.falls = running;
                },
                else => return error.Unproven,
            }
        }
        return flow;
    }
    fn function(self: *Engine, f: ast.Function, args: []const Range) Error!Range {
        if (f.params.len != args.len or self.active.items.len >= 32) return error.Unproven;
        for (self.active.items) |name| if (std.mem.eql(u8, name, f.name)) return error.Unproven;
        const result_max = maximum(f.return_type) orelse return error.Unproven;
        try self.active.append(self.a, f.name);
        defer _ = self.active.pop();
        self.evaluations += 1;
        var env = Env.init(self.a);
        defer env.deinit();
        for (f.params, args) |param, range| {
            const limit = maximum(param.ty) orelse return error.Unproven;
            if (range.minimum > range.maximum or range.maximum > limit or env.contains(param.name)) return error.Unproven;
            try env.put(param.name, .{ .range = range, .maximum = limit, .mutable = false });
        }
        const flow = try self.statements(&env, f.body, result_max);
        return if (flow.falls) error.Unproven else flow.returned orelse error.Unproven;
    }
};

/// A hypothesis about unsigned scalar SOURCE execution under the supplied full
/// argument domains. This neither admits a rewrite nor proves native aliases,
/// source/call ABI, IRQ effects, pointer origins, layout or observers safe.
pub fn analyze(a: std.mem.Allocator, program: ast.Program, name: []const u8, args: []const Range) !?Summary {
    const f = reachability.findFunctionForCall(program, name) orelse return null;
    var engine: Engine = .{ .a = a, .program = program };
    defer engine.active.deinit(a);
    const result = engine.function(f, args) catch |err| switch (err) {
        error.Unproven => return null,
        else => return err,
    };
    return .{ .result = result, .visited_nodes = engine.visited, .function_evaluations = engine.evaluations };
}

/// Explicit proven source values at the query point. The consumer must prove
/// scope, reaching definitions and stability; these are not native RAM facts.
pub const NamedRange = struct { name: []const u8, ty: ast.Type, range: Range };

/// Query an original expression without manufacturing a function or narrowing
/// its declarations. Shares exactly the same evaluator and proof budgets as
/// analyze(). Unknown names/effects/types and invalid input domains stay unknown.
pub fn analyzeExpression(a: std.mem.Allocator, program: ast.Program, expr: ast.Expr, bindings: []const NamedRange) !?Summary {
    var engine: Engine = .{ .a = a, .program = program };
    defer engine.active.deinit(a);
    var env = Env.init(a);
    defer env.deinit();
    for (bindings) |binding| {
        const limit = maximum(binding.ty) orelse return null;
        if (binding.name.len == 0 or env.contains(binding.name) or binding.range.minimum > binding.range.maximum or binding.range.maximum > limit) return null;
        try env.put(binding.name, .{ .range = binding.range, .maximum = limit, .mutable = false });
    }
    const result = engine.expression(&env, expr) catch |err| switch (err) {
        error.Unproven => return null,
        else => return err,
    };
    return .{ .result = result, .visited_nodes = engine.visited, .function_evaluations = engine.evaluations };
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;

test "source expression ranges share original helper evaluation and explicit domains" {
    const parsed = try parser.parseSource(ta, "fn add(n:u16)u16{return n+40;} fn f(base:u16,p:u8)u16{return add(base)+p;} export fn main()void{}");
    defer parsed.deinit(ta);
    const f = parsed.program.findFunction("f").?;
    const bindings = [_]NamedRange{ .{ .name = "base", .ty = f.params[0].ty, .range = .{ .minimum = 214, .maximum = 542 } }, .{ .name = "p", .ty = f.params[1].ty, .range = .{ .minimum = 0, .maximum = 8 } } };
    const expr = f.body[0].return_expr;
    const expression = (try analyzeExpression(ta, parsed.program, expr, &bindings)).?;
    const function = (try analyze(ta, parsed.program, "f", &.{ bindings[0].range, bindings[1].range })).?;
    try std.testing.expectEqual(function.result, expression.result);
    try std.testing.expectEqual(@as(u16, 590), expression.result.maximum);
    try std.testing.expect((try analyzeExpression(ta, parsed.program, expr, bindings[0..1])) == null);
    try std.testing.expect((try analyzeExpression(ta, parsed.program, expr, &.{ bindings[0], bindings[0] })) == null);
    try std.testing.expect((try analyzeExpression(ta, parsed.program, expr, &.{ .{ .name = "base", .ty = .u8, .range = bindings[0].range }, bindings[1] })) == null);
    try std.testing.expect((try analyzeExpression(ta, parsed.program, expr, &.{ .{ .name = "base", .ty = .i16, .range = bindings[0].range }, bindings[1] })) == null);
    try std.testing.expect((try analyzeExpression(ta, parsed.program, .{ .int_from_ptr = @constCast(&expr) }, &bindings)) == null);
}

fn query(text: []const u8, name: []const u8, args: []const Range) !?Summary {
    const parsed = try parser.parseSource(ta, text);
    defer parsed.deinit(ta);
    return analyze(ta, parsed.program, name, args);
}
test "source integer ranges join switch constants and sequential branch updates" {
    const source = "fn cell(i:u8)u16{return switch(i){0=>214,1=>542,else=>218,};} fn pixel(base:u16,p:u8)u16{var x=base;if(p>=3){x=x+40;}if(p>=6){x=x+40;}if(p==1){x=x+1;}else if(p==2){x=x+2;}return x;} export fn main()void{}";
    const cell = (try query(source, "cell", &.{.{ .minimum = 0, .maximum = 255 }})).?;
    try std.testing.expectEqual(Range{ .minimum = 214, .maximum = 542 }, cell.result);
    const pixel = (try query(source, "pixel", &.{ cell.result, .{ .minimum = 0, .maximum = 255 } })).?;
    try std.testing.expectEqual(@as(u16, 624), pixel.result.maximum);
    try std.testing.expect(pixel.result.contains(214) and pixel.result.contains(624));
}
test "source integer ranges keep returned paths distinct from later assignments" {
    const summary = (try query("fn f(p:u8)u16{var x:u16=3;if(p==0){return 500;}else{x=7;}return x;} export fn main()void{}", "f", &.{.{ .minimum = 0, .maximum = 255 }})).?;
    try std.testing.expectEqual(Range{ .minimum = 7, .maximum = 500 }, summary.result);
}
test "source integer ranges propagate complete arguments through pure helper calls" {
    const source = "fn add(n:u16)u16{return n+40;} fn f(n:u16,p:u8)u16{const x=add(n);return if(p==0)x else add(x);} export fn main()void{}";
    const summary = (try query(source, "f", &.{ .{ .minimum = 214, .maximum = 542 }, .{ .minimum = 0, .maximum = 255 } })).?;
    try std.testing.expectEqual(@as(u16, 622), summary.result.maximum);
    try std.testing.expectEqual(@as(usize, 3), summary.function_evaluations);
}
test "source integer ranges validate bounded loop state and retain scoped locals" {
    const source = "fn f(n:u8)u16{var x:u16=0;for(0..9)|i|{const step:u16=i+n;x+=step;}return x;} export fn main()void{}";
    const summary = (try query(source, "f", &.{.{ .minimum = 0, .maximum = 255 }})).?;
    try std.testing.expectEqual(@as(u16, 2331), summary.result.maximum);
    const zero = (try query("fn f()u16{var x:u16=7;for(0..0)|i|{x+=i;}return x;} export fn main()void{}", "f", &.{})).?;
    try std.testing.expectEqual(Range.literal(7), zero.result);
}
test "source integer ranges include wrapping byte and word intermediates" {
    const source = "fn byte(n:u8)u8{var x:u8=n;x+=10;return x;} fn word(n:u16)u16{return n-1;} export fn main()void{}";
    const byte = (try query(source, "byte", &.{.{ .minimum = 0, .maximum = 255 }})).?;
    const word = (try query(source, "word", &.{.{ .minimum = 0, .maximum = 65535 }})).?;
    for (0..256) |i| try std.testing.expect(byte.result.contains(@as(u8, @intCast(i)) +% 10));
    for (0..65536) |i| try std.testing.expect(word.result.contains(@as(u16, @intCast(i)) -% 1));
}
test "source integer ranges reject aliases foreign effects signed recursion and unbounded loops" {
    for ([_][]const u8{
        "fn f(n:u16)u16{const p:*u16=@ptrFromInt(0xc100);return p.*;}",
        "fn f(n:u16)u16{asm {\n nop\n}\n return n;}",
        "fn f(n:u16)u16{var x=n;const p:*u16=&x;p.* = 4000;return x;}",
        "fn f(n:u16)u16{return f(n);}",
        "fn f(n:u16)u16{var x=n;while(x<100){x+=1;}return x;}",
        "fn f(n:u16)u16{return missing(n);}",
        "fn f(n:i16)i16{return n;}",
        "fn f(n:u16)u16{return @as(u16,@intFromPtr(@as(*u8,@ptrFromInt(n))));}",
    }) |body| {
        const source = try std.mem.concat(ta, u8, &.{ body, " export fn main()void{}" });
        defer ta.free(source);
        try std.testing.expect((try query(source, "f", &.{.{ .minimum = 0, .maximum = 255 }})) == null);
    }
}
test "source integer ranges preserve original full types policies and argument domain" {
    const parsed = try parser.parseSource(ta, "export fn f(n:u16)callconv(.static)u16{return n+40;} export fn main()void{}");
    defer parsed.deinit(ta);
    const summary = (try analyze(ta, parsed.program, "f", &.{.{ .minimum = 256, .maximum = 542 }})).?;
    try std.testing.expectEqual(@as(u16, 582), summary.result.maximum);
    const f = parsed.program.findFunction("f").?;
    try std.testing.expect(f.exported and f.params[0].ty == .u16 and f.return_type == .u16);
    try std.testing.expect((try analyze(ta, parsed.program, "f", &.{.{ .minimum = 543, .maximum = 542 }})) == null);
    try std.testing.expect((try query("fn f(n:u8)u8{return n;} export fn main()void{}", "f", &.{.{ .minimum = 0, .maximum = 256 }})) == null);
}
test "source integer ranges bound proof work independently of runtime trip count" {
    const source = "fn f(n:u16)u16{var x=n;for(0..255)|i|{for(0..255)|j|{x+=i+j;}}return x;} export fn main()void{}";
    try std.testing.expect((try query(source, "f", &.{.{ .minimum = 0, .maximum = 255 }})) == null);
    try std.testing.expectError(error.UnsupportedForRange, query("fn f()u16{for(0..256)|i|{_=i;}return 0;} export fn main()void{}", "f", &.{}));
}
test "source integer ranges do not hide unknown effects behind unreachable source" {
    for ([_][]const u8{
        "fn f(n:u16)u16{return n;asm {\n nop\n}\n}",
        "fn f(n:u16)u16{for(0..0)|i|{asm {\n nop\n}\n}return n;}",
        "fn g(n:u16)u16{const p:*u16=@ptrFromInt(0xc100);return p.*;} fn f(n:u16)u16{return g(n);}",
    }) |body| {
        const source = try std.mem.concat(ta, u8, &.{ body, " export fn main()void{}" });
        defer ta.free(source);
        try std.testing.expect((try query(source, "f", &.{.{ .minimum = 0, .maximum = 255 }})) == null);
    }
}
test "source integer ranges include raw and screen encoded character lowering" {
    for ([_]u8{ 'A', 'Z', 'a', 'z', '@', '[', '0', ' ' }) |ch| {
        const source = try std.fmt.allocPrint(ta, "fn f()u16{{return '{c}';}} export fn main()void{{}}", .{ch});
        defer ta.free(source);
        const summary = (try query(source, "f", &.{})).?;
        try std.testing.expect(summary.result.contains(ch));
        try std.testing.expect(summary.result.contains(runtime.screenCode(ch)));
    }
}
