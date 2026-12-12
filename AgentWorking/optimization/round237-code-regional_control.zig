const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("leaf_region_layout.zig");
const branches = @import("short_branches.zig");
const selectors = @import("selector_word_add.zig");
fn trim(raw: []const u8) []const u8 {
    return std.mem.trim(u8, raw, " \t\r");
}
fn same(x: []const u8, y: []const u8) bool {
    return std.mem.eql(u8, x, y);
}
fn lower(a: std.mem.Allocator, text: []const u8) ![]u8 {
    const result = try a.dupe(u8, text);
    for (result) |*c| c.* = std.ascii.toLower(c.*);
    return result;
}
// In particular there is no computed/numeric/interior entry that can bypass a
// compiler lookup guard. ROM JSRs cannot enter an unlabelled resident packet;
// their caller itself is not admitted as a region by regionControls.
fn globalControls(a: std.mem.Allocator, lines: []const []const u8, model: storage.Model) !bool {
    var names = std.StringHashMap(void).init(a);
    for (lines) |raw| if (layout.label(trim(raw))) |name| {
        const entry = try names.getOrPut(try lower(a, name));
        if (entry.found_existing) return false;
    };
    for (lines) |raw| {
        const text = trim(raw);
        const inst = machine.Instruction.parse(text) orelse continue;
        if (inst.op != .jmp and inst.op != .jsr and !layout.conditional(inst.op)) continue;
        if (inst.operand == .address and inst.op == .jsr and inst.operand.address >= 0xe000) continue;
        if (inst.operand != .direct or inst.operand.direct.offset != 0 or model.labels.contains(inst.operand.direct.name) or
            !names.contains(try lower(a, inst.operand.direct.name))) return false;
    }
    return true;
}

/// Apply shared control simplifications to proved private application regions.
/// No arithmetic, store, source label, object or caller convention is changed.
/// Exact tail fill keeps subsequent entries/data fixed; internal JSR PCs can
/// move, so the consumer contract excludes physical stack/code observers and
/// requires each real image to retain its own return-PC/payload correctness.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.stack != null or options.memory.placements.len != 0 or
        options.abi.functions.len != 0 or options.abi.default_frame != .static or options.zero_page.declared or options.image.load_addr < 0x0801 or
        std.mem.indexOf(u8, assembly, "; inline asm") == null or std.mem.indexOf(u8, assembly, "; fixed-extent regional control ") != null) return null;
    for (program.functions) |f| if (f.exported and !same(f.name, "main")) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const index_bytes = try @import("placement_domains.zig").boundedLeafIndexBytes(a, program, .{ .start = options.image.load_addr, .end = 0x8000 }) orelse return null;
    var lines: std.ArrayList([]const u8) = .empty;
    var split = std.mem.splitScalar(u8, assembly, '\n');
    while (split.next()) |line| try lines.append(a, line);
    var model = storage.Model.init(a);
    try model.collect(assembly);
    if (!try globalControls(a, lines.items, model)) return null;
    const bounds = try regions.collect(a, lines.items, model) orelse return null;
    const lookups = try selectors.guardedLookups(a, program, lines.items, model, bounds, index_bytes) orelse return null;
    for (lines.items, 0..) |raw, i| {
        const note = trim(raw);
        if (!std.mem.startsWith(u8, note, "; zeropage_") or std.mem.startsWith(u8, note, "; zeropage_section_") or
            same(note, "; zeropage_zero_page_runtime_anchor") or @import("cfg_dead_values.zig").sourceNoteKnown(note)) continue;
        var certified = false;
        for (lookups) |lookup| if (lookup.note_raw == i) {
            certified = true;
        };
        if (!certified) return null;
    }
    // This is ONLY an origin-analysis projection. Keep the immutable full
    // native input for all control, table, byte-size and emitted-code checks.
    const origin_lines = try a.dupe([]const u8, lines.items);
    for (lookups) |lookup| origin_lines[lookup.raw_load] = "";
    var output: std.Io.Writer.Allocating = .init(a);
    var copied: usize = 0;
    var changed = false;
    var cursor: usize = 0;
    while (cursor < lines.items.len) : (cursor += 1) {
        const owner = storage.sectionOwner(trim(lines.items[cursor]), "code") orelse continue;
        const function = program.findFunction(owner) orelse continue;
        if (function.exported) continue;
        const span = bounds.function(owner) orelse continue;
        if (span.first < 0x0801 or span.end >= 0x8000 or !bounds.disjointOriginsWithFollowingIndexed(model, origin_lines, owner, index_bytes)) continue;
        var end = cursor + 1;
        while (end < lines.items.len and !std.mem.startsWith(u8, trim(lines.items[end]), "; zeropage_section_end ")) : (end += 1) {}
        if (end == lines.items.len) return null;
        var tables_safe = true;
        for (lookups) |lookup| {
            const frame = model.frames.items[lookup.frame];
            const physical = bounds.frames[lookup.frame] orelse return null;
            if (!frame.valid or !frame.ordinary_ram or physical.first < 0x200 or physical.end >= 0x8000 or
                !(lookup.section_end < cursor or lookup.section_first > end)) tables_safe = false;
        }
        if (!tables_safe) continue;
        const part = try std.mem.join(a, "\n", lines.items[cursor .. end + 1]);
        var graph = try layout.parseForSize(a, part);
        if (!@import("pointer_add_forwarding.zig").regionControls(program, graph, lines.items, cursor, end, null, owner)) continue;
        const fallthrough = try branches.removeFallthroughJumpsFromProvedRegion(a, graph);
        graph = try layout.parseForSize(a, fallthrough.assembly);
        if (!graph.complete) continue;
        const short = try branches.rewriteProvedRegion(a, graph);
        const saved = fallthrough.stats.bytes_saved + short.stats.bytes_saved;
        if (saved == 0) continue;
        const verified = try layout.parseForSize(a, short.assembly);
        if (!verified.complete or !@import("pointer_add_forwarding.zig").regionControls(program, verified, lines.items, cursor, end, null, owner)) continue;
        // Both transformations delete only fixed3-byte absolute JMPs. All
        // remaining branches shrink or are independently range-proved by the
        // shared shortener. Preserve every original internal label verbatim.
        for (lines.items[copied..cursor]) |line| try output.writer.print("{s}\n", .{line});
        try output.writer.writeAll(short.assembly);
        try output.writer.print("\n; fixed-extent regional control owner={s} jumps={d} bytes={d}\n    .fill {d},0\n", .{ owner, fallthrough.stats.folds + short.stats.folds, saved, saved });
        copied = end + 1;
        changed = true;
        cursor = end;
    }
    if (!changed) return null;
    for (lines.items[copied..]) |line| try output.writer.print("{s}\n", .{line});
    return try allocator.dupe(u8, output.written());
}
