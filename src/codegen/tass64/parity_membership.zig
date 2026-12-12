const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn immediate(node: layout.Line, op: machine.Op, value: u32) bool {
    const inst = machine.Instruction.parse(node.text) orelse return false;
    return inst.op == op and inst.operand == .immediate and machine.integer(inst.operand.immediate) == value;
}
const Source = struct { name: ?[]const u8 = null, count: u16 = 0 };
fn progression(expr: ast.Expr, source: *Source, depth: usize) bool {
    if (depth > 128) return false;
    if (expr == .bool_or) return progression(expr.bool_or.lhs.*, source, depth + 1) and progression(expr.bool_or.rhs.*, source, depth + 1);
    if (expr != .eq or expr.eq.lhs.* != .value or expr.eq.rhs.* != .value) return false;
    const lhs = expr.eq.lhs.value;
    const rhs = expr.eq.rhs.value;
    if (lhs != .ident or rhs != .int or source.count >= 128 or rhs.int != source.count * 2) return false;
    if (source.name) |name| {
        if (!same(name, lhs.ident)) return false;
    } else source.name = lhs.ident;
    source.count += 1;
    return true;
}
fn collect(a: std.mem.Allocator, body: []const ast.Stmt, found: *std.ArrayList(Source), depth: usize) anyerror!void {
    if (depth > 64) return;
    for (body) |stmt| switch (stmt) {
        .return_expr => |expr| {
            var one: Source = .{};
            if (progression(expr, &one, 0) and one.count >= 3) try found.append(a, one);
        },
        .if_stmt => |branch| {
            try collect(a, branch.then_body, found, depth + 1);
            try collect(a, branch.else_body, found, depth + 1);
        },
        else => {},
    };
}
fn load(node: layout.Line, symbol: []const u8) bool {
    const inst = machine.Instruction.parse(node.text) orelse return false;
    return inst.op == .lda and inst.operand == .direct and inst.operand.direct.offset == 0 and same(inst.operand.direct.name, symbol) and same(trim(node.text[3..]), symbol);
}
fn targetOf(graph: layout.Analysis, node: layout.Line, op: machine.Op) ?usize {
    const inst = machine.Instruction.parse(node.text) orelse return null;
    if (inst.op != op or inst.operand != .direct or inst.operand.direct.offset != 0) return null;
    return graph.target(inst.operand.direct.name);
}
// Exact widths for this restricted pure decision, not a loose layout bound.
// The only direct load is the certified ordinary 0200+ byte, hence absolute.
fn width(node: layout.Line, symbol: []const u8) ?usize {
    if (layout.label(node.text) != null) return 0;
    const inst = machine.Instruction.parse(node.text) orelse return null;
    if (load(node, symbol)) return 3;
    return switch (inst.op) {
        .lda, .cmp => if (inst.operand == .immediate and (machine.integer(inst.operand.immediate) orelse return null) <= 255) 2 else null,
        .beq, .bne => if (inst.operand == .direct and inst.operand.direct.offset == 0) 2 else null,
        .jmp => if (inst.operand == .direct and inst.operand.direct.offset == 0) 3 else null,
        .sec, .rts => if (inst.operand == .none) 1 else null,
        else => null,
    };
}
const State = struct {
    a: u8 = 0xa7,
    c: bool,
    n: bool = false,
    z: bool = false,
    fn nz(self: *State, value: u8) void {
        self.n = value & 128 != 0;
        self.z = value == 0;
    }
};
// Whitelist means X/Y/V/D/I/SP and all memory remain unchanged, even along
// unreachable native paths. Actual source result AND A/C/N/Z are proved over
// every byte and incoming carry. No source range narrowing or CPU mask.
fn evaluate(graph: layout.Analysis, first: usize, end: usize, input: u8, carry: bool) ?State {
    var state = State{ .c = carry };
    var pc = first;
    var steps: usize = 0;
    while (steps < graph.nodes.items.len * 4) : (steps += 1) {
        if (pc < first or pc > end) return null;
        const node = graph.nodes.items[pc];
        if (layout.label(node.text) != null) {
            pc += 1;
            continue;
        }
        const inst = machine.Instruction.parse(node.text) orelse return null;
        switch (inst.op) {
            .lda => {
                state.a = if (inst.operand == .direct) input else @intCast(machine.integer(inst.operand.immediate) orelse return null);
                state.nz(state.a);
            },
            .cmp => {
                const value: u8 = @intCast(machine.integer(inst.operand.immediate) orelse return null);
                state.c = state.a >= value;
                state.nz(state.a -% value);
            },
            .sec => state.c = true,
            .jmp, .beq, .bne => {
                const take = inst.op == .jmp or (if (inst.op == .beq) state.z else !state.z);
                if (take) {
                    pc = graph.target(inst.operand.direct.name) orelse return null;
                    continue;
                }
            },
            .rts => return if (pc == end) state else null,
            else => return null,
        }
        pc += 1;
    }
    return null;
}

/// Replace a source-bound even finite-membership decision with a guarded bit
/// test. Exact interior fill keeps original zero fast-path/tail addresses,
/// source entries/RTS, all calls and physical return bytes unchanged.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; bounded parity membership ") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const context = try regions.prepare(a, program, assembly) orelse return null;
    var cursor: usize = 0;
    while (cursor < context.lines.len) : (cursor += 1) {
        const owner = storage.sectionOwner(trim(context.lines[cursor]), "code") orelse continue;
        const f = program.findFunction(owner) orelse continue;
        if (f.exported or f.return_type != .bool) continue;
        var end = cursor + 1;
        while (end < context.lines.len and !std.mem.startsWith(u8, trim(context.lines[end]), "; zeropage_section_end ")) : (end += 1) {}
        if (end == context.lines.len) return null;
        const graph = try layout.parseForSize(a, try std.mem.join(a, "\n", context.lines[cursor .. end + 1]));
        if (!context.admits(owner, cursor, end, graph)) continue;
        var sources: std.ArrayList(Source) = .empty;
        try collect(a, f.body, &sources, 0);
        for (sources.items) |source| {
            const name = source.name orelse continue;
            var typed = false;
            for (f.params) |param| if (same(param.name, name) and param.ty == .u8) {
                typed = true;
            };
            if (!typed) continue;
            const symbol = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, name });
            const loc = context.model.resolveObject(.{ .name = symbol }, 1) orelse continue;
            const physical = context.bounds.frames[loc.frame] orelse continue;
            if (!same(context.model.frames.items[loc.frame].owner, owner) or physical.first < 0x200 or physical.end >= 0x8000) continue;
            const ns = graph.nodes.items;
            for (ns, 0..) |node, first| {
                if (first + 3 >= ns.len or !load(node, symbol) or !immediate(ns[first + 1], .cmp, 0)) continue;
                const fast = targetOf(graph, ns[first + 2], .beq) orelse continue;
                if (fast <= first + 3) continue;
                var finish = fast;
                while (finish < ns.len and !same(ns[finish].text, "rts")) : (finish += 1) {}
                if (finish == ns.len or finish < 6) continue;
                const false_label = layout.label(ns[finish - 6].text) orelse continue;
                const true_label = layout.label(ns[finish - 3].text) orelse continue;
                const done_label = layout.label(ns[finish - 1].text) orelse continue;
                if (!immediate(ns[finish - 5], .lda, 0) or !immediate(ns[finish - 2], .lda, 1) or targetOf(graph, ns[finish - 4], .jmp) != finish - 1) continue;
                var safe = true;
                var bytes: usize = 0;
                var false_offset: usize = 0;
                for (ns[first .. finish + 1], first..) |one, at| {
                    const size = width(one, symbol) orelse {
                        safe = false;
                        break;
                    };
                    if (at >= first + 3 and at < fast) bytes += size;
                    if (at < finish - 6) false_offset += size;
                    const inst = machine.Instruction.parse(one.text) orelse continue;
                    if (inst.op == .jmp or layout.conditional(inst.op)) {
                        const to = graph.target(inst.operand.direct.name) orelse {
                            safe = false;
                            break;
                        };
                        if (to < first or to > finish) safe = false;
                    } else if (inst.op == .rts and at != finish) safe = false;
                }
                if (!safe or bytes < 12 or false_offset < 11 or false_offset - 11 > 127) continue;
                // No retained control may bypass the new guard via a removed
                // interior decision label. The zero branch targets the retained
                // fast suffix, outside the edited half-open interval.
                for (ns, 0..) |one, at| {
                    if (at >= first + 3 and at < fast) continue;
                    const inst = machine.Instruction.parse(one.text) orelse continue;
                    if (inst.op != .jmp and inst.op != .jsr and !layout.conditional(inst.op)) continue;
                    if (inst.operand != .direct) {
                        safe = false;
                        break;
                    }
                    if (graph.target(inst.operand.direct.name)) |to| if (to >= first + 3 and to < fast) {
                        safe = false;
                    };
                }
                if (!safe) continue;
                for (graph.raw.items[ns[first + 3].index..ns[fast].index]) |raw| if (std.mem.startsWith(u8, trim(raw), "; zeropage_")) {
                    safe = false;
                };
                if (!safe) continue;
                const last: u16 = (source.count - 1) * 2;
                for (0..256) |value| {
                    const expected: u8 = @intFromBool(value <= last and value % 2 == 0);
                    for ([_]bool{ false, true }) |carry| {
                        const result = evaluate(graph, first, finish, @intCast(value), carry) orelse {
                            safe = false;
                            break;
                        };
                        if (result.a != expected or !result.c or result.n or result.z != (expected == 0)) safe = false;
                    }
                    if (!safe) break;
                }
                if (!safe) continue;
                // Verify the retained zero target really executes the exact
                // original SEC/JMP-to-one fast path, not an edited interior.
                var target = fast;
                while (target < finish and layout.label(ns[target].text) != null) : (target += 1) {}
                if (target + 1 >= finish or !same(ns[target].text, "sec") or targetOf(graph, ns[target + 1], .jmp) != graph.target(true_label)) continue;
                var out: std.Io.Writer.Allocating = .init(a);
                for (graph.raw.items, 0..) |raw, at| {
                    if (at == ns[first + 3].index) try out.writer.print("; bounded parity membership owner={s} source={s} last={d} interior_padding={d}\n    cmp #{d}\n    bcs {s}\n    and #1\n    eor #1\n    sec\n    jmp {s}\n", .{ owner, symbol, last, bytes - 12, last + 1, false_label, done_label });
                    if (at == ns[fast].index) {
                        try out.writer.print("; fixed-extent parity membership padding bytes={d}\n", .{bytes - 12});
                        for (0..bytes - 12) |_| try out.writer.writeAll("    nop\n");
                    }
                    if (at >= ns[first + 3].index and at < ns[fast].index and machine.Instruction.parse(trim(raw)) != null) continue;
                    try out.writer.print("{s}\n", .{raw});
                }
                if (!context.admits(owner, cursor, end, try layout.parseForSize(a, out.written()))) continue;
                var full: std.Io.Writer.Allocating = .init(a);
                for (context.lines[0..cursor]) |raw| try full.writer.print("{s}\n", .{raw});
                try full.writer.writeAll(out.written());
                for (context.lines[end + 1 ..]) |raw| try full.writer.print("{s}\n", .{raw});
                return try allocator.dupe(u8, full.written());
            }
        }
        cursor = end;
    }
    return null;
}
