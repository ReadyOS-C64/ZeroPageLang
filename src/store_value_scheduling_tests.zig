const std = @import("std");
const pass = @import("codegen/tass64/store_value_scheduling.zig");
const storage = @import("codegen/tass64/storage_model.zig");
const layout = @import("codegen/tass64/branch_layout.zig");
const physical = @import("codegen/tass64/leaf_region_layout.zig");
const a = std.testing.allocator;
const data = "* = $2000\nzeropage_ptr_tmp = $fb\n; zeropage_section_begin owner=function:f kind=static_frame\nf_offset:\n .word 0\nf_base:\n .word 0\nf_value:\n .byte 0\n; zeropage_section_end owner=function:f kind=static_frame\n; zeropage_section_begin owner=compiler kind=scratch\nzeropage_ptr_value:\n .word 0\n; zeropage_section_end owner=compiler kind=scratch\n";
const setup = " lda f_offset\n sta zeropage_ptr_value\n stx zeropage_ptr_value+1\n clc\n adc f_base\n sta zeropage_ptr_tmp\n txa\n adc f_base+1\n sta zeropage_ptr_tmp+1\n ldy #0\n";
fn attempt(body: []const u8) !?pass.Result {
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const aa = arena.allocator();
    const code = try std.fmt.allocPrint(aa, "; zeropage_section_begin owner=function:f kind=code\nf:\n{s}; zeropage_section_end owner=function:f kind=code\n", .{body});
    const text = try std.mem.concat(aa, u8, &.{ data, code });
    var model = storage.Model.init(aa);
    try model.collect(text);
    var rows: std.ArrayList([]const u8) = .empty;
    var split = std.mem.splitScalar(u8, text, '\n');
    while (split.next()) |raw| try rows.append(aa, raw);
    const bounds = try physical.collect(aa, rows.items, model) orelse return null;
    return pass.rewriteProvedRegion(a, try layout.parseForSize(aa, code), model, bounds, "f");
}
test "store value scheduling delays full ordinary and literal loads with exact endpoint flags" {
    for ([_][]const u8{ "lda #160", "lda f_value" }) |load| {
        const body = try std.fmt.allocPrint(a, " {s}\n pha\n{s} pla\n sta (zeropage_ptr_tmp),y\n rts\n", .{ load, setup });
        defer a.free(body);
        const result = try attempt(body) orelse return error.ExpectedStoreScheduling;
        defer a.free(result.assembly);
        try std.testing.expectEqual(@as(usize, 1), result.pairs);
        try std.testing.expectEqual(@as(usize, 2), result.bytes_saved);
        const expected = try std.fmt.allocPrint(a, "{s}    {s}\n sta (zeropage_ptr_tmp),y", .{ setup, load });
        defer a.free(expected);
        try std.testing.expect(std.mem.indexOf(u8, result.assembly, expected) != null);
        try std.testing.expect(std.mem.indexOf(u8, result.assembly, " pha\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, result.assembly, " pla\n") == null);
    }
}
test "store value scheduling rejects live incoming values flags modes observers entries and malformed packets" {
    for ([_][]const u8{
        " lda #160\n pha\n adc f_base\n pla\n rts\n",
        " lda #160\n pha\n rol\n pla\n rts\n",
        " lda #160\n pha\n lda f_offset\n php\n pla\n rts\n",
        " lda #160\n pha\n lda f_offset\n tsx\n pla\n rts\n",
        " lda #160\n pha\n lda f_offset\n sed\n pla\n rts\n",
        " lda #160\n pha\n lda f_offset\n cli\n pla\n rts\n",
        " lda #160\n pha\n lda f_offset\n jsr f\n pla\n rts\n",
        " lda #160\n pha\n lda f_offset\n sta f_value\n pla\n rts\n",
        " lda #160\n pha\n lda $d012\n pla\n rts\n",
        " lda $d012\n pha\n lda f_offset\n pla\n rts\n",
        " lda zeropage_ptr_value\n pha\n lda f_offset\n pla\n rts\n",
        " lda @b f_value\n pha\n lda f_offset\n pla\n rts\n",
        " lda f_value\n pha\n lda @b f_offset\n pla\n rts\n",
        " lda #160\nentry:\n pha\n lda f_offset\n pla\n rts\n",
        " lda #160\n pha\nentry:\n lda f_offset\n pla\n rts\n",
        " lda #160\n pha\n lda f_offset\nentry:\n pla\n rts\n",
        " lda #160\n pha\n; zeropage_future_consumer register=a\n lda f_offset\n pla\n rts\n",
        " lda #160\n pha\n lda f_offset\n; publication\n pla\n rts\n",
        " lda #160\n pha\n lda f_offset\n sta zeropage_ptr_tmp+2\n pla\n rts\n",
    }) |body| {
        const result = try attempt(body);
        defer if (result) |r| a.free(r.assembly);
        try std.testing.expect(result == null);
    }
}
test "store value scheduling shares complete application consumer and leaves source calling contracts unchanged" {
    const pipeline = @import("codegen/tass64/pipeline.zig");
    const parser = @import("parser.zig");
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        var arena = std.heap.ArenaAllocator.init(a);
        defer arena.deinit();
        const aa = arena.allocator();
        const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, aa, .limited(65536));
        const parsed = try parser.parseSource(aa, source);
        const original = try std.json.Stringify.valueAlloc(aa, parsed.program, .{});
        const before = try pipeline.emitBeforeStoreSchedulingForTest(aa, parsed.program);
        const result = try pass.rewrite(aa, parsed.program, before) orelse return error.ExpectedApplicationScheduling;
        try std.testing.expect(std.mem.indexOf(u8, result, "; store value scheduling owner=drawCell pairs=4 bytes=8") != null);
        try std.testing.expectEqualStrings(result, try pipeline.emitBeforeScratchSinkingForTest(aa, parsed.program));
        const final = try pipeline.emitProgram(aa, parsed.program);
        try std.testing.expect(std.mem.indexOf(u8, final, "; loop word recurrence owner=drawCell callee=pixelOffset count=9") != null);
        try std.testing.expectEqualStrings(original, try std.json.Stringify.valueAlloc(aa, parsed.program, .{}));
        try std.testing.expect((try pass.rewrite(aa, parsed.program, result)) == null);
        var published = parsed.program;
        const fs = try aa.dupe(@import("ast.zig").Function, published.functions);
        for (fs) |*f| if (std.mem.eql(u8, f.name, "drawCell")) {
            f.exported = true;
        };
        published.functions = fs;
        try std.testing.expect((try pass.rewrite(aa, published, before)) == null);
        for ([_][2][]const u8{
            .{ "zeropage_ptr_tmp = $fb", "zeropage_ptr_tmp = $ff" },
            .{ "zeropage_ptr_tmp = $fb", "zeropage_ptr_tmp = $20" },
            .{ "drawCell:\n", "drawCell:\n; zeropage_future_consumer register=a\n" },
            .{ "drawCell:\n", "drawCell:\n    lda @B\tdrawCell_screen,y\n" },
            .{ "    lda #160\n    pha", "    lda #160\nentry:\n    pha" },
            .{ "    sta zeropage_ptr_value\n    stx zeropage_ptr_value+1", "    sta zeropage_ptr_value\n    jsr glyphColor\n    stx zeropage_ptr_value+1" },
        }) |pair| {
            const changed = try std.mem.replaceOwned(u8, aa, before, pair[0], pair[1]);
            // An isolated invalid packet need not prevent other independent
            // packets. Whole-region call/control/observer failures must.
            if (std.mem.indexOf(u8, pair[1], "entry:") == null) try std.testing.expect((try pass.rewrite(aa, parsed.program, changed)) == null);
        }
    }
}
