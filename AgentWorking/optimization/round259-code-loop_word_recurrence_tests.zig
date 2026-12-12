const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const selector = @import("codegen/tass64/selector_word_add.zig");
const regions = @import("codegen/tass64/regional_control.zig");
const loops = @import("codegen/tass64/loop_invariants.zig");
const layout = @import("codegen/tass64/branch_layout.zig");
test "word recurrence projection derives row column strides without narrowing base or index" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = "fn locate(base:u16,index:u8)u16{var value=base;if(index>=3){value=value+40;}if(index>=6){value=value+40;}if(index==1 or index==4 or index==7){value=value+1;}else if(index==2 or index==5 or index==8){value=value+2;}return value;} export fn main()void{}";
    const p = try parser.parseSource(a, source);
    const f = p.program.findFunction("locate").?;
    for ([_]u8{ 2, 3, 8, 9 }) |count| {
        const plan = selector.recurrenceProjection(f, count) orelse return error.ExpectedProjection;
        for (0..65536) |base| {
            var value: u16 = @intCast(base);
            for (0..count) |i| {
                if (i != 0) value +%= plan.steps[i - 1];
                try std.testing.expectEqual(@as(u16, @truncate(base + i / 3 * 40 + i % 3)), value);
            }
        }
    }
    try std.testing.expect(selector.recurrenceProjection(f, 10) == null); // index9 drops from82 to80, unsupported negative step.
    var public = f;
    public.exported = true;
    try std.testing.expect(selector.recurrenceProjection(public, 9) == null);
    var wide = f;
    const ps = try a.dupe(@import("ast.zig").Param, f.params);
    ps[1].ty = .u16;
    wide.params = ps;
    try std.testing.expect(selector.recurrenceProjection(wide, 9) == null);
}
test "word recurrence native certificate binds actual full application body and rejects altered arithmetic control effects" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    const p = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeWordRecurrenceForTest(a, p.program);
    const ctx = try regions.prepare(a, p.program, before) orelse return error.ExpectedContext;
    const functions = try loops.collectFunctions(a, ctx.lines);
    const helper = for (functions.items) |f| {
        if (std.mem.eql(u8, f.name, "pixelOffset")) break f;
    } else return error.ExpectedHelper;
    const text = try std.mem.join(a, "\n", ctx.lines[helper.first - 1 .. helper.end + 1]);
    const graph = try layout.parseForSize(a, text);
    const plan = try selector.recurrenceNative(a, p.program.findFunction("pixelOffset").?, 9, graph, "zeropage_selector_add_20_table") orelse return error.ExpectedNative;
    try std.testing.expectEqualSlices(u8, &.{ 1, 1, 38, 1, 1, 38, 1, 1 }, plan.steps[0..8]);
    for ([_][2][]const u8{ .{ "adc #40", "adc #41" }, .{ "cmp #3", "cmp #4" }, .{ "bcc if_30_else", "bcs if_30_else" }, .{ "lda pixelOffset_base", "lda @b pixelOffset_base" }, .{ "adc pixelOffset_offset", "adc pixelOffset_base" }, .{ "pixelOffset:\n", "pixelOffset:\n    php\n    plp\n" }, .{ "adc #0", "adc #1" }, .{ "stx pixelOffset_offset+1", "stx pixelOffset_base+1" } }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, text, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, text, pair[0], pair[1]);
        try std.testing.expect((try selector.recurrenceNative(a, p.program.findFunction("pixelOffset").?, 9, try layout.parseForSize(a, changed), "zeropage_selector_add_20_table")) == null);
    }
}

test "word recurrence shared consumer admits the complete unchanged source and keeps real calls" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    const p = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeWordRecurrenceForTest(a, p.program);
    const after = try @import("codegen/tass64/loop_word_recurrence.zig").rewrite(a, p.program, before) orelse return error.ExpectedRecurrence;
    try std.testing.expectEqualStrings(after, try pipeline.emitProgram(a, p.program));
    try std.testing.expect(std.mem.indexOf(u8, after, "; loop word recurrence owner=drawCell callee=pixelOffset count=9") != null);
    try std.testing.expectEqual(std.mem.count(u8, before, "    jsr "), std.mem.count(u8, after, "    jsr "));
}
test "word recurrence rejects changing cache base mode counter sequence effects entries and live return flags" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    const p = try parser.parseSource(a, source);
    const before = try pipeline.emitBeforeLiteralFormalReadsForTest(a, p.program);
    for ([_][2][]const u8{
        .{ "    jsr pixelOffset\n", "    jsr pixelOffset\n    php\n    plp\n" },
        .{ "    jsr pixelOffset\n", "    jsr pixelOffset\n    bvc if_39_else\n" },
        .{ "    jsr pixelOffset\n", "    jsr pixelOffset\n    sta pixelOffset_base\n" },
        .{ "    jsr pixelOffset\n", "    jsr pixelOffset\n    sta pixelOffset_offset\n" },
        .{ "    jsr pixelOffset\n", "    jsr pixelOffset\n    sed\n" },
        .{ "    sta pixelOffset_pixel\n", "    sta @b pixelOffset_pixel\n" },
        .{ "    lda drawCell_pixel\n", "    lda #7\n" },
        .{ "for_8_next:\n    inc", "for_8_next:\n    dec" },
        .{ "for_8_top:\n    lda drawCell_for_8_index", "for_8_top:\n    lda @b drawCell_for_8_index" },
        .{ "    sta drawCell_for_8_index+1\n", "    sta drawCell_for_8_index+1\n    inc drawCell_for_8_index\n" },
        .{ "    jsr drawCell\n", "    jsr for_8_top\n" },
        .{ "glyphColor:\n", "glyphColor:\n    jsr pixelOffset\n" },
        .{ "    adc drawCell_color\n", "    adc pixelOffset_offset\n" },
        .{ "    adc drawCell_color\n", "    adc @b drawCell_color\n" },
        .{ "    adc #40\n", "    adc #41\n" },
        .{ "drawCell:\n", "drawCell:\nzeropage_loop_step_drawCell_pixelOffset_8_steps:\n" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        if ((try @import("codegen/tass64/loop_word_recurrence.zig").rewrite(a, p.program, changed)) != null) {
            std.debug.print("unsafe recurrence for {s}\n", .{pair[1]});
            return error.UnsafeRecurrence;
        }
    }
    var no_space: std.Io.Writer.Allocating = .init(a);
    var split = std.mem.splitScalar(u8, before, '\n');
    while (split.next()) |line| {
        const t = std.mem.trim(u8, line, " \t\r");
        if (std.mem.startsWith(u8, t, ".fill ") and std.mem.endsWith(u8, t, ",0")) try no_space.writer.writeAll("    .fill 0,0\n") else try no_space.writer.print("{s}\n", .{line});
    }
    try std.testing.expect((try @import("codegen/tass64/loop_word_recurrence.zig").rewrite(a, p.program, no_space.written())) == null);
}
test "word recurrence handles renamed eight trip and twelve trip four column source families" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const original = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    for ([_]u8{ 8, 12 }) |count| {
        const range = try std.fmt.allocPrint(a, "for (0..{d}) |pixel|", .{count});
        var source = try std.mem.replaceOwned(u8, a, original, "for (0..9) |pixel|", range);
        if (count == 12) {
            const start = std.mem.indexOf(u8, source, "fn pixelOffset(").?;
            const end = std.mem.indexOf(u8, source, "fn glyphFilled(").?;
            const helper = "fn pixelOffset(base:u16,pixel:u8)u16{var offset=base;if(pixel>=4){offset=offset+40;}if(pixel>=8){offset=offset+40;}if(pixel==1 or pixel==5 or pixel==9){offset=offset+1;}else if(pixel==2 or pixel==6 or pixel==10){offset=offset+2;}else if(pixel==3 or pixel==7 or pixel==11){offset=offset+3;}return offset;}\n\n";
            source = try std.mem.concat(a, u8, &.{ source[0..start], helper, source[end..] });
        }
        for ([_][2][]const u8{ .{ "drawCell", "paintTile" }, .{ "pixelOffset", "locateDot" }, .{ "pixel", "dot" }, .{ "offset", "distance" } }) |pair| source = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        const p = try parser.parseSource(a, source);
        const saved = try std.json.Stringify.valueAlloc(a, p.program, .{});
        const before = try pipeline.emitBeforeWordRecurrenceForTest(a, p.program);
        const after = try @import("codegen/tass64/loop_word_recurrence.zig").rewrite(a, p.program, before) orelse return error.ExpectedRenamedRecurrence;
        try std.testing.expectEqualStrings(after, try pipeline.emitProgram(a, p.program));
        try std.testing.expectEqualStrings(saved, try std.json.Stringify.valueAlloc(a, p.program, .{}));
        try std.testing.expect(std.mem.indexOf(u8, after, "; loop word recurrence owner=paintTile callee=locateDot") != null);
    }
}
test "word recurrence keeps public explicit ABI zero page stack and physical observers out of specialized entries" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const original = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    for ([_][2][]const u8{ .{ "fn pixelOffset(", "export fn pixelOffset(" }, .{ "    lda @color", "    lda $0100" }, .{ "for (0..9) |pixel|", "for (0..0) |pixel|" }, .{ "export fn main() void {", "export fn main() void {const observer:*volatile u8=@ptrFromInt(0x081c);_=observer.*;" } }) |pair| {
        const p = try parser.parseSource(a, try std.mem.replaceOwned(u8, a, original, pair[0], pair[1]));
        const before = try pipeline.emitBeforeWordRecurrenceForTest(a, p.program);
        try std.testing.expect((try @import("codegen/tass64/loop_word_recurrence.zig").rewrite(a, p.program, before)) == null);
    }
    const p = try parser.parseSource(a, original);
    const before = try pipeline.emitBeforeWordRecurrenceForTest(a, p.program);
    var configured = p.program;
    configured.zeropage_options.zero_page.declared = true;
    try std.testing.expect((try @import("codegen/tass64/loop_word_recurrence.zig").rewrite(a, configured, before)) == null);
    configured = p.program;
    configured.zeropage_options.abi.default_frame = .stack;
    try std.testing.expect((try @import("codegen/tass64/loop_word_recurrence.zig").rewrite(a, configured, before)) == null);
}
test "word recurrence binary profitability includes seed page crossing and declines long cheap plateaus" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = "fn flat(base:u16,index:u8)u16{var value=base;if(index==28 or index==29){value=value+1;}else if(index==30 or index==31){value=value+2;}return value;} export fn main()void{}";
    const p = try parser.parseSource(a, source);
    const f = p.program.findFunction("flat").?;
    const text = "; zeropage_section_begin owner=function:flat kind=code\nflat:\n ldx flat_base+1\n lda flat_base\n sta flat_value\n stx flat_value+1\n lda flat_index\n cmp #32\n bcs done\n tax\n lda @w table,x\n beq no\n adc flat_value\n sta flat_value\n lda flat_value+1\n adc #0\n tax\n stx flat_value+1\n jmp done\nno:\n ldx flat_value+1\ndone:\n lda flat_value\n rts\n; zeropage_section_end owner=function:flat kind=code\n";
    const graph = try layout.parseForSize(a, text);
    // Same fully matched native body: 2trips have47+47old cycles versus
    // 40+53new worst-case cycles, including BOTH possible page penalties.
    try std.testing.expect((try selector.recurrenceNative(a, f, 2, graph, "table")) != null);
    try std.testing.expect(selector.recurrenceProjection(f, 32) != null);
    // 28cheap zero cases make the32trip recurrence slower in aggregate.
    try std.testing.expect((try selector.recurrenceNative(a, f, 32, graph, "table")) == null);
}
