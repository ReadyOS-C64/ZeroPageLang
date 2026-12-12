const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const frames = @import("frame_layout.zig");
const states = @import("stack_states.zig");
const private = @import("private_stack_memory.zig");
const pointers = @import("stack_pointer_proof.zig");
const functions = @import("loop_invariants.zig");
const image = @import("unreachable_code.zig");
const cfg = @import("cfg_dead_values.zig");
const recurrence = @import("loop_recurrence.zig");
const summaries = @import("closed_word_recurrence.zig");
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
fn singleton(bound: pointers.PointerBounds) ?u16 {
    return if (bound == .known and bound.known.minimum == bound.known.maximum) bound.known.minimum else null;
}
fn physical(model: storage.Model, proof: pointers.Certificate, node: layout.Line, inst: machine.Instruction) ?u16 {
    if (inst.operand == .address) return inst.operand.address;
    if (inst.operand == .direct and model.resolve(inst.operand.direct, 1) != null) return null;
    return singleton(proof.access_bounds[node.index]);
}
fn ownByte(model: storage.Model, inst: machine.Instruction, name: []const u8, width: u32) bool {
    if (inst.operand != .direct) return false;
    const actual = model.resolve(inst.operand.direct, 1) orelse return false;
    const base = model.resolveObject(.{ .name = name }, width) orelse return false;
    return actual.frame == base.frame and actual.offset >= base.offset and actual.offset < base.offset + width;
}
fn parameterBit(params: []const u16, at: u16) ?u6 {
    for (params, 0..) |p, i| if (p == at) return @intCast(i);
    return null;
}

// Every actual native helper read is of a freshly staged complete formal.
// This first consumer admits no other helper memory effects or nested calls.
// Source types/frame/locals are retained; existing native elisions are facts,
// never a reason to manufacture a smaller source declaration.
fn leaf(graph: layout.Analysis, query: *cfg.OutputQuery, model: storage.Model, proof: pointers.Certificate, entry: usize, params: []const u16) bool {
    const scope = graph.nodes.items[entry].scope;
    var end = entry + 1;
    while (end < graph.nodes.items.len and graph.nodes.items[end].scope == scope) : (end += 1) {}
    if (end == entry + 1) return false;
    const last_raw = graph.nodes.items[end - 1].index;
    for (query.analysis.nodes.items[graph.nodes.items[entry].index .. last_raw + 1]) |node| if (node.boundary) return false;
    var returns: usize = 0;
    for (graph.nodes.items[entry + 1 .. end]) |node| {
        if (layout.label(node.text) != null) continue;
        const inst = machine.Instruction.parse(node.text) orelse return false;
        if (inst.op == .rts) {
            returns += 1;
            continue;
        }
        if (inst.op == .jmp or layout.conditional(inst.op)) {
            if (inst.operand != .direct or inst.operand.direct.offset != 0) return false;
            const target = graph.target(inst.operand.direct.name) orelse return false;
            if (target <= entry or target >= end) return false;
            continue;
        }
        const effect = inst.effects();
        if (effect.barrier or effect.memory == .stack or (effect.reads | effect.writes) & machine.sp != 0 or effect.writes & (machine.i | machine.d) != 0) return false;
        if (effect.memory == .none) continue;
        if (effect.memory != .read) return false;
        const at = physical(model, proof, node, inst) orelse return false;
        if (parameterBit(params, at) == null) return false;
    }
    return returns != 0;
}

// Forward acyclic must-definition meet. All full formal bytes must be written
// before the one real JSR, and no caller value depends on previous frame data.
fn body(a: std.mem.Allocator, graph: layout.Analysis, query: *cfg.OutputQuery, model: storage.Model, proof: pointers.Certificate, first: usize, last: usize, callee: []const u8, params: []const u16, expected_fp: u16, expected_sp: u16, state: []const u8, index: []const u8) !?u8 {
    if (params.len == 0 or params.len > 63 or first >= last) return null;
    const all = (@as(u64, 1) << @as(u6, @intCast(params.len))) - 1;
    const called = @as(u64, 1) << @as(u6, @intCast(params.len));
    const incoming = try a.alloc(?u64, last - first + 1);
    @memset(incoming, null);
    incoming[0] = 0;
    var call_seen = false;
    var y: ?u8 = null;
    for (query.analysis.nodes.items[graph.nodes.items[first].index .. graph.nodes.items[last - 1].index + 1]) |node| if (node.boundary) return null;
    for (first..last) |i| {
        var known = incoming[i - first] orelse continue;
        const node = graph.nodes.items[i];
        const inst = machine.Instruction.parse(node.text);
        if (inst) |op| {
            if (op.op == .jsr) {
                if (call_seen or known != all or op.operand != .direct or op.operand.direct.offset != 0 or !same(op.operand.direct.name, callee) or
                    singleton(proof.frame_pointer_bounds[node.index]) != expected_fp or singleton(proof.stack_pointer_bounds[node.index]) != expected_sp) return null;
                call_seen = true;
                known |= called;
                y = null;
            } else if (op.op == .jmp or layout.conditional(op.op)) {
                if (call_seen or op.operand != .direct or op.operand.direct.offset != 0) return null;
                const target = graph.target(op.operand.direct.name) orelse return null;
                if (target <= i or target >= last) return null;
                const offset = target - first;
                incoming[offset] = if (incoming[offset]) |old| old & known else known;
                if (op.op == .jmp) continue;
            } else {
                const effect = op.effects();
                if (effect.barrier or effect.memory == .stack or (effect.reads | effect.writes) & machine.sp != 0 or effect.writes & (machine.i | machine.d) != 0) return null;
                if (call_seen and effect.writes & machine.y != 0) {
                    if (op.op != .ldy or op.operand != .immediate) return null;
                    const value = machine.integer(op.operand.immediate) orelse return null;
                    if (value > 255) return null;
                    y = @intCast(value);
                }
                if (effect.memory != .none) {
                    if (op.operand == .direct and (ownByte(model, op, state, 2) or ownByte(model, op, index, 2))) {
                        if (effect.memory != .read and !ownByte(model, op, state, 2)) return null;
                    } else {
                        const at = physical(model, proof, node, op) orelse return null;
                        const bit = parameterBit(params, at) orelse return null;
                        if (call_seen) return null;
                        if (effect.memory == .write and (op.op == .sta or op.op == .stx or op.op == .sty)) known |= @as(u64, 1) << bit else if (effect.memory != .read or known & (@as(u64, 1) << bit) == 0) return null;
                    }
                }
            }
        } else if (layout.label(node.text) == null) return null;
        const next = i + 1 - first;
        incoming[next] = if (incoming[next]) |old| old & known else known;
    }
    if (!call_seen or incoming[last - first] == null or incoming[last - first].? & called == 0) return null;
    return y;
}
fn branchesFit(graph: layout.Analysis) bool {
    for (graph.nodes.items, 0..) |node, i| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (!layout.conditional(inst.op)) continue;
        if (inst.operand != .direct or inst.operand.direct.offset != 0) return false;
        const target = graph.target(inst.operand.direct.name) orelse return false;
        const span = graph.maxBytes(if (target > i) i + 1 else target, if (target > i) target else i + 1) orelse return false;
        if (span > (if (target > i) @as(usize, 127) else 128)) return false;
    }
    return true;
}

/// Summarize a source/native-proved pure prefix and retain the original final
/// complete stack call/body/latch. No helper/frame/interface is pruned. Binary
/// mode and count>=4 take the summary; other contexts execute original loops.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (options.stack == null or program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or
        std.mem.indexOf(u8, assembly, "; stack recurrence prefix ") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var graph = try layout.parseForSize(a, assembly);
    if (!graph.complete or !try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    const domain = try private.prove(a, program, graph.raw.items) orelse return null;
    var model = storage.Model.init(a);
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    const code = try functions.collectFunctions(a, graph.raw.items);
    const proof = try pointers.prove(a, graph, &model, domain, code.items) orelse return null;
    const offsets = try states.knownFrameOffsets(a, program);
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    for (program.functions) |f| {
        const shape = try recurrence.analyzeRetainedCalls(a, program, f) orelse continue;
        // Source algebra stays unchanged. Native definitions select an actual
        // private stack leaf or complete acyclic helper tree.
        if (shape.helper_count == 0) continue;
        const linear = shape.update.state == 1 and shape.update.index == 1;
        const doubling = shape.update.state == 2 and shape.update.index >= 3 and shape.update.index <= 129 and std.math.isPowerOfTwo(shape.update.index - 1);
        if (!linear and !doubling) continue;
        const callee = program.findFunction(shape.helpers[0].?) orelse continue;
        if (frames.effectivePolicy(program, callee.name) != .stack) continue;
        const callee_plan = try frames.planFunction(a, program, callee, .stack);
        const ci = for (program.functions, 0..) |one, j| {
            if (same(one.name, callee.name)) break j;
        } else continue;
        const offset = offsets[ci] orelse continue;
        const fp = domain.start + offset;
        if (fp + callee_plan.byte_size > domain.end) continue;
        var params: std.ArrayList(u16) = .empty;
        for (callee_plan.slots) |slot| if (slot.kind == .param) {
            for (0..slot.size) |byte| try params.append(a, @intCast(fp + slot.offset + byte));
        };
        if (params.items.len != 2 * callee.params.len) continue;
        const entry = graph.target(callee.name) orelse continue;
        if (singleton(proof.frame_pointer_bounds[graph.nodes.items[entry].index]) != @as(u16, @intCast(fp)) or singleton(proof.stack_pointer_bounds[graph.nodes.items[entry].index]) != @as(u16, @intCast(fp + callee_plan.byte_size))) continue;
        if (shape.helper_count == 1) {
            if (!leaf(graph, &query, model, proof, entry, params.items)) continue;
        } else if (!try @import("stack_recurrence_closure.zig").prove(a, program, shape, graph, &query, model, proof, offsets, domain, callee.name, params.items)) continue;
        const state = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, shape.state });
        const index = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, shape.index });
        const count = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, shape.count });
        var locations: [3]storage.Location = undefined;
        var valid = true;
        for ([_][]const u8{ state, index, count }, [_]u32{ 2, 2, 1 }, 0..) |name, width, j| {
            const loc = model.resolveObject(.{ .name = name }, width) orelse {
                valid = false;
                break;
            };
            const frame = model.frames.items[loc.frame];
            if (!frame.valid or !frame.ordinary_ram or !same(frame.owner, f.name) or frame.lower < 0x200 or frame.upper > 0xa000) valid = false;
            for (locations[0..j], ([_]u32{ 2, 2, 1 })[0..j]) |other, size| if (!model.disjoint(loc, width, other, size)) {
                valid = false;
            };
            locations[j] = loc;
        }
        if (!valid) continue;
        const ns = graph.nodes.items;
        for (ns, 0..) |node, top| {
            const label = layout.label(node.text) orelse continue;
            if (!std.mem.startsWith(u8, label, "while_") or !std.mem.endsWith(u8, label, "_top") or top + 6 >= ns.len) continue;
            if (!direct(ns[top + 1], .lda, index, 0) or !direct(ns[top + 2], .cmp, count, 0) or layout.label(ns[top + 3].text) == null) continue;
            const branch = machine.Instruction.parse(ns[top + 4].text) orelse continue;
            if (branch.op != .bcs or branch.operand != .direct or branch.operand.direct.offset != 0 or layout.label(ns[top + 5].text) == null) continue;
            const done = graph.target(branch.operand.direct.name) orelse continue;
            if (done < top + 12 or ns[done].scope != node.scope or !direct(ns[done - 1], .jmp, label, 0) or !same(ns[done - 2].text, "clv") or !direct(ns[done - 3], .inc, index, 0) or !direct(ns[done - 4], .stx, state, 1) or !direct(ns[done - 5], .sta, state, 0)) continue;
            // Actual counter-zero stores dominate the original first header.
            // Only immediate stores into SP may intervene (R235 reservation).
            var init = top;
            while (init > 0 and top - init < 12) {
                if (direct(ns[init - 1], .stx, index, 1)) break;
                const inst = machine.Instruction.parse(ns[init - 1].text) orelse break;
                const safe = (inst.op == .lda and inst.operand == .immediate) or
                    ((inst.op == .sta or inst.op == .stx or inst.op == .sty) and inst.operand == .direct and same(inst.operand.direct.name, "zeropage_stack_sp"));
                if (!safe) break;
                init -= 1;
            }
            if (init < 4 or !direct(ns[init - 1], .stx, index, 1) or !direct(ns[init - 2], .sta, index, 0) or !same(ns[init - 3].text, "txa") or !same(ns[init - 4].text, "ldx #0")) continue;
            if (!try query.deadAfterLine(ns[top + 5].index, machine.a)) continue;
            const y = try body(a, graph, &query, model, proof, top + 6, done - 3, callee.name, params.items, @intCast(fp), @intCast(fp + callee_plan.byte_size), state, index) orelse continue;
            var tail: ?usize = null;
            for (code.items) |one| if (same(one.name, f.name) and node.index >= one.first and ns[done].index < one.end) {
                tail = one.end;
            };
            const end = tail orelse continue;
            // No nonlocal entry into either decision, old latch or code tail.
            var sealed = true;
            for (graph.raw.items, 0..) |raw, at| {
                const text = trim(raw);
                if (at == node.index or at == ns[done - 1].index or text.len == 0 or text[0] == ';') continue;
                if (layout.tokenPresent(text, label)) sealed = false;
            }
            for (ns[top + 5 .. done]) |inside| if (layout.label(inside.text)) |name| {
                for (graph.raw.items, 0..) |raw, at| {
                    const text = trim(raw);
                    if ((at < ns[top].index or at > ns[done - 1].index) and text.len != 0 and text[0] != ';' and layout.tokenPresent(text, name)) sealed = false;
                }
            };
            if (!sealed) continue;
            const repeat = try std.fmt.allocPrint(a, "zeropage_stack_prefix_{s}_repeat", .{index});
            const plain = try std.fmt.allocPrint(a, "zeropage_stack_prefix_{s}_body", .{index});
            const prefix = try std.fmt.allocPrint(a, "zeropage_stack_prefix_{s}_summary", .{index});
            for ([_][]const u8{ repeat, plain, prefix }) |name| for (graph.raw.items) |raw| {
                const text = trim(raw);
                if (text.len != 0 and text[0] != ';' and layout.tokenPresent(text, name)) sealed = false;
            };
            if (!sealed) continue;
            var output: std.Io.Writer.Allocating = .init(a);
            for (graph.raw.items, 0..) |raw, at| {
                if (at == ns[top + 5].index + 1) {
                    try output.writer.print("; stack recurrence prefix owner={s} callee={s} counter={s} state={s} count={s} minimum=4 y={d}\n    lda {s}\n    cmp #4\n    bcc {s}\n    php\n    pla\n    and #8\n    bne {s}\n    jmp {s}\n{s}:\n    lda {s}\n    cmp {s}\n    bcs {s}\n{s}:\n", .{ f.name, callee.name, index, state, count, y, count, plain, repeat, prefix, repeat, index, count, branch.operand.direct.name, plain });
                }
                if (at == end) {
                    try output.writer.print("{s}:\n    dec {s}\n", .{ prefix, count });
                    if (!try summaries.writeProvedSummary(&output.writer, f.name, state, index, count, shape.update, true)) return null;
                    try output.writer.print("    inc {s}\n    ldy #{d}\n    clv\n    jmp {s}\n", .{ count, y, repeat });
                }
                if (at == ns[done - 1].index) try output.writer.print("    jmp {s}\n", .{repeat}) else try output.writer.print("{s}\n", .{raw});
            }
            const final = try layout.parseForSize(a, output.written());
            const upper = try image.residentLayoutUpperBound(a, output.written()) orelse continue;
            const previous = try image.residentLayoutUpperBound(a, assembly) orelse continue;
            if (!final.complete or !branchesFit(final) or upper > previous + 256 or upper > options.image.address_limit or !(upper <= domain.start or options.image.load_addr >= domain.end) or !try image.permitsPrivateStackRewriteWithOverflowTrap(a, final, program)) continue;
            var final_model = storage.Model.init(a);
            try final_model.collectWithPromotedParameters(output.written(), final.raw.items);
            const final_functions = try functions.collectFunctions(a, final.raw.items);
            const verified = try pointers.prove(a, final, &final_model, domain, final_functions.items) orelse continue;
            var abi_exact = true;
            for (code.items) |one| {
                const old_entry = graph.target(one.name) orelse {
                    abi_exact = false;
                    break;
                };
                const new_entry = final.target(one.name) orelse {
                    abi_exact = false;
                    break;
                };
                const old_raw = ns[old_entry].index;
                const new_raw = final.nodes.items[new_entry].index;
                if (!std.meta.eql(proof.stack_pointer_bounds[old_raw], verified.stack_pointer_bounds[new_raw]) or
                    !std.meta.eql(proof.frame_pointer_bounds[old_raw], verified.frame_pointer_bounds[new_raw])) abi_exact = false;
            }
            var next_return: usize = 0;
            for (ns) |old_node| {
                if (!same(old_node.text, "rts")) continue;
                while (next_return < final.nodes.items.len and !same(final.nodes.items[next_return].text, "rts")) : (next_return += 1) {}
                if (next_return == final.nodes.items.len) {
                    abi_exact = false;
                    break;
                }
                const new_raw = final.nodes.items[next_return].index;
                if (!std.meta.eql(proof.stack_pointer_bounds[old_node.index], verified.stack_pointer_bounds[new_raw]) or
                    !std.meta.eql(proof.frame_pointer_bounds[old_node.index], verified.frame_pointer_bounds[new_raw])) abi_exact = false;
                next_return += 1;
            }
            if (!abi_exact) continue;
            return try allocator.dupe(u8, output.written());
        }
    }
    return null;
}
