const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("leaf_region_layout.zig");

// A late, fixed-extent application leaf transform. The original source and
// complete native packets are both certificates; neither supplies narrower
// parameter types or a license to observe changed code. In particular array
// declarations are NOT index bounds. Reuse R228's full-program origin query.
const Prefix = struct { threshold: u8, amount: u8 };
const Group = struct { keys: [32]u8 = undefined, count: usize = 0, amount: u8 = 0 };
const Plan = struct {
    base: []const u8,
    selector: []const u8,
    state: []const u8,
    prefix: [8]Prefix = undefined,
    prefix_count: usize = 0,
    groups: [8]Group = undefined,
    group_count: usize = 0,
    entries: [32]u8 = [_]u8{0} ** 32,
    count: usize = 0,
};
fn trim(raw: []const u8) []const u8 {
    return std.mem.trim(u8, raw, " \t\r");
}
fn ident(expr: ast.Expr, name: []const u8) bool {
    return expr == .value and expr.value == .ident and std.mem.eql(u8, expr.value.ident, name);
}
fn integer(expr: ast.Expr) ?u16 {
    return if (expr == .value and expr.value == .int) expr.value.int else null;
}
fn addition(body: []const ast.Stmt, state: []const u8) ?u8 {
    if (body.len != 1) return null;
    const value = switch (body[0]) {
        .assign => |set| blk: {
            if (!std.mem.eql(u8, set.name, state) or set.value != .add or !ident(set.value.add.lhs.*, state)) return null;
            break :blk set.value.add.rhs.*;
        },
        .add_assign => |set| if (std.mem.eql(u8, set.name, state)) set.value else return null,
        else => return null,
    };
    const amount = integer(value) orelse return null;
    // Zero must remain a no-write default, never an arithmetic alternative.
    return if (amount > 0 and amount <= 255) @intCast(amount) else null;
}
fn keys(expr: ast.Expr, selector: []const u8, group: *Group) bool {
    if (expr == .bool_or) return keys(expr.bool_or.lhs.*, selector, group) and keys(expr.bool_or.rhs.*, selector, group);
    if (expr != .eq or !ident(expr.eq.lhs.*, selector) or group.count == group.keys.len) return false;
    const key = integer(expr.eq.rhs.*) orelse return false;
    if (key >= 32 or (group.count > 0 and group.keys[group.count - 1] >= key)) return false;
    group.keys[group.count] = @intCast(key);
    group.count += 1;
    return true;
}
fn sourcePlan(function: ast.Function) ?Plan {
    if (function.exported or function.return_type != .u16 or function.params.len != 2 or
        function.params[0].ty != .u16 or function.params[1].ty != .u8 or function.body.len < 3 or
        function.body[0] != .var_decl) return null;
    const local = function.body[0].var_decl;
    if (!local.mutable or (local.ty != null and local.ty.? != .u16) or !ident(local.init, function.params[0].name) or
        std.mem.eql(u8, local.name, function.params[0].name) or std.mem.eql(u8, local.name, function.params[1].name)) return null;
    var plan = Plan{ .base = function.params[0].name, .selector = function.params[1].name, .state = local.name };
    const last = function.body[function.body.len - 1];
    if (last != .return_expr or !ident(last.return_expr, plan.state)) return null;
    for (function.body[1 .. function.body.len - 2]) |statement| {
        if (statement != .if_stmt or plan.prefix_count == plan.prefix.len) return null;
        const branch = statement.if_stmt;
        if (branch.payload_name != null or branch.else_body.len != 0 or branch.condition != .gte or !ident(branch.condition.gte.lhs.*, plan.selector)) return null;
        const threshold = integer(branch.condition.gte.rhs.*) orelse return null;
        if (threshold > 255) return null;
        plan.prefix[plan.prefix_count] = .{ .threshold = @intCast(threshold), .amount = addition(branch.then_body, plan.state) orelse return null };
        plan.prefix_count += 1;
    }
    var tail: []const ast.Stmt = function.body[function.body.len - 2 .. function.body.len - 1];
    while (tail.len != 0) {
        if (tail.len != 1 or tail[0] != .if_stmt or plan.group_count == plan.groups.len) return null;
        const branch = tail[0].if_stmt;
        if (branch.payload_name != null) return null;
        var group = Group{ .amount = addition(branch.then_body, plan.state) orelse return null };
        if (!keys(branch.condition, plan.selector, &group) or group.count < 2) return null;
        for (group.keys[0..group.count]) |key| {
            if (plan.entries[key] != 0) return null;
            plan.entries[key] = group.amount;
            plan.count = @max(plan.count, @as(usize, key) + 1);
        }
        plan.groups[plan.group_count] = group;
        plan.group_count += 1;
        tail = branch.else_body;
    }
    // The original default path leaves C from its final CMP. A single upper
    // guard and the no-add holes preserve it only when that CMP is the maximum.
    if (plan.group_count < 2) return null;
    const final = plan.groups[plan.group_count - 1];
    if (@as(usize, final.keys[final.count - 1]) + 1 != plan.count) return null;
    return plan;
}

const Cursor = struct {
    nodes: []const layout.Line,
    index: usize = 0,
    fn take(self: *Cursor, text: []const u8) bool {
        if (self.index >= self.nodes.len or !std.mem.eql(u8, self.nodes[self.index].text, text)) return false;
        self.index += 1;
        return true;
    }
    fn formatted(self: *Cursor, a: std.mem.Allocator, comptime format: []const u8, args: anytype) !bool {
        const text = try std.fmt.allocPrint(a, format, args);
        defer a.free(text);
        return self.take(text);
    }
    fn target(self: *Cursor, op: []const u8) ?[]const u8 {
        if (self.index >= self.nodes.len) return null;
        const text = self.nodes[self.index].text;
        if (text.len <= op.len or !std.mem.eql(u8, text[0..op.len], op) or text[op.len] != ' ') return null;
        const name = text[op.len + 1 ..];
        const parsed = machine.parseOperand(name);
        if (parsed != .direct or parsed.direct.offset != 0 or !std.mem.eql(u8, parsed.direct.name, name)) return null;
        self.index += 1;
        return name;
    }
    fn labelAt(self: *Cursor, a: std.mem.Allocator, name: []const u8) !bool {
        return self.formatted(a, "{s}:", .{name});
    }
    fn wordAdd(self: *Cursor, a: std.mem.Allocator, state: []const u8, amount: u8) !bool {
        return try self.formatted(a, "lda {s}", .{state}) and self.take("clc") and
            try self.formatted(a, "adc #{d}", .{amount}) and self.take("pha") and self.take("txa") and
            self.take("adc #0") and self.take("tax") and self.take("pla") and
            try self.formatted(a, "sta {s}", .{state}) and try self.formatted(a, "stx {s}+1", .{state});
    }
};

fn isolated(lines: []const []const u8, nodes: []const layout.Line, owner: []const u8, first: usize, end: usize, tail: ?CertifiedTail) bool {
    for (nodes) |node| {
        if (layout.label(node.text)) |name| {
            var definitions: usize = 0;
            for (lines, 0..) |raw, index| {
                const text = trim(raw);
                if (layout.label(text)) |defined| {
                    if (std.ascii.eqlIgnoreCase(name, defined)) definitions += 1;
                    continue;
                }
                if (text.len == 0 or text[0] == ';') continue;
                if (machine.Instruction.parse(text)) |inst| {
                    if ((inst.op == .jmp or inst.op == .jsr or layout.conditional(inst.op)) and inst.operand == .direct and
                        inst.operand.direct.offset == 0 and std.ascii.eqlIgnoreCase(inst.operand.direct.name, name) and
                        ((index > first and index < end) or (std.mem.eql(u8, name, owner) and inst.op == .jsr))) continue;
                }
                // A consumer supplies this ONLY after exact full producer
                // replay binds the actual generated cold JMP. It remains a
                // tail continuation, not an ordinary source JSR or entry.
                if (tail) |t| if (index == t.raw and std.mem.eql(u8, owner, t.owner) and std.mem.eql(u8, name, owner)) {
                    const jump = machine.Instruction.parse(text) orelse return false;
                    if (jump.op == .jmp and jump.operand == .direct and jump.operand.direct.offset == 0 and std.mem.eql(u8, jump.operand.direct.name, owner)) continue;
                };
                if (layout.tokenPresent(text, name)) return false;
            }
            if (definitions != 1) return false;
        } else {
            const inst = machine.Instruction.parse(node.text) orelse return false;
            if (inst.op == .jsr or inst.op == .brk or inst.op == .rti) return false;
        }
    }
    return true;
}

// Match every original instruction, not just the attractive compare chain.
// The initial copy and every unchanged prefix add maintain X == state.high.
fn nativeTail(a: std.mem.Allocator, graph: layout.Analysis, owner: []const u8, plan: Plan, base: []const u8, selector: []const u8, state: []const u8) !?usize {
    var cursor = Cursor{ .nodes = graph.nodes.items };
    if (!try cursor.labelAt(a, owner) or !try cursor.formatted(a, "ldx {s}+1", .{base}) or
        !try cursor.formatted(a, "lda {s}", .{base}) or !try cursor.formatted(a, "sta {s}", .{state}) or
        !try cursor.formatted(a, "stx {s}+1", .{state})) return null;
    for (plan.prefix[0..plan.prefix_count]) |prefix| {
        if (!try cursor.formatted(a, "lda {s}", .{selector}) or !try cursor.formatted(a, "cmp #{d}", .{prefix.threshold})) return null;
        const yes = cursor.target("bcs") orelse return null;
        const no = cursor.target("jmp") orelse return null;
        if (!try cursor.labelAt(a, yes) or !try cursor.wordAdd(a, state, prefix.amount)) return null;
        const done = cursor.target("jmp") orelse return null;
        if (!try cursor.labelAt(a, no) or !try cursor.labelAt(a, done)) return null;
    }
    const start = cursor.index;
    if (!try cursor.formatted(a, "lda {s}", .{selector})) return null;
    var dones: [8][]const u8 = undefined;
    for (plan.groups[0..plan.group_count], 0..) |group, g| {
        var yes: ?[]const u8 = null;
        for (group.keys[0..group.count], 0..) |key, k| {
            if (!try cursor.formatted(a, "cmp #{d}", .{key})) return null;
            if (k + 1 < group.count) {
                const rhs = cursor.target("bne") orelse return null;
                const target = cursor.target("jmp") orelse return null;
                if (yes) |old| {
                    if (!std.mem.eql(u8, old, target)) return null;
                } else yes = target;
                if (!try cursor.labelAt(a, rhs)) return null;
            } else {
                const target = cursor.target("beq") orelse return null;
                if (!std.mem.eql(u8, yes orelse return null, target)) return null;
            }
        }
        const no = cursor.target("jmp") orelse return null;
        if (!try cursor.labelAt(a, yes.?) or !try cursor.wordAdd(a, state, group.amount)) return null;
        dones[g] = cursor.target("jmp") orelse return null;
        if (!try cursor.labelAt(a, no)) return null;
    }
    var g = plan.group_count;
    while (g > 0) {
        g -= 1;
        if (!try cursor.labelAt(a, dones[g])) return null;
    }
    if (!try cursor.formatted(a, "lda {s}", .{state}) or !cursor.take("rts") or !cursor.take("rts") or cursor.index != cursor.nodes.len) return null;
    return start;
}

/// A finite pure word projection can become a recurrence at a separately
/// certified sequential call site. Normal helper code/entry stays untouched.
/// The source family and its ordinary word-add semantics are shared with the
/// existing selector lowering; no enum bounds or narrowed formal types.
pub const Recurrence = struct {
    base: []const u8,
    selector: []const u8,
    state: []const u8,
    count: u8,
    offsets: [32]u16 = @splat(0),
    steps: [31]u8 = @splat(0),
};
pub fn recurrenceProjection(function: ast.Function, count: u8) ?Recurrence {
    if (count < 2 or count > 32) return null;
    const plan = sourcePlan(function) orelse return null;
    var result = Recurrence{ .base = plan.base, .selector = plan.selector, .state = plan.state, .count = count };
    for (0..count) |i| {
        var amount: u16 = if (i < plan.count) plan.entries[i] else 0;
        for (plan.prefix[0..plan.prefix_count]) |p| if (i >= p.threshold) {
            amount += p.amount;
        };
        result.offsets[i] = amount;
        if (i == 0) {
            if (amount != 0) return null;
        } else {
            if (amount < result.offsets[i - 1] or amount - result.offsets[i - 1] > 255) return null;
            result.steps[i - 1] = @intCast(amount - result.offsets[i - 1]);
        }
    }
    return result;
}
fn skipLabels(c: *Cursor) void {
    while (c.index < c.nodes.len and layout.label(c.nodes[c.index].text) != null) c.index += 1;
}
/// Exact native certificate for the current coalesced/spill-forwarded source
/// family. GuardedLookups independently certifies this immutable table and
/// source payload. Each prefix is an actual binary word addition, with X
/// carrying high; the tail's CMP upper guard establishes C=0 for its ADC.
/// There are no incoming A/X/NZ/C dependencies or Y/SP/D/I/V observations.
/// D=1 is NOT reassociated: a new private entry must run the original body.
pub fn recurrenceNative(a: std.mem.Allocator, function: ast.Function, count: u8, graph: layout.Analysis, table: []const u8) !?Recurrence {
    if (!graph.complete) return null;
    const plan = sourcePlan(function) orelse return null;
    const result = recurrenceProjection(function, count) orelse return null;
    const base = try std.fmt.allocPrint(a, "{s}_{s}", .{ function.name, plan.base });
    defer a.free(base);
    const index = try std.fmt.allocPrint(a, "{s}_{s}", .{ function.name, plan.selector });
    defer a.free(index);
    const state = try std.fmt.allocPrint(a, "{s}_{s}", .{ function.name, plan.state });
    defer a.free(state);
    var c = Cursor{ .nodes = graph.nodes.items };
    if (!try c.labelAt(a, function.name) or !try c.formatted(a, "ldx {s}+1", .{base}) or !try c.formatted(a, "lda {s}", .{base}) or !try c.formatted(a, "sta {s}", .{state})) return null;
    for (plan.prefix[0..plan.prefix_count]) |p| {
        if (!try c.formatted(a, "lda {s}", .{index}) or !try c.formatted(a, "cmp #{d}", .{p.threshold})) return null;
        const no = c.target("bcc") orelse return null;
        skipLabels(&c);
        if (!try c.formatted(a, "lda {s}", .{state}) or !c.take("clc") or !try c.formatted(a, "adc #{d}", .{p.amount}) or !try c.formatted(a, "sta {s}", .{state}) or !c.take("txa") or !c.take("adc #0") or !c.take("tax") or !try c.labelAt(a, no)) return null;
        skipLabels(&c);
    }
    if (!try c.formatted(a, "stx {s}+1", .{state}) or !try c.formatted(a, "lda {s}", .{index}) or !try c.formatted(a, "cmp #{d}", .{plan.count})) return null;
    const done = c.target("bcs") orelse return null;
    if (!c.take("tax") or !try c.formatted(a, "lda @w {s},x", .{table})) return null;
    const no = c.target("beq") orelse return null;
    if (!try c.formatted(a, "adc {s}", .{state}) or !try c.formatted(a, "sta {s}", .{state}) or !try c.formatted(a, "lda {s}+1", .{state}) or !c.take("adc #0") or !c.take("tax") or !try c.formatted(a, "stx {s}+1", .{state})) return null;
    const to = c.target("jmp") orelse return null;
    if (!std.mem.eql(u8, to, done) or !try c.labelAt(a, no) or !try c.formatted(a, "ldx {s}+1", .{state}) or !try c.labelAt(a, done)) return null;
    skipLabels(&c);
    if (!try c.formatted(a, "lda {s}", .{state}) or !c.take("rts")) return null;
    // Old lowering may leave one unreachable terminal RTS; nothing else.
    if (c.index < c.nodes.len and c.take("rts")) {}
    if (c.index != c.nodes.len) return null;
    // This exact native family has selector-only paths. Price its absolute
    // reads at their minimum, the new indexed read at its page-crossing
    // maximum, and require a binary-mode win over the WHOLE proved loop.
    var before: u32 = 0;
    for (0..count) |i| {
        var cost: u32 = 12 + 4; // initial word low and final coalesced high.
        for (plan.prefix[0..plan.prefix_count]) |p| cost += if (i >= p.threshold) @as(u32, 26) else 9;
        cost += if (i >= plan.count) @as(u32, 19) else if (plan.entries[i] == 0) 31 else 49;
        before += cost;
    }
    const after: u32 = 40 + @as(u32, count - 1) * 53;
    if (after >= before) return null;
    return result;
}

pub const CertifiedTail = struct { raw: usize, owner: []const u8 };

pub const Lookup = struct { raw_load: usize, note_raw: usize, section_first: usize, section_end: usize, frame: usize, count: usize };

/// An introduced compiler lookup is not an arbitrary original source origin.
/// Require its complete source plan, exact immutable native guard, isolated
/// owner and literal table. The caller separately proves global native control
/// and the table's spatial relation to each newly edited region.
pub fn guardedLookups(allocator: std.mem.Allocator, program: ast.Program, lines: []const []const u8, model: storage.Model, bounds: regions.Bounds, index_bytes: u32) !?[]Lookup {
    return guardedLookupsWithTail(allocator, program, lines, model, bounds, index_bytes, null);
}

/// Explicit capability from a complete replay-bound generated continuation.
/// Existing consumers use guardedLookups and retain its original rejection.
pub fn guardedLookupsWithTail(allocator: std.mem.Allocator, program: ast.Program, lines: []const []const u8, model: storage.Model, bounds: regions.Bounds, index_bytes: u32, tail: ?CertifiedTail) !?[]Lookup {
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var result: std.ArrayList(Lookup) = .empty;
    errdefer result.deinit(a);
    for (program.functions, 0..) |function, id| {
        const plan = sourcePlan(function) orelse continue;
        const name = try std.fmt.allocPrint(a, "zeropage_selector_add_{d}_table", .{id});
        defer a.free(name);
        const loc = model.resolveObject(.{ .name = name }, @intCast(plan.count)) orelse continue;
        if (!model.frames.items[loc.frame].valid or loc.offset != 0 or model.frames.items[loc.frame].bytes != plan.count or
            !bounds.disjointOriginsWithFollowingIndexed(model, lines, function.name, index_bytes)) return null;
        const load = try std.fmt.allocPrint(a, "lda @w {s},x", .{name});
        defer a.free(load);
        var raw_load: ?usize = null;
        var first: ?usize = null;
        const begin = try std.fmt.allocPrint(a, "; zeropage_section_begin owner=compiler:selector_add_{d} kind=rodata lifetime=static address=near", .{id});
        defer a.free(begin);
        for (lines, 0..) |line, i| {
            if (std.mem.eql(u8, trim(line), load)) {
                if (raw_load != null) return null;
                raw_load = i;
            }
            if (std.mem.eql(u8, trim(line), begin)) {
                if (first != null) return null;
                first = i;
            }
        }
        const raw = raw_load orelse return null;
        const start = first orelse return null;
        if (raw < 5 or start + 3 >= lines.len) return null;
        const note = try std.fmt.allocPrint(a, "; zeropage_selector_word_add id={d} entries={d}", .{ id, plan.count });
        defer a.free(note);
        if (!std.mem.eql(u8, trim(lines[raw - 5]), note)) return null;
        const selector = try std.fmt.allocPrint(a, "{s}_{s}", .{ function.name, plan.selector });
        defer a.free(selector);
        for ([_][]const u8{
            try std.fmt.allocPrint(a, "lda {s}", .{selector}),
            try std.fmt.allocPrint(a, "cmp #{d}", .{plan.count}),
            try std.fmt.allocPrint(a, "bcs zeropage_selector_add_{d}_done", .{id}),
            try a.dupe(u8, "tax"),
        }, 0..) |expected, i| {
            defer a.free(expected);
            if (!std.mem.eql(u8, trim(lines[raw - 4 + i]), expected)) return null;
        }
        const label_name = try std.fmt.allocPrint(a, "{s}:", .{name});
        defer a.free(label_name);
        const ending = try std.fmt.allocPrint(a, "; zeropage_section_end owner=compiler:selector_add_{d} kind=rodata", .{id});
        defer a.free(ending);
        const bytes = trim(lines[start + 2]);
        if (!std.mem.eql(u8, trim(lines[start + 1]), label_name) or !std.mem.startsWith(u8, bytes, ".byte ") or
            !std.mem.eql(u8, trim(lines[start + 3]), ending)) return null;
        var values = std.mem.splitScalar(u8, bytes[6..], ',');
        var count: usize = 0;
        while (values.next()) |value| {
            if (count >= plan.count or machine.integer(trim(value)) != plan.entries[count]) return null;
            count += 1;
        }
        if (count != plan.count) return null;
        var function_first: ?usize = null;
        var function_end: ?usize = null;
        for (lines, 0..) |line, i| {
            if (storage.sectionOwner(trim(line), "code")) |owner| {
                if (std.mem.eql(u8, owner, function.name)) function_first = i;
            }
            if (function_first != null and function_end == null and i > function_first.? and std.mem.startsWith(u8, trim(line), "; zeropage_section_end ")) function_end = i;
        }
        const lo = function_first orelse return null;
        const hi = function_end orelse return null;
        if (raw <= lo or raw >= hi) return null;
        const text = try std.mem.join(a, "\n", lines[lo .. hi + 1]);
        defer a.free(text);
        var graph = try layout.parse(a, text);
        defer graph.deinit(a);
        if (!graph.complete or !isolated(lines, graph.nodes.items, function.name, lo, hi, tail)) return null;
        try result.append(a, .{ .raw_load = raw, .note_raw = raw - 5, .section_first = start, .section_end = start + 3, .frame = loc.frame, .count = plan.count });
    }
    return try allocator.dupe(Lookup, result.items);
}

pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.stack != null or options.memory.placements.len != 0 or
        options.abi.functions.len != 0 or options.abi.default_frame != .static or options.zero_page.declared or options.image.load_addr < 0x0801 or
        std.mem.indexOf(u8, assembly, "; inline asm") == null or std.mem.indexOf(u8, assembly, "zeropage_selector_add_") != null) return null;
    for (program.functions) |function| if (function.exported and !std.mem.eql(u8, function.name, "main")) return null;
    // Candidate filtering avoids an expensive whole-application query unless
    // there is an actual supported original-source transformation to attempt.
    var candidate = false;
    for (program.functions) |function| if (sourcePlan(function) != null) {
        candidate = true;
        break;
    };
    if (!candidate) return null;
    const index_bytes = try @import("placement_domains.zig").boundedLeafIndexBytes(a, program, .{ .start = options.image.load_addr, .end = 0x8000 }) orelse return null;
    var lines: std.ArrayList([]const u8) = .empty;
    defer lines.deinit(a);
    var split = std.mem.splitScalar(u8, assembly, '\n');
    while (split.next()) |line| try lines.append(a, line);
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collect(assembly);
    var intervals = try regions.collect(a, lines.items, model) orelse return null;
    defer intervals.deinit(a);
    var output: std.Io.Writer.Allocating = .init(a);
    defer output.deinit();
    var copied: usize = 0;
    var changed = false;
    for (program.functions, 0..) |function, id| {
        const plan = sourcePlan(function) orelse continue;
        // Functions occur in emission order. Decline rather than reorder edits
        // if a future backend changes that relation.
        var first: ?usize = null;
        for (lines.items[copied..], copied..) |line, i| if (std.mem.eql(u8, storage.sectionOwner(trim(line), "code") orelse "", function.name)) {
            first = i;
            break;
        };
        const start = first orelse continue;
        var end = start + 1;
        while (end < lines.items.len and !std.mem.startsWith(u8, trim(lines.items[end]), "; zeropage_section_end ")) : (end += 1) {}
        if (end == lines.items.len) return null;
        const region = intervals.function(function.name) orelse continue;
        if (region.first < 0x0801 or region.end >= 0x8000 or !intervals.disjointOrigins(model, lines.items, region, index_bytes)) continue;
        const part = try std.mem.join(a, "\n", lines.items[start .. end + 1]);
        defer a.free(part);
        var graph = try layout.parse(a, part);
        defer graph.deinit(a);
        if (!graph.complete or !isolated(lines.items, graph.nodes.items, function.name, start, end, null)) continue;
        const base = try std.fmt.allocPrint(a, "{s}_{s}", .{ function.name, plan.base });
        defer a.free(base);
        const selector = try std.fmt.allocPrint(a, "{s}_{s}", .{ function.name, plan.selector });
        defer a.free(selector);
        const state = try std.fmt.allocPrint(a, "{s}_{s}", .{ function.name, plan.state });
        defer a.free(state);
        const b = model.resolveObject(.{ .name = base, .offset = 0 }, 2) orelse continue;
        const s = model.resolveObject(.{ .name = selector, .offset = 0 }, 1) orelse continue;
        const t = model.resolveObject(.{ .name = state, .offset = 0 }, 2) orelse continue;
        if (b.frame != s.frame or b.frame != t.frame or !std.mem.eql(u8, model.frames.items[b.frame].owner, function.name) or
            model.frames.items[b.frame].upper > 0x8000 or !model.disjoint(b, 2, s, 1) or !model.disjoint(b, 2, t, 2) or !model.disjoint(s, 1, t, 2)) continue;
        const tail = try nativeTail(a, graph, function.name, plan, base, selector, state) orelse continue;
        const raw_start = start + graph.nodes.items[tail].index;
        var fragment: std.Io.Writer.Allocating = .init(a);
        defer fragment.deinit();
        try fragment.writer.print("    ; zeropage_selector_word_add id={d} entries={d}\n    lda {s}\n    cmp #{d}\n    bcs zeropage_selector_add_{d}_done\n    tax\n    lda @w zeropage_selector_add_{d}_table,x\n    beq zeropage_selector_add_{d}_no_add\n    adc {s}\n    pha\n    lda {s}+1\n    adc #0\n    tax\n    pla\n    sta {s}\n    stx {s}+1\n    jmp zeropage_selector_add_{d}_done\nzeropage_selector_add_{d}_no_add:\n    ldx {s}+1\nzeropage_selector_add_{d}_done:\n", .{ id, plan.count, selector, plan.count, id, id, id, state, state, state, state, id, id, state, id });
        // Keep source/helper label names without consuming source label IDs.
        // External entries/addresses were excluded by the isolation proof.
        for (graph.nodes.items[tail..]) |node| if (layout.label(node.text) != null) try fragment.writer.print("{s}\n", .{node.text});
        try fragment.writer.print("    lda {s}\n    rts\n    rts\n", .{state});
        var replacement = try layout.parse(a, fragment.written());
        defer replacement.deinit(a);
        // The fragment has an external readonly table reference but all its
        // control labels are self-contained. No location-dependent encoding:
        // every data address (old and new) is above ZP, so maxBytes is exact.
        const old_bytes = graph.maxBytes(tail, graph.nodes.items.len) orelse continue;
        const new_bytes = replacement.maxBytes(0, replacement.nodes.items.len) orelse continue;
        if (new_bytes + plan.count >= old_bytes) continue;
        for (lines.items[copied..raw_start]) |line| try output.writer.print("{s}\n", .{line});
        try output.writer.writeAll(fragment.written());
        try output.writer.print("{s}\n; zeropage_section_begin owner=compiler:selector_add_{d} kind=rodata lifetime=static address=near\nzeropage_selector_add_{d}_table:\n    .byte ", .{ lines.items[end], id, id });
        for (plan.entries[0..plan.count], 0..) |value, k| {
            if (k != 0) try output.writer.writeByte(',');
            try output.writer.print("{d}", .{value});
        }
        try output.writer.print("\n; zeropage_section_end owner=compiler:selector_add_{d} kind=rodata\n; fixed-extent selector word addition\n    .fill {d},0\n", .{ id, old_bytes - new_bytes - plan.count });
        copied = end + 1;
        changed = true;
    }
    if (!changed) return null;
    for (lines.items[copied..]) |line| try output.writer.print("{s}\n", .{line});
    return try output.toOwnedSlice();
}
