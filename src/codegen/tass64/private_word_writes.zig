// A returned word can be forwarded to the next call without keeping a
// second copy in a local. Track physical bytes through the complete image,
// including later calls that reuse a different function's software frame.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const frames = @import("frame_layout.zig");
const links = @import("saved_frame_links.zig");
const pointers = @import("stack_pointer_proof.zig");
const loops = @import("loop_invariants.zig");
const cfg = @import("cfg_dead_values.zig");
const image = @import("word_loop_layout.zig");
const Context = @import("loop_register_carry.zig").Context;
const Inst = machine.Instruction;
const Line = layout.Line;
const Allocator = std.mem.Allocator;
const Text = []const u8;

fn same(a: Text, b: Text) bool {
    return std.mem.eql(u8, a, b);
}

const Pair = struct { raw: usize, cell: usize, resident: bool };

// A/X must be the result of an actual private source call. Allow only
// the compiler's pointer restoration between the return and the pair.
fn producer(p: ast.Program, owner: ast.Function, ns: []const Line, i: usize) ?ast.Type {
    var j = i;
    while (j > 0 and i - j < 6) {
        j -= 1;
        if (ns[j].scope != ns[i].scope or ns[j].index + 1 != ns[j + 1].index) return null;
        const inst = Inst.parse(ns[j].text) orelse return null;
        if (inst.op == .ldy and inst.operand == .immediate) continue;
        if (same(ns[j].text, "sty zeropage_stack_fp") or same(ns[j].text, "sty zeropage_stack_sp")) continue;
        if (inst.op != .jsr or inst.operand != .direct or inst.operand.direct.offset != 0) return null;
        const callee = p.findFunction(inst.operand.direct.name) orelse return null;
        if (callee.exported or !links.calls(p, owner.body, callee.name)) return null;
        return switch (callee.return_type) {
            .u16, .i16 => callee.return_type,
            else => null,
        };
    }
    return null;
}

fn candidate(a: Allocator, p: ast.Program, ctx: Context, f: loops.Function, i: usize) !?Pair {
    const ns = ctx.graph.nodes.items;
    if (i + 1 >= ns.len or ns[i + 1].index != ns[i].index + 1 or ns[i + 1].index >= f.end or
        ns[i].zone != .code or ns[i].runtime or ns[i].scope != ns[i + 1].scope) return null;
    const low = Inst.parse(ns[i].text) orelse return null;
    const high = Inst.parse(ns[i + 1].text) orelse return null;
    if (low.op != .sta or high.op != .stx) return null;
    const owner = p.findFunction(f.name) orelse return null;
    const ty = producer(p, owner, ns, i) orelse return null;
    const policy = frames.effectivePolicy(p, f.name);
    if (policy == .static) {
        if (low.operand != .direct or high.operand != .direct or low.operand.direct.offset != 0 or
            high.operand.direct.offset != 1 or !same(low.operand.direct.name, high.operand.direct.name)) return null;
        const ref = low.operand.direct;
        const loc = ctx.model.resolveObject(ref, 2) orelse return null;
        const frame = ctx.model.frames.items[loc.frame];
        if (!same(frame.owner, f.name) or frame.lower < 0x200 or frame.upper > 0xa000) return null;
        for (owner.body) |stmt| {
            if (stmt != .var_decl or !std.meta.eql(stmt.var_decl.ty, @as(?ast.Type, ty))) continue;
            if (same(ref.name, try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, stmt.var_decl.name }))) break;
        } else return null;
        // Keep the last publication. A later spelling alone is insufficient:
        // the dataflow below must see an overwrite on every escaping path.
        for (ns[i + 2 ..], i + 2..) |n, j| {
            if (n.index >= f.end or j + 1 >= ns.len) return null;
            if (same(ns[i].text, n.text) and same(ns[i + 1].text, ns[j + 1].text)) break;
        } else return null;
        const domain = if (ctx.stack) |stack| stack.domain else null;
        return .{ .raw = ns[i].index, .cell = pointers.staticCell(&ctx.model, domain, loc), .resident = true };
    }
    const stack = ctx.stack orelse return null;
    if (low.operand != .address or high.operand != .address or
        @as(u32, low.operand.address) + 1 != high.operand.address) return null;
    const base = links.singleton(stack.proof.frame_pointer_bounds[f.first]) orelse return null;
    const frame = try frames.planFunction(a, p, owner, .stack);
    const end = @as(u32, base) + frame.byte_size;
    if (base < stack.domain.start or end > stack.domain.end or
        (links.singleton(stack.proof.stack_pointer_bounds[f.first]) orelse return null) != end) return null;
    for (frame.slots) |slot| {
        if (slot.kind != .local or slot.size != 2 or !std.meta.eql(slot.ty, ty) or
            @as(u32, base) + slot.offset != low.operand.address) continue;
        // The physical FP may already refer to a child. A literal store
        // must still resolve to a local of this exact incoming frame.
        return .{ .raw = ns[i].index, .cell = 256 + @as(u32, low.operand.address) - stack.domain.start, .resident = false };
    }
    return null;
}

pub fn rewrite(allocator: Allocator, p: ast.Program, text: Text) !?[]u8 {
    if (!image.privateProgram(p) or std.mem.indexOf(u8, text, "    jsr ") == null or
        std.mem.indexOf(u8, text, "\n    sta ") == null or std.mem.indexOf(u8, text, "\n    stx ") == null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try Context.buildForMode(a, p, text, true) orelse return null;
    if (!image.movable(ctx)) return null;
    const ns = ctx.graph.nodes.items;
    const lines = ctx.graph.raw.items;
    const functions = try loops.collectFunctions(a, lines);
    const parameters = try a.alloc(?u16, ns.len);
    @memset(parameters, null);
    var pairs: std.ArrayList(Pair) = .empty;
    for (functions.items) |f| {
        var i = ctx.graph.target(f.name) orelse return null;
        if (ns[i].index != f.first) return null;
        if (frames.effectivePolicy(p, f.name) == .stack) {
            const owner = p.findFunction(f.name) orelse return null;
            const frame = try frames.planFunction(a, p, owner, .stack);
            var bytes: u16 = 0;
            for (frame.slots) |slot| {
                if (slot.kind == .param) bytes = @max(bytes, slot.offset + slot.size);
            }
            parameters[i] = bytes;
        }
        for (lines[f.first..f.end]) |line| {
            const note = std.mem.trim(u8, line, " \t\r");
            if (std.mem.startsWith(u8, note, ";") and !cfg.sourceNoteKnown(note)) return null;
        }
        while (i < ns.len and ns[i].index < f.end) : (i += 1) {
            if (!std.mem.startsWith(u8, ns[i].text, "sta ")) continue;
            const pair = try candidate(a, p, ctx, f, i) orelse continue;
            if (pairs.items.len == 32) return null;
            for (pairs.items) |other| {
                if (other.cell <= pair.cell + 1 and pair.cell <= other.cell + 1) return null;
            }
            try pairs.append(a, pair);
        }
    }
    if (pairs.items.len == 0) return null;
    const sites = try a.alloc(?u6, lines.len);
    @memset(sites, null);
    const cells = try a.alloc(usize, pairs.items.len * 2);
    var watch = pointers.WriteWatch{ .parameters = parameters, .sites = sites, .cells = cells, .static_mask = 0 };
    for (pairs.items, 0..) |pair, index| {
        if (pair.resident) watch.static_mask |= @as(u64, 3) << @intCast(2 * index);
        for (0..2) |byte| {
            cells[2 * index + byte] = pair.cell + byte;
            sites[pair.raw + byte] = @intCast(2 * index + byte);
        }
    }
    const domain = if (ctx.stack) |stack| stack.domain else null;
    if (!try pointers.observeWrites(a, ctx.graph, &ctx.model, domain, functions.items, &watch)) return null;
    const dead = watch.reached & ~watch.observed;
    const original = try a.alloc(usize, lines.len);
    var count: usize = 0;
    var out: std.Io.Writer.Allocating = .init(a);
    for (lines, 0..) |line, raw| {
        if (sites[raw]) |k| {
            const mask = @as(u64, 3) << (k & ~@as(u6, 1));
            if (dead & mask == mask) continue;
        }
        if (count != 0) try out.writer.writeByte('\n');
        try out.writer.writeAll(line);
        original[count] = raw;
        count += 1;
    }
    if (count == lines.len) return null;
    const final = try image.verifyShortening(a, p, ctx, out.written(), original[0..count]) orelse return null;
    return try allocator.dupe(u8, final.text);
}
