const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const physical = @import("leaf_region_layout.zig");
const regions = @import("regional_control.zig");
const pointer = @import("pointer_add_forwarding.zig");

fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn canonical(text: []const u8, inst: machine.Instruction) bool {
    const split = std.mem.indexOfAny(u8, text, " \t");
    switch (inst.operand) {
        .none => return same(text, @tagName(inst.op)),
        .immediate => |s| {
            const actual = trim(text[split orelse return false ..]);
            return actual.len > 1 and actual[0] == '#' and machine.integer(s) != null and machine.integer(s).? <= 255;
        },
        .direct => |ref| {
            if (ref.offset < 0) return false;
            var buf: [512]u8 = undefined;
            const expected = if (ref.offset == 0) ref.name else std.fmt.bufPrint(&buf, "{s}+{d}", .{ ref.name, ref.offset }) catch return false;
            return same(trim(text[split orelse return false ..]), expected);
        },
        else => return false,
    }
}
fn ordinary(model: storage.Model, bounds: physical.Bounds, ref: machine.Symbol) ?storage.Location {
    const loc = model.resolveObject(ref, 1) orelse return null;
    const frame = model.frames.items[loc.frame];
    const span = bounds.frames[loc.frame] orelse return null;
    return if (frame.valid and frame.ordinary_ram and span.first >= 0x200 and span.end < 0x8000) loc else null;
}
fn scratch(inst: machine.Instruction) bool {
    if (inst.operand != .direct or inst.operand.direct.offset < 0 or inst.operand.direct.offset > 1) return false;
    return same(inst.operand.direct.name, "zeropage_ptr_tmp") or same(inst.operand.direct.name, "zeropage_ptr_value");
}
pub const Result = struct { assembly: []u8, pairs: usize, bytes_saved: usize, first_edit: usize };

/// Requires the original complete source/native/IRQ/observer certificate and
/// canonical disjoint private pointer scratch. Delay a literal or ordinary
/// owned LDA until its PLA: crossed code must kill A/NZ before reading them,
/// and cannot observe SP, change mode, publish source values, branch or call.
/// Keep every other instruction and scratch write in order. The delayed LDA
/// has exactly PLA's A/NZ effect; all final CPU flags, registers and SP match,
/// including NMOS decimal ADC. Only the paired HW push/pop is omitted.
pub fn rewriteProvedRegion(allocator: std.mem.Allocator, graph: layout.Analysis, model: storage.Model, bounds: physical.Bounds, owner: []const u8) !?Result {
    if (!graph.complete) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ns = graph.nodes.items;
    const removed = try a.alloc(bool, graph.raw.items.len);
    @memset(removed, false);
    const replacement = try a.alloc(?[]const u8, graph.raw.items.len);
    @memset(replacement, null);
    var pairs: usize = 0;
    var first_edit: usize = graph.raw.items.len;
    var cursor: usize = 0;
    while (cursor + 3 < ns.len) : (cursor += 1) {
        const load = machine.Instruction.parse(ns[cursor].text) orelse continue;
        if (load.op != .lda or !canonical(ns[cursor].text, load) or !same(ns[cursor + 1].text, "pha")) continue;
        switch (load.operand) {
            .immediate => {},
            .direct => |ref| {
                const loc = ordinary(model, bounds, ref) orelse continue;
                if (!same(model.frames.items[loc.frame].owner, owner)) continue;
            },
            else => continue,
        }
        var pop = cursor + 2;
        var live: u16 = machine.a | machine.nz;
        var safe = true;
        while (pop < ns.len and pop - cursor <= 32 and !same(ns[pop].text, "pla")) : (pop += 1) {
            const node = ns[pop];
            if (node.index != ns[cursor].index + pop - cursor or node.scope != ns[cursor].scope or node.zone != .code or removed[node.index] or replacement[node.index] != null) {
                safe = false;
                break;
            }
            const inst = machine.Instruction.parse(node.text) orelse {
                safe = false;
                break;
            };
            const effect = inst.effects();
            if (!canonical(node.text, inst) or effect.barrier or (effect.reads | effect.writes) & machine.sp != 0 or
                effect.writes & (machine.d | machine.i) != 0 or inst.op == .jsr or inst.op == .jmp or inst.op == .rts or layout.conditional(inst.op) or effect.reads & live != 0)
            {
                safe = false;
                break;
            }
            live &= ~effect.writes;
            switch (effect.memory) {
                .none => {},
                .read => {
                    if (inst.operand != .direct or (!scratch(inst) and ordinary(model, bounds, inst.operand.direct) == null)) {
                        safe = false;
                        break;
                    }
                },
                .write => {
                    if (!scratch(inst) or (inst.op != .sta and inst.op != .stx and inst.op != .sty)) {
                        safe = false;
                        break;
                    }
                },
                else => {
                    safe = false;
                    break;
                },
            }
        }
        if (!safe or live != 0 or pop >= ns.len or pop - cursor > 32 or !same(ns[pop].text, "pla")) continue;
        // Include both ends and the PHA in the contiguous no-entry/no-note
        // proof. Nothing may bypass the moved load or observe its old event.
        for (ns[cursor .. pop + 1], 0..) |node, i| {
            if (node.index != ns[cursor].index + i or node.scope != ns[cursor].scope or node.zone != .code or removed[node.index] or replacement[node.index] != null) safe = false;
        }
        if (!safe) continue;
        removed[ns[cursor].index] = true;
        removed[ns[cursor + 1].index] = true;
        replacement[ns[pop].index] = ns[cursor].text;
        first_edit = @min(first_edit, ns[cursor].index);
        pairs += 1;
        cursor = pop;
    }
    if (pairs == 0) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    for (graph.raw.items, 0..) |raw, i| {
        if (removed[i]) continue;
        if (replacement[i]) |text| try out.writer.print("    {s}\n", .{text}) else try out.writer.print("{s}\n", .{raw});
    }
    return .{ .assembly = try allocator.dupe(u8, out.written()), .pairs = pairs, .bytes_saved = 2 * pairs, .first_edit = first_edit };
}

/// Original source ownership and complete physical/IRQ gates are shared with
/// the regional optimizers. Edits follow all real JSRs in their region; exact
/// tail fill retains following code/data/call sites and full physical ABI.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; store value scheduling owner=") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try regions.prepareSourceApplication(a, program, assembly) orelse return null;
    // Resolve the actual canonical scratch pair/word, including uniqueness
    // and policy ownership. This is the same gate as pointer forwarding.
    if (!try pointer.permitsStoreSchedulingScratch(a, program, ctx.lines, ctx.model)) return null;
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
        const result = try rewriteProvedRegion(a, graph, ctx.model, ctx.bounds, owner) orelse continue;
        if (!pointer.regionControls(program, graph, ctx.lines, cursor, end, result.first_edit, owner)) continue;
        const verify = try layout.parseForSize(a, result.assembly);
        if (!ctx.admits(owner, cursor, end, verify) or graph.maxBytes(0, graph.nodes.items.len) == null or verify.maxBytes(0, verify.nodes.items.len) == null or
            graph.maxBytes(0, graph.nodes.items.len).? != verify.maxBytes(0, verify.nodes.items.len).? + result.bytes_saved) continue;
        for (ctx.lines[copied..cursor]) |line| try out.writer.print("{s}\n", .{line});
        try out.writer.print("{s}\n; store value scheduling owner={s} pairs={d} bytes={d}\n    .fill {d},0\n", .{ result.assembly, owner, result.pairs, result.bytes_saved, result.bytes_saved });
        copied = end + 1;
        cursor = end;
        changed = true;
    }
    if (!changed) return null;
    for (ctx.lines[copied..]) |line| try out.writer.print("{s}\n", .{line});
    if (try regions.prepareSourceApplication(a, program, out.written()) == null) return null;
    return try allocator.dupe(u8, out.written());
}
