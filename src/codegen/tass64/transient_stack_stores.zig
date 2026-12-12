const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const private = @import("private_stack_memory.zig");
const pointers = @import("stack_pointer_proof.zig");
const functions = @import("loop_invariants.zig");
const image = @import("unreachable_code.zig");
const cfg = @import("cfg_dead_values.zig");

fn field(inst: machine.Instruction, sp: u8, fp: u8) ?u16 {
    if (inst.operand != .direct or inst.operand.direct.offset < 0 or inst.operand.direct.offset > 1) return null;
    const ref = inst.operand.direct;
    const base: u16 = if (std.mem.eql(u8, ref.name, "zeropage_stack_sp")) sp else if (std.mem.eql(u8, ref.name, "zeropage_stack_fp")) fp else return null;
    return base + @as(u16, @intCast(ref.offset));
}
fn store(inst: machine.Instruction) bool {
    return inst.op == .sta or inst.op == .stx or inst.op == .sty;
}
// (pair),Y reads BOTH pointer bytes even when its final access is elsewhere.
// A pointee enclosure alone cannot establish address independence.
fn independentPair(inst: machine.Instruction, address: u16, lines: []const []const u8) bool {
    if (inst.operand != .indirect) return true;
    const text = inst.operand.indirect;
    if (!std.mem.startsWith(u8, text, "(") or !std.mem.endsWith(u8, text, "),y")) return false;
    const name = text[1 .. text.len - 3];
    var result: ?u32 = null;
    for (lines) |line| {
        const equal = std.mem.indexOfScalar(u8, line, '=') orelse continue;
        if (!std.mem.eql(u8, std.mem.trim(u8, line[0..equal], " \t"), name)) continue;
        if (result != null) return false;
        var value = std.mem.trim(u8, line[equal + 1 ..], " \t\r");
        if (std.mem.startsWith(u8, value, "address(") and std.mem.endsWith(u8, value, ")")) value = value[8 .. value.len - 1];
        result = machine.integer(value) orelse return false;
    }
    const pair = result orelse return false;
    return pair >= 2 and pair < 255 and (address < pair or address > pair + 1);
}
fn disjoint(inst: machine.Instruction, raw: usize, address: u16, model: storage.Model, proof: pointers.Certificate, lines: []const []const u8) bool {
    if (!independentPair(inst, address, lines)) return false;
    const effect = inst.effects();
    if (effect.memory == .none or effect.memory == .stack) return true;
    if (inst.operand == .direct) {
        if (model.resolve(inst.operand.direct, 1)) |loc| {
            const frame = model.frames.items[loc.frame];
            if (frame.valid and frame.ordinary_ram and frame.lower >= 0x200 and frame.upper <= 0xa000) return true;
        }
    }
    const bound: pointers.PointerBounds = if (inst.operand == .address)
        .{ .known = .{ .minimum = inst.operand.address, .maximum = inst.operand.address } }
    else
        proof.access_bounds[raw];
    if (bound != .known) return false;
    const lo = bound.known.minimum;
    const hi = bound.known.maximum;
    const ordinary = lo >= 2 and lo <= hi and (hi < 0x100 or (lo >= 0x200 and hi < 0xa000) or (lo >= 0xc000 and hi < 0xd000));
    return ordinary and (address < lo or address > hi);
}
fn unread(a: std.mem.Allocator, graph: layout.Analysis, query: *cfg.OutputQuery, model: storage.Model, proof: pointers.Certificate, removed: []const bool, candidate: usize, address: u16, sp: u8, fp: u8) !bool {
    const scope = graph.nodes.items[candidate].scope;
    var pending: std.ArrayList(usize) = .empty;
    const seen = try a.alloc(bool, graph.nodes.items.len);
    @memset(seen, false);
    try pending.append(a, candidate + 1);
    while (pending.pop()) |i| {
        if (i >= seen.len or graph.nodes.items[i].scope != scope or graph.nodes.items[i].zone != .code or graph.nodes.items[i].runtime) return false;
        if (seen[i]) continue;
        seen[i] = true;
        const node = graph.nodes.items[i];
        // Conservative physical interval includes byte-free notes even when
        // a branch bypasses them. Never erase an unknown observer from proof.
        for (query.analysis.nodes.items[graph.nodes.items[candidate].index + 1 .. node.index + 1]) |raw| if (raw.boundary) return false;
        if (!removed[node.index] and layout.label(node.text) == null) {
            const inst = machine.Instruction.parse(node.text) orelse return false;
            if (inst.op == .jsr or inst.op == .rts or inst.op == .rti or inst.op == .brk) return false;
            if (inst.op == .jmp or layout.conditional(inst.op)) {
                if (inst.operand != .direct or inst.operand.direct.offset != 0) return false;
                const target = graph.target(inst.operand.direct.name) orelse return false;
                if (target <= i) return false;
                try pending.append(a, target);
                if (inst.op == .jmp) continue;
            } else if (field(inst, sp, fp)) |access| {
                if (access == address) {
                    if (!store(inst)) return false;
                    continue; // This path reaches an actual retained overwrite.
                }
            } else {
                if (inst.effects().barrier or !disjoint(inst, node.index, address, model, proof, graph.raw.items)) return false;
            }
        }
        try pending.append(a, i + 1);
    }
    return true;
}

/// Remove only an unread private transient software SP/FP byte write. Every
/// real call/return still sees the original full pointers and formal objects.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const stack = program.zeropage_options.stack orelse return null;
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
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    const removed = try a.alloc(bool, graph.raw.items.len);
    @memset(removed, false);
    var count: usize = 0;
    // Reverse order skips already removed stores as overwrite witnesses.
    var cursor = graph.nodes.items.len;
    while (cursor != 0) {
        cursor -= 1;
        const node = graph.nodes.items[cursor];
        if (node.zone != .code or node.runtime or query.analysis.nodes.items[node.index].boundary) continue;
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (!store(inst)) continue;
        const address = field(inst, stack.zp.sp, stack.zp.fp) orelse continue;
        if (!try unread(a, graph, &query, model, proof, removed, cursor, address, stack.zp.sp, stack.zp.fp)) continue;
        removed[node.index] = true;
        count += 1;
    }
    if (count == 0) return null;
    var output: std.Io.Writer.Allocating = .init(a);
    for (graph.raw.items, removed) |line, drop| if (!drop) {
        try output.writer.print("{s}\n", .{line});
    };
    const cleaned = try cfg.rewriteUnreadCycles(a, program, output.written());
    const proposed = cleaned orelse output.written();
    var final = try layout.parseForSize(a, proposed);
    if (!final.complete or !@import("loop_stack_reservation.zig").branchesFit(graph, final) or !try image.permitsPrivateStackRewriteWithOverflowTrap(a, final, program)) return null;
    const upper = try image.residentLayoutUpperBound(a, proposed) orelse return null;
    if (upper > program.zeropage_options.image.address_limit or !(upper <= domain.start or program.zeropage_options.image.load_addr >= domain.end)) return null;
    var final_model = storage.Model.init(a);
    try final_model.collectWithPromotedParameters(proposed, final.raw.items);
    const final_functions = try functions.collectFunctions(a, final.raw.items);
    const verified = try pointers.prove(a, final, &final_model, domain, final_functions.items) orelse return null;
    for (code.items) |f| {
        const old_raw = graph.nodes.items[graph.target(f.name) orelse return null].index;
        const new_raw = final.nodes.items[final.target(f.name) orelse return null].index;
        if (!std.meta.eql(proof.stack_pointer_bounds[old_raw], verified.stack_pointer_bounds[new_raw]) or
            !std.meta.eql(proof.frame_pointer_bounds[old_raw], verified.frame_pointer_bounds[new_raw])) return null;
    }
    var next: usize = 0;
    for (graph.nodes.items) |node| {
        if (!std.mem.eql(u8, node.text, "rts")) continue;
        while (next < final.nodes.items.len and !std.mem.eql(u8, final.nodes.items[next].text, "rts")) : (next += 1) {}
        if (next == final.nodes.items.len) return null;
        const raw = final.nodes.items[next].index;
        if (!std.meta.eql(proof.stack_pointer_bounds[node.index], verified.stack_pointer_bounds[raw]) or
            !std.meta.eql(proof.frame_pointer_bounds[node.index], verified.frame_pointer_bounds[raw])) return null;
        next += 1;
    }
    return try allocator.dupe(u8, proposed);
}
