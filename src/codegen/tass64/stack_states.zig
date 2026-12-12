const std = @import("std");
const ast = @import("../../ast.zig");
const frame_layout = @import("frame_layout.zig");
const reachability = @import("reachability.zig");

const Edge = struct { caller: usize, callee: usize };

/// A true entry has both software pointers at the configured base. Only
/// main-reachable static functions with no unknown incoming context qualify.
/// Closed static cycles preserve this state; active stack callers invalidate it.
pub fn knownBaseFunctions(a: std.mem.Allocator, program: ast.Program) ![]bool {
    const known = try a.alloc(bool, program.functions.len);
    errdefer a.free(known);
    @memset(known, false);
    if (!try frame_layout.canRewritePrivateStack(a, program)) return known;
    const main_index = functionIndex(program, "main") orelse return known;
    if (frame_layout.effectivePolicy(program, "main") != .static) return known;

    const barriers = try a.alloc(bool, known.len);
    defer a.free(barriers);
    @memset(barriers, false);
    var graph = Graph{ .a = a, .program = program, .barriers = barriers };
    defer graph.edges.deinit(a);
    for (program.functions, 0..) |function, index| {
        graph.caller = index;
        try graph.walk(function.body);
    }
    // Entry uncertainty flows to callees, but opaque effects also flow back
    // to callers: a later bridge must not reuse stale pointer-state facts.
    var effects_changed = true;
    while (effects_changed) {
        effects_changed = false;
        for (graph.edges.items) |edge| {
            if (barriers[edge.callee] and !barriers[edge.caller]) {
                barriers[edge.caller] = true;
                effects_changed = true;
            }
        }
    }
    const reached = try a.alloc(bool, known.len);
    defer a.free(reached);
    @memset(reached, false);
    reached[main_index] = true;
    var changed = true;
    while (changed) {
        changed = false;
        for (graph.edges.items) |edge| {
            if (reached[edge.caller] and !reached[edge.callee]) {
                reached[edge.callee] = true;
                changed = true;
            }
        }
    }
    for (program.functions, 0..) |function, index|
        known[index] = reached[index] and !barriers[index] and
            frame_layout.effectivePolicy(program, function.name) == .static;
    changed = true;
    while (changed) {
        changed = false;
        for (graph.edges.items) |edge| {
            // A retained ABI root outside main's graph is also an unknown
            // incoming context. Do not assume it is an ordinary main call.
            if (!known[edge.caller] and known[edge.callee]) {
                known[edge.callee] = false;
                changed = true;
            }
        }
    }
    return known;
}

const Context = union(enum) { unvisited, exact: u16, unknown };

/// Exact FP offsets for closed stack callees. A static function's context is
/// its stable SP, whereas a stack function's context is its stable FP. Both
/// kinds of outgoing stack call include the caller's saved-FP link when the
/// caller itself uses a software frame. Static calls preserve their SP.
pub fn knownFrameOffsets(a: std.mem.Allocator, program: ast.Program) ![]?u16 {
    const result = try a.alloc(?u16, program.functions.len);
    errdefer a.free(result);
    @memset(result, null);
    if (!try frame_layout.canRewritePrivateStack(a, program)) return result;
    const main_index = functionIndex(program, "main") orelse return result;
    const capacity = program.zeropage_options.stack.?.size;

    const barriers = try a.alloc(bool, result.len);
    defer a.free(barriers);
    @memset(barriers, false);
    var graph = Graph{ .a = a, .program = program, .barriers = barriers };
    defer graph.edges.deinit(a);
    for (program.functions, 0..) |function, index| {
        graph.caller = index;
        try graph.walk(function.body);
    }
    var changed = true;
    while (changed) {
        changed = false;
        for (graph.edges.items) |edge| {
            if (barriers[edge.callee] and !barriers[edge.caller]) {
                barriers[edge.caller] = true;
                changed = true;
            }
        }
    }
    const reached = try a.alloc(bool, result.len);
    defer a.free(reached);
    @memset(reached, false);
    reached[main_index] = true;
    changed = true;
    while (changed) {
        changed = false;
        for (graph.edges.items) |edge| {
            if (reached[edge.caller] and !reached[edge.callee]) {
                reached[edge.callee] = true;
                changed = true;
            }
        }
    }
    const frames = try a.alloc(?u16, result.len);
    defer a.free(frames);
    const contexts = try a.alloc(Context, result.len);
    defer a.free(contexts);
    for (program.functions, 0..) |function, index| {
        frames[index] = null;
        if (frame_layout.effectivePolicy(program, function.name) == .stack) {
            var layout = try frame_layout.planFunction(a, program, function, .stack);
            defer layout.deinit(a);
            frames[index] = layout.byte_size;
        }
        contexts[index] = if (reached[index] and !barriers[index]) .unvisited else .unknown;
    }
    if (!barriers[main_index] and (frames[main_index] orelse 0) <= capacity)
        contexts[main_index] = .{ .exact = 0 }
    else
        contexts[main_index] = .unknown;

    // Each entry progresses at most unvisited -> exact -> unknown. Conflicting
    // offsets and growing recursive cycles cannot oscillate or select one of
    // their incoming contexts. Retained, unreached callers contribute unknown.
    changed = true;
    while (changed) {
        changed = false;
        for (graph.edges.items) |edge| {
            const incoming: Context = switch (contexts[edge.caller]) {
                .unvisited => continue,
                .unknown => .unknown,
                .exact => |offset| blk: {
                    const next = @as(u32, offset) + if (frames[edge.caller]) |size| @as(u32, size) + 2 else @as(u32, 0);
                    if (next + (frames[edge.callee] orelse 0) > capacity) break :blk .unknown;
                    break :blk .{ .exact = @intCast(next) };
                },
            };
            switch (contexts[edge.callee]) {
                .unknown => {},
                .unvisited => {
                    contexts[edge.callee] = incoming;
                    changed = true;
                },
                .exact => |offset| {
                    if (incoming == .unknown or incoming.exact != offset) {
                        contexts[edge.callee] = .unknown;
                        changed = true;
                    }
                },
            }
        }
    }
    for (contexts, frames, 0..) |context, frame, index| {
        if (frame != null and context == .exact) result[index] = context.exact;
    }
    return result;
}

fn functionIndex(program: ast.Program, name: []const u8) ?usize {
    for (program.functions, 0..) |function, index|
        if (std.mem.eql(u8, function.name, name)) return index;
    return null;
}

const Graph = struct {
    a: std.mem.Allocator,
    program: ast.Program,
    barriers: []bool,
    caller: usize = 0,
    edges: std.ArrayList(Edge) = .empty,

    /// Structural traversal also finds calls in casts, initializers, branch
    /// expressions, aggregate elements and arguments of other calls. Types and
    /// literal values cannot contain executable source calls.
    fn walk(self: *Graph, value: anytype) anyerror!void {
        const T = @TypeOf(value);
        if (T == ast.Type or T == ast.Value) return;
        if (T == ast.CallExpr) {
            if (reachability.findFunctionForCall(self.program, value.target)) |function| {
                try self.edges.append(self.a, .{ .caller = self.caller, .callee = functionIndex(self.program, function.name).? });
            } else self.barriers[self.caller] = true;
        }
        if (T == ast.Stmt) switch (value) {
            // Runtime helpers and foreign code need explicit SP/FP effect
            // contracts before they can preserve an entry-state fact.
            .inline_asm,
            .builtin,
            .reu,
            .heap_reset,
            .heap_free,
            .reu_heap_reset,
            .module_unload,
            .module_unload_dependency,
            .module_release_dependency,
            .module_release_dependency_graph,
            .string_var,
            .string_assign,
            .struct_var,
            => self.barriers[self.caller] = true,
            else => {},
        };
        if (T == ast.Expr) switch (value) {
            .c64_read_petscii,
            .c64_wait_petscii,
            .reu_present,
            .reu_compare,
            .reu_heap_alloc,
            .reu_view,
            .far_view_materialize,
            .far_view_materialize_range,
            .module_load,
            .module_disk_load,
            .module_load_dependency,
            .module_acquire_dependency,
            .module_load_dependency_graph,
            .module_acquire_dependency_graph,
            .module_is_loaded,
            .module_call,
            .heap_alloc,
            => self.barriers[self.caller] = true,
            else => {},
        };
        if (T == ast.Test6502Call) switch (value) {
            .expect_equal_u8, .expect_equal_i8, .expect_equal_u16, .expect_equal_bool => {},
            else => self.barriers[self.caller] = true,
        };
        switch (@typeInfo(T)) {
            .@"struct" => |info| inline for (info.fields) |field| try self.walk(@field(value, field.name)),
            .@"union" => |info| {
                if (info.tag_type) |Tag| {
                    inline for (info.fields) |field| {
                        if (std.meta.activeTag(value) == @field(Tag, field.name)) try self.walk(@field(value, field.name));
                    }
                } else self.barriers[self.caller] = true;
            },
            .pointer => |info| switch (info.size) {
                .one => if (info.child != u8) try self.walk(value.*),
                .slice => if (info.child != u8) {
                    for (value) |item| try self.walk(item);
                },
                else => self.barriers[self.caller] = true,
            },
            .optional => if (value) |item| try self.walk(item),
            .array => for (value) |item| try self.walk(item),
            else => {},
        }
    }
};

fn expectKnown(program: ast.Program, known: []const bool, name: []const u8, expected: bool) !void {
    try std.testing.expectEqual(expected, known[functionIndex(program, name).?]);
}

fn expectFrame(program: ast.Program, frames: []const ?u16, name: []const u8, expected: ?u16) !void {
    try std.testing.expectEqual(expected, frames[functionIndex(program, name).?]);
}

test "frame offsets pass through static helpers in active stack contexts" {
    const parser = @import("../../parser.zig");
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a,
        \\memory { region frames: c64 at 0xc8ff size 128; stack in frames; }
        \\fn leaf(n: u8) callconv(.stack) u16 { return @as(u16, n); }
        \\fn hop(n: u8) callconv(.static) u16 { return leaf(n); }
        \\fn active(n: u8) callconv(.stack) u16 { return hop(n); }
        \\fn driver(n: u8) callconv(.static) u16 { return active(n); }
        \\export fn main() void { _ = driver(0x5a); }
    );
    defer parsed.deinit(a);
    const frames = try knownFrameOffsets(a, parsed.program);
    defer a.free(frames);
    var layout = try frame_layout.planFunction(a, parsed.program, parsed.program.findFunction("active").?, .stack);
    defer layout.deinit(a);
    try expectFrame(parsed.program, frames, "main", null);
    try expectFrame(parsed.program, frames, "driver", null);
    try expectFrame(parsed.program, frames, "active", 0);
    try expectFrame(parsed.program, frames, "hop", null);
    try expectFrame(parsed.program, frames, "leaf", layout.byte_size + 2);
}

test "frame offset joins require every retained caller to agree" {
    const parser = @import("../../parser.zig");
    const a = std.testing.allocator;
    for ([_][]const u8{ "", "var extra: u8 = 0; _ = extra;" }, 0..) |extra, variant| {
        const source = try std.fmt.allocPrint(a,
            \\memory {{ region frames: c64 at 0xc800 size 128; stack in frames; }}
            \\fn leaf(n: u8) callconv(.stack) u8 {{ return n; }}
            \\fn first(n: u8) callconv(.stack) u8 {{ return leaf(n); }}
            \\fn second(n: u8) callconv(.stack) u8 {{ {s} return leaf(n); }}
            \\export fn main() void {{ _ = first(3); _ = second(4); }}
        , .{extra});
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const frames = try knownFrameOffsets(a, parsed.program);
        defer a.free(frames);
        try expectFrame(parsed.program, frames, "first", 0);
        try expectFrame(parsed.program, frames, "second", 0);
        try expectFrame(parsed.program, frames, "leaf", if (variant == 0) 3 else null);
    }
}

test "frame offsets survive static cycles but growing stack recursion is unknown" {
    const parser = @import("../../parser.zig");
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a,
        \\memory { region frames: c64 at 0xc800 size 128; stack in frames; }
        \\fn leaf(n: u8) callconv(.stack) u8 { return n; }
        \\fn first(n: u8) callconv(.static) u8 { if (n > 0) { return second(n - 1); } return leaf(5); }
        \\fn second(n: u8) callconv(.static) u8 { return first(n); }
        \\fn active(n: u8) callconv(.stack) u8 { return first(n); }
        \\fn recursive(n: u8) callconv(.stack) u8 { if (n > 0) { return recursive(n - 1); } return recursive_leaf(n); }
        \\fn recursive_leaf(n: u8) callconv(.stack) u8 { return n; }
        \\export fn main() void { _ = active(3); _ = recursive(3); }
    );
    defer parsed.deinit(a);
    const frames = try knownFrameOffsets(a, parsed.program);
    defer a.free(frames);
    var layout = try frame_layout.planFunction(a, parsed.program, parsed.program.findFunction("active").?, .stack);
    defer layout.deinit(a);
    try expectFrame(parsed.program, frames, "active", 0);
    try expectFrame(parsed.program, frames, "leaf", layout.byte_size + 2);
    try expectFrame(parsed.program, frames, "recursive", null);
    try expectFrame(parsed.program, frames, "recursive_leaf", null);
}

test "frame entry uncertainty propagates forward from unreached retained callers" {
    const parser = @import("../../parser.zig");
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a,
        \\memory { region frames: c64 at 0xc800 size 128; stack in frames; }
        \\fn leaf(n: u8) callconv(.stack) u8 { return n; }
        \\fn active(n: u8) callconv(.stack) u8 { return leaf(n); }
        \\fn retained() callconv(.static) u8 { return active(7); }
        \\fn other(n: u8) callconv(.stack) u8 { return n; }
        \\export fn main() void { _ = active(3); _ = other(4); }
    );
    defer parsed.deinit(a);
    const frames = try knownFrameOffsets(a, parsed.program);
    defer a.free(frames);
    try expectFrame(parsed.program, frames, "active", null);
    try expectFrame(parsed.program, frames, "leaf", null);
    try expectFrame(parsed.program, frames, "other", 0);
}

test "stack main seeds a frame base only within complete region bounds" {
    const parser = @import("../../parser.zig");
    const a = std.testing.allocator;
    for ([_]u16{ 1, 128 }) |capacity| {
        const source = try std.fmt.allocPrint(a,
            \\memory {{ region frames: c64 at 0xc800 size {d}; stack in frames; }}
            \\fn leaf(n: u8) callconv(.stack) u8 {{ return n; }}
            \\export fn main() callconv(.stack) void {{ var value: u8 = 3; _ = leaf(value); }}
        , .{capacity});
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const frames = try knownFrameOffsets(a, parsed.program);
        defer a.free(frames);
        try expectFrame(parsed.program, frames, "main", 0);
        try expectFrame(parsed.program, frames, "leaf", if (capacity == 1) null else 3);
    }
}

test "frame facts reject transitive effects and public or observed memory" {
    const parser = @import("../../parser.zig");
    const a = std.testing.allocator;
    for ([_][]const u8{
        "const c64 = @import(\"c64\");\nmemory { region frames: c64 at 0xc800 size 128; stack in frames; }\nfn leaf(n: u8) callconv(.stack) u8 { return n; }\nfn input() u8 { return c64.keyboard.readPetscii(); }\nfn driver() u8 { _ = input(); return leaf(3); }\nexport fn main() void { _ = driver(); }",
        "const test6502 = @import(\"test6502\");\nmemory { region frames: c64 at 0xc800 size 128; stack in frames; }\nfn leaf(n: u8) callconv(.stack) u8 { return n; }\nexport fn main() void { _ = leaf(3); test6502.expectMemU8(1, 0xf7, 0); }",
        "memory { region frames: c64 at 0xc800 size 128; stack in frames; }\nmodule library abi 1 { export leaf; }\nfn leaf(n: u8) callconv(.stack) u8 { return n; }\nexport fn main() void {}",
    }) |source| {
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const frames = try knownFrameOffsets(a, parsed.program);
        defer a.free(frames);
        for (frames) |frame| try std.testing.expectEqual(@as(?u16, null), frame);
    }
}

test "base state reaches pure static cycles and expression calls" {
    const parser = @import("../../parser.zig");
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a,
        \\memory { region frames: c64 at 0xc8ff size 128; stack in frames; }
        \\fn leaf(n: u8) callconv(.stack) u8 { return n + 3; }
        \\fn first(n: u8) callconv(.static) u8 { if (n > 0) { return second(n - 1); } return leaf(n); }
        \\fn second(n: u8) callconv(.static) u8 { return first(n); }
        \\fn unused() callconv(.static) u8 { return leaf(0); }
        \\export fn main() void { const value: u8 = @as(u8, first(3)); _ = value; }
    );
    defer parsed.deinit(a);
    const known = try knownBaseFunctions(a, parsed.program);
    defer a.free(known);
    try expectKnown(parsed.program, known, "main", true);
    try expectKnown(parsed.program, known, "first", true);
    try expectKnown(parsed.program, known, "second", true);
    try expectKnown(parsed.program, known, "leaf", false);
    try expectKnown(parsed.program, known, "unused", false);
}

test "mixed stack incoming edges invalidate the static cycle" {
    const parser = @import("../../parser.zig");
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a,
        \\memory { region frames: c64 at 0xc800 size 128; stack in frames; }
        \\fn leaf(n: u8) callconv(.stack) u8 { return n + 1; }
        \\fn first(n: u8) callconv(.static) u8 { if (n > 0) { return second(n - 1); } return leaf(n); }
        \\fn second(n: u8) callconv(.static) u8 { return first(n); }
        \\fn active() callconv(.stack) u8 { return second(1); }
        \\export fn main() void { _ = first(2); _ = active(); }
    );
    defer parsed.deinit(a);
    const known = try knownBaseFunctions(a, parsed.program);
    defer a.free(known);
    try expectKnown(parsed.program, known, "main", true);
    try expectKnown(parsed.program, known, "first", false);
    try expectKnown(parsed.program, known, "second", false);
    try expectKnown(parsed.program, known, "active", false);
}

test "opaque effects propagate back to callers before subsequent calls" {
    const parser = @import("../../parser.zig");
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a,
        \\const c64 = @import("c64");
        \\memory { region frames: c64 at 0xc800 size 128; stack in frames; }
        \\fn leaf(n: u8) callconv(.stack) u8 { return n + 1; }
        \\fn input() u8 { return c64.keyboard.readPetscii(); }
        \\fn driver() u8 { _ = input(); return leaf(3); }
        \\export fn main() void { _ = driver(); _ = leaf(4); }
    );
    defer parsed.deinit(a);
    try std.testing.expect(try frame_layout.canRewritePrivateStack(a, parsed.program));
    const known = try knownBaseFunctions(a, parsed.program);
    defer a.free(known);
    for (known) |value| try std.testing.expect(!value);
}

test "stack main and frame observers cannot seed base facts" {
    const parser = @import("../../parser.zig");
    const a = std.testing.allocator;
    for ([_][]const u8{
        "memory { region frames: c64 at 0xc800 size 128; stack in frames; }\nfn leaf(n: u8) callconv(.stack) u8 { return n; }\nfn driver() u8 { return leaf(3); }\nexport fn main() callconv(.stack) void { _ = driver(); }",
        "const test6502 = @import(\"test6502\");\nmemory { region frames: c64 at 0xc800 size 128; stack in frames; }\nfn leaf(n: u8) callconv(.stack) u8 { return n; }\nexport fn main() void { _ = leaf(3); test6502.expectMemU8(1, 0xf7, 0); }",
    }) |source| {
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const known = try knownBaseFunctions(a, parsed.program);
        defer a.free(known);
        for (known) |value| try std.testing.expect(!value);
    }
}

test "unreached retained callers do not supply a base-state fact" {
    const parser = @import("../../parser.zig");
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a,
        \\memory { region frames: c64 at 0xc800 size 128; stack in frames; }
        \\fn leaf(n: u16) callconv(.stack) u16 { return n; }
        \\fn driver(n: u16) callconv(.static) u16 { return leaf(n); }
        \\fn alternate() callconv(.static) u16 { return driver(0); }
        \\export fn main() void { _ = driver(3); }
    );
    defer parsed.deinit(a);
    const known = try knownBaseFunctions(a, parsed.program);
    defer a.free(known);
    try expectKnown(parsed.program, known, "main", true);
    try expectKnown(parsed.program, known, "alternate", false);
    try expectKnown(parsed.program, known, "driver", false);
}

/// Determine the sensitivity of EVERY originally exact numeric entry to this
/// candidate frame's size. A constant coefficient on every incoming path
/// preserves that equality for any combination of independently selected
/// one-byte reductions. This avoids both accidental numeric coincidences and
/// a blanket rejection of unrelated stable regions. Calls/entries/barriers
/// use the original complete source graph; no allocation or ABI is assumed.
pub fn canKeepWordMathInRegisters(allocator: std.mem.Allocator, program: ast.Program, name: []const u8) !bool {
    if (program.functions.len == 0 or program.functions.len > 128 or
        !try frame_layout.canElideLiteralMathScratch(allocator, program)) return false;
    const wanted = functionIndex(program, name) orelse return false;
    const main_index = functionIndex(program, "main") orelse return false;
    if (frame_layout.effectivePolicy(program, name) != .stack) return false;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const n = program.functions.len;
    const barriers = try a.alloc(bool, n);
    @memset(barriers, false);
    var graph = Graph{ .a = a, .program = program, .barriers = barriers };
    for (program.functions, 0..) |function, index| {
        graph.caller = index;
        try graph.walk(function.body);
    }
    if (graph.edges.items.len > 4096) return false;
    var changed = true;
    while (changed) {
        changed = false;
        for (graph.edges.items) |edge| if (barriers[edge.callee] and !barriers[edge.caller]) {
            barriers[edge.caller] = true;
            changed = true;
        };
    }
    const reached = try a.alloc(bool, n);
    @memset(reached, false);
    reached[main_index] = true;
    changed = true;
    while (changed) {
        changed = false;
        for (graph.edges.items) |edge| if (reached[edge.caller] and !reached[edge.callee]) {
            reached[edge.callee] = true;
            changed = true;
        };
    }
    const old_sizes = try a.alloc(?u16, n);
    const numeric = try a.alloc(Context, n);
    const coefficient = try a.alloc(Context, n);
    for (program.functions, 0..) |function, index| {
        old_sizes[index] = null;
        if (frame_layout.effectivePolicy(program, function.name) == .stack) {
            // Reserve original scratch in this view. No context query may
            // depend recursively on the new layout it is deciding.
            var old = frame_layout.planFunctionWithReservedWordScratch(a, program, function, .stack) catch |err| switch (err) {
                error.OutOfMemory => return err,
                else => return false,
            };
            defer old.deinit(a);
            old_sizes[index] = old.byte_size;
            if (index == wanted) {
                const scratch = old.findSlot("zeropage_math_tmp") orelse return false;
                if (scratch.size != 1 or old.byte_size == 0) return false;
            }
        }
        numeric[index] = if (reached[index] and !barriers[index]) .unvisited else .unknown;
        coefficient[index] = numeric[index];
    }
    if (barriers[main_index]) return false;
    numeric[main_index] = .{ .exact = 0 };
    coefficient[main_index] = .{ .exact = 0 };
    changed = true;
    while (changed) {
        changed = false;
        for (graph.edges.items) |edge| for ([_][]Context{ numeric, coefficient }, 0..) |contexts, kind| {
            const incoming: Context = switch (contexts[edge.caller]) {
                .unvisited => continue,
                .unknown => .unknown,
                .exact => |value| blk: {
                    const amount: u32 = if (kind == 0)
                        (if (old_sizes[edge.caller]) |size| @as(u32, size) + 2 else 0)
                    else
                        (if (edge.caller == wanted) 1 else 0);
                    const next = @as(u32, value) + amount;
                    if (next > 65535) break :blk .unknown;
                    break :blk .{ .exact = @intCast(next) };
                },
            };
            if (includeAllocationContext(&contexts[edge.callee], incoming)) changed = true;
        };
    }
    // Preserve ALL existing exact contexts, even those outside this frame's
    // own path. Each independently chosen reduction has a fixed coefficient
    // here, so their sum cannot split an old equality after frame planning.
    for (numeric, coefficient) |address, factor| {
        if (address == .exact and factor != .exact) return false;
    }
    if (numeric[wanted] != .exact) return false;
    const bound = @as(u32, numeric[wanted].exact) + old_sizes[wanted].? - 1;
    return bound <= program.zeropage_options.stack.?.size;
}

fn includeAllocationContext(destination: *Context, incoming: Context) bool {
    if (incoming == .unvisited) return false;
    switch (destination.*) {
        .unknown => return false,
        .unvisited => destination.* = incoming,
        .exact => |value| {
            if (incoming == .exact and incoming.exact == value) return false;
            destination.* = .unknown;
        },
    }
    return true;
}
