const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const frames = @import("frame_layout.zig");
const loops = @import("loop_invariants.zig");
const pointers = @import("stack_pointer_proof.zig");
const private = @import("private_stack_memory.zig");
const image = @import("unreachable_code.zig");

const Local = struct {
    owner: []const u8,
    binding: []const u8,
    first: usize,
    end: usize,
    fp: u16,
    frame_size: u16,
    offset: u16,
    width: u16,
    address: u32,
    dead: bool = true,
    writes: usize = 0,
};

fn store(op: machine.Op) bool {
    return op == .sta or op == .stx or op == .sty;
}
fn singleton(bound: pointers.PointerBounds) ?u16 {
    return if (bound == .known and bound.known.minimum == bound.known.maximum) bound.known.minimum else null;
}
fn intersects(local: Local, bound: pointers.PointerBounds) bool {
    return bound != .known or (bound.known.minimum < local.address + local.width and bound.known.maximum >= local.address);
}
fn owns(local: Local, node: layout.Line, inst: machine.Instruction, proof: pointers.Certificate) bool {
    return store(inst.op) and inst.operand == .address and node.index >= local.first and node.index < local.end and
        inst.operand.address >= local.address and inst.operand.address < local.address + local.width and
        singleton(proof.frame_pointer_bounds[node.index]) == local.fp;
}

/// A fixed address alone is not a source slot. Require the actual declared
/// stack frame, allocated entry SP, singleton FP and source code owner. Global
/// physical read exclusion deliberately retains lifetime-aliased/mixed contexts.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (options.stack == null or program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0) return null;
    var possible = false;
    for (program.functions) |function| {
        if (function.exported and !std.mem.eql(u8, function.name, "main")) return null;
        if (frames.effectivePolicy(program, function.name) == .stack) possible = true;
    }
    if (!possible or std.mem.indexOf(u8, assembly, "zeropage_stack_fp") == null) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    const domain = (try private.prove(a, program, graph.raw.items)) orelse return null;
    if (!try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    var functions = try loops.collectFunctions(a, graph.raw.items);
    defer functions.deinit(a);
    // Avoid another interpreter run when there is no emitted typed local.
    var locals: std.ArrayList(Local) = .empty;
    defer locals.deinit(a);
    for (functions.items) |code| {
        const function = program.findFunction(code.name) orelse continue;
        if (frames.effectivePolicy(program, function.name) != .stack) continue;
        var plan = frames.planFunction(a, program, function, .stack) catch |err| switch (err) {
            error.OutOfMemory => return err,
            else => continue,
        };
        defer plan.deinit(a);
        for (plan.slots) |slot| {
            if (slot.kind != .local or slot.size == 0 or slot.size > 2 or @as(u32, slot.offset) + slot.size > plan.byte_size) continue;
            switch (slot.ty) {
                .bool, .u8, .i8, .u16, .i16, .usize => {},
                .custom => |name| if (program.findEnum(name) == null) continue,
                else => continue,
            }
            try locals.append(a, .{ .owner = code.name, .binding = slot.name, .first = code.first, .end = code.end, .fp = 0, .frame_size = plan.byte_size, .offset = slot.offset, .width = slot.size, .address = 0 });
        }
    }
    if (locals.items.len == 0) return null;
    const certificate = (try pointers.prove(a, graph, &model, domain, functions.items)) orelse return null;
    defer certificate.deinit(a);
    for (locals.items) |*local| {
        const entry = graph.target(local.owner) orelse {
            local.dead = false;
            continue;
        };
        const raw = graph.nodes.items[entry].index;
        const fp = singleton(certificate.frame_pointer_bounds[raw]) orelse {
            local.dead = false;
            continue;
        };
        const sp = singleton(certificate.stack_pointer_bounds[raw]) orelse {
            local.dead = false;
            continue;
        };
        const frame_size = local.frame_size;
        if (raw < local.first or raw >= local.end) {
            local.dead = false;
            continue;
        }
        if (fp < domain.start or @as(u32, fp) + frame_size > domain.end or @as(u32, fp) + frame_size != sp) {
            local.dead = false;
            continue;
        }
        local.fp = fp;
        local.address = @as(u32, fp) + local.offset;
    }
    for (graph.nodes.items) |node| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (inst.operand == .none or inst.operand == .immediate or inst.op == .jsr or inst.op == .jmp or layout.conditional(inst.op)) continue;
        if (inst.operand == .direct) {
            if (model.resolve(inst.operand.direct, 1)) |location| {
                const owner = model.frames.items[location.frame];
                if (owner.valid and owner.ordinary_ram and owner.lower >= 0x200 and owner.upper <= 0xa000) continue;
            }
        }
        const bound = certificate.access_bounds[node.index];
        for (locals.items) |*local| {
            if (!local.dead or !intersects(local.*, bound)) continue;
            if (owns(local.*, node, inst, certificate)) local.writes += 1 else local.dead = false;
        }
    }
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    var changed = false;
    for (graph.raw.items, 0..) |raw, index| {
        const inst = machine.Instruction.parse(std.mem.trim(u8, raw, " \t\r"));
        var selected: ?Local = null;
        if (inst) |op| if (store(op.op) and op.operand == .address) {
            for (locals.items) |local| if (local.dead and local.writes != 0 and index >= local.first and index < local.end and
                op.operand.address >= local.address and op.operand.address < local.address + local.width)
            {
                selected = local;
                break;
            };
        };
        if (selected) |local| {
            const reg: u8 = if (inst.?.op == .sta) 'a' else if (inst.?.op == .stx) 'x' else 'y';
            try out.writer.print("    ; zeropage_private_arena_store owner={s} binding={s} offset={d} width={d} fp={d} byte={d} register={c}", .{ local.owner, local.binding, local.offset, local.width, local.fp, inst.?.operand.address - local.address, reg });
            changed = true;
        } else try out.writer.writeAll(raw);
        if (index + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    if (!changed) {
        out.deinit();
        return null;
    }
    return try out.toOwnedSlice();
}
