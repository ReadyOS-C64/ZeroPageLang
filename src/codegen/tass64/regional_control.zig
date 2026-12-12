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
pub fn globalControls(a: std.mem.Allocator, lines: []const []const u8, model: storage.Model) !bool {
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

/// Arena-owned complete source/native application certificate. Consumers must
/// still prove their selected transform and call admits() for each code region.
pub const Context = struct {
    program: ast.Program,
    lines: []const []const u8,
    model: storage.Model,
    bounds: regions.Bounds,
    index_bytes: u32,
    lookups: []selectors.Lookup,
    origin_lines: []const []const u8,
    pub fn admits(self: Context, owner: []const u8, first: usize, end: usize, graph: layout.Analysis) bool {
        const function = self.program.findFunction(owner) orelse return false;
        if (function.exported) return false;
        const span = self.bounds.function(owner) orelse return false;
        if (span.first < 0x0801 or span.end >= 0x8000 or !self.bounds.disjointOriginsWithFollowingIndexed(self.model, self.origin_lines, owner, self.index_bytes)) return false;
        for (self.lookups) |lookup| {
            const frame = self.model.frames.items[lookup.frame];
            const physical = self.bounds.frames[lookup.frame] orelse return false;
            if (!frame.valid or !frame.ordinary_ram or physical.first < 0x200 or physical.end >= 0x8000 or
                !(lookup.section_end < first or lookup.section_first > end)) return false;
        }
        return @import("pointer_add_forwarding.zig").regionControls(self.program, graph, self.lines, first, end, null, owner);
    }
};

/// Retain the original scope for consumers whose pure-source coverage and
/// benefit have not yet been established. Avoid repeating their expensive
/// source scans on programs for which they currently produce no improvement.
pub fn prepare(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?Context {
    if (std.mem.indexOf(u8, assembly, "; inline asm") == null) return null;
    return prepareSourceApplication(a, program, assembly);
}

/// Allocate into the caller's short-lived arena. Control flow, return tails
/// and store scheduling share R237's complete source/native admission for pure
/// programs too. Absence of assembly supplies no additional observer or entry;
/// every original ownership, control, interface and physical check still runs.
pub fn prepareSourceApplication(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?Context {
    return prepareInternal(a, program, assembly, false);
}

/// Fixed-extent, full-state consumers may inspect PRIVATE STATIC regions in a
/// mixed stack application. The original Program/policies remain intact.
/// This supplies no stack-access rewrite or guard-elision permission. Every
/// original source/control/observer/layout test below still runs; an actual
/// private arena and bindings must additionally be proved when stack is used.
pub fn prepareStaticRegions(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?Context {
    return prepareInternal(a, program, assembly, true);
}
fn prepareInternal(a: std.mem.Allocator, program: ast.Program, assembly: []const u8, mixed: bool) !?Context {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or options.zero_page.declared or options.image.load_addr < 0x0801) return null;
    if (!mixed and (options.stack != null or options.abi.functions.len != 0 or options.abi.default_frame != .static)) return null;
    for (program.functions) |f| if (f.exported and !same(f.name, "main")) return null;
    const index_bytes = try @import("placement_domains.zig").boundedLeafIndexBytes(a, program, .{ .start = options.image.load_addr, .end = 0x8000 }) orelse return null;
    var lines: std.ArrayList([]const u8) = .empty;
    var split = std.mem.splitScalar(u8, assembly, '\n');
    while (split.next()) |line| try lines.append(a, line);
    var model = storage.Model.init(a);
    try model.collect(assembly);
    if (mixed) {
        var stack_used = options.stack != null or options.abi.default_frame != .static;
        for (program.functions) |f| if (@import("frame_layout.zig").effectivePolicy(program, f.name) != .static) {
            stack_used = true;
        };
        if (stack_used and (try @import("private_stack_memory.zig").prove(a, program, lines.items)) == null) return null;
    }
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
    return .{ .program = program, .lines = lines.items, .model = model, .bounds = bounds, .index_bytes = index_bytes, .lookups = lookups, .origin_lines = origin_lines };
}

/// Shared branch simplification, with exact tail fill and real own-return
/// payload obligations for internal relocated calls.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteInternal(allocator, program, assembly, true);
}

pub fn rewriteWithoutBooleanForTest(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (!@import("builtin").is_test) return error.TestOnly;
    return rewriteInternal(allocator, program, assembly, false);
}

fn rewriteInternal(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8, enable_boolean: bool) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; fixed-extent regional control ") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const context = try prepareSourceApplication(a, program, assembly) orelse return null;
    var output: std.Io.Writer.Allocating = .init(a);
    var copied: usize = 0;
    var changed = false;
    var cursor: usize = 0;
    while (cursor < context.lines.len) : (cursor += 1) {
        const owner = storage.sectionOwner(trim(context.lines[cursor]), "code") orelse continue;
        var end = cursor + 1;
        while (end < context.lines.len and !std.mem.startsWith(u8, trim(context.lines[end]), "; zeropage_section_end ")) : (end += 1) {}
        if (end == context.lines.len) return null;
        const part = try std.mem.join(a, "\n", context.lines[cursor .. end + 1]);
        var graph = try layout.parseForSize(a, part);
        if (!context.admits(owner, cursor, end, graph)) continue;
        const boolean = @import("boolean_materialization.zig");
        const retests = if (enable_boolean) try boolean.rewriteProvedRegion(a, graph) else boolean.Result{ .assembly = try a.dupe(u8, part), .stats = .{} };
        graph = try layout.parseForSize(a, retests.assembly);
        if (!graph.complete) continue;
        const values = @import("cfg_dead_values.zig");
        const dead = if (enable_boolean) try values.rewriteProvedSourceRegion(a, graph) else values.Result{ .assembly = try a.dupe(u8, retests.assembly), .stats = .{} };
        graph = try layout.parseForSize(a, dead.assembly);
        if (!graph.complete) continue;
        const threaded = if (enable_boolean) try branches.threadProvedRegion(a, graph) else branches.Threaded{ .assembly = try a.dupe(u8, dead.assembly) };
        graph = try layout.parseForSize(a, threaded.assembly);
        if (!graph.complete) continue;
        const fallthrough = try branches.removeFallthroughJumpsFromProvedRegion(a, graph);
        graph = try layout.parseForSize(a, fallthrough.assembly);
        if (!graph.complete) continue;
        const short = try branches.rewriteProvedRegion(a, graph);
        const saved = retests.stats.bytes_saved + dead.stats.bytes_saved + fallthrough.stats.bytes_saved + short.stats.bytes_saved;
        if (saved == 0 and threaded.targets_rewritten == 0) continue;
        const verified = try layout.parseForSize(a, short.assembly);
        if (!verified.complete or !@import("pointer_add_forwarding.zig").regionControls(program, verified, context.lines, cursor, end, null, owner)) continue;
        // Boolean retests use the unchanged LDA/SEC recipe and all remaining
        // branches shrink or are range-proved by the shared shortener. Keep
        // every original label and fill the exact fixed-width byte saving.
        for (context.lines[copied..cursor]) |line| try output.writer.print("{s}\n", .{line});
        try output.writer.writeAll(short.assembly);
        if (retests.stats.folds != 0) try output.writer.print("\n; fixed-extent regional boolean retests owner={s} folds={d} bytes={d}\n", .{ owner, retests.stats.folds, retests.stats.bytes_saved });
        if (dead.stats.removed != 0) try output.writer.print("\n; fixed-extent regional pure values owner={s} instructions={d} bytes={d}\n", .{ owner, dead.stats.removed, dead.stats.bytes_saved });
        if (threaded.targets_rewritten != 0) try output.writer.print("\n; fixed-extent regional jump threading owner={s} targets={d}\n", .{ owner, threaded.targets_rewritten });
        try output.writer.print("\n; fixed-extent regional control owner={s} jumps={d} bytes={d}\n    .fill {d},0\n", .{ owner, fallthrough.stats.folds + short.stats.folds, saved, saved });
        copied = end + 1;
        changed = true;
        cursor = end;
    }
    if (!changed) return null;
    for (context.lines[copied..]) |line| try output.writer.print("{s}\n", .{line});
    return try allocator.dupe(u8, output.written());
}
