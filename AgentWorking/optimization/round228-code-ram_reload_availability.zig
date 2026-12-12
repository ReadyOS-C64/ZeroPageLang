const std = @import("std");
const ast = @import("../../ast.zig");

const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const cfg = @import("cfg_dead_values.zig");
const image = @import("unreachable_code.zig");
const frames = @import("frame_layout.zig");
const Predecessors = @import("cfg_predecessors.zig").Graph;

fn reg(op: machine.Op) ?u16 {
    return switch (op) {
        .lda, .sta => machine.a,
        .ldx, .stx => machine.x,
        .ldy, .sty => machine.y,
        else => null,
    };
}
fn owned(model: storage.Model, inst: machine.Instruction) ?storage.Location {
    if (inst.operand != .direct) return null;
    const loc = model.resolve(inst.operand.direct, 1) orelse return null;
    const frame = model.frames.items[loc.frame];
    return if (frame.lower >= 0x200 and frame.upper <= 0xa000) loc else null;
}
fn sameByte(model: storage.Model, one: machine.Instruction, two: machine.Instruction) bool {
    const left = owned(model, one) orelse return false;
    const right = owned(model, two) orelse return false;
    return std.meta.eql(left, right);
}

// Every predecessor must terminate at an actual retained definition. A strict
// decreasing order rejects unproved cycles, never assumes loop/call facts.
// Earlier accepted deletions are transparent rather than reaching definitions.
fn available(a: std.mem.Allocator, incoming: *Predecessors, graph: layout.Analysis, model: storage.Model, query: *cfg.OutputQuery, candidate: usize, load: machine.Instruction) !bool {
    @memset(incoming.seen, false);
    incoming.pending.clearRetainingCapacity();
    try incoming.pending.append(a, candidate);
    incoming.seen[candidate] = true;
    const scope = graph.nodes.items[candidate].scope;
    const mask = reg(load.op).?;
    while (incoming.pending.pop()) |node| {
        var edge = incoming.heads[node];
        if (edge == Predecessors.absent) return false;
        while (edge != Predecessors.absent) {
            const p = incoming.edges.items[edge].from;
            edge = incoming.edges.items[edge].next;
            const before = graph.nodes.items[p];
            if (p >= node or before.zone != .code or before.runtime or before.scope != scope) return false;
            // Size CFG omits comments. Unknown source/control notes in the
            // physical fallthrough gap must not silently disappear from proof.
            if (p + 1 == node) for (query.analysis.nodes.items[before.index + 1 .. graph.nodes.items[node].index]) |note| {
                if (note.boundary) return false;
            };
            if (!query.removed[before.index] and layout.label(before.text) == null) {
                const inst = machine.Instruction.parse(before.text) orelse return false;
                // The real load/store establishes the predicate immediately
                // after itself, even when its earlier incoming facts differ.
                if (reg(inst.op) == mask and sameByte(model, inst, load)) continue;
                if (inst.op == .jmp or layout.conditional(inst.op)) {
                    if (inst.operand != .direct or inst.operand.direct.offset != 0) return false;
                } else {
                    const effect = inst.effects();
                    if (effect.barrier or effect.memory == .stack or (effect.reads | effect.writes) & machine.sp != 0 or effect.writes & (mask | machine.i | machine.d) != 0) return false;
                    if (effect.memory != .none) {
                        const touched = owned(model, inst) orelse return false;
                        if (effect.memory == .write or effect.memory == .read_write) {
                            const target = owned(model, load).?;
                            if (!model.disjoint(touched, 1, target, 1)) return false;
                        }
                    }
                }
            }
            if (!incoming.seen[p]) {
                incoming.seen[p] = true;
                try incoming.pending.append(a, p);
            }
        }
    }
    return true;
}

/// Ordinary same-byte register availability over all real CFG predecessors.
/// This adds no register promise across JSR/RTS or external/public interfaces.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.stack != null or options.memory.placements.len != 0 or options.abi.default_frame != .static or std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    for (program.functions) |f| if (frames.effectivePolicy(program, f.name) != .static or (f.exported and !std.mem.eql(u8, f.name, "main"))) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete or !try image.permitsPrivateStackRewrite(a, graph, program)) return null;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    var incoming = try Predecessors.init(a, graph);
    defer incoming.deinit(a);
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    defer query.deinit();
    query.allowUnreadCycles();
    var changed = false;
    // Source order ensures a retained earlier load cannot be removed later.
    for (graph.nodes.items, 0..) |node, index| {
        if (node.zone != .code or node.runtime or node.scope == 0 or query.analysis.nodes.items[node.index].boundary) continue;
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if ((inst.op != .lda and inst.op != .ldx and inst.op != .ldy) or owned(model, inst) == null) continue;
        if (!try available(a, &incoming, graph, model, &query, index, inst)) continue;
        query.markRemoved(node.index);
        if (!try query.deadAfterLine(node.index, machine.nz)) {
            query.restoreLine(node.index);
            continue;
        }
        changed = true;
    }
    if (!changed) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (graph.raw.items, query.removed, 0..) |line, removed, index| {
        if (removed) continue;
        try out.writer.writeAll(line);
        if (index + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n";
const tail = "    ora #0\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:main kind=static_frame\nmain_value:\n    .byte 0\nmain_other:\n    .byte 0\n; zeropage_section_end owner=function:main kind=static_frame\n";
fn checkLoad(body: []const u8, removed: usize, needle: []const u8) !void {
    const text = try std.mem.concat(ta, u8, &.{ head, body, tail });
    defer ta.free(text);
    const parsed = try parser.parseSource(ta, "export fn main()void{var value:u8=0;var other:u8=0;_=value;_=other;}");
    defer parsed.deinit(ta);
    const output = try rewrite(ta, parsed.program, text);
    defer if (output) |s| ta.free(s);
    if (removed == 0) return std.testing.expect(output == null);
    const result = output orelse return error.ExpectedRamReloadRemoval;
    try std.testing.expectEqual(std.mem.count(u8, text, needle) - removed, std.mem.count(u8, result, needle));
    var labels = std.mem.splitScalar(u8, text, '\n');
    while (labels.next()) |line| if (std.mem.endsWith(u8, line, ":") or std.mem.startsWith(u8, std.mem.trim(u8, line, " "), ";")) {
        try std.testing.expect(std.mem.indexOf(u8, result, line) != null);
    };
    const again = try rewrite(ta, parsed.program, result);
    defer if (again) |s| ta.free(s);
    try std.testing.expect(again == null);
}
fn check(body: []const u8, removed: usize) !void {
    return checkLoad(body, removed, "    lda main_value\n");
}
test "RAM reload availability uses stores and every join predecessor" {
    try check("    lda #19\n    sta main_value\n    ldx #29\n    lda main_value\n    cmp #64\n    bcs high\n    ldy #3\n    jmp join\nhigh:\n    ldy #17\njoin:\n    lda main_value\n    cmp #160\n", 2);
    try check("    lda main_value\n    cmp #64\n    bcs high\n    ldy #3\n    jmp join\nhigh:\n    ldy #17\njoin:\n    lda main_value\n    cmp #160\n", 1);
}
test "RAM reload availability rejects a clobbered or uninitialized join path" {
    try check("    lda main_value\n    cmp #64\n    bcs high\n    lda #3\n    jmp join\nhigh:\n    ldy #17\njoin:\n    lda main_value\n    cmp #160\n", 0);
    try check("    bcc join\n    lda #19\n    sta main_value\njoin:\n    lda main_value\n    cmp #160\n", 0);
}
test "RAM reload availability protects flags source observations and unknown notes" {
    for ([_][]const u8{ "    bne used\nused:\n", "    php\n    plp\n", "    ; zeropage_unknown source=flags\n" }) |observe| {
        const body = try std.mem.concat(ta, u8, &.{ "    lda #19\n    sta main_value\n    cmp #64\n    lda main_value\n", observe, "    cmp #160\n" });
        defer ta.free(body);
        try check(body, 0);
    }
}
test "RAM reload availability rejects alias unknown and indirect writes" {
    for ([_][]const u8{ "    sty main_value\n", "    inc main_value\n", "    sta $2000\n", "    sta (ptr),y\n" }) |write| {
        const body = try std.mem.concat(ta, u8, &.{ "    lda #19\n    sta main_value\n", write, "    lda main_value\n    cmp #160\n" });
        defer ta.free(body);
        try check(body, 0);
    }
    try check("    lda #19\n    sta main_value\n    sty main_other\n    lda main_value\n    cmp #160\n", 1);
}
test "RAM reload availability does not infer loop entry or call preservation" {
    try check("loop:\n    lda main_value\n    cmp #160\n    bcs loop\n", 0);
    try check("    lda #19\n    sta main_value\n    jsr callee\n    lda main_value\n    cmp #160\n    jmp done\ncallee:\n    rts\ndone:\n", 0);
    try check("loop:\n    lda #19\n    sta main_value\n    lda main_value\n    cmp #160\n    bcs loop\n", 1);
}
test "RAM reload availability keeps retained definitions after multiple removals" {
    try check("    lda main_value\n    cmp #2\n    lda main_value\n    cmp #3\n    lda main_value\n    cmp #4\n", 2);
    try check("    lda #19\n    sta main_value\n    lda main_value\n    lda main_value\n    bne used\nused:\n", 1);
}

test "RAM reload availability handles actual X and Y with live return registers" {
    try checkLoad("    ldx #19\n    stx main_value\n    ldx main_value\n    cmp #64\n", 1, "    ldx main_value\n");
    try checkLoad("    ldy #19\n    sty main_value\n    ldy main_value\n    cmp #64\n", 1, "    ldy main_value\n");
    try checkLoad("    ldx #19\n    stx main_value\n    inx\n    ldx main_value\n    cmp #64\n", 0, "    ldx main_value\n");
    try checkLoad("    ldy #19\n    sty main_value\n    iny\n    ldy main_value\n    cmp #64\n", 0, "    ldy main_value\n");
}
test "RAM reload availability accepts separate actual definitions on all paths" {
    try check("    bcc high\n    lda #19\n    sta main_value\n    jmp join\nhigh:\n    lda #91\n    sta main_value\njoin:\n    lda main_value\n    cmp #160\n", 1);
}
test "RAM reload availability retains public stack opaque and device domains" {
    const text = head ++ "    lda #19\n    sta main_value\n    lda main_value\n    cmp #160\n" ++ tail;
    for ([_][]const u8{ "export fn main()void{} export fn helper()void{}", "export fn main()callconv(.stack)void{}" }) |source| {
        const parsed = try parser.parseSource(ta, source);
        defer parsed.deinit(ta);
        const output = try rewrite(ta, parsed.program, text);
        defer if (output) |r| ta.free(r);
        try std.testing.expect(output == null);
    }
    const parsed = try parser.parseSource(ta, "export fn main()void{}");
    defer parsed.deinit(ta);
    for ([_][2][]const u8{ .{ "$2000", "$d000" }, .{ "    cmp #160", "; inline asm\n    cmp #160" }, .{ "    sta main_value\n", "    sta main_value\n    sty alias\n" } }) |edit| {
        const changed = try std.mem.replaceOwned(u8, ta, text, edit[0], edit[1]);
        defer ta.free(changed);
        const output = try rewrite(ta, parsed.program, changed);
        defer if (output) |r| ta.free(r);
        try std.testing.expect(output == null);
    }
}

pub const LeafFragment = struct { assembly: []u8, bytes_removed: usize };

/// Consumer-proved fixed-extent leaf only. The consumer supplies the complete
/// leaf CFG and whole-image storage model, rejects external interior entries,
/// code/HW observers and opaque effects, retains all following addresses, and
/// pads these exact absolute-load bytes outside executable fallthrough. This
/// API deliberately does not weaken rewrite()'s whole-image admission rules.
pub fn rewriteProvedLeaf(a: std.mem.Allocator, graph: layout.Analysis, model: storage.Model, owner: []const u8) !?LeafFragment {
    var incoming = try Predecessors.init(a, graph);
    defer incoming.deinit(a);
    const part = try std.mem.join(a, "\n", graph.raw.items);
    defer a.free(part);
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, part);
    defer query.deinit();
    query.allowUnreadCycles();
    var bytes: usize = 0;
    for (graph.nodes.items, 0..) |node, index| {
        if (node.zone != .code or node.runtime or node.scope == 0 or query.analysis.nodes.items[node.index].boundary) continue;
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (inst.op != .lda and inst.op != .ldx and inst.op != .ldy) continue;
        const location = owned(model, inst) orelse continue;
        const frame = model.frames.items[location.frame];
        if (!std.mem.eql(u8, frame.owner, owner) or frame.lower < 0x0801 or frame.upper > 0x8000) continue;
        if (!try available(a, &incoming, graph, model, &query, index, inst)) continue;
        query.markRemoved(node.index);
        if (!try query.deadAfterLine(node.index, machine.nz)) {
            query.restoreLine(node.index);
            continue;
        }
        bytes += 3;
    }
    if (bytes == 0) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    for (graph.raw.items, query.removed, 0..) |line, removed, index| {
        if (removed) continue;
        try out.writer.writeAll(line);
        if (index + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    return .{ .assembly = try out.toOwnedSlice(), .bytes_removed = bytes };
}
