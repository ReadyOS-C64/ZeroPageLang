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
fn byteType(p: ast.Program, ty: ast.Type) bool {
    return ty == .u8 or ty == .bool or (ty == .custom and p.findEnum(ty.custom) != null);
}

// A prefix call may observe an early-published formal even when it never
// writes it. Check every actual native effect, transitively and without
// recursive assumptions. Indexed reads need the original source/native
// guarded lookup certificate, not a blanket 255-byte approximation.
// Shared early-publication observer proof. A consumer still proves the moved
// value, mandatory execution, source ownership and all interval writes.
pub const Prefix = struct {
    a: std.mem.Allocator,
    context: regions.Context,
    functions: []const loops.Function,
    targets: []const storage.Location,
    active: std.ArrayList([]const u8) = .empty,
    pub fn instruction(self: *Prefix, inst: machine.Instruction, raw: ?usize) anyerror!bool {
        if (inst.op == .jsr) {
            if (inst.operand != .direct or inst.operand.direct.offset != 0) return false;
            const name = inst.operand.direct.name;
            for (self.active.items) |one| if (same(one, name)) return false;
            const f = for (self.functions) |one| {
                if (same(one.name, name)) break one;
            } else return false;
            const text = try std.mem.join(self.a, "\n", self.context.lines[f.first - 1 .. f.end + 1]);
            const graph = try layout.parseForSize(self.a, text);
            if (!self.context.admits(name, f.first - 1, f.end, graph)) return false;
            try self.active.append(self.a, name);
            defer _ = self.active.pop();
            for (graph.nodes.items) |node| {
                if (layout.label(node.text) != null) continue;
                const next = machine.Instruction.parse(node.text) orelse return false;
                if (!try self.instruction(next, f.first - 1 + node.index)) return false;
            }
            return true;
        }
        if (inst.op == .rts or inst.op == .jmp or layout.conditional(inst.op)) return true; // admits validated local control.
        const effect = inst.effects();
        if (effect.barrier or effect.writes & (machine.i | machine.d) != 0) return false;
        if (effect.memory == .none) return true;
        if (effect.memory == .stack) return inst.op == .pha or inst.op == .pla or inst.op == .php; // disjoint hardware page, preserved.
        var location: storage.Location = undefined;
        var width: u32 = 1;
        if (inst.operand == .direct) {
            location = self.context.model.resolveObject(inst.operand.direct, 1) orelse return false;
        } else if (inst.operand == .indexed and effect.memory == .read and raw != null) {
            const lookup = for (self.context.lookups) |one| {
                if (one.raw_load == raw.?) break one;
            } else return false;
            location = .{ .frame = lookup.frame, .offset = 0 };
            width = std.math.cast(u32, lookup.count) orelse return false;
            const actual = self.context.model.resolveObject(inst.operand.indexed.base, width) orelse return false;
            if (actual.frame != location.frame or actual.offset != 0) return false;
            // A crossing NMOS absolute-indexed read also reads the old page
            // with the new low byte. That dummy address can precede the table,
            // never follow the guarded final address. Restrict this admission
            // to complete target frames following the table in the same
            // monotonic RAM segment; ordinary object disjointness alone would
            // not exclude an earlier target on the dummy-read page.
            const table = self.context.model.frames.items[location.frame];
            const physical = self.context.bounds.frames[location.frame] orelse return false;
            if (table.domain == 0 or physical.first < 0x200 or physical.end >= 0x8000) return false;
            for (self.targets) |target| {
                const frame = self.context.model.frames.items[target.frame];
                if (target.frame <= location.frame or frame.domain != table.domain) return false;
            }
        } else return false;
        const frame = self.context.model.frames.items[location.frame];
        if (!frame.valid or !frame.ordinary_ram) return false;
        for (self.targets) |target| if (!self.context.model.disjoint(location, width, target, 1)) return false;
        return true;
    }
};

/// Move two complete private invariant byte formals across a mandatory real
/// prefix call. Keep argument scratch writes, source events and every JSR.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; loop invariant byte formals ") != null) return null;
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
            if (loop.source != .range or loop.source.range != .int or loop.source.range.int < 2 or loop.source.range.int > 255 or loop.body.len < 2 or loop.body[0] != .var_decl or loop.body[1] != .if_stmt) continue;
            const first = loop.body[0].var_decl;
            if (first.init != .call) continue;
            const condition = loop.body[1].if_stmt.condition;
            if (condition != .call or condition.call.args.len != 3) continue;
            const helper = program.findFunction(condition.call.target) orelse continue;
            if (helper.exported or same(helper.name, owner) or helper.params.len != 3 or !byteType(program, helper.params[0].ty) or !byteType(program, helper.params[1].ty) or !byteType(program, helper.params[2].ty)) continue;
            var sources: [2][]const u8 = undefined;
            var targets: [2][]const u8 = undefined;
            var source_locs: [2]storage.Location = undefined;
            var target_locs: [2]storage.Location = undefined;
            var safe = true;
            for (0..2) |i| {
                const arg = condition.call.args[i];
                if (arg != .value or arg.value != .ident) {
                    safe = false;
                    break;
                }
                sources[i] = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, arg.value.ident });
                targets[i] = try std.fmt.allocPrint(a, "{s}_{s}", .{ helper.name, helper.params[i].name });
                source_locs[i] = context.model.resolveObject(.{ .name = sources[i] }, 1) orelse {
                    safe = false;
                    break;
                };
                target_locs[i] = context.model.resolveObject(.{ .name = targets[i] }, 1) orelse {
                    safe = false;
                    break;
                };
                if (!same(context.model.frames.items[source_locs[i].frame].owner, owner) or !same(context.model.frames.items[target_locs[i].frame].owner, helper.name) or !formals.protectedOrigins(context, source_locs[i]) or !formals.protectedOrigins(context, target_locs[i])) {
                    safe = false;
                    break;
                }
            }
            if (!safe) continue;
            for (source_locs) |source| for (target_locs) |target| {
                if (!context.model.disjoint(source, 1, target, 1)) safe = false;
            };
            if (!safe or !context.model.disjoint(target_locs[0], 1, target_locs[1], 1)) continue;
            const ns = graph.nodes.items;
            const top_name = try std.fmt.allocPrint(a, "for_{d}_top", .{loop.id});
            const body_name = try std.fmt.allocPrint(a, "for_{d}_body", .{loop.id});
            const next_name = try std.fmt.allocPrint(a, "for_{d}_next", .{loop.id});
            const done_name = try std.fmt.allocPrint(a, "for_{d}_done", .{loop.id});
            const top = graph.target(top_name) orelse continue;
            const body = graph.target(body_name) orelse continue;
            const next = graph.target(next_name) orelse continue;
            const done = graph.target(done_name) orelse continue;
            if (top < 3 or body <= top or next <= body or done != next + 3) continue;
            const index_inst = machine.Instruction.parse(ns[top + 1].text) orelse continue;
            if (index_inst.op != .lda or index_inst.operand != .direct or index_inst.operand.direct.offset != 0) continue;
            const index = index_inst.operand.direct.name;
            const index_loc = context.model.resolveObject(.{ .name = index }, 2) orelse continue;
            if (!same(context.model.frames.items[index_loc.frame].owner, owner) or !immediate(ns[top - 3], .lda, 0) or !direct(ns[top - 2], .sta, index, 0) or !direct(ns[top - 1], .sta, index, 1) or !immediate(ns[top + 2], .cmp, loop.source.range.int) or !direct(ns[next + 1], .inc, index, 0) or !direct(ns[next + 2], .jmp, top_name, 0)) continue;
            for (source_locs) |loc| {
                if (!context.model.disjoint(index_loc, 2, loc, 1)) safe = false;
            }
            for (target_locs) |loc| {
                if (!context.model.disjoint(index_loc, 2, loc, 1)) safe = false;
            }
            if (!safe or !((body == top + 4 and direct(ns[top + 3], .bcs, done_name, 0)) or (body == top + 5 and direct(ns[top + 3], .bcc, body_name, 0) and direct(ns[top + 4], .jmp, done_name, 0)))) continue;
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
                }
            }
            if (!safe) continue;
            const last_target = try std.fmt.allocPrint(a, "{s}_{s}", .{ helper.name, helper.params[2].name });
            var packet: ?usize = null;
            for (body + 1..next) |at| {
                if (at + 12 >= next or !direct(ns[at], .lda, sources[0], 0) or !direct(ns[at + 2], .lda, sources[1], 0) or !direct(ns[at + 7], .sta, targets[0], 0) or !direct(ns[at + 9], .sta, targets[1], 0) or !direct(ns[at + 11], .sta, last_target, 0) or !direct(ns[at + 12], .jsr, helper.name, 0)) continue;
                var scratch: [3][]const u8 = undefined;
                var complete = true;
                for (0..3) |i| {
                    const store = machine.Instruction.parse(ns[at + i * 2 + 1].text) orelse {
                        complete = false;
                        break;
                    };
                    if (store.op != .sta or store.operand != .direct or store.operand.direct.offset != 0) {
                        complete = false;
                        break;
                    }
                    scratch[i] = store.operand.direct.name;
                    const loc = context.model.resolveObject(store.operand.direct, 1) orelse {
                        complete = false;
                        break;
                    };
                    if (!same(context.model.frames.items[loc.frame].owner, "compiler:scratch") or !direct(ns[at + 6 + i * 2], .lda, scratch[i], 0)) {
                        complete = false;
                        break;
                    }
                    for (0..i) |j| if (same(scratch[i], scratch[j])) {
                        complete = false;
                    };
                }
                const last_load = machine.Instruction.parse(ns[at + 4].text) orelse continue;
                if (!complete or last_load.op != .lda or last_load.operand != .direct or context.model.resolveObject(last_load.operand.direct, 1) == null) continue;
                for (graph.raw.items[ns[at].index + 1 .. ns[at + 11].index]) |raw| if (std.mem.startsWith(u8, trim(raw), "; zeropage_")) {
                    complete = false;
                };
                if (complete) {
                    packet = at;
                    break;
                }
            }
            const p = packet orelse continue;
            // All branch spans are non-growing under the exact +12/-3 edit.
            for (ns, 0..) |node, from| {
                const inst = machine.Instruction.parse(node.text) orelse continue;
                if (!layout.conditional(inst.op)) continue;
                const to = graph.target(inst.operand.direct.name) orelse {
                    safe = false;
                    break;
                };
                const fd: i8 = if (from < top - 3) 0 else if (from < p + 6) 12 else -3;
                const td: i8 = if (to < top - 3) 0 else if (to < p + 6) 12 else -3;
                if ((to > from and td > fd) or (to < from and fd > td)) safe = false;
            }
            if (!safe) continue;
            var prefix = Prefix{ .a = a, .context = context, .functions = functions.items, .targets = &target_locs };
            var prefix_calls: usize = 0;
            for (ns[body + 1 .. p]) |node| {
                const inst = machine.Instruction.parse(node.text) orelse {
                    safe = false;
                    break;
                };
                if (inst.op == .jmp or inst.op == .rts or layout.conditional(inst.op)) {
                    safe = false;
                    break;
                }
                if (inst.op == .jsr) prefix_calls += 1;
                if (!try prefix.instruction(inst, cursor + node.index)) {
                    safe = false;
                    break;
                }
            }
            if (!safe or prefix_calls == 0) continue;
            var protected: std.ArrayList(formals.Protected) = .empty;
            for (source_locs) |loc| try protected.append(a, .{ .location = loc, .width = 1 });
            for (target_locs) |loc| try protected.append(a, .{ .location = loc, .width = 1 });
            try protected.append(a, .{ .location = index_loc, .width = 2 });
            for (f.params) |param| if (param.ty == .pointer) {
                const symbol = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, param.name });
                const loc = context.model.resolveObject(.{ .name = symbol }, 2) orelse {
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
                    if (!try formals.sourceIndirect(a, context, graph, f, loop.body, first.name, at)) {
                        safe = false;
                        break;
                    }
                    indirect[at] = true;
                }
            }
            if (!safe or !try formals.writesSafe(a, context, graph, functions.items, function, body + 1, next, &.{ p + 7, p + 9 }, protected.items, indirect)) continue;
            var out: std.Io.Writer.Allocating = .init(a);
            for (graph.raw.items, 0..) |raw, at| {
                if (at == ns[top - 3].index) try out.writer.print("; loop invariant byte formals owner={s} callee={s} source0={s} target0={s} source1={s} target1={s} count={d}\n    lda {s}\n    sta {s}\n    lda {s}\n    sta {s}\n", .{ owner, helper.name, sources[0], targets[0], sources[1], targets[1], loop.source.range.int, sources[0], targets[0], sources[1], targets[1] });
                var dropped = false;
                for (ns[p + 6 .. p + 11]) |one| if (one.index == at) {
                    dropped = true;
                };
                if (!dropped) try out.writer.print("{s}\n", .{raw});
            }
            if (!context.admits(owner, cursor, end, try layout.parseForSize(a, out.written()))) continue;
            var full: std.Io.Writer.Allocating = .init(a);
            for (context.lines[0..cursor]) |raw| try full.writer.print("{s}\n", .{raw});
            try full.writer.writeAll(out.written());
            try full.writer.print("; fixed-extent loop byte formal padding owner={s} bytes=3\n    .fill 3,0\n", .{owner});
            for (context.lines[end + 1 ..]) |raw| try full.writer.print("{s}\n", .{raw});
            return try allocator.dupe(u8, full.written());
        }
        cursor = end;
    }
    return null;
}
