const std = @import("std");
const ranges = @import("codegen/tass64/byte_ranges.zig");
const layout = @import("codegen/tass64/branch_layout.zig");
const storage = @import("codegen/tass64/storage_model.zig");
const physical = @import("codegen/tass64/leaf_region_layout.zig");
const a = std.testing.allocator;
const data = "* = $2000\n; zeropage_section_begin owner=function:f kind=static_frame\ninput:\n .byte 0\ncounter:\n .byte 0\ncaptured:\n .byte 0\n; zeropage_section_end owner=function:f kind=static_frame\n; zeropage_section_begin owner=compiler kind=rodata\ntable:\n .byte 0\n; zeropage_section_end owner=compiler kind=rodata\n";
fn code(name: []const u8, body: []const u8) ![]u8 {
    return std.fmt.allocPrint(a, "; zeropage_section_begin owner=function:{s} kind=code\n{s}:\n{s}; zeropage_section_end owner=function:{s} kind=code\n", .{ name, name, body, name });
}
fn at(body: []const u8, helper: []const u8, label: []const u8, reg: usize) !?ranges.Range {
    const f = try code("f", body);
    defer a.free(f);
    const child = try code("leaf", helper);
    defer a.free(child);
    const text = try std.mem.concat(a, u8, &.{ data, f, child });
    defer a.free(text);
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collect(text);
    var lines: std.ArrayList([]const u8) = .empty;
    defer lines.deinit(a);
    var split = std.mem.splitScalar(u8, text, '\n');
    while (split.next()) |line| try lines.append(a, line);
    var bounds = try physical.collect(a, lines.items, model) orelse return null;
    defer bounds.deinit(a);
    var graph = try layout.parseForSize(a, f);
    defer graph.deinit(a);
    var child_graph = try layout.parseForSize(a, child);
    defer child_graph.deinit(a);
    var result = try ranges.analyze(a, model, bounds, &.{.{ .name = "leaf", .graph = child_graph }}, graph) orelse return null;
    defer result.deinit(a);
    const index = graph.target(label) orelse return error.BadLabel;
    return if (result.before[index]) |regs| regs[reg] else null;
}
test "native byte ranges derive every unsigned compare edge independently of storage initializers" {
    for ([_][]const u8{ "bcc", "bcs", "beq", "bne" }, 0..) |branch, kind| for (0..256) |n| {
        const text = try std.fmt.allocPrint(a, " lda input\n cmp #{d}\n {s} yes\nno:\n rts\nyes:\n rts\n", .{ n, branch });
        defer a.free(text);
        const yes = try at(text, " rts\n", "yes", 0);
        const no = try at(text, " rts\n", "no", 0);
        var expected_yes: ?ranges.Range = null;
        var expected_no: ?ranges.Range = null;
        for (0..256) |v| {
            const take = switch (kind) {
                0 => v < n,
                1 => v >= n,
                2 => v == n,
                else => v != n,
            };
            const dest = if (take) &expected_yes else &expected_no;
            if (dest.*) |*r| r.hi = @intCast(v) else dest.* = .{ .lo = @intCast(v), .hi = @intCast(v) };
        }
        try std.testing.expectEqualDeep(expected_yes, yes);
        try std.testing.expectEqualDeep(expected_no, no);
    };
}
test "native byte ranges converge through the actual counter guard capture and latch" {
    const text = " lda #0\n sta counter\ntop:\n lda counter\n cmp #9\n bcs done\n lda counter\n sta captured\n lda captured\n tay\nuse:\n lda table,y\n inc counter\n jmp top\ndone:\n rts\n";
    try std.testing.expectEqualDeep(@as(?ranges.Range, .{ .lo = 0, .hi = 8 }), try at(text, " rts\n", "use", 2));
    try std.testing.expectEqualDeep(@as(?ranges.Range, .{}), try at(" lda captured\n tay\nuse:\n lda table,y\n rts\n", " rts\n", "use", 2));
}
test "native byte ranges combine real logical instructions and compare edges" {
    const masked = " lda input\n and #8\n cmp #8\n bne zero\n rts\nzero:\n rts\n";
    try std.testing.expectEqualDeep(@as(?ranges.Range, .{ .lo = 0, .hi = 0 }), try at(masked, " rts\n", "zero", 0));
    const disjoint = " lda input\n and #15\n cmp #16\n bcs impossible\n rts\nimpossible:\n rts\n";
    try std.testing.expectEqual(@as(?ranges.Range, null), try at(disjoint, " rts\n", "impossible", 0));
    const source = " lda counter\n and #8\n cmp #8\n bne zero\n rts\nzero:\n lda counter\nuse:\n rts\n";
    try std.testing.expectEqualDeep(@as(?ranges.Range, .{}), try at(source, " rts\n", "use", 0));
    const stale_flags = " lda input\n and #8\n cmp #8\n inx\n bne zero\n rts\nzero:\n rts\n";
    try std.testing.expectEqualDeep(@as(?ranges.Range, .{ .lo = 0, .hi = 8 }), try at(stale_flags, " rts\n", "zero", 0));
}
test "native byte ranges retain native shifts and wrapping memory updates" {
    const shift = " lda input\n lsr\n cmp #128\n bcs impossible\n rts\nimpossible:\n rts\n";
    try std.testing.expectEqual(@as(?ranges.Range, null), try at(shift, " rts\n", "impossible", 0));
    const increment = " lda #255\n sta counter\n inc counter\n lda counter\nuse:\n rts\n";
    try std.testing.expectEqualDeep(@as(?ranges.Range, .{ .lo = 0, .hi = 0 }), try at(increment, " rts\n", "use", 0));
    const decrement = " lda #0\n sta counter\n dec counter\n lda counter\nuse:\n rts\n";
    try std.testing.expectEqualDeep(@as(?ranges.Range, .{ .lo = 255, .hi = 255 }), try at(decrement, " rts\n", "use", 0));
}
test "native byte ranges carry masked memory facts through precise call clobbers" {
    const body = " lda input\n and #15\n sta captured\n jsr leaf\n lda captured\n tay\nuse:\n rts\n";
    try std.testing.expectEqualDeep(@as(?ranges.Range, .{ .lo = 0, .hi = 15 }), try at(body, " lda #255\n sta input\n rts\n", "use", 2));
    try std.testing.expectEqualDeep(@as(?ranges.Range, .{}), try at(body, " inc captured\n rts\n", "use", 2));
    try std.testing.expectEqualDeep(@as(?ranges.Range, .{}), try at(body, " sta ($fb),y\n rts\n", "use", 2));
}
test "native byte ranges index induction covers every byte and exact wrap for all four opcodes" {
    for ([_][]const u8{ "inx", "iny", "dex", "dey" }, 0..) |op, which| for (0..256) |n| {
        const reg = if (which % 2 == 0) "x" else "y";
        const body = try std.fmt.allocPrint(a, " ld{s} #{d}\n {s}\nuse:\n rts\n", .{ reg, n, op });
        defer a.free(body);
        const expected: u8 = if (which < 2) @truncate(n + 1) else @truncate(n + 255);
        try std.testing.expectEqualDeep(@as(?ranges.Range, .{ .lo = expected, .hi = expected }), try at(body, " rts\n", "use", if (which % 2 == 0) 1 else 2));
    };
}
test "native byte ranges bound guarded register loops and detach incremented memory origins" {
    for ([_][]const u8{ "x", "y" }, 0..) |reg, ri| {
        const rising = try std.fmt.allocPrint(a, " ld{s} #0\nuse:\n lda table,{s}\n in{s}\n cp{s} #9\n bne use\n rts\n", .{ reg, reg, reg, reg });
        defer a.free(rising);
        try std.testing.expectEqualDeep(@as(?ranges.Range, .{ .lo = 0, .hi = 8 }), try at(rising, " rts\n", "use", ri + 1));
        const falling = try std.fmt.allocPrint(a, " ld{s} #9\ntop:\n de{s}\nuse:\n lda table,{s}\n cp{s} #0\n bne top\n rts\n", .{ reg, reg, reg, reg });
        defer a.free(falling);
        try std.testing.expectEqualDeep(@as(?ranges.Range, .{ .lo = 0, .hi = 8 }), try at(falling, " rts\n", "use", ri + 1));
    }
    const detached = " ldx counter\n inx\n cpx #9\n bcs done\n lda counter\nuse:\n rts\ndone:\n rts\n";
    try std.testing.expectEqualDeep(@as(?ranges.Range, .{}), try at(detached, " rts\n", "use", 0));
}
test "native byte ranges preserve guarded captures across read-only calls and kill all real clobbers" {
    const text = " lda input\n cmp #8\n bcs done\n sta captured\n jsr leaf\n lda captured\n tay\nuse:\n lda table,y\ndone:\n rts\n";
    try std.testing.expectEqualDeep(@as(?ranges.Range, .{ .lo = 0, .hi = 7 }), try at(text, " lda captured\n rts\n", "use", 2));
    for ([_][]const u8{ " lda #255\n sta captured\n rts\n", " lda #0\n sta (counter),y\n rts\n", " jsr absent\n rts\n", " jsr leaf\n rts\n", " jmp absent\n" }) |helper| {
        try std.testing.expectEqualDeep(@as(?ranges.Range, .{}), try at(text, helper, "use", 2));
    }
}
test "native byte ranges do not reuse killed flags stale memory or forced byte operands" {
    for ([_][]const u8{
        " lda input\n cmp #8\n clc\n bcs done\n tay\nuse:\n lda table,y\ndone:\n rts\n",
        " lda input\n cmp #8\n bcs done\n sta captured\n lda #255\n sta captured\n lda captured\n tay\nuse:\n lda table,y\ndone:\n rts\n",
    }, 0..) |text, i| {
        try std.testing.expectEqualDeep(@as(?ranges.Range, if (i == 0) ranges.Range{} else ranges.Range{ .lo = 255, .hi = 255 }), try at(text, " rts\n", "use", 2));
    }
    try std.testing.expect((try at(" lda #0\n sta captured\n lda @b captured\n tay\nuse:\n lda table,y\n rts\n", " rts\n", "use", 2)) == null);
    try std.testing.expect((try at(" brk\nuse:\n rts\n", " rts\n", "use", 2)) == null);
}
test "native byte ranges prove full current application lookup domains from original native guards" {
    const parser = @import("parser.zig");
    const pipeline = @import("codegen/tass64/pipeline.zig");
    const machine = @import("codegen/tass64/instruction.zig");
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        var arena = std.heap.ArenaAllocator.init(a);
        defer arena.deinit();
        const aa = arena.allocator();
        const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, aa, .limited(65536));
        const parsed = try parser.parseSource(aa, source);
        const assembly = try pipeline.emitProgram(aa, parsed.program);
        // This tests native range facts on the actual FINAL image, not a
        // code-rewrite admission. R255 adds a compiler-owned continuation
        // whose loop contract is certified separately; a generic source-call
        // topology gate is intentionally conservative about that new edge.
        var model = storage.Model.init(aa);
        try model.collect(assembly);
        var native_lines: std.ArrayList([]const u8) = .empty;
        var split = std.mem.splitScalar(u8, assembly, '\n');
        while (split.next()) |line| try native_lines.append(aa, line);
        const bounds = try physical.collect(aa, native_lines.items, model) orelse return error.BadApplication;
        const ctx = .{ .model = model, .bounds = bounds, .lines = native_lines.items };
        var functions: std.ArrayList(ranges.Function) = .empty;
        var i: usize = 0;
        while (i < ctx.lines.len) : (i += 1) {
            const owner = storage.sectionOwner(std.mem.trim(u8, ctx.lines[i], " \t\r"), "code") orelse continue;
            var end = i + 1;
            while (end < ctx.lines.len and !std.mem.startsWith(u8, std.mem.trim(u8, ctx.lines[end], " \t\r"), "; zeropage_section_end ")) : (end += 1) {}
            const graph = try layout.parseForSize(aa, try std.mem.join(aa, "\n", ctx.lines[i .. end + 1]));
            try functions.append(aa, .{ .name = owner, .graph = graph });
            i = end;
        }
        var observed: usize = 0;
        for (functions.items) |f| {
            if (!f.graph.complete) continue;
            var result = try ranges.analyze(aa, ctx.model, ctx.bounds, functions.items, f.graph) orelse continue;
            defer result.deinit(aa);
            for (f.graph.nodes.items, 0..) |node, index| {
                const inst = machine.Instruction.parse(node.text) orelse continue;
                if (inst.operand != .indexed) continue;
                const ref = inst.operand.indexed.base;
                const source_table = std.mem.startsWith(u8, ref.name, "zeropage_arr_");
                const compiler_table = std.mem.startsWith(u8, ref.name, "zeropage_lookup_");
                if (!source_table and !compiler_table) continue;
                const regs = result.before[index] orelse return error.UnexpectedDeadTable;
                const r = regs[if (inst.operand.indexed.register == machine.x) @as(usize, 1) else 2];
                const count: u16 = if (std.mem.eql(u8, f.name, "firstPreferredEmpty") or std.mem.eql(u8, f.name, "bitFor")) 9 else 8;
                try std.testing.expect(@as(i32, r.lo) + ref.offset >= 0 and @as(i32, r.hi) + ref.offset < count);
                observed += 1;
            }
        }
        try std.testing.expectEqual(@as(usize, 11), observed);
    }
}
