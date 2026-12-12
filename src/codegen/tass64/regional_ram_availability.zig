const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const reloads = @import("ram_reload_availability.zig");
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
const Region = struct { name: []const u8, first: usize, end: usize, graph: layout.Analysis };

// Summarize EVERY native instruction, including currently unreachable code.
// A union of actual may-writes needs no source purity or ABI-clobber guess.
// Indexed/indirect/numeric memory effects and unknown/recursive calls decline.
fn summarize(a: std.mem.Allocator, region: Region, model: storage.Model, known: []const reloads.CallEffects) !?reloads.CallEffects {
    var written: std.ArrayList(storage.Location) = .empty;
    var registers: u16 = 0;
    for (region.graph.nodes.items) |node| {
        if (layout.label(node.text) != null) continue;
        const inst = machine.Instruction.parse(node.text) orelse return null;
        if (inst.op == .rts or inst.op == .jmp or layout.conditional(inst.op)) continue;
        if (inst.op == .jsr) {
            if (inst.operand != .direct or inst.operand.direct.offset != 0) return null;
            var found = false;
            for (known) |call| if (std.mem.eql(u8, call.name, inst.operand.direct.name)) {
                registers |= call.registers_written;
                try written.appendSlice(a, call.bytes_written);
                found = true;
                break;
            };
            if (!found) return null;
            continue;
        }
        const effect = inst.effects();
        if (effect.barrier or effect.writes & (machine.i | machine.d) != 0) return null;
        registers |= effect.writes;
        if (inst.op == .pha or inst.op == .php or inst.op == .pla) continue;
        if (effect.memory == .stack or (effect.reads | effect.writes) & machine.sp != 0) return null;
        if (effect.memory != .none) {
            if (inst.operand != .direct) return null;
            const loc = model.resolve(inst.operand.direct, 1) orelse return null;
            const frame = model.frames.items[loc.frame];
            if (!frame.valid or !frame.ordinary_ram or frame.lower < 0x200 or frame.upper > 0x8000) return null;
            if (effect.memory == .write or effect.memory == .read_write) try written.append(a, loc);
        }
    }
    return .{ .name = region.name, .registers_written = registers, .bytes_written = try written.toOwnedSlice(a) };
}

/// Carry existing same-owned-byte facts across certified private native calls.
/// All source objects/stores/calls and every original label remain; exact tail
/// fill retains subsequent addresses. Relocated actual return PCs have the
/// same own-payload/observer obligations as the regional control consumer.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; fixed-extent regional RAM availability ") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const context = try regions.prepare(a, program, assembly) orelse return null;
    var candidates: std.ArrayList(Region) = .empty;
    var cursor: usize = 0;
    while (cursor < context.lines.len) : (cursor += 1) {
        const owner = storage.sectionOwner(trim(context.lines[cursor]), "code") orelse continue;
        var end = cursor + 1;
        while (end < context.lines.len and !std.mem.startsWith(u8, trim(context.lines[end]), "; zeropage_section_end ")) : (end += 1) {}
        if (end == context.lines.len) return null;
        const part = try std.mem.join(a, "\n", context.lines[cursor .. end + 1]);
        const graph = try layout.parseForSize(a, part);
        if (context.admits(owner, cursor, end, graph)) try candidates.append(a, .{ .name = owner, .first = cursor, .end = end, .graph = graph });
        cursor = end;
    }
    var known: std.ArrayList(reloads.CallEffects) = .empty;
    const summarized = try a.alloc(bool, candidates.items.len);
    @memset(summarized, false);
    // Monotone leaf-to-caller closure. Cycles cannot seed their own facts.
    while (true) {
        const previous = known.items.len;
        for (candidates.items, 0..) |region, i| {
            if (summarized[i]) continue;
            if (try summarize(a, region, context.model, known.items)) |effect| {
                try known.append(a, effect);
                summarized[i] = true;
            }
        }
        if (known.items.len == previous) break;
    }
    var output: std.Io.Writer.Allocating = .init(a);
    var copied: usize = 0;
    var changed = false;
    for (candidates.items) |region| {
        const fragment = try reloads.rewriteProvedRegion(a, region.graph, context.model, region.name, known.items) orelse continue;
        const verified = try layout.parseForSize(a, fragment.assembly);
        if (!context.admits(region.name, region.first, region.end, verified)) continue;
        for (context.lines[copied..region.first]) |line| try output.writer.print("{s}\n", .{line});
        try output.writer.print("{s}\n; fixed-extent regional RAM availability owner={s} bytes={d}\n    .fill {d},0\n", .{ fragment.assembly, region.name, fragment.bytes_removed, fragment.bytes_removed });
        copied = region.end + 1;
        changed = true;
    }
    if (!changed) return null;
    for (context.lines[copied..]) |line| try output.writer.print("{s}\n", .{line});
    return try allocator.dupe(u8, output.written());
}
