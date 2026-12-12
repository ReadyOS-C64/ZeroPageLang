const std = @import("std");
const ast = @import("../../ast.zig");
const frames = @import("frame_layout.zig");

/// Source effect proof for scalar computations. This does not prove machine
/// aliases, readonly storage or CFG lifetime; each consumer must do that too.
/// Unknown effects and recursive call closures fail closed.
pub const Analysis = struct {
    allocator: std.mem.Allocator,
    program: ast.Program,
    states: []State,
    const State = enum { unknown, visiting, pure, impure };

    pub fn init(a: std.mem.Allocator, program: ast.Program) !Analysis {
        const states = try a.alloc(State, program.functions.len);
        @memset(states, .unknown);
        return .{ .allocator = a, .program = program, .states = states };
    }
    pub fn deinit(self: *Analysis) void {
        self.allocator.free(self.states);
    }
    fn scalar(self: Analysis, ty: ast.Type) bool {
        return switch (ty) {
            .bool, .u8, .i8, .u16, .i16, .usize => true,
            .custom => |name| self.program.findEnum(name) != null,
            else => false,
        };
    }
    fn binding(self: Analysis, plan: frames.FrameLayout, name: []const u8) bool {
        const slot = plan.findSlot(name) orelse return false;
        return (slot.kind == .param or slot.kind == .local) and self.scalar(slot.ty);
    }
    fn value(self: Analysis, plan: frames.FrameLayout, v: ast.Value) bool {
        return switch (v) {
            .int, .bool, .char, .enum_literal => true,
            .ident => |name| self.binding(plan, name),
            else => false,
        };
    }
    fn call(self: *Analysis, plan: frames.FrameLayout, c: ast.CallExpr) anyerror!bool {
        const target = self.program.findFunction(c.target) orelse return false;
        if (target.params.len != c.args.len) return false;
        for (c.args) |arg| if (!try self.expr(plan, arg)) return false;
        return self.isPure(c.target);
    }
    fn expr(self: *Analysis, plan: frames.FrameLayout, e: ast.Expr) anyerror!bool {
        return switch (e) {
            .value => |v| self.value(plan, v),
            .add,
            .sub,
            .mul,
            .bit_and,
            .bit_or,
            .bit_xor,
            .shl,
            .shr,
            .eq,
            .ne,
            .lt,
            .lte,
            .gt,
            .gte,
            .bool_and,
            .bool_or,
            => |b| try self.expr(plan, b.lhs.*) and try self.expr(plan, b.rhs.*),
            .bit_not, .not => |inner| self.expr(plan, inner.*),
            .as_cast => |cast| self.scalar(cast.ty) and try self.expr(plan, cast.expr.*),
            .size_of, .align_of, .offset_of => true,
            .call => |c| self.call(plan, c),
            .if_expr => |i| i.payload_name == null and try self.expr(plan, i.condition.*) and
                try self.expr(plan, i.then_expr.*) and try self.expr(plan, i.else_expr.*),
            .switch_expr => |s| blk: {
                if (!try self.expr(plan, s.operand.*)) break :blk false;
                for (s.prongs) |p| {
                    if (p.payload_name != null or !self.selectors(plan, p.selectors) or !try self.expr(plan, p.value)) break :blk false;
                }
                break :blk true;
            },
            .block_expr => |b| self.statements(plan, b.body),
            else => false,
        };
    }
    fn selectors(self: Analysis, plan: frames.FrameLayout, list: []const ast.SwitchSelector) bool {
        for (list) |s| switch (s) {
            .scalar => |v| if (!self.value(plan, v)) return false,
            .range => |r| if (!self.value(plan, r.first) or !self.value(plan, r.last)) return false,
            .else_prong => {},
        };
        return true;
    }
    fn statements(self: *Analysis, plan: frames.FrameLayout, body: []const ast.Stmt) anyerror!bool {
        for (body) |s| switch (s) {
            .var_decl => |v| if (!self.binding(plan, v.name) or !try self.expr(plan, v.init)) return false,
            .assign => |v| if (!self.binding(plan, v.name) or !try self.expr(plan, v.value)) return false,
            .add_assign,
            .sub_assign,
            .mul_assign,
            .bit_and_assign,
            .bit_or_assign,
            .bit_xor_assign,
            .shl_assign,
            .shr_assign,
            => |v| if (!self.binding(plan, v.name) or !try self.expr(plan, v.value)) return false,
            .return_expr, .discard => |e| if (!try self.expr(plan, e)) return false,
            .call => |c| if (!try self.call(plan, c)) return false,
            .if_stmt => |i| if (i.payload_name != null or !try self.expr(plan, i.condition) or
                !try self.statements(plan, i.then_body) or !try self.statements(plan, i.else_body)) return false,
            .while_stmt => |loop| if (!try self.expr(plan, loop.condition) or !try self.statements(plan, loop.body)) return false,
            .switch_stmt => |swt| {
                if (!try self.expr(plan, swt.operand)) return false;
                for (swt.prongs) |p| if (p.payload_name != null or !self.selectors(plan, p.selectors) or !try self.statements(plan, p.body)) return false;
            },
            .break_stmt, .continue_stmt => {},
            .break_expr => |b| if (!try self.expr(plan, b.value)) return false,
            else => return false,
        };
        return true;
    }
    pub fn isPure(self: *Analysis, name: []const u8) anyerror!bool {
        for (self.program.functions, 0..) |f, index| {
            if (!std.mem.eql(u8, f.name, name)) continue;
            switch (self.states[index]) {
                .pure => return true,
                .impure, .visiting => return false,
                .unknown => {},
            }
            self.states[index] = .visiting;
            errdefer self.states[index] = .unknown;
            var result = false;
            defer self.states[index] = if (result) .pure else .impure;
            if ((f.return_type != .void and !self.scalar(f.return_type)) or frames.effectivePolicy(self.program, name) != .static) return false;
            for (f.params) |p| if (!self.scalar(p.ty)) return false;
            var plan = frames.planFunction(self.allocator, self.program, f, .static) catch |err| switch (err) {
                error.OutOfMemory => return err,
                else => return false,
            };
            defer plan.deinit(self.allocator);
            for (plan.slots) |slot| if ((slot.kind == .param or slot.kind == .local) and !self.scalar(slot.ty)) return false;
            result = try self.statements(plan, f.body);
            return result;
        }
        return false;
    }
};

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
fn check(source: []const u8, name: []const u8, want: bool) !void {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    var proof = try Analysis.init(ta, parsed.program);
    defer proof.deinit();
    try std.testing.expectEqual(want, try proof.isPure(name));
    try std.testing.expectEqual(want, try proof.isPure(name));
}
test "scalar purity admits mutable scalars branches loops and pure calls" {
    try check("fn mix(x:u16)u16{return x+3;}fn f(x:u16)u16{var a:u16=x;while(a<7){a+=1;}if(a==9){a=mix(a);}else{a+=2;}return a;}export fn main()void{}", "f", true);
    try check("fn f(x:u8)u16{return switch(x){0=>@as(u16,3),else=>@as(u16,7)};}export fn main()void{}", "f", true);
}
test "scalar purity admits the actual nested benchmark source closure" {
    const text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/calls/nested_static.zp64", ta, .limited(1024 * 1024));
    defer ta.free(text);
    const parsed = try parser.parseSource(ta, text);
    defer parsed.deinit(ta);
    var proof = try Analysis.init(ta, parsed.program);
    defer proof.deinit();
    try std.testing.expect(try proof.isPure("workload_update"));
    try std.testing.expect(try proof.isPure("workload_run"));
    try std.testing.expect(!try proof.isPure("benchmark"));
}
test "scalar purity rejects recursion pointers escaped storage unknown and asm effects" {
    try check("fn f(x:u16)u16{return f(x);}export fn main()void{}", "f", false);
    try check("fn f(x:u16)u16{return g(x);}fn g(x:u16)u16{return f(x);}export fn main()void{}", "f", false);
    try check("fn f(x:*u16)u16{return x.*;}export fn main()void{}", "f", false);
    try check("fn f(x:u16)u16{const p:*u16=&x;return p.*;}export fn main()void{}", "f", false);
    try check("fn f(x:u16)u16{asm {\n nop\n}\n return x;}export fn main()void{}", "f", false);
    try check("fn f(x:u16)u16{return missing(x);}export fn main()void{}", "f", false);
    try check("fn f(x:u16)callconv(.stack)u16{return x;}export fn main()void{}", "f", false);
}
test "scalar purity rejects globals IO and an impure callee without tainting an independent function" {
    try check("const n:u16=7;fn f(x:u16)u16{return x+n;}export fn main()void{}", "f", false);
    const text = "fn io()u16{const p:*volatile u16=@ptrFromInt(0xc100);return p.*;}fn bad(x:u16)u16{return io()+x;}fn good(x:u16)u16{return x+1;}export fn main()void{}";
    const parsed = try parser.parseSource(ta, text);
    defer parsed.deinit(ta);
    var proof = try Analysis.init(ta, parsed.program);
    defer proof.deinit();
    try std.testing.expect(!try proof.isPure("bad"));
    try std.testing.expect(try proof.isPure("good"));
}
