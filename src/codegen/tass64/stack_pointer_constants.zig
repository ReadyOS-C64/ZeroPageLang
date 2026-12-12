const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const loops = @import("loop_invariants.zig");
const private = @import("private_stack_memory.zig");
const pointers = @import("stack_pointer_proof.zig");
const image = @import("unreachable_code.zig");
const cfg = @import("cfg_dead_values.zig");

const Packet = struct { first: usize, source_fp: bool, subtract: bool, amount: u16 };
const LoadKind = union(enum) { pointer: struct { source_fp: bool, high: bool }, absolute: u32, indirect, owned: machine.Symbol };
const PointerLoad = struct { raw: usize, op: machine.Op, kind: LoadKind };
const LoadPlan = struct { raw: usize, op: machine.Op, value: u8 };
const Plan = struct { first: usize, result: u16, carry: ?bool, clear_v: bool };

// Symbolic identities are tracked separately from numeric addresses. Restrict
// forwarding to certified resident RAM; the engine rejects any numeric alias
// into an imprecisely located frame instead of guessing its final address.
fn ownedByte(model: *const storage.Model, reference: machine.Symbol) bool {
    const location = model.resolve(reference, 1) orelse return false;
    const frame = model.frames.items[location.frame];
    return frame.valid and frame.ordinary_ram and frame.lower >= 0x200 and frame.upper <= 0xa000;
}

fn symbol(node: layout.Line, op: machine.Op, name: []const u8, offset: i32) bool {
    const inst = machine.Instruction.parse(node.text) orelse return false;
    return inst.op == op and inst.operand == .direct and inst.operand.direct.offset == offset and std.mem.eql(u8, inst.operand.direct.name, name);
}

fn literal(node: layout.Line, op: machine.Op) ?u16 {
    const inst = machine.Instruction.parse(node.text) orelse return null;
    if (inst.op != op or inst.operand != .immediate) return null;
    const value = machine.integer(inst.operand.immediate) orelse return null;
    return if (value <= 255) @intCast(value) else null;
}

fn match(graph: layout.Analysis, first: usize) ?Packet {
    if (first + 7 > graph.nodes.items.len) return null;
    const nodes = graph.nodes.items[first..][0..7];
    const subtract = std.mem.eql(u8, nodes[0].text, "sec");
    if (!subtract and !std.mem.eql(u8, nodes[0].text, "clc")) return null;
    const op: machine.Op = if (subtract) .sbc else .adc;
    const source_fp = symbol(nodes[1], .lda, "zeropage_stack_fp", 0);
    const source = if (source_fp) "zeropage_stack_fp" else "zeropage_stack_sp";
    if (!symbol(nodes[1], .lda, source, 0) or !symbol(nodes[3], .sta, "zeropage_stack_sp", 0) or
        !symbol(nodes[4], .lda, source, 1) or !symbol(nodes[6], .sta, "zeropage_stack_sp", 1)) return null;
    const low = literal(nodes[2], op) orelse return null;
    const high = literal(nodes[5], op) orelse return null;
    // Any interior label/control entry or directive is a node and breaks this
    // exact packet. Comments stay byte-free and are preserved during rendering.
    for (nodes) |node| if (node.zone != .code or node.runtime or node.scope != nodes[0].scope) return null;
    return .{ .first = first, .source_fp = source_fp, .subtract = subtract, .amount = low | (high << 8) };
}

fn matchLoad(node: layout.Line) ?PointerLoad {
    if (node.zone != .code or node.runtime) return null;
    const inst = machine.Instruction.parse(node.text) orelse return null;
    if (inst.op != .lda and inst.op != .ldx and inst.op != .ldy) return null;
    if (inst.operand == .address) return .{ .raw = node.index, .op = inst.op, .kind = .{ .absolute = inst.operand.address } };
    if (inst.op == .lda and inst.operand == .indirect and
        (std.mem.eql(u8, inst.operand.indirect, "(zeropage_stack_sp),y") or std.mem.eql(u8, inst.operand.indirect, "(zeropage_stack_fp),y")))
        return .{ .raw = node.index, .op = inst.op, .kind = .indirect };
    if (inst.operand != .direct) return null;
    const ref = inst.operand.direct;
    const source_fp = std.mem.eql(u8, ref.name, "zeropage_stack_fp");
    if (!source_fp and !std.mem.eql(u8, ref.name, "zeropage_stack_sp"))
        return .{ .raw = node.index, .op = inst.op, .kind = .{ .owned = ref } };
    if (ref.offset != 0 and ref.offset != 1) return null;
    return .{ .raw = node.index, .op = inst.op, .kind = .{ .pointer = .{ .source_fp = source_fp, .high = ref.offset == 1 } } };
}

// Retain the packet-specific entry for its focused tests. Production plans
// packets and loads together against one certificate for one immutable input.
pub fn rewritePackets(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteInternal(a, program, assembly, false);
}

pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteInternal(a, program, assembly, true);
}

fn rewriteInternal(a: std.mem.Allocator, program: ast.Program, assembly: []const u8, include_loads: bool) !?[]u8 {
    const has_stack = std.mem.indexOf(u8, assembly, "zeropage_stack_sp") != null;
    if (!has_stack and !include_loads) return null;
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0) return null;
    for (program.functions) |function| if (function.exported and !std.mem.eql(u8, function.name, "main")) return null;
    if (!has_stack) {
        if (options.abi.default_frame != .static) return null;
        for (options.abi.functions) |policy| if (policy.frame != .static) return null;
    }
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    var packets: std.ArrayList(Packet) = .empty;
    defer packets.deinit(a);
    for (graph.nodes.items, 0..) |_, index| if (match(graph, index)) |packet| try packets.append(a, packet);
    var loads: std.ArrayList(PointerLoad) = .empty;
    defer loads.deinit(a);
    if (include_loads) for (graph.nodes.items) |node| {
        if (matchLoad(node)) |load| try loads.append(a, load);
    };
    if (packets.items.len == 0 and loads.items.len == 0) return null;
    const domain: ?private.Domain = if (has_stack) (try private.prove(a, program, graph.raw.items)) orelse return null else null;
    if (!try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    var functions = try loops.collectFunctions(a, graph.raw.items);
    defer functions.deinit(a);
    var capture_values = false;
    for (loads.items) |load| switch (load.kind) {
        .absolute => |address| if (domain) |arena| {
            if (address >= arena.start and address < arena.end) capture_values = true;
        },
        .indirect => if (domain != null) { capture_values = true; },
        .owned => |reference| if (ownedByte(&model, reference)) { capture_values = true; },
        .pointer => {},
    };
    if (!has_stack and !capture_values) return null;
    const proof = if (domain) |arena|
        (if (capture_values) try pointers.proveWithLoadedValues(a, graph, &model, arena, functions.items) else try pointers.prove(a, graph, &model, arena, functions.items))
    else try pointers.proveStaticWithLoadedValues(a, graph, &model, functions.items);
    const certificate = proof orelse return null;
    defer certificate.deinit(a);
    var query: ?cfg.OutputQuery = null;
    if (packets.items.len != 0) query = try cfg.OutputQuery.initWithLiteralIndex(a, assembly);
    defer if (query) |*value| value.deinit();
    var plans: std.ArrayList(Plan) = .empty;
    defer plans.deinit(a);
    for (packets.items) |packet| {
        const arena = domain orelse continue;
        const raw = graph.nodes.items[packet.first].index;
        const bound = if (packet.source_fp) certificate.frame_pointer_bounds[raw] else certificate.stack_pointer_bounds[raw];
        if (bound != .known or bound.known.minimum != bound.known.maximum) continue;
        const incoming: u32 = bound.known.minimum;
        if (incoming < arena.start or incoming > arena.end or (packet.subtract and incoming < packet.amount)) continue;
        const wide = if (packet.subtract) incoming - packet.amount else incoming + packet.amount;
        if (wide < arena.start or wide > arena.end or wide > 65535) continue;
        const result: u16 = @intCast(wide);
        // Binary ADC/SBC overflow depends on the actual high operand, result
        // and incoming high byte. Low carry/borrow is already in the result.
        const high_in: u8 = @intCast(incoming >> 8);
        const high_arg: u8 = @intCast(packet.amount >> 8);
        const high_out: u8 = @intCast(result >> 8);
        const overflow = (if (packet.subtract) high_in ^ high_arg else ~(high_in ^ high_arg)) & (high_in ^ high_out) & 0x80 != 0;
        const last = graph.nodes.items[packet.first + 6].index;
        const dead_v = try query.?.deadAfterLine(last, machine.v);
        if (overflow and !dead_v) continue; // No SETV instruction or extra RAM read.
        const dead_c = try query.?.deadAfterLine(last, machine.c);
        try plans.append(a, .{ .first = packet.first, .result = result, .carry = if (dead_c) null else packet.subtract, .clear_v = !dead_v });
    }
    const removed = try a.alloc(bool, graph.raw.items.len);
    defer a.free(removed);
    @memset(removed, false);
    for (plans.items) |plan| for (graph.nodes.items[plan.first..][0..7]) |node| {
        removed[node.index] = true;
    };
    var load_plans: std.ArrayList(LoadPlan) = .empty;
    defer load_plans.deinit(a);
    for (loads.items) |load| {
        if (removed[load.raw]) continue;
        const value: u8 = switch (load.kind) {
            .pointer => |pointer| pointer_value: {
                const arena = domain orelse continue;
                const bound = if (pointer.source_fp) certificate.frame_pointer_bounds[load.raw] else certificate.stack_pointer_bounds[load.raw];
                if (bound != .known or bound.known.minimum < arena.start or bound.known.maximum > arena.end) continue;
                const minimum = bound.known.minimum;
                const maximum = bound.known.maximum;
                if (pointer.high) {
                    if (minimum >> 8 != maximum >> 8) continue;
                } else if (minimum != maximum) continue;
                break :pointer_value @intCast(if (pointer.high) minimum >> 8 else minimum & 255);
            },
            .absolute, .indirect, .owned => arena_value: {
                if (!capture_values) continue;
                switch (load.kind) {
                    .absolute => |address| {
                        const arena = domain orelse continue;
                        if (address < arena.start or address >= arena.end) continue;
                    },
                    .indirect => {
                        const arena = domain orelse continue;
                        const bound = certificate.access_bounds[load.raw];
                        if (!certificate.accesses[load.raw] or bound != .known or bound.known.minimum < arena.start or bound.known.maximum >= arena.end) continue;
                    },
                    .owned => |reference| if (!ownedByte(&model, reference)) { continue; },
                    else => unreachable,
                }
                const fact = certificate.loaded_values[load.raw];
                if (fact != .known) continue;
                break :arena_value fact.known;
            },
        };
        try load_plans.append(a, .{ .raw = load.raw, .op = load.op, .value = value });
    }
    if (plans.items.len == 0 and load_plans.items.len == 0) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    var next: usize = 0;
    var next_load: usize = 0;
    for (graph.raw.items, 0..) |line, raw| {
        if (next < plans.items.len and raw == graph.nodes.items[plans.items[next].first].index) {
            const plan = plans.items[next];
            if (plan.carry) |carry| try out.writer.print("    {s}\n", .{if (carry) "sec" else "clc"});
            if (plan.clear_v) try out.writer.writeAll("    clv\n");
            try out.writer.print("    lda #${x:0>2}\n    sta zeropage_stack_sp\n    lda #${x:0>2}\n    sta zeropage_stack_sp+1", .{ plan.result & 255, plan.result >> 8 });
            if (raw + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
            next += 1;
        }
        if (removed[raw]) continue;
        if (next_load < load_plans.items.len and raw == load_plans.items[next_load].raw) {
            const load = load_plans.items[next_load];
            try out.writer.print("    {s} #${x:0>2}", .{ @tagName(load.op), load.value });
            next_load += 1;
        } else try out.writer.writeAll(line);
        if (raw + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}
