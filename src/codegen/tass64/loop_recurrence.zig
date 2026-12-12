const std = @import("std");
const ast = @import("../../ast.zig");
const frames = @import("frame_layout.zig");
const roots = @import("reachability.zig");

/// Coefficients describe ordinary u16 wrapping arithmetic, not CPU flags.
/// The original AST/types remain authoritative and are never rewritten here.
pub const Form = struct {
    state: u16 = 0,
    index: u16 = 0,
    constant: u16 = 0,
    fn add(a: Form, b: Form) Form {
        return .{ .state = a.state +% b.state, .index = a.index +% b.index, .constant = a.constant +% b.constant };
    }
    fn scale(a: Form, k: u16) Form {
        return .{ .state = a.state *% k, .index = a.index *% k, .constant = a.constant *% k };
    }
    fn literal(a: Form) bool {
        return a.state == 0 and a.index == 0;
    }
};
pub const Shape = struct {
    state: []const u8,
    index: []const u8,
    count: []const u8,
    seed: []const u8,
    update: Form,
    helpers: [32]?[]const u8 = @splat(null),
    helper_count: usize = 0,
};
const Binding = struct { form: Form, mutable: bool = false };
const Env = std.StringHashMap(Binding);
const Summary = struct {
    a: std.mem.Allocator,
    program: ast.Program,
    helpers: *std.ArrayList([]const u8),
    steps: *usize,
    retained_calls: bool = false,
    fn expr(self: Summary, env: Env, e: ast.Expr, active: []const []const u8) anyerror!?Form {
        self.steps.* += 1;
        if (self.steps.* > 8192) return null;
        return switch (e) {
            .value => |v| switch (v) {
                .int => |n| Form{ .constant = n },
                .ident => |name| if (env.get(name)) |b| b.form else null,
                else => null,
            },
            .add, .sub, .mul => |b| blk: {
                const left = (try self.expr(env, b.lhs.*, active)) orelse break :blk null;
                const right = (try self.expr(env, b.rhs.*, active)) orelse break :blk null;
                break :blk switch (e) {
                    .add => left.add(right),
                    .sub => left.add(right.scale(65535)),
                    .mul => if (left.literal()) right.scale(left.constant) else if (right.literal()) left.scale(right.constant) else null,
                    else => unreachable,
                };
            },
            .shl => |b| blk: {
                const left = (try self.expr(env, b.lhs.*, active)) orelse break :blk null;
                const right = (try self.expr(env, b.rhs.*, active)) orelse break :blk null;
                if (!right.literal() or right.constant >= 16) break :blk null;
                break :blk left.scale(@as(u16, 1) << @as(u4, @intCast(right.constant)));
            },
            .as_cast => |c| if (c.ty == .u16) self.expr(env, c.expr.*, active) else null,
            .call => |c| self.call(env, c, active),
            else => null,
        };
    }
    fn call(self: Summary, env: Env, c: ast.CallExpr, active: []const []const u8) anyerror!?Form {
        if (active.len >= 32) return null;
        for (active) |name| if (std.mem.eql(u8, name, c.target)) return null;
        const f = self.program.findFunction(c.target) orelse return null;
        if (f.return_type != .u16 or !privateArithmetic(self.program, f, self.retained_calls) or
            (!self.retained_calls and frames.effectivePolicy(self.program, f.name) != .static) or f.params.len != c.args.len or f.body.len == 0) return null;
        var recorded = false;
        for (self.helpers.items) |name| if (std.mem.eql(u8, name, f.name)) {
            recorded = true;
        };
        if (!recorded) {
            if (self.helpers.items.len == 32) return null;
            try self.helpers.append(self.a, f.name);
        }
        var locals = Env.init(self.a);
        const chain = try self.a.alloc([]const u8, active.len + 1);
        @memcpy(chain[0..active.len], active);
        chain[active.len] = f.name;
        for (f.params, c.args) |p, e| {
            if (p.ty != .u16 or locals.contains(p.name)) return null;
            const form = (try self.expr(env, e, active)) orelse return null;
            // Parameters are immutable bindings in the supported source model.
            try locals.put(p.name, .{ .form = form });
        }
        for (f.body, 0..) |stmt, i| switch (stmt) {
            .var_decl => |v| {
                if (v.ty == null or v.ty.? != .u16 or locals.contains(v.name)) return null;
                const form = (try self.expr(locals, v.init, chain)) orelse return null;
                try locals.put(v.name, .{ .form = form, .mutable = v.mutable });
            },
            .assign => |v| {
                const binding = locals.get(v.name) orelse return null;
                if (!binding.mutable) return null;
                const form = (try self.expr(locals, v.value, chain)) orelse return null;
                try locals.put(v.name, .{ .form = form, .mutable = true });
            },
            .return_expr => |e| return if (i + 1 == f.body.len) self.expr(locals, e, chain) else null,
            else => return null,
        };
        return null;
    }
};
fn ident(e: ast.Expr) ?[]const u8 {
    return if (e == .value and e.value == .ident) e.value.ident else null;
}
fn integer(e: ast.Expr, n: u16) bool {
    return e == .value and e.value == .int and e.value.int == n;
}
fn same(a: ?[]const u8, b: []const u8) bool {
    return if (a) |s| std.mem.eql(u8, s, b) else false;
}

/// Summarize a bounded scalar recurrence and its acyclic private helper closure.
/// This is a source algebra proof only; it authorizes no machine edit or
/// deletion of public interfaces, frame bytes, source events or real IO.
pub fn analyze(a: std.mem.Allocator, program: ast.Program, f: ast.Function) !?Shape {
    return analyzeInternal(a, program, f, false);
}

fn privateArithmetic(program: ast.Program, f: ast.Function, retained: bool) bool {
    const reason = roots.rootReason(program, f) orelse return true;
    return retained and std.mem.eql(u8, reason, "explicit_abi_policy");
}

/// Source algebra only for a consumer retaining the actual complete private
/// configured interface/call/frame. It does not authorize pruning interfaces
/// or waive native effect, parameter, alias, flag or image proofs.
pub fn analyzeRetainedCalls(a: std.mem.Allocator, program: ast.Program, f: ast.Function) !?Shape {
    return analyzeInternal(a, program, f, true);
}

fn analyzeInternal(a: std.mem.Allocator, program: ast.Program, f: ast.Function, retained: bool) !?Shape {
    if (f.return_type != .u16 or f.params.len != 2 or f.body.len != 4 or
        !privateArithmetic(program, f, retained) or frames.effectivePolicy(program, f.name) != .static) return null;
    const ss = f.body;
    if (ss[0] != .var_decl or ss[1] != .var_decl or ss[2] != .while_stmt or ss[3] != .return_expr) return null;
    const state = ss[0].var_decl;
    const index = ss[1].var_decl;
    if (!state.mutable or !index.mutable or state.ty == null or state.ty.? != .u16 or
        index.ty == null or index.ty.? != .u16 or !integer(index.init, 0) or !same(ident(ss[3].return_expr), state.name)) return null;
    const seed = ident(state.init) orelse return null;
    const loop = ss[2].while_stmt;
    if (loop.condition != .lt or !same(ident(loop.condition.lt.lhs.*), index.name) or loop.body.len != 2) return null;
    const count = ident(loop.condition.lt.rhs.*) orelse return null;
    for (f.params) |p| {
        if (!(p.ty == .u16 and std.mem.eql(u8, p.name, seed)) and !(p.ty == .u8 and std.mem.eql(u8, p.name, count))) return null;
    }
    if (std.mem.eql(u8, state.name, index.name) or std.mem.eql(u8, seed, count) or
        loop.body[0] != .assign or !std.mem.eql(u8, loop.body[0].assign.name, state.name) or
        loop.body[1] != .add_assign or !std.mem.eql(u8, loop.body[1].add_assign.name, index.name) or !integer(loop.body[1].add_assign.value, 1)) return null;
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const temp = arena.allocator();
    var env = Env.init(temp);
    try env.put(state.name, .{ .form = .{ .state = 1 }, .mutable = true });
    try env.put(index.name, .{ .form = .{ .index = 1 }, .mutable = true });
    var helpers: std.ArrayList([]const u8) = .empty;
    var steps: usize = 0;
    const summary: Summary = .{ .a = temp, .program = program, .helpers = &helpers, .steps = &steps, .retained_calls = retained };
    const form = (try summary.expr(env, loop.body[0].assign.value, &.{f.name})) orelse return null;
    if (form.state != 1 and form.state != 2) return null;
    var result: Shape = .{ .state = state.name, .index = index.name, .count = count, .seed = seed, .update = form, .helper_count = helpers.items.len };
    for (helpers.items, 0..) |name, i| result.helpers[i] = name;
    return result;
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const head = "fn run(seed:u16,count:u8)u16{var state:u16=seed;var i:u16=0;while(i<count){";
const tail = "i+=1;}return state;}export fn main()void{_=run(3,7);}";
fn check(src: []const u8, expected: ?Form) !void {
    const p = try parser.parseSource(ta, src);
    defer p.deinit(ta);
    const actual = try analyze(ta, p.program, p.program.findFunction("run").?);
    try std.testing.expectEqual(expected != null, actual != null);
    if (actual) |s| try std.testing.expectEqualDeep(expected.?, s.update);
}
test "recurrence summary follows complete word arithmetic and private nested mutable helpers" {
    try check(head ++ "state=state+i+0x8103;" ++ tail, .{ .state = 1, .index = 1, .constant = 0x8103 });
    try check("fn mix(word:u16,salt:u16)u16{const adjusted:u16=salt+0x305;return word+adjusted;}fn update(s:u16,x:u16)u16{var delta:u16=x;delta=delta+delta;delta=delta+delta;const left:u16=s+delta;const right:u16=mix(left,x);return right+left;}" ++ head ++ "state=update(state,i);" ++ tail, .{ .state = 2, .index = 9, .constant = 0x305 });
    try check(head ++ "state=state+(i<<3)+i-65535;" ++ tail, .{ .state = 1, .index = 9, .constant = 1 });
}
test "recurrence summary preserves wrapping coefficients instead of host integer arithmetic" {
    try check(head ++ "state=state+i*65535+i*2+65535+2;" ++ tail, .{ .state = 1, .index = 1, .constant = 1 });
}
test "recurrence summary rejects nonlinear narrowing masks count dependencies and source effects" {
    for ([_][]const u8{
        "state=state*i;", "state=state+count;", "state=state+@as(u8,i);", "state=state+(i&255);", "state=state+unknown(i);", "state=state*3;",
    }) |body| {
        const src = try std.mem.concat(ta, u8, &.{ head, body, tail });
        defer ta.free(src);
        try check(src, null);
    }
}
test "recurrence summary retains public configured stack recursive and pointer helper interfaces" {
    for ([_][]const u8{
        "export fn step(x:u16)u16{return x+3;}",
        "fn step(x:u16)callconv(.static)u16{return x+3;}",
        "fn step(x:u16)callconv(.stack)u16{return x+3;}",
        "fn step(x:u16)u16{return step(x);}",
        "fn step(x:u16)u16{const p:*u16=&x;return p.*;}",
        "fn step(x:u16)u16{const y:u8=3;return x+@as(u16,y);}",
    }) |helper| {
        const src = try std.mem.concat(ta, u8, &.{ helper, head, "state=state+step(i);", tail });
        defer ta.free(src);
        try check(src, null);
    }
}
test "recurrence summary rejects changed bounds widths escapes and visible loop results" {
    for ([_][2][]const u8{
        .{ "i<count", "i<=count" },              .{ "var i:u16", "var i:u8" },                                                         .{ "i+=1", "i+=2" },
        .{ "return state;", "return state+i;" }, .{ "fn run(seed:u16,count:u8)u16", "fn run(seed:u16,count:u8)callconv(.static)u16" }, .{ "fn run", "export fn run" },
        .{ "var state:u16", "var state:u8" },
    }) |edit| {
        const src = try std.mem.replaceOwned(u8, ta, head ++ "state=state+i;" ++ tail, edit[0], edit[1]);
        defer ta.free(src);
        try check(src, null);
    }
}

test "recurrence summary recognizes the original nested static benchmark source" {
    const text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/calls/nested_static.zp64", ta, .limited(1024 * 1024));
    defer ta.free(text);
    const p = try parser.parseSource(ta, text);
    defer p.deinit(ta);
    const actual = (try analyze(ta, p.program, p.program.findFunction("workload_run").?)) orelse return error.MissingSummary;
    try std.testing.expectEqualDeep(Form{ .state = 2, .index = 9, .constant = 0x305 }, actual.update);
}

test "recurrence summary bounds repeated acyclic helper expansion work" {
    for ([_]usize{ 4, 14 }) |depth| {
        var text: std.Io.Writer.Allocating = .init(ta);
        defer text.deinit();
        for (0..depth) |i| try text.writer.print("fn f{d}(x:u16)u16{{return f{d}(x)+f{d}(x);}}", .{ i, i + 1, i + 1 });
        try text.writer.print("fn f{d}(x:u16)u16{{return x;}}", .{depth});
        try text.writer.writeAll(head ++ "state=state+f0(i);" ++ tail);
        try check(text.written(), if (depth == 4) Form{ .state = 1, .index = 16 } else null);
    }
}
