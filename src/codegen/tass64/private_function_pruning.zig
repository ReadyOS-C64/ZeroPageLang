const std = @import("std");
const ast = @import("../../ast.zig");
const frames = @import("frame_layout.zig");
const roots = @import("reachability.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const image = @import("unreachable_code.zig");
const machine = @import("instruction.zig");
fn terminalBefore(graph: layout.Analysis, at: usize, removed: []const bool) bool {
    var i = graph.nodes.items.len;
    while (i != 0) {
        i -= 1;
        const n = graph.nodes.items[i];
        if (n.index >= at or removed[n.index] or n.zone == .data) continue;
        if (layout.label(n.text) != null) return false;
        const inst = machine.Instruction.parse(n.text) orelse return false;
        return inst.op == .rts or inst.op == .jmp;
    }
    return true;
}
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}

/// Prune an actual source-private code section only after all native references
/// to every label in it disappear. Keep source declarations and all frame/data
/// allocations. Explicit ABI/public roots survive even without a native caller.
/// Module relocations and stack/placement/assembly interfaces need separate proofs.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.stack != null or
        options.memory.placements.len != 0 or options.abi.default_frame != .static or
        std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    for (program.functions) |f| if (frames.effectivePolicy(program, f.name) != .static) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete or !try image.permitsPrivateStackRewrite(a, graph, program)) return null;
    const removed = try a.alloc(bool, graph.raw.items.len);
    defer a.free(removed);
    @memset(removed, false);
    var changed = false;
    var again = true;
    while (again) {
        again = false;
        for (program.functions) |f| {
            if (roots.rootReason(program, f) != null) continue;
            var first: ?usize = null;
            var end: ?usize = null;
            var ambiguous = false;
            for (graph.raw.items, 0..) |line, i| {
                if (removed[i]) continue;
                if (storage.sectionOwner(trim(line), "code")) |owner| {
                    if (std.mem.eql(u8, owner, f.name)) {
                        if (first != null) {
                            ambiguous = true;
                            break;
                        }
                        first = i;
                    }
                } else if (first != null and end == null and std.mem.startsWith(u8, trim(line), "; zeropage_section_end ")) end = i + 1;
            }
            if (ambiguous or first == null or end == null) continue;
            const begin = first.?;
            const stop = end.?;
            if (!terminalBefore(graph, begin, removed) or !terminalBefore(graph, stop, removed)) continue;
            var labels: usize = 0;
            var entry = false;
            var referenced = false;
            for (graph.raw.items[begin + 1 .. stop]) |line| {
                const label = layout.label(trim(line)) orelse continue;
                labels += 1;
                if (std.mem.eql(u8, label, f.name)) entry = true;
                for (graph.raw.items, 0..) |other, i| {
                    if (removed[i] or (i >= begin and i < stop)) continue;
                    const text = trim(other);
                    if (text.len != 0 and text[0] != ';' and layout.tokenPresent(text, label)) referenced = true;
                }
            }
            if (!entry or labels == 0 or referenced) continue;
            @memset(removed[begin..stop], true);
            changed = true;
            again = true;
        }
    }
    if (!changed) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    for (graph.raw.items, 0..) |line, i| {
        if (removed[i]) continue;
        try out.writer.writeAll(line);
        if (i + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    const result = try out.toOwnedSlice();
    errdefer a.free(result);
    var final = try layout.parseForSize(a, result);
    defer final.deinit(a);
    if (!final.complete or !try image.permitsPrivateStackRewrite(a, final, program)) {
        a.free(result);
        return null;
    }
    return result;
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    rts\n; zeropage_section_end owner=function:main kind=code\n";
const leaf = "; zeropage_section_begin owner=function:leaf kind=code\nleaf:\n    lda leaf_x\ninside:\n    clc\n    adc #1\n    rts\n; zeropage_section_end owner=function:leaf kind=code\n";
const data = "; zeropage_section_begin owner=function:leaf kind=static_frame\nleaf_x:\n    .byte 0\n; zeropage_section_end owner=function:leaf kind=static_frame\n";
fn check(source_text: []const u8, text: []const u8, want: bool) !void {
    const p = try parser.parseSource(ta, source_text);
    defer p.deinit(ta);
    const output = try rewrite(ta, p.program, text);
    defer if (output) |s| ta.free(s);
    try std.testing.expectEqual(want, output != null);
    if (output) |s| {
        try std.testing.expect(std.mem.indexOf(u8, s, "\nleaf:\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, s, data) != null);
    }
}
const src = "fn leaf(x:u8)u8{return x+1;}export fn main()void{}";
test "native private function pruning removes orphan code while retaining its frame" {
    try check(src, head ++ leaf ++ data, true);
}
test "native private function pruning retains public and configured roots" {
    for ([_][]const u8{ "export fn leaf(x:u8)u8{return x+1;}export fn main()void{}", "fn leaf(x:u8)callconv(.static)u8{return x+1;}export fn main()void{}" }) |s| try check(s, head ++ leaf ++ data, false);
}
test "native private function pruning retains calls tail calls interior entries and code addresses" {
    for ([_][]const u8{ "    jsr leaf\n", "    jsr inside\n", "    jmp leaf\n", "    lda #<leaf\n", "    lda #<inside\n" }) |inst| {
        const insertion = try std.fmt.allocPrint(ta, "main:\n{s}", .{inst});
        defer ta.free(insertion);
        const changed = try std.mem.replaceOwned(u8, ta, head ++ leaf ++ data, "main:\n", insertion);
        defer ta.free(changed);
        try check(src, changed, false);
    }
    try check(src, head ++ leaf ++ data ++ "external = leaf\n", false);
}
test "native private function pruning removes an orphan dependency chain" {
    const source = "fn wrapper(x:u8)u8{return leaf(x);}fn leaf(x:u8)u8{return x+1;}export fn main()void{}";
    const text = head ++ "; zeropage_section_begin owner=function:wrapper kind=code\nwrapper:\n    jsr leaf\n    rts\n; zeropage_section_end owner=function:wrapper kind=code\n" ++ leaf ++ data;
    const p = try parser.parseSource(ta, source);
    defer p.deinit(ta);
    const output = (try rewrite(ta, p.program, text)) orelse return error.ExpectedPruning;
    defer ta.free(output);
    try std.testing.expect(std.mem.indexOf(u8, output, "\nwrapper:\n") == null);
    try std.testing.expect(std.mem.indexOf(u8, output, "\nleaf:\n") == null);
    try std.testing.expect(std.mem.indexOf(u8, output, data) != null);
}

test "native private function pruning declines fallthrough sections stack arenas and module artifacts" {
    const broken = try std.mem.replaceOwned(u8, ta, head ++ leaf ++ data, "main:\n    rts", "main:\n    nop");
    defer ta.free(broken);
    try check(src, broken, false);
    const broken_return = try std.mem.replaceOwned(u8, ta, head ++ leaf ++ data, "    rts\n; zeropage_section_end owner=function:leaf", "    nop\n; zeropage_section_end owner=function:leaf");
    defer ta.free(broken_return);
    try check(src, broken_return, false);
    try check("memory { region frames:c64 at 0xc800 size 256; stack in frames; }" ++ src, head ++ leaf ++ data, false);
    const p = try parser.parseSource(ta, src);
    defer p.deinit(ta);
    var external = p.program;
    external.zeropage_module = .{ .id = "opaque-module", .abi = 1 };
    try std.testing.expect((try rewrite(ta, external, head ++ leaf ++ data)) == null);
}
