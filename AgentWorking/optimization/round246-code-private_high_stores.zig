const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const invariants = @import("loop_formal_invariants.zig");
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn scalar(ty: ast.Type) bool {
    return ty == .u8 or ty == .u16 or ty == .usize or ty == .bool or ty == .i8 or ty == .i16;
}
fn pureExpr(expr: ast.Expr, depth: usize) bool {
    if (depth > 128) return false;
    return switch (expr) {
        .value => |value| value == .ident or value == .int or value == .bool,
        .add, .sub, .mul, .bit_and, .bit_or, .bit_xor, .shl, .shr, .eq, .ne, .lt, .lte, .gt, .gte, .bool_and, .bool_or => |binary| pureExpr(binary.lhs.*, depth + 1) and pureExpr(binary.rhs.*, depth + 1),
        .not, .bit_not => |child| pureExpr(child.*, depth + 1),
        else => false,
    };
}
fn pureBody(body: []const ast.Stmt, local: []const u8, depth: usize) bool {
    if (depth > 64) return false;
    for (body) |stmt| switch (stmt) {
        .assign => |set| {
            if (!same(set.name, local) or !pureExpr(set.value, 0)) return false;
        },
        .if_stmt => |branch| {
            if (!pureExpr(branch.condition, 0) or !pureBody(branch.then_body, local, depth + 1) or !pureBody(branch.else_body, local, depth + 1)) return false;
        },
        .return_expr => |expr| {
            if (expr != .value or expr.value != .ident or !same(expr.value.ident, local)) return false;
        },
        else => return false,
    };
    return true;
}
fn sourceLocal(f: ast.Function) ?[]const u8 {
    if (f.exported or f.return_type != .u16 or f.body.len < 2 or f.body[0] != .var_decl) return null;
    for (f.params) |p| if (!scalar(p.ty)) return null;
    const local = f.body[0].var_decl;
    if (!local.mutable or (local.ty != null and local.ty.? != .u16) or local.init != .value or local.init.value != .ident) return null;
    const word = for (f.params) |p| {
        if (same(p.name, local.init.value.ident)) break p.ty == .u16;
    } else false;
    if (!word or !pureBody(f.body[1..], local.name, 0)) return null;
    return local.name;
}
fn highStore(node: layout.Line, symbol: []const u8) bool {
    const inst = machine.Instruction.parse(node.text) orelse return false;
    const operand = trim(node.text[3..]);
    return inst.op == .stx and inst.operand == .direct and same(inst.operand.direct.name, symbol) and inst.operand.direct.offset == 1 and operand.len == symbol.len + 2 and std.mem.startsWith(u8, operand, symbol) and std.mem.endsWith(u8, operand, "+1");
}
fn sameLoc(a: storage.Location, b: storage.Location) bool {
    return a.frame == b.frame and a.offset == b.offset;
}
// The whole leaf has only source-owned scalar accesses, hardware PHA/PLA and
// the independently certified immutable lookup. No native callback or hidden
// source observer may occur while the private temporary is unpublished.
fn nativeLeaf(context: regions.Context, graph: layout.Analysis, cursor: usize, word: storage.Location) bool {
    const owner = context.model.frames.items[word.frame].owner;
    for (graph.nodes.items) |node| {
        if (layout.label(node.text) != null) continue;
        const inst = machine.Instruction.parse(node.text) orelse return false;
        if (inst.op == .jsr or inst.op == .brk or inst.op == .rti) return false;
        if (inst.op == .rts or inst.op == .jmp or layout.conditional(inst.op)) continue;
        const effect = inst.effects();
        if (effect.barrier or effect.writes & (machine.d | machine.i) != 0) return false;
        if (effect.memory == .stack) {
            if (inst.op != .pha and inst.op != .pla) return false;
            continue;
        }
        if ((effect.reads | effect.writes) & machine.sp != 0) return false;
        if (effect.memory == .none) continue;
        if (effect.memory == .read and inst.operand == .indexed) {
            var guarded = false;
            for (context.lookups) |lookup| if (lookup.raw_load == cursor + node.index) {
                guarded = true;
            };
            if (!guarded) return false;
            continue;
        }
        if (inst.operand != .direct) return false;
        const loc = context.model.resolveObject(inst.operand.direct, 1) orelse return false;
        if (!same(context.model.frames.items[loc.frame].owner, owner)) return false;
        if (effect.memory == .write or effect.memory == .read_write) {
            if (loc.frame != word.frame or loc.offset < word.offset or loc.offset >= word.offset + 2) return false;
        }
    }
    return true;
}
fn meet(reachable: []bool, facts: []bool, to: usize, value: bool) void {
    if (reachable[to]) facts[to] = facts[to] and value else {
        reachable[to] = true;
        facts[to] = value;
    }
}

/// Sink source-private high-word STX publications to a proved merge before
/// its first lookup/guard exit. Intermediate writes may differ, observations,
/// complete final word and CPU may not. No source type or actual call changes.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; coalesced private high ") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const context = try regions.prepare(a, program, assembly) orelse return null;
    var cursor: usize = 0;
    while (cursor < context.lines.len) : (cursor += 1) {
        const owner = storage.sectionOwner(trim(context.lines[cursor]), "code") orelse continue;
        const f = program.findFunction(owner) orelse continue;
        const local = sourceLocal(f) orelse continue;
        var end = cursor + 1;
        while (end < context.lines.len and !std.mem.startsWith(u8, trim(context.lines[end]), "; zeropage_section_end ")) : (end += 1) {}
        if (end == context.lines.len) return null;
        const graph = try layout.parseForSize(a, try std.mem.join(a, "\n", context.lines[cursor .. end + 1]));
        if (!context.admits(owner, cursor, end, graph)) continue;
        const symbol = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, local });
        const word = context.model.resolveObject(.{ .name = symbol }, 2) orelse continue;
        const high = storage.Location{ .frame = word.frame, .offset = word.offset + 1 };
        const physical = context.bounds.frames[word.frame] orelse continue;
        if (!same(context.model.frames.items[word.frame].owner, owner) or physical.first < 0x200 or physical.end >= 0x8000 or !invariants.protectedOrigins(context, word) or !nativeLeaf(context, graph, cursor, word)) continue;
        // Source scope is authoritative, but additionally reject unexpected
        // native direct references to this private local from another owner.
        var escaped = false;
        for (context.lines, 0..) |raw, at| {
            if (at >= cursor and at <= end) continue;
            const inst = machine.Instruction.parse(trim(raw)) orelse continue;
            if (inst.operand == .immediate) {
                if (layout.tokenPresent(inst.operand.immediate, symbol)) escaped = true;
            }
            if (inst.operand == .direct and inst.effects().memory != .none) {
                if (context.model.resolve(inst.operand.direct, 1)) |loc| {
                    if (!context.model.disjoint(loc, 1, word, 2)) escaped = true;
                }
            }
        }
        if (escaped) continue;
        for (context.lookups) |lookup| {
            if (lookup.note_raw <= cursor or lookup.raw_load >= end) continue;
            const ns = graph.nodes.items;
            const note = lookup.note_raw - cursor;
            const merge = for (ns, 0..) |node, i| {
                if (node.index > note) break i;
            } else continue;
            // Keep the exact note/guard packet intact and put the new store
            // after every incoming label, before the note and selector load.
            if (merge == 0 or ns[merge].index != note + 1 or layout.label(ns[merge].text) != null) continue;
            var safe = true;
            var stores: std.ArrayList(usize) = .empty;
            const reachable = try a.alloc(bool, merge + 1);
            const facts = try a.alloc(bool, merge + 1);
            @memset(reachable, false);
            @memset(facts, false);
            reachable[0] = true;
            for (ns[0..merge], 0..) |node, at| {
                var fact = facts[at];
                if (layout.label(node.text) != null) {
                    if (reachable[at]) meet(reachable, facts, at + 1, fact);
                    continue;
                }
                const inst = machine.Instruction.parse(node.text) orelse {
                    safe = false;
                    break;
                };
                if (inst.op == .rts or inst.op == .jsr) {
                    safe = false;
                    break;
                }
                if (inst.effects().memory != .none and inst.effects().memory != .stack) {
                    if (inst.operand != .direct) {
                        safe = false;
                        break;
                    }
                    const loc = context.model.resolveObject(inst.operand.direct, 1) orelse {
                        safe = false;
                        break;
                    };
                    if (!context.model.disjoint(loc, 1, high, 1)) {
                        if (!sameLoc(loc, high) or !highStore(node, symbol)) {
                            safe = false;
                            break;
                        }
                        if (!reachable[at]) {
                            safe = false;
                            break;
                        }
                        try stores.append(a, at);
                        fact = true;
                    }
                }
                if (inst.effects().writes & machine.x != 0) fact = false;
                if (inst.op == .jmp or layout.conditional(inst.op)) {
                    const to = graph.target(inst.operand.direct.name) orelse {
                        safe = false;
                        break;
                    };
                    if (to <= at or to > merge) {
                        safe = false;
                        break;
                    }
                    if (reachable[at]) meet(reachable, facts, to, fact);
                    if (inst.op == .jmp) continue;
                }
                if (reachable[at]) meet(reachable, facts, at + 1, fact);
            }
            if (!safe or stores.items.len < 2 or !reachable[merge] or !facts[merge]) continue;
            for (ns[merge..]) |node| {
                const inst = machine.Instruction.parse(node.text) orelse continue;
                if (inst.op != .jmp and inst.op != .jsr and !layout.conditional(inst.op)) continue;
                if (graph.target(inst.operand.direct.name)) |to| if (to < merge) {
                    safe = false;
                };
            }
            for (graph.raw.items[ns[0].index..note]) |raw| if (std.mem.startsWith(u8, trim(raw), "; zeropage_")) {
                safe = false;
            };
            if (!safe) continue;
            // Exact removed stores are ordinary absolute STX (3B). The new
            // store sits before the guard; no existing branch span may grow.
            for (ns, 0..) |node, from| {
                const inst = machine.Instruction.parse(node.text) orelse continue;
                if (!layout.conditional(inst.op)) continue;
                const to = graph.target(inst.operand.direct.name) orelse {
                    safe = false;
                    break;
                };
                var fd: i32 = if (from >= merge) 3 else 0;
                var td: i32 = if (to >= merge) 3 else 0;
                for (stores.items) |at| {
                    if (from > at) fd -= 3;
                    if (to > at) td -= 3;
                }
                if ((to > from and td > fd) or (to < from and fd > td)) safe = false;
            }
            if (!safe) continue;
            const padding = (stores.items.len - 1) * 3;
            var out: std.Io.Writer.Allocating = .init(a);
            for (graph.raw.items, 0..) |raw, at| {
                if (at == note) try out.writer.print("; coalesced private high owner={s} source={s} width=2 high=1 stores={d} padding={d}\n    stx {s}+1\n", .{ owner, symbol, stores.items.len, padding, symbol });
                var removed = false;
                for (stores.items) |i| if (ns[i].index == at) {
                    removed = true;
                };
                if (!removed) try out.writer.print("{s}\n", .{raw});
            }
            if (!context.admits(owner, cursor, end, try layout.parseForSize(a, out.written()))) continue;
            var full: std.Io.Writer.Allocating = .init(a);
            for (context.lines[0..cursor]) |raw| try full.writer.print("{s}\n", .{raw});
            try full.writer.writeAll(out.written());
            try full.writer.print("; fixed-extent private high padding owner={s} bytes={d}\n    .fill {d},0\n", .{ owner, padding, padding });
            for (context.lines[end + 1 ..]) |raw| try full.writer.print("{s}\n", .{raw});
            // Rebuild source/native lookup admission after insertion, keeping
            // the original guard packet and immutable table proof authoritative.
            if (try regions.prepare(a, program, full.written()) == null) continue;
            return try allocator.dupe(u8, full.written());
        }
        cursor = end;
    }
    return null;
}
