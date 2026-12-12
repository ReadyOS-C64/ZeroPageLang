const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const loops = @import("loop_invariants.zig");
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
const Shape = struct { count: u16, id: usize, source: []const u8, callee: ast.Function, body: []const ast.Stmt, offset: []const u8 };
// The selected call is mandatory as the first statement of a positive fixed
// for range. Its full word formal and unchanged source are real declarations.
fn sourceShape(program: ast.Program, f: ast.Function, statement: ast.Stmt) ?Shape {
    if (statement != .for_stmt or f.exported) return null;
    const loop = statement.for_stmt;
    if (loop.source != .range or loop.source.range != .int or loop.source.range.int == 0 or loop.source.range.int > 255 or loop.body.len == 0 or loop.body[0] != .var_decl) return null;
    const init = loop.body[0].var_decl.init;
    if (init != .call or init.call.args.len != 2) return null;
    const callee = program.findFunction(init.call.target) orelse return null;
    if (callee.exported or same(callee.name, f.name) or callee.params.len != 2 or callee.params[0].ty != .u16) return null;
    if (callee.params[1].ty != .u8 and callee.params[1].ty != .bool and !(callee.params[1].ty == .custom and program.findEnum(callee.params[1].ty.custom) != null)) return null;
    const arg = init.call.args[0];
    if (arg != .value or arg.value != .ident) return null;
    return .{ .count = loop.source.range.int, .id = loop.id, .source = arg.value.ident, .callee = callee, .body = loop.body, .offset = loop.body[0].var_decl.name };
}
fn sourceWrite(body: []const ast.Stmt, pointer: []const u8, offset: []const u8) bool {
    for (body) |statement| switch (statement) {
        .array_assign => |set| if (same(set.name, pointer) and set.index == .value and set.index.value == .ident and same(set.index.value.ident, offset)) {
            return true;
        },
        .if_stmt => |branch| if (sourceWrite(branch.then_body, pointer, offset) or sourceWrite(branch.else_body, pointer, offset)) {
            return true;
        },
        else => {},
    };
    return false;
}
// Couple every projected indirect store to the original source pointer/index
// and complete unchanged native address packet. Arbitrary numeric P setups,
// alternate index modes, clobbered base words and unknown writes decline.
pub fn sourceIndirect(a: std.mem.Allocator, context: regions.Context, graph: layout.Analysis, f: ast.Function, source_body: []const ast.Stmt, source_offset: []const u8, at: usize) !bool {
    return sourceIndirectWithLiterals(a, context, graph, f, source_body, source_offset, at, &.{});
}
/// Immediate pointer-base operands require the independently revalidated full
/// caller initialization/staging/formal certificate. A generated note never
/// authorizes a different native address operation.
pub fn sourceIndirectWithLiterals(a: std.mem.Allocator, context: regions.Context, graph: layout.Analysis, f: ast.Function, source_body: []const ast.Stmt, source_offset: []const u8, at: usize, literals: []const @import("literal_formal_values.zig").Value) !bool {
    const ns = graph.nodes.items;
    if (at < 12 or !same(ns[at].text, "sta (zeropage_ptr_tmp),y") or !immediate(ns[at - 2], .ldy, 0) or !direct(ns[at - 3], .sta, "zeropage_ptr_tmp", 1) or !same(ns[at - 5].text, "txa") or !direct(ns[at - 6], .sta, "zeropage_ptr_tmp", 0) or !same(ns[at - 8].text, "clc")) return false;
    // Store scheduling replaces only the value restoration, not a single
    // address operation. An actual canonical pure load cannot modify P/Y or
    // its target address. Validate that opcode/operand here; a marker alone
    // is never permission to skip an arbitrary indirect write.
    if (!same(ns[at - 1].text, "pla")) {
        const value = machine.Instruction.parse(ns[at - 1].text) orelse return false;
        if (value.op != .lda or std.mem.indexOfScalar(u8, ns[at - 1].text, '@') != null) return false;
        switch (value.operand) {
            .immediate => |v| if ((machine.integer(v) orelse 256) > 255) return false,
            .direct => |ref| {
                const loc = context.model.resolveObject(ref, 1) orelse return false;
                const frame = context.model.frames.items[loc.frame];
                const span = context.bounds.frames[loc.frame] orelse return false;
                if (!same(frame.owner, f.name) or !frame.valid or !frame.ordinary_ram or span.first < 0x200 or span.end >= 0x8000) return false;
                const split = std.mem.indexOfAny(u8, ns[at - 1].text, " \t") orelse return false;
                var buf: [512]u8 = undefined;
                const expected = if (ref.offset == 0) ref.name else std.fmt.bufPrint(&buf, "{s}+{d}", .{ ref.name, ref.offset }) catch return false;
                if (ref.offset < 0 or !same(trim(ns[at - 1].text[split..]), expected)) return false;
            },
            else => return false,
        }
    }
    const offset = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, source_offset });
    // The direct-base address recipe consumes A/X, never the staging word.
    // Its two stores can be absent after private scratch sinking; every real
    // address input/operation remains mandatory. Do not infer this from notes.
    var offset_load = at - 9;
    if (direct(ns[at - 9], .stx, "zeropage_ptr_value", 1)) {
        if (!direct(ns[at - 10], .sta, "zeropage_ptr_value", 0)) return false;
        offset_load = at - 11;
    }
    if (!direct(ns[offset_load], .lda, offset, 0) or context.model.resolveObject(.{ .name = offset }, 2) == null or hasNotes(graph, ns[offset_load].index + 1, ns[at].index)) return false;
    for (f.params) |param| {
        if (param.ty != .pointer or param.ty.pointer.child != .scalar or param.ty.pointer.child.scalar != .u8 or !sourceWrite(source_body, param.name, source_offset)) continue;
        const pointer = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, param.name });
        if (direct(ns[at - 7], .adc, pointer, 0) and direct(ns[at - 4], .adc, pointer, 1)) return true;
        const values = @import("literal_formal_values.zig");
        const finite = @import("finite_loop_control.zig");
        const lo = values.byte(literals, context, f.name, .{ .name = pointer }) orelse continue;
        const hi = values.byte(literals, context, f.name, .{ .name = pointer, .offset = 1 }) orelse continue;
        if (finite.immediate(ns[at - 7], .adc, lo) and finite.immediate(ns[at - 4], .adc, hi)) return true;
    }
    return false;
}
pub fn protectedOrigins(context: regions.Context, loc: storage.Location) bool {
    const frame = context.model.frames.items[loc.frame];
    const span = context.bounds.frames[loc.frame] orelse return false;
    if (!frame.valid or !frame.ordinary_ram or span.first < 0x200 or span.end >= 0x8000) return false;
    for (context.origin_lines) |raw| {
        if (context.bounds.disjointOrigins(context.model, &.{raw}, span, context.index_bytes)) continue;
        const inst = machine.Instruction.parse(trim(raw)) orelse return false;
        if (inst.operand != .indexed) return false;
        // Only writes can invalidate these words. Before the original first
        // publication a separate linear-prefix proof excludes all alias reads.
        const indexed = inst.operand.indexed;
        if (inst.effects().memory == .read) {
            const label = context.model.labels.get(indexed.base.name) orelse return false;
            const physical = context.bounds.frames[label.frame] orelse return false;
            if (!context.model.indexedReadIsRam(indexed.base) or @as(i64, physical.first) + indexed.base.offset < 0x200 or @as(i64, physical.end) + indexed.base.offset + 255 > 0x8000) return false;
            continue;
        }
        if (indexed.base.offset < 0 or (indexed.register != machine.x and indexed.register != machine.y)) return false;
        switch (inst.op) {
            .sta => {},
            .inc, .dec, .asl, .lsr, .rol, .ror => if (indexed.register != machine.x) return false,
            else => return false,
        }
        const actual = context.model.resolve(indexed.base, 1) orelse return false;
        const other = context.model.frames.items[actual.frame];
        const physical = context.bounds.frames[actual.frame] orelse return false;
        // Separately emitted following storage in the same monotonic segment
        // stays after the entire protected frame even when conservative byte
        // intervals overlap. Unsigned X/Y cannot write backwards; ignored
        // NMOS dummy reads are not value-changing writes. No wrap/MMIO range.
        if (actual.frame <= loc.frame or frame.domain == 0 or other.domain != frame.domain or !other.valid or !other.ordinary_ram or physical.first < 0x200 or @as(u64, physical.end) + 255 > 0x8000) return false;
    }
    return true;
}
fn hasNotes(graph: layout.Analysis, first: usize, end: usize) bool {
    for (graph.raw.items[first..end]) |raw| if (std.mem.startsWith(u8, trim(raw), "; zeropage_")) return true;
    return false;
}
// All direct effects and transitive calls must preserve each protected word.
// Only source/native-certified nonaliasing indirect writes can be projected
// out of this query. Unknown/numeric effects and recursive calls still fail.
pub const Protected = struct { location: storage.Location, width: u32 };
pub fn writesSafe(a: std.mem.Allocator, context: regions.Context, graph: layout.Analysis, functions: []const loops.Function, f: loops.Function, first: usize, end: usize, skipped: []const usize, protected: []const Protected, indirect: []const bool) !bool {
    for (protected) |source| {
        var query = loops.Analysis{ .allocator = a, .model = &context.model, .lines = context.lines, .functions = functions, .source = source.location, .source_width = source.width, .allow_pointer_scratch_writes = true, .preserve_decimal_mode = true, .require_closed_calls = true };
        defer query.callers.deinit(a);
        for (graph.nodes.items[first..end], first..) |node, at| {
            if (std.mem.indexOfScalar(usize, skipped, at) != null or layout.label(node.text) != null) continue;
            const inst = machine.Instruction.parse(node.text) orelse return false;
            if (at < indirect.len and indirect[at]) continue;
            if (!try query.instructionSafe(inst, f)) return false;
        }
    }
    return true;
}

/// Set a closed private helper's invariant full word formal before a proved
/// positive loop, retaining every original source declaration and real call.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; loop invariant formal ") != null) return null;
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
        const part = try std.mem.join(a, "\n", context.lines[cursor .. end + 1]);
        const graph = try layout.parseForSize(a, part);
        if (!context.admits(owner, cursor, end, graph)) continue;
        const function = for (functions.items) |one| {
            if (same(one.name, owner)) break one;
        } else continue;
        for (f.body) |statement| {
            const shape = sourceShape(program, f, statement) orelse continue;
            const source = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, shape.source });
            const target = try std.fmt.allocPrint(a, "{s}_{s}", .{ shape.callee.name, shape.callee.params[0].name });
            const other = try std.fmt.allocPrint(a, "{s}_{s}", .{ shape.callee.name, shape.callee.params[1].name });
            const source_loc = context.model.resolveObject(.{ .name = source }, 2) orelse continue;
            const target_loc = context.model.resolveObject(.{ .name = target }, 2) orelse continue;
            if (!same(context.model.frames.items[source_loc.frame].owner, owner) or !same(context.model.frames.items[target_loc.frame].owner, shape.callee.name) or !context.model.disjoint(source_loc, 2, target_loc, 2) or !protectedOrigins(context, source_loc) or !protectedOrigins(context, target_loc)) continue;
            const callee = for (functions.items) |one| {
                if (same(one.name, shape.callee.name)) break one;
            } else continue;
            const callee_part = try std.mem.join(a, "\n", context.lines[callee.first - 1 .. callee.end + 1]);
            const callee_graph = try layout.parseForSize(a, callee_part);
            if (!context.admits(callee.name, callee.first - 1, callee.end, callee_graph)) continue;
            const top_name = try std.fmt.allocPrint(a, "for_{d}_top", .{shape.id});
            const body_name = try std.fmt.allocPrint(a, "for_{d}_body", .{shape.id});
            const next_name = try std.fmt.allocPrint(a, "for_{d}_next", .{shape.id});
            const done_name = try std.fmt.allocPrint(a, "for_{d}_done", .{shape.id});
            const top = graph.target(top_name) orelse continue;
            const body = graph.target(body_name) orelse continue;
            const next = graph.target(next_name) orelse continue;
            const done = graph.target(done_name) orelse continue;
            const ns = graph.nodes.items;
            if (top < 3 or body <= top or next <= body or done != next + 3) continue;
            const index_inst = machine.Instruction.parse(ns[top + 1].text) orelse continue;
            if (index_inst.op != .lda or index_inst.operand != .direct or index_inst.operand.direct.offset != 0) continue;
            const index = index_inst.operand.direct.name;
            const index_loc = context.model.resolveObject(.{ .name = index }, 2) orelse continue;
            if (!same(context.model.frames.items[index_loc.frame].owner, owner) or !context.model.disjoint(index_loc, 2, source_loc, 2) or !context.model.disjoint(index_loc, 2, target_loc, 2)) continue;
            if (!immediate(ns[top - 3], .lda, 0) or !direct(ns[top - 2], .sta, index, 0) or !direct(ns[top - 1], .sta, index, 1) or !immediate(ns[top + 2], .cmp, shape.count) or !direct(ns[next + 1], .inc, index, 0) or !direct(ns[next + 2], .jmp, top_name, 0)) continue;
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
                }
            }
            if (!safe) continue;
            // The complete ordinary two-argument staging packet is retained
            // except the word publication and its dead producers/reload. The
            // retained preceding LDA establishes identical live A/NZ for STA.
            var packet: ?usize = null;
            for (body + 1..next) |i| {
                if (i < 6 or i + 6 >= next or !direct(ns[i + 6], .jsr, callee.name, 0)) continue;
                const word_arg = machine.Instruction.parse(ns[i].text) orelse continue;
                const byte_arg = machine.Instruction.parse(ns[i + 4].text) orelse continue;
                if (word_arg.op != .lda or word_arg.operand != .direct or word_arg.operand.direct.offset != 0 or byte_arg.op != .lda or byte_arg.operand != .direct or byte_arg.operand.direct.offset != 0) continue;
                const w = word_arg.operand.direct.name;
                const b = byte_arg.operand.direct.name;
                const word_loc = context.model.resolveObject(.{ .name = w }, 2) orelse continue;
                const byte_loc = context.model.resolveObject(.{ .name = b }, 1) orelse continue;
                if (!same(context.model.frames.items[word_loc.frame].owner, "compiler:scratch") or !same(context.model.frames.items[byte_loc.frame].owner, "compiler:scratch") or !context.model.disjoint(word_loc, 2, byte_loc, 1)) continue;
                const byte_load = machine.Instruction.parse(ns[i - 2].text) orelse continue;
                if (byte_load.op != .lda or byte_load.operand != .direct or context.model.resolve(byte_load.operand.direct, 1) == null) continue;
                if (!direct(ns[i - 6], .ldx, source, 1) or !direct(ns[i - 5], .lda, source, 0) or !direct(ns[i - 4], .sta, w, 0) or !direct(ns[i - 3], .stx, w, 1) or !direct(ns[i - 1], .sta, b, 0) or !direct(ns[i + 1], .sta, target, 0) or !same(ns[i + 2].text, "txa") or !direct(ns[i + 3], .sta, target, 1) or !direct(ns[i + 5], .sta, other, 0) or hasNotes(graph, ns[i - 6].index + 1, ns[i + 5].index)) continue;
                packet = i;
                break;
            }
            const p = packet orelse continue;
            // The old input's literal branches stay in range: every retained
            // endpoint moves by 0,+12 or-1 bytes, and no signed span may grow.
            // This uses actual edit widths, avoiding a loose whole-body bound
            // that would count proven ZP accesses as absolute instructions.
            for (ns, 0..) |node, from| {
                const inst = machine.Instruction.parse(node.text) orelse continue;
                if (!layout.conditional(inst.op)) continue;
                const to = graph.target(inst.operand.direct.name) orelse {
                    safe = false;
                    break;
                };
                const from_delta: i8 = if (from < top - 3) 0 else if (from < p) 12 else -1;
                const to_delta: i8 = if (to < top - 3) 0 else if (to < p) 12 else -1;
                if ((to > from and to_delta > from_delta) or (to < from and from_delta > to_delta)) {
                    safe = false;
                    break;
                }
            }
            if (!safe) continue;
            // No source observation, control or alias before the original
            // first publication can be crossed by hoisting it.
            for (ns[body + 1 .. p]) |node| {
                const inst = machine.Instruction.parse(node.text) orelse {
                    safe = false;
                    break;
                };
                if (inst.op == .jsr or inst.op == .jmp or layout.conditional(inst.op) or inst.operand == .indirect or inst.operand == .indexed) {
                    safe = false;
                    break;
                }
                if (inst.effects().memory != .none) {
                    if (inst.operand != .direct) {
                        safe = false;
                        break;
                    }
                    const loc = context.model.resolve(inst.operand.direct, 1) orelse {
                        safe = false;
                        break;
                    };
                    if (!context.model.disjoint(loc, 1, target_loc, 2)) {
                        safe = false;
                        break;
                    }
                }
            }
            if (!safe) continue;
            var protected: std.ArrayList(Protected) = .empty;
            try protected.appendSlice(a, &.{ .{ .location = source_loc, .width = 2 }, .{ .location = target_loc, .width = 2 }, .{ .location = index_loc, .width = 2 } });
            for (f.params) |param| if (param.ty == .pointer) {
                const pointer = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, param.name });
                const loc = context.model.resolveObject(.{ .name = pointer }, 2) orelse {
                    safe = false;
                    break;
                };
                if (!protectedOrigins(context, loc)) {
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
                    if (!try sourceIndirect(a, context, graph, f, shape.body, shape.offset, at)) {
                        safe = false;
                        break;
                    }
                    indirect[at] = true;
                }
            }
            if (!safe or !try writesSafe(a, context, graph, functions.items, function, body + 1, next, &.{ p + 1, p + 3 }, protected.items, indirect)) continue;
            var out: std.Io.Writer.Allocating = .init(a);
            for (graph.raw.items, 0..) |raw, at| {
                if (at == ns[top - 3].index) try out.writer.print("; loop invariant formal owner={s} callee={s} source={s} target={s} width=2 count={d}\n    lda {s}\n    sta {s}\n    lda {s}+1\n    sta {s}+1\n", .{ owner, callee.name, source, target, shape.count, source, target, source, target });
                var dropped = false;
                for (ns[p .. p + 5]) |one| if (one.index == at) {
                    dropped = true;
                };
                if (dropped) continue;
                try out.writer.print("{s}\n", .{raw});
            }
            const verified = try layout.parseForSize(a, out.written());
            if (!context.admits(owner, cursor, end, verified)) continue;
            var full: std.Io.Writer.Allocating = .init(a);
            for (context.lines[0..cursor]) |raw| try full.writer.print("{s}\n", .{raw});
            try full.writer.writeAll(out.written());
            try full.writer.print("; fixed-extent loop formal padding owner={s} bytes=1\n    .fill 1,0\n", .{owner});
            for (context.lines[end + 1 ..]) |raw| try full.writer.print("{s}\n", .{raw});
            return try allocator.dupe(u8, full.written());
        }
        cursor = end;
    }
    return null;
}
