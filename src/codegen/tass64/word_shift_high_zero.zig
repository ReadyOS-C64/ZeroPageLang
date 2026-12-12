const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const image = @import("unreachable_code.zig");
const cfg = @import("cfg_dead_values.zig");
const Kind = enum { register_y, hardware_stack };
const Label = struct { kind: Kind, serial: usize };
const Plan = struct { first: usize, label: Label, bounded_low: bool };
const Edit = union(enum) { keep, drop, branch: Label, increment, label: Label };
const prefix = "zeropage_shift_high_zero_";
const stack_prefix = "zeropage_shift_stack_high_zero_";
fn labelPrefix(kind: Kind) []const u8 {
    return if (kind == .register_y) prefix else stack_prefix;
}

fn packet(graph: layout.Analysis, first: usize) ?Kind {
    if (first + 6 > graph.nodes.items.len) return null;
    const second = machine.Instruction.parse(graph.nodes.items[first + 1].text) orelse return null;
    const kind: Kind = if (second.op == .tay) .register_y else if (second.op == .pha) .hardware_stack else return null;
    const ops = [_]machine.Op{ .asl, second.op, .txa, .rol, .tax, if (kind == .register_y) .tya else .pla };
    const nodes = graph.nodes.items[first..][0..ops.len];
    for (nodes, ops, 0..) |node, op, i| {
        if (node.zone != .code or node.runtime or node.scope != nodes[0].scope) return null;
        const inst = machine.Instruction.parse(node.text) orelse return null;
        if (inst.op != op or inst.operand != .none) return null;
        if (i != 0) for (graph.raw.items[nodes[i - 1].index + 1 .. node.index]) |raw| {
            // Source assignment/debug events inside the machine packet would
            // observe intermediate registers. Do not move those observations.
            if (std.mem.startsWith(u8, std.mem.trim(u8, raw, " \t\r"), "; zeropage_")) return null;
        };
    }
    return kind;
}

// Widened byte masks use this real emitter packet to clear X while restoring
// the masked low A. Keep every instruction and physical stack operation.
fn zeroHighMaskBridge(graph: layout.Analysis, first: usize) bool {
    const ops = [_]machine.Op{ .pha, .txa, .@"and", .tax, .pla };
    if (first + ops.len > graph.nodes.items.len) return false;
    const nodes = graph.nodes.items[first..][0..ops.len];
    for (nodes, ops, 0..) |node, op, i| {
        if (node.zone != .code or node.runtime or node.scope != nodes[0].scope) return false;
        const inst = machine.Instruction.parse(node.text) orelse return false;
        if (inst.op != op) return false;
        if (i == 2) {
            if (inst.operand != .immediate or machine.integer(inst.operand.immediate) != 0) return false;
        } else if (inst.operand != .none) return false;
        if (i != 0) for (graph.raw.items[nodes[i - 1].index + 1 .. node.index]) |raw| {
            if (std.mem.startsWith(u8, std.mem.trim(u8, raw, " \t\r"), "; zeropage_")) return false;
        };
    }
    return true;
}

/// A zero high byte lets ASL/TAY/BCC/INX replace the general AX word shift.
/// A/X/Y and all memory events agree. C/N/Z must be overwritten on every
/// continuation before observation; other flags and SP are always preserved.
/// The PHA/PLA form retains both actual stack operations and their values.
/// Its PLA restores N/Z, so only C needs a dead-output proof. It stays six bytes.
/// With low A < 128, retain ASL/TAY or ASL/PHA/PLA: high X remains zero and
/// C/N/Z agree exactly, including when live. Stack operations stay physical.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "    asl") == null or std.mem.indexOf(u8, assembly, "    rol") == null) return null;
    const unavailable = [2]bool{ std.mem.indexOf(u8, assembly, prefix) != null, std.mem.indexOf(u8, assembly, stack_prefix) != null };
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    var plans: std.ArrayList(Plan) = .empty;
    defer plans.deinit(a);
    var serials: [2]usize = .{ 0, 0 };
    var zero_x = false;
    var low_a = false;
    var bounded_only = false;
    var scope: usize = 0;
    var index: usize = 0;
    while (index < graph.nodes.items.len) : (index += 1) {
        const node = graph.nodes.items[index];
        if (node.scope != scope) {
            zero_x = false;
            low_a = false;
            bounded_only = false;
        }
        scope = node.scope;
        if (node.zone != .code or node.runtime or layout.label(node.text) != null) {
            zero_x = false;
            low_a = false;
            bounded_only = false;
            continue;
        }
        if (zeroHighMaskBridge(graph, index)) {
            // The original local LDX proof stopped at TAX. This extra X fact
            // is only enrolled for label-free bounded shifts, so it cannot
            // consume a previous round's general-packet scratch serial.
            bounded_only = true;
            zero_x = true; // AND #0/TAX proves this independently of incoming X.
            index += 4;
            continue;
        }
        if (zero_x and (low_a or !bounded_only)) if (packet(graph, index)) |kind| {
            const k = @intFromEnum(kind);
            if (!unavailable[k] or low_a) {
                try plans.append(a, .{ .first = index, .label = .{ .kind = kind, .serial = serials[k] }, .bounded_low = low_a });
                // Consume the original candidate serial even if no label is
                // now needed, keeping subsequent general packet names stable.
                if (!bounded_only) serials[k] += 1;
                zero_x = false; // Shifted high byte is now zero or one, not known zero.
                low_a = false;
                bounded_only = false;
                index += 5;
                continue;
            }
        };
        const inst = machine.Instruction.parse(node.text) orelse {
            zero_x = false;
            low_a = false;
            bounded_only = false;
            continue;
        };
        const effects = inst.effects();
        if (effects.barrier) {
            low_a = false;
        } else if (effects.writes & machine.a != 0) {
            low_a = switch (inst.op) {
                .lda => inst.operand == .immediate and (machine.integer(inst.operand.immediate) orelse 256) < 128,
                .@"and" => low_a or (inst.operand == .immediate and (machine.integer(inst.operand.immediate) orelse 256) < 128),
                .lsr => inst.operand == .none,
                .txa => inst.operand == .none and zero_x,
                else => false,
            };
        }
        if (effects.barrier or effects.writes & machine.x != 0) {
            zero_x = false;
            bounded_only = false;
        }
        if (inst.op == .ldx and inst.operand == .immediate) {
            zero_x = machine.integer(inst.operand.immediate) == 0;
            bounded_only = false;
        }
    }
    if (plans.items.len == 0) return null;
    // Protect both movable image addresses and physical return-address/stack
    // observers. No private fixed-input or calling-context assumptions are used.
    if (!try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    var query = try cfg.OutputQuery.initWithLiteralIndex(a, assembly);
    defer query.deinit();
    for (plans.items) |plan| for (graph.nodes.items[plan.first + 2 ..][0..if (plan.label.kind == .register_y) @as(usize, 4) else 3]) |node| query.markRemoved(node.index);
    const edits = try a.alloc(Edit, graph.raw.items.len);
    defer a.free(edits);
    @memset(edits, .keep);
    var changed = false;
    for (plans.items) |plan| {
        const part = graph.nodes.items[plan.first..][0..6];
        if (plan.bounded_low) {
            for (part[2..if (plan.label.kind == .register_y) @as(usize, 6) else 5]) |node| edits[node.index] = .drop;
            changed = true;
            continue;
        }
        const mask = machine.c | (if (plan.label.kind == .register_y) machine.nz else @as(u16, 0));
        if (!try query.deadAfterLine(part[5].index, mask)) continue;
        edits[part[2].index] = .{ .branch = plan.label };
        edits[part[3].index] = .increment;
        edits[part[4].index] = .{ .label = plan.label };
        if (plan.label.kind == .register_y) edits[part[5].index] = .drop;
        changed = true;
    }
    if (!changed) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (graph.raw.items, edits, 0..) |raw, edit, i| {
        switch (edit) {
            .keep => try out.writer.writeAll(raw),
            .drop => continue,
            .branch => |label| try out.writer.print("    bcc {s}{d}_done", .{ labelPrefix(label.kind), label.serial }),
            .increment => try out.writer.writeAll("    inx"),
            .label => |label| try out.writer.print("{s}{d}_done:", .{ labelPrefix(label.kind), label.serial }),
        }
        if (i + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

/// Remove only redundant high-byte mask arithmetic, after bounded shifts have
/// consumed the intact emitter bridge. PHA/PLA and their physical events stay;
/// their final NZ and the unchanged X/C/V/D/I make a flag-demand query needless.
pub fn rewriteZeroHighMasks(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "    txa") == null) return null;
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    const removed = try a.alloc(bool, graph.raw.items.len);
    defer a.free(removed);
    @memset(removed, false);
    var zero_x = false;
    var scope: usize = 0;
    var changed = false;
    var index: usize = 0;
    while (index < graph.nodes.items.len) : (index += 1) {
        const node = graph.nodes.items[index];
        if (node.scope != scope) zero_x = false;
        scope = node.scope;
        if (node.zone != .code or node.runtime or layout.label(node.text) != null) {
            zero_x = false;
            continue;
        }
        if (zeroHighMaskBridge(graph, index)) {
            if (zero_x) {
                for (graph.nodes.items[index + 1 ..][0..3]) |part| removed[part.index] = true;
                changed = true;
            }
            // Even a retained bridge establishes zero for a subsequent mask.
            zero_x = true;
            index += 4;
            continue;
        }
        const inst = machine.Instruction.parse(node.text) orelse {
            zero_x = false;
            continue;
        };
        const effect = inst.effects();
        if (effect.barrier or effect.writes & machine.x != 0) zero_x = false;
        if (inst.op == .ldx and inst.operand == .immediate)
            zero_x = machine.integer(inst.operand.immediate) == 0;
    }
    if (!changed or !try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (graph.raw.items, removed, 0..) |raw, drop, i| {
        if (drop) continue;
        try out.writer.writeAll(raw);
        if (i + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}
