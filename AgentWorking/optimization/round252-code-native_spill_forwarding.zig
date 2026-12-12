const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const physical = @import("leaf_region_layout.zig");
const regions = @import("regional_control.zig");
const values = @import("cfg_dead_values.zig");
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn ordinary(model: storage.Model, bounds: physical.Bounds, ref: machine.Symbol) ?storage.Location {
    const loc = model.resolveObject(ref, 1) orelse return null;
    const frame = model.frames.items[loc.frame];
    const span = bounds.frames[loc.frame] orelse return null;
    if (!frame.valid or !frame.ordinary_ram or span.first < 0x200 or span.end >= 0x8000) return null;
    return loc;
}
fn canonical(text: []const u8, inst: machine.Instruction) bool {
    const split = std.mem.indexOfAny(u8, text, " \t");
    switch (inst.operand) {
        .none => return same(text, @tagName(inst.op)),
        .immediate => |s| return (machine.integer(s) orelse 256) <= 255,
        .direct => |ref| {
            if (ref.offset < 0) return false;
            var buf: [512]u8 = undefined;
            const expected = if (ref.offset == 0) ref.name else std.fmt.bufPrint(&buf, "{s}+{d}", .{ ref.name, ref.offset }) catch return false;
            const actual = trim(text[split orelse return false ..]);
            return same(actual, expected); // no forced byte spelling
        },
        else => return false,
    }
}
pub const Result = struct { assembly: []u8, pairs: usize, bytes_saved: usize };

/// Consumer must prove the complete native region, original source/IRQ/physical
/// observers, private ownership and fixed ordinary placement. This local proof
/// moves the existing STA to PHA, crosses only non-SP operations and disjoint
/// ordinary reads, then removes PLA/STA. No memory write/read/call is omitted
/// except the paired hardware push/pop. All resulting A/NZ uses must be dead;
/// every other CPU output and final SP is identical, including decimal ADC.
pub fn rewriteProvedRegion(allocator: std.mem.Allocator, graph: layout.Analysis, model: storage.Model, bounds: physical.Bounds, owner: []const u8) !?Result {
    return rewriteRegion(allocator, graph, model, bounds, owner, &.{});
}

fn rewriteRegion(allocator: std.mem.Allocator, graph: layout.Analysis, model: storage.Model, bounds: physical.Bounds, owner: []const u8, certified_selector_notes: []const usize) !?Result {
    if (!graph.complete) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ns = graph.nodes.items;
    const removed = try a.alloc(bool, graph.raw.items.len);
    @memset(removed, false);
    const replacement = try a.alloc(?[]const u8, graph.raw.items.len);
    @memset(replacement, null);
    // Origin/guard certification does not make arbitrary source notes dead.
    // Only the exact immutable selector producer notes already validated by
    // regional_control.prepare are non-value publications in this projection.
    // Every native instruction and all original source events stay untouched.
    const proof_rows = try a.dupe([]const u8, graph.raw.items);
    for (certified_selector_notes) |raw| {
        if (raw >= proof_rows.len or !std.mem.startsWith(u8, trim(proof_rows[raw]), "; zeropage_selector_word_add ")) return null;
        proof_rows[raw] = "; certified immutable selector producer";
    }
    var query = try values.OutputQuery.initWithSourceConsumers(a, try std.mem.join(a, "\n", proof_rows));
    var pairs: usize = 0;
    var cursor = ns.len;
    while (cursor > 0) {
        cursor -= 1;
        const first = ns[cursor];
        if (!same(first.text, "pha") or removed[first.index] or replacement[first.index] != null) continue;
        var pop = cursor + 1;
        while (pop < ns.len and pop <= cursor + 9 and !same(ns[pop].text, "pla")) : (pop += 1) {}
        if (pop <= cursor + 1 or pop + 1 >= ns.len or pop > cursor + 9 or !same(ns[pop].text, "pla")) continue;
        const store = machine.Instruction.parse(ns[pop + 1].text) orelse continue;
        if (store.op != .sta or store.operand != .direct or !canonical(ns[pop + 1].text, store)) continue;
        const dest = ordinary(model, bounds, store.operand.direct) orelse continue;
        if (!same(model.frames.items[dest.frame].owner, owner)) continue;
        var safe = true;
        for (ns[cursor .. pop + 2], 0..) |node, i| {
            // No source event, comment, label, alias, alternate entry or an
            // already edited packet may hide among the crossed operations.
            if (node.index != first.index + i or node.scope != first.scope or node.zone != .code or removed[node.index] or replacement[node.index] != null) {
                safe = false;
                break;
            }
            if (i == 0 or i >= pop - cursor) continue;
            const inst = machine.Instruction.parse(node.text) orelse {
                safe = false;
                break;
            };
            const effect = inst.effects();
            if (!canonical(node.text, inst) or effect.barrier or (effect.reads | effect.writes) & machine.sp != 0 or effect.writes & (machine.d | machine.i) != 0 or inst.op == .jsr or inst.op == .jmp or inst.op == .rts or layout.conditional(inst.op)) {
                safe = false;
                break;
            }
            if (effect.memory != .none) {
                if (effect.memory != .read or inst.operand != .direct) {
                    safe = false;
                    break;
                }
                const read = ordinary(model, bounds, inst.operand.direct) orelse {
                    safe = false;
                    break;
                };
                if (!model.disjoint(dest, 1, read, 1)) {
                    safe = false;
                    break;
                }
            }
        }
        if (!safe or !try query.deadAfterLine(ns[pop + 1].index, machine.a | machine.nz)) continue;
        replacement[first.index] = ns[pop + 1].text;
        removed[ns[pop].index] = true;
        removed[ns[pop + 1].index] = true;
        // A moved STA has the same A read as PHA and no A/NZ kill. Never use
        // an eliminated PLA as a later liveness witness.
        query.markRemoved(ns[pop].index);
        query.markRemoved(ns[pop + 1].index);
        pairs += 1;
    }
    if (pairs == 0) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    for (graph.raw.items, 0..) |raw, i| {
        if (removed[i]) continue;
        if (replacement[i]) |text| try out.writer.print("    {s}\n", .{text}) else try out.writer.print("{s}\n", .{raw});
    }
    return .{ .assembly = try allocator.dupe(u8, out.written()), .pairs = pairs, .bytes_saved = pairs * 2 };
}

/// Private complete-application leaf consumer. No actual JSR PC, function
/// entry, frame, remaining table or following object moves. Only the leaf's
/// interior instructions change; exact tail fill retains its allocation.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; native spill forwarding owner=") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try regions.prepare(a, program, assembly) orelse return null;
    var out: std.Io.Writer.Allocating = .init(a);
    var copied: usize = 0;
    var changed = false;
    var cursor: usize = 0;
    while (cursor < ctx.lines.len) : (cursor += 1) {
        const owner = storage.sectionOwner(trim(ctx.lines[cursor]), "code") orelse continue;
        const f = program.findFunction(owner) orelse continue;
        if (@import("reachability.zig").rootReason(program, f) != null) continue;
        var end = cursor + 1;
        while (end < ctx.lines.len and !std.mem.startsWith(u8, trim(ctx.lines[end]), "; zeropage_section_end ")) : (end += 1) {}
        if (end == ctx.lines.len) return null;
        const graph = try layout.parseForSize(a, try std.mem.join(a, "\n", ctx.lines[cursor .. end + 1]));
        if (!ctx.admits(owner, cursor, end, graph)) continue;
        var leaf = true;
        for (graph.nodes.items) |node| if (machine.Instruction.parse(node.text)) |inst| {
            if (inst.op == .jsr) {
                leaf = false;
                break;
            }
        };
        if (!leaf) continue;
        var selector_notes: std.ArrayList(usize) = .empty;
        for (ctx.lookups) |lookup| if (lookup.note_raw >= cursor and lookup.note_raw <= end) {
            try selector_notes.append(a, lookup.note_raw - cursor);
        };
        const result = try rewriteRegion(a, graph, ctx.model, ctx.bounds, owner, selector_notes.items) orelse continue;
        const verify = try layout.parseForSize(a, result.assembly);
        if (!ctx.admits(owner, cursor, end, verify) or graph.maxBytes(0, graph.nodes.items.len) == null or verify.maxBytes(0, verify.nodes.items.len) == null or graph.maxBytes(0, graph.nodes.items.len).? != verify.maxBytes(0, verify.nodes.items.len).? + result.bytes_saved) continue;
        for (ctx.lines[copied..cursor]) |line| try out.writer.print("{s}\n", .{line});
        try out.writer.print("{s}\n; native spill forwarding owner={s} pairs={d} bytes={d}\n    .fill {d},0\n", .{ result.assembly, owner, result.pairs, result.bytes_saved, result.bytes_saved });
        copied = end + 1;
        cursor = end;
        changed = true;
    }
    if (!changed) return null;
    for (ctx.lines[copied..]) |line| try out.writer.print("{s}\n", .{line});
    if (try regions.prepare(a, program, out.written()) == null) return null;
    return try allocator.dupe(u8, out.written());
}
