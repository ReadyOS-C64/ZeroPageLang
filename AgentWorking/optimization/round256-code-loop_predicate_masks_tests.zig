const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/loop_predicate_masks.zig");
const finite = @import("codegen/tass64/finite_predicate.zig");
const native = @import("codegen/tass64/finite_predicate_native.zig");
const layout = @import("codegen/tass64/branch_layout.zig");
const a = std.testing.allocator;
fn read(aa: std.mem.Allocator, path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, aa, .limited(65536));
}
fn section(text: []const u8, name: []const u8) ![]const u8 {
    const begin = try std.fmt.allocPrint(a, "; zeropage_section_begin owner=function:{s} kind=code", .{name});
    defer a.free(begin);
    const end = try std.fmt.allocPrint(a, "; zeropage_section_end owner=function:{s} kind=code", .{name});
    defer a.free(end);
    const at = std.mem.indexOf(u8, text, begin) orelse return error.MissingSection;
    return text[at .. std.mem.indexOfPos(u8, text, at, end) orelse return error.MissingSection];
}
test "loop predicate mask complete applications preserve AST full helper interface stores and final shared consumer" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        var arena = std.heap.ArenaAllocator.init(a);
        defer arena.deinit();
        const aa = arena.allocator();
        const parsed = try parser.parseSource(aa, try read(aa, path));
        const saved = try std.json.Stringify.valueAlloc(aa, parsed.program, .{});
        const before = try pipeline.emitBeforeLoopMaskForTest(aa, parsed.program);
        const after = try pass.rewrite(aa, parsed.program, before) orelse return error.ExpectedLoopMask;
        try std.testing.expectEqualStrings(after, try pipeline.emitBeforeStoreSchedulingForTest(aa, parsed.program));
        try std.testing.expectEqualStrings(saved, try std.json.Stringify.valueAlloc(aa, parsed.program, .{}));
        try std.testing.expect(std.mem.indexOf(u8, after, "; loop predicate mask owner=drawCell callee=glyphFilled count=9") != null);
        try std.testing.expectEqualStrings(try section(before, "glyphFilled"), try section(after, "glyphFilled"));
        for ([_][]const u8{ "    sta glyphFilled_cell\n", "    sta glyphFilled_selected\n", "    sta glyphFilled_pixel\n", "    jsr pixelOffset\n", "    sta drawCell_pixel\n" }) |packet| {
            try std.testing.expectEqual(std.mem.count(u8, before, packet), std.mem.count(u8, after, packet));
        }
        try std.testing.expect((try pass.rewrite(aa, parsed.program, after)) == null);
    }
}
test "loop predicate mask declines altered native truth flags loop state effects alias controls notes and encodings" {
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const aa = arena.allocator();
    const parsed = try parser.parseSource(aa, try read(aa, "sampleapps/tictactoe/tictactoe.zp64"));
    const before = try pipeline.emitBeforeLoopMaskForTest(aa, parsed.program);
    for ([_][2][]const u8{
        .{ "zeropage_regional_inline_drawCell_glyphFilled_entry:\n", "zeropage_regional_inline_drawCell_glyphFilled_entry:\n    sta glyphFilled_cell\n" },
        .{ "zeropage_regional_inline_drawCell_glyphFilled_entry:\n    lda glyphFilled_cell", "zeropage_regional_inline_drawCell_glyphFilled_entry:\n    lda @b glyphFilled_cell" },
        .{ "zeropage_regional_inline_drawCell_glyphFilled_entry:\n    lda glyphFilled_cell", "zeropage_regional_inline_drawCell_glyphFilled_entry:\n    bcs zeropage_regional_inline_drawCell_glyphFilled_done\n    lda glyphFilled_cell" },
        .{ "zeropage_regional_inline_drawCell_glyphFilled_entry:\n    lda glyphFilled_cell", "zeropage_regional_inline_drawCell_glyphFilled_entry:\n    lda glyphFilled_selected" },
        .{ "zeropage_regional_inline_drawCell_glyphFilled_entry:\n", "zeropage_regional_inline_drawCell_glyphFilled_entry:\n    ldx #0\n" },
        .{ "if_39_then:\n", "if_39_then:\n    php\n    plp\n" },
        .{ "if_39_else:\n", "if_39_else:\n    adc #0\n" },
        .{ "for_8_top:\n", "for_8_top:\n    adc #0\n" },
        .{ "for_8_top:\n    lda drawCell_for_8_index", "for_8_top:\n    lda @b drawCell_for_8_index" },
        .{ "for_8_next:\n    inc drawCell_for_8_index", "for_8_next:\n    inc @b drawCell_for_8_index" },
        .{ "    sta drawCell_pixel\n", "    sta @b drawCell_pixel\n" },
        .{ "for_8_next:\n    inc", "for_8_next:\n    dec" },
        .{ "    lda drawCell_pixel\n    sta zeropage_call_arg_2", "    lda #0\n    sta zeropage_call_arg_2" },
        .{ "    sta drawCell_pixel+1\n", "    sta drawCell_pixel+1\n    ldx #0\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    sta glyphFilled_selected\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    sta drawCell_for_8_index\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    sta drawCell_pixel\n" },
        .{ "pixelOffset:\n", "pixelOffset:\n    lda $df00\n" },
        .{ "    jsr drawCell\n", "    jsr for_8_body\n" },
        .{ "    jsr pixelOffset\n", "    jmp zeropage_regional_inline_drawCell_glyphFilled_entry\n" },
        .{ "for_8_top:\n", "for_8_top:\n; zeropage_future_consumer register=a\n" },
        .{ "drawCell:\n", "drawCell:\nzeropage_loop_mask_drawCell_8_low:\n" },
        .{ "entries=9", "entries=10" },
        .{ "    adc drawCell_color\n", "    adc glyphFilled_cell\n" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const changed = try std.mem.replaceOwned(u8, aa, before, pair[0], pair[1]);
        if ((try pass.rewrite(aa, parsed.program, changed)) != null) {
            std.debug.print("unexpected loop mask admission for {s}\n", .{pair[1]});
            return error.UnsafeAdmission;
        }
    }
}
test "loop predicate mask retains source public configured zero trip nonfinite and observer fallbacks" {
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const aa = arena.allocator();
    const source = try read(aa, "sampleapps/tictactoe/tictactoe.zp64");
    for ([_][2][]const u8{
        .{ "fn glyphFilled(", "export fn glyphFilled(" },
        .{ "for (0..9) |pixel|", "for (0..0) |pixel|" },
        .{ "for (0..9) |pixel|", "for (0..17) |pixel|" },
        .{ "    lda @color", "    lda $0100" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x081c);_=watch.*;" },
    }) |pair| {
        const parsed = try parser.parseSource(aa, try std.mem.replaceOwned(u8, aa, source, pair[0], pair[1]));
        const before = try pipeline.emitBeforeLoopMaskForTest(aa, parsed.program);
        try std.testing.expect((try pass.rewrite(aa, parsed.program, before)) == null);
    }
    const parsed = try parser.parseSource(aa, source);
    const before = try pipeline.emitBeforeLoopMaskForTest(aa, parsed.program);
    var configured = parsed.program;
    configured.zeropage_options.zero_page.declared = true;
    try std.testing.expect((try pass.rewrite(aa, configured, before)) == null);
    configured = parsed.program;
    configured.zeropage_options.abi.default_frame = .stack;
    try std.testing.expect((try pass.rewrite(aa, configured, before)) == null);
}
test "loop predicate mask source names and finite trip counts are not hardcoded" {
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const aa = arena.allocator();
    var source = try read(aa, "sampleapps/tictactoe/tictactoe.zp64");
    for ([_][2][]const u8{ .{ "drawCell", "paintTile" }, .{ "glyphFilled", "isCovered" }, .{ "pixelOffset", "locateDot" }, .{ "pixel", "dot" }, .{ "selected", "highlighted" } }) |pair| source = try std.mem.replaceOwned(u8, aa, source, pair[0], pair[1]);
    for ([_]u8{ 9, 10, 16 }) |count| {
        const range = try std.fmt.allocPrint(aa, "for (0..{d}) |dot|", .{count});
        const parsed = try parser.parseSource(aa, try std.mem.replaceOwned(u8, aa, source, "for (0..9) |dot|", range));
        const before = try pipeline.emitBeforeLoopMaskForTest(aa, parsed.program);
        const after = try pass.rewrite(aa, parsed.program, before) orelse return error.ExpectedRenamedLoopMask;
        try std.testing.expect(std.mem.indexOf(u8, after, "; loop predicate mask owner=paintTile callee=isCovered") != null);
    }
}
fn graph(aa: std.mem.Allocator, text: []const u8) !layout.Analysis {
    return layout.parseForSize(aa, try std.fmt.allocPrint(aa, "; zeropage_section_begin owner=function:proof kind=code\n{s}\n rts\n; zeropage_section_end owner=function:proof kind=code\n", .{text}));
}
test "loop predicate mask setup handles all invariant relations with actual NZ carry A reuse and all high mask bits" {
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const aa = arena.allocator();
    for ([_][]const u8{ "==", "!=", "<", "<=", ">", ">=" }) |op| {
        const source = try std.fmt.allocPrint(aa, "fn pred(left:u8,right:u8,index:u8)bool{{if(left{s}right){{return index!=5;}}return index==15;}} export fn main()void{{}}", .{op});
        const parsed = try parser.parseSource(aa, source);
        const f = parsed.program.findFunction("pred").?;
        const plan = try finite.plan(aa, parsed.program, f, 16) orelse return error.ExpectedFinite;
        const setup = try pass.setupForProof(aa, plan, &.{ "left", "right", "index" }, "proof_", .{ "low", "high" });
        const vm = try native.decode(aa, try graph(aa, setup), &.{ "left", "right", "index" }, .{ "low", "high" }) orelse return error.ExpectedSetup;
        for (0..256) |x| for (0..256) |y| {
            const values = [3]u8{ @intCast(x), @intCast(y), 0 };
            const actual = vm.run(values) orelse return error.InvalidSetup;
            try std.testing.expectEqual(@as(?u16, plan.root.mask(values)), actual.mask);
        };
    }
}
test "loop predicate mask profitability rejects a cheaper predicate across the entire finite byte domain" {
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const aa = arena.allocator();
    const parsed = try parser.parseSource(aa, "fn pred(flag:bool,index:u8)bool{return flag;} export fn main()void{}");
    const plan = try finite.plan(aa, parsed.program, parsed.program.findFunction("pred").?, 9) orelse return error.ExpectedFinite;
    const setup = try pass.setupForProof(aa, plan, &.{ "flag", "index" }, "proof_", .{ "low", "high" });
    const old = try native.decode(aa, try graph(aa, " lda flag\n"), &.{ "flag", "index" }, null) orelse return error.ExpectedNative;
    const next = try native.decode(aa, try graph(aa, setup), &.{ "flag", "index" }, .{ "low", "high" }) orelse return error.ExpectedSetup;
    try std.testing.expect(!pass.proveMasks(plan, old, next, 0));
}
