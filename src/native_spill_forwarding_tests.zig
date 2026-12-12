const std = @import("std");
const pass = @import("codegen/tass64/native_spill_forwarding.zig");
const storage = @import("codegen/tass64/storage_model.zig");
const layout = @import("codegen/tass64/branch_layout.zig");
const physical = @import("codegen/tass64/leaf_region_layout.zig");
const a = std.testing.allocator;
const data = "* = $2000\n; zeropage_section_begin owner=function:f kind=static_frame\nslot:\n .word 0\nother:\n .byte 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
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
test "native spill forwarding preserves disjoint reads and live carry overflow X Y with dead A NZ" {
    for ([_][]const u8{
        " pha\n txa\n adc #0\n tax\n pla\n sta slot\n lda other\n rts\n",
        " pha\n lda slot+1\n adc #0\n tax\n pla\n sta slot\n stx slot+1\n lda slot\n rts\n",
    }) |body| {
        const result = try attempt(body) orelse return error.ExpectedForwarding;
        defer a.free(result.assembly);
        try std.testing.expectEqual(@as(usize, 1), result.pairs);
        try std.testing.expectEqual(@as(usize, 2), result.bytes_saved);
        try std.testing.expect(std.mem.indexOf(u8, result.assembly, "    sta slot\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, result.assembly, " pha\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, result.assembly, " pla\n") == null);
    }
}
test "native spill forwarding rejects live A NZ aliases memory effects SP observers controls notes widths and unknowns" {
    for ([_][]const u8{
        " pha\n txa\n adc #0\n tax\n pla\n sta slot\n rts\n",
        " pha\n txa\n adc #0\n tax\n pla\n sta slot\n bne done\n lda other\ndone:\n rts\n",
        " pha\n lda slot\n adc #0\n tax\n pla\n sta slot\n lda other\n rts\n",
        " pha\n sta other\n pla\n sta slot\n lda other\n rts\n",
        " pha\n tsx\n pla\n sta slot\n lda other\n rts\n",
        " pha\n txs\n pla\n sta slot\n lda other\n rts\n",
        " pha\n jsr f\n pla\n sta slot\n lda other\n rts\n",
        " pha\ninside:\n txa\n pla\n sta slot\n lda other\n rts\n",
        " pha\n; zeropage_future_consumer register=a\n txa\n pla\n sta slot\n lda other\n rts\n",
        " pha\n lda $d020\n pla\n sta slot\n lda other\n rts\n",
        " pha\n lda slot,y\n pla\n sta slot\n lda other\n rts\n",
        " pha\n sed\n pla\n sta slot\n lda other\n rts\n",
        " pha\n txa\n pla\n sta @b slot\n lda other\n rts\n",
        " pha\n .byte 0\n txa\n pla\n sta slot\n lda other\n rts\n",
        " pha\n txa\n pla\n sta slot\n; zeropage_selector_word_add id=20 entries=9\n lda other\n rts\n",
    }) |body| {
        const result = try attempt(body);
        defer if (result) |r| a.free(r.assembly);
        try std.testing.expect(result == null);
    }
}
test "native spill forwarding uses retained A NZ consumers after multiple paired edits" {
    const result = try attempt(" pha\n txa\n pla\n sta slot\n pha\n txa\n pla\n sta slot+1\n lda other\n rts\n") orelse return error.ExpectedForwarding;
    defer a.free(result.assembly);
    // The second moved store still consumes A at its original PHA. The first
    // PLA cannot be deleted on the strength of the second PLA's old kill.
    try std.testing.expectEqual(@as(usize, 1), result.pairs);
    try std.testing.expect(std.mem.indexOf(u8, result.assembly, " pla\n") != null);
}
test "native spill forwarding full application wrapper retains private source ABI and rejects configured roots" {
    const parser = @import("parser.zig");
    const pipeline = @import("codegen/tass64/pipeline.zig");
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        var arena = std.heap.ArenaAllocator.init(a);
        defer arena.deinit();
        const aa = arena.allocator();
        const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, aa, .limited(65536));
        const parsed = try parser.parseSource(aa, source);
        const original = try std.json.Stringify.valueAlloc(aa, parsed.program, .{});
        const before = try pipeline.emitBeforeNativeSpillsForTest(aa, parsed.program);
        const result = try pass.rewrite(aa, parsed.program, before) orelse return error.ExpectedApplicationForwarding;
        if (std.mem.indexOf(u8, result, "; native spill forwarding owner=pixelOffset pairs=3 bytes=6") == null) {
            var rows = std.mem.splitScalar(u8, result, '\n');
            while (rows.next()) |line| if (std.mem.startsWith(u8, line, "; native spill forwarding")) {
                std.debug.print("{s}: {s}\n", .{ path, line });
            };
        }
        try std.testing.expect(std.mem.indexOf(u8, result, "; native spill forwarding owner=pixelOffset pairs=3 bytes=6") != null);
        try std.testing.expectEqualStrings(result, try pipeline.emitBeforeLoopMaskForTest(aa, parsed.program));
        try std.testing.expectEqualStrings(original, try std.json.Stringify.valueAlloc(aa, parsed.program, .{}));
        try std.testing.expect((try pass.rewrite(aa, parsed.program, result)) == null);
        var published = parsed.program;
        const fs = try aa.dupe(@import("ast.zig").Function, published.functions);
        for (fs) |*f| if (std.mem.eql(u8, f.name, "pixelOffset")) {
            f.exported = true;
        };
        published.functions = fs;
        try std.testing.expect((try pass.rewrite(aa, published, before)) == null);
        for ([_][2][]const u8{
            .{ "pixelOffset:\n", "pixelOffset:\n    jsr glyphColor\n" },
            .{ "pixelOffset:\n", "pixelOffset:\n    jsr if_30_then\n" },
            .{ "pixelOffset:\n", "pixelOffset:\n; zeropage_future_consumer register=a\n" },
            .{ "entries=9", "entries=10" },
        }) |pair| {
            const changed = try std.mem.replaceOwned(u8, aa, before, pair[0], pair[1]);
            try std.testing.expect(!std.mem.eql(u8, changed, before));
            try std.testing.expect((try pass.rewrite(aa, parsed.program, changed)) == null);
        }
    }
}
