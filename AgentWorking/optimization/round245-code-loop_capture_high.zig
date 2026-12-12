const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const loops = @import("loop_invariants.zig");
const formals = @import("loop_formal_invariants.zig");
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn direct(node: layout.Line, op: machine.Op, name: []const u8, offset: i32) bool {
    const inst = machine.Instruction.parse(node.text) orelse return false;
    return inst.op == op and inst.operand == .direct and same(inst.operand.direct.name, name) and inst.operand.direct.offset == offset;
}
fn immediate(node: layout.Line, op: machine.Op, value: u32) bool {
    const inst = machine.Instruction.parse(node.text) orelse return false;
    return inst.op == op and inst.operand == .immediate and machine.integer(inst.operand.immediate) == value;
}
fn deadZero(graph: layout.Analysis, first: usize, end: usize) bool {
    var code: [16]machine.Instruction = undefined;
    var count: usize = 0;
    for (graph.nodes.items[first..end]) |node| {
        if (layout.label(node.text) != null) break;
        const inst = machine.Instruction.parse(node.text) orelse break;
        if (count == code.len) break;
        code[count] = inst;
        count += 1;
        if (machine.outputsDeadBeforeRead(code[0..count], machine.a | machine.nz)) return true;
        if (inst.op == .jsr or inst.op == .rts or inst.op == .jmp or layout.conditional(inst.op)) break;
    }
    return false;
}
fn rewriteOne(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const context = try regions.prepare(a, program, assembly) orelse return null;
    const functions = try loops.collectFunctions(a, context.lines);
    var cursor: usize = 0;
    while (cursor < context.lines.len) : (cursor += 1) {
        const owner = storage.sectionOwner(trim(context.lines[cursor]), "code") orelse continue;
        const f = program.findFunction(owner) orelse continue;
        var end = cursor + 1;
        while (end < context.lines.len and !std.mem.startsWith(u8, trim(context.lines[end]), "; zeropage_section_end ")) : (end += 1) {}
        if (end == context.lines.len) return null;
        const graph = try layout.parseForSize(a, try std.mem.join(a, "\n", context.lines[cursor .. end + 1]));
        if (!context.admits(owner, cursor, end, graph)) continue;
        const function = for (functions.items) |one| {
            if (same(one.name, owner)) break one;
        } else continue;
        for (f.body) |stmt| {
            if (stmt != .for_stmt) continue;
            const loop = stmt.for_stmt;
            if (loop.source != .range or loop.source.range != .int or loop.source.range.int < 2 or loop.source.range.int > 255 or loop.item_name == null) continue;
            const capture = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, loop.item_name.? });
            const capture_loc = context.model.resolveObject(.{ .name = capture }, 2) orelse continue;
            const high = storage.Location{ .frame = capture_loc.frame, .offset = capture_loc.offset + 1 };
            if (!same(context.model.frames.items[capture_loc.frame].owner, owner) or !formals.protectedOrigins(context, high)) continue;
            const top_name = try std.fmt.allocPrint(a, "for_{d}_top", .{loop.id});
            const body_name = try std.fmt.allocPrint(a, "for_{d}_body", .{loop.id});
            const next_name = try std.fmt.allocPrint(a, "for_{d}_next", .{loop.id});
            const done_name = try std.fmt.allocPrint(a, "for_{d}_done", .{loop.id});
            const top = graph.target(top_name) orelse continue;
            const body = graph.target(body_name) orelse continue;
            const next = graph.target(next_name) orelse continue;
            const done = graph.target(done_name) orelse continue;
            const ns = graph.nodes.items;
            if (top < 3 or body <= top or next <= body + 4 or done != next + 3 or !direct(ns[body + 1], .sta, capture, 0) or !immediate(ns[body + 2], .lda, 0) or !direct(ns[body + 3], .sta, capture, 1)) continue;
            const marker = try std.fmt.allocPrint(a, "; zeropage_loop_capture source={s}", .{capture});
            var marked = false;
            for (graph.raw.items[ns[body].index + 1 .. ns[body + 1].index]) |raw| if (same(trim(raw), marker)) {
                marked = true;
            };
            if (!marked) continue;
            const index_inst = machine.Instruction.parse(ns[top + 1].text) orelse continue;
            if (index_inst.op != .lda or index_inst.operand != .direct or index_inst.operand.direct.offset != 0) continue;
            const index = index_inst.operand.direct.name;
            const index_loc = context.model.resolveObject(.{ .name = index }, 2) orelse continue;
            if (!same(context.model.frames.items[index_loc.frame].owner, owner) or !context.model.disjoint(index_loc, 2, capture_loc, 2) or !formals.protectedOrigins(context, index_loc)) continue;
            if (!immediate(ns[top - 3], .lda, 0) or !direct(ns[top - 2], .sta, index, 0) or !direct(ns[top - 1], .sta, index, 1) or !immediate(ns[top + 2], .cmp, loop.source.range.int) or !direct(ns[next + 1], .inc, index, 0) or !direct(ns[next + 2], .jmp, top_name, 0)) continue;
            if (!((body == top + 4 and direct(ns[top + 3], .bcs, done_name, 0)) or (body == top + 5 and direct(ns[top + 3], .bcc, body_name, 0) and direct(ns[top + 4], .jmp, done_name, 0)))) continue;
            var safe = true;
            for (ns, 0..) |node, at| {
                const inst = machine.Instruction.parse(node.text) orelse continue;
                if (inst.op != .jsr and inst.op != .jmp and !layout.conditional(inst.op)) continue;
                if (inst.operand != .direct or inst.operand.direct.offset != 0) {
                    safe = false;
                    break;
                }
                if (graph.target(inst.operand.direct.name)) |to| {
                    if (to >= top and to < done and (at < top or at >= done)) safe = false;
                    if (to == top and at != next + 2) safe = false;
                    if (to > body and to <= body + 3) safe = false; // no bypass of first capture publication.
                }
            }
            if (!safe) continue;
            // The crossed prefix is only the known counter header and low
            // capture store, all disjoint from this complete word's high byte.
            var protected: std.ArrayList(formals.Protected) = .empty;
            try protected.appendSlice(a, &.{ .{ .location = high, .width = 1 }, .{ .location = index_loc, .width = 2 } });
            for (f.params) |param| if (param.ty == .pointer) {
                const pointer = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, param.name });
                const loc = context.model.resolveObject(.{ .name = pointer }, 2) orelse {
                    safe = false;
                    break;
                };
                if (!formals.protectedOrigins(context, loc)) {
                    safe = false;
                    break;
                }
                try protected.append(a, .{ .location = loc, .width = 2 });
            };
            const indirect = try a.alloc(bool, ns.len);
            @memset(indirect, false);
            for (ns[body + 1 .. next], body + 1..) |node, at| {
                const inst = machine.Instruction.parse(node.text) orelse continue;
                if (inst.effects().memory == .write and inst.operand == .indirect) {
                    if (loop.body.len == 0 or loop.body[0] != .var_decl or !try formals.sourceIndirect(a, context, graph, f, loop.body, loop.body[0].var_decl.name, at)) {
                        safe = false;
                        break;
                    }
                    indirect[at] = true;
                }
            }
            if (!safe or !try formals.writesSafe(a, context, graph, functions.items, function, body + 1, next, &.{body + 3}, protected.items, indirect)) continue;
            const drop_zero = deadZero(graph, body + 4, next);
            const padding: usize = if (drop_zero) 2 else 0;
            // Retained endpoints move by 0,+3 or -padding. Every branch span
            // must be non-growing, with no entry into the removed packet.
            for (ns, 0..) |node, from| {
                const inst = machine.Instruction.parse(node.text) orelse continue;
                if (!layout.conditional(inst.op)) continue;
                const to = graph.target(inst.operand.direct.name) orelse {
                    safe = false;
                    break;
                };
                const fd: i8 = if (from < top) 0 else if (from < body + 4) 3 else -@as(i8, @intCast(padding));
                const td: i8 = if (to < top) 0 else if (to < body + 4) 3 else -@as(i8, @intCast(padding));
                if ((to > from and td > fd) or (to < from and fd > td)) safe = false;
            }
            if (!safe) continue;
            var out: std.Io.Writer.Allocating = .init(a);
            for (graph.raw.items, 0..) |raw, at| {
                if (at == ns[body + 3].index or (drop_zero and at == ns[body + 2].index)) continue;
                try out.writer.print("{s}\n", .{raw});
                if (at == ns[top - 1].index) try out.writer.print("; invariant loop capture high owner={s} source={s} counter={s} count={d} width=2 high=1 dead_zero={d} padding={d}\n    sta {s}+1\n", .{ owner, capture, index, loop.source.range.int, @intFromBool(drop_zero), padding, capture });
            }
            if (!context.admits(owner, cursor, end, try layout.parseForSize(a, out.written()))) continue;
            var full: std.Io.Writer.Allocating = .init(a);
            for (context.lines[0..cursor]) |raw| try full.writer.print("{s}\n", .{raw});
            try full.writer.writeAll(out.written());
            if (padding != 0) try full.writer.print("; fixed-extent loop capture padding owner={s} bytes={d}\n    .fill {d},0\n", .{ owner, padding, padding });
            for (context.lines[end + 1 ..]) |raw| try full.writer.print("{s}\n", .{raw});
            return try allocator.dupe(u8, full.written());
        }
        cursor = end;
    }
    return null;
}

/// Each successful step removes an original body high-publication packet;
/// rebuild the shared certificate and continue across all eligible loops.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    var result: ?[]u8 = null;
    errdefer if (result) |text| allocator.free(text);
    while (try rewriteOne(allocator, program, result orelse assembly)) |next| {
        if (result) |text| allocator.free(text);
        result = next;
    }
    return result;
}
