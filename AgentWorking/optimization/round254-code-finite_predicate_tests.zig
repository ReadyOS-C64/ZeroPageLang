const std = @import("std");
const parser = @import("parser.zig");
const masks = @import("codegen/tass64/finite_predicate.zig");
const native = @import("codegen/tass64/finite_predicate_native.zig");
const layout = @import("codegen/tass64/branch_layout.zig");
const a = std.testing.allocator;
const source = "const Shape=enum(u8){none=0,cross=1,ring=2}; fn pattern(shape:Shape,selected:bool,position:u8)bool{if(shape==Shape.none){return selected;}else if(shape==Shape.cross){return position==0 or position==2 or position==4 or position==6 or position==8;}else{return position!=4;}} export fn main()void{}";
test "finite predicate mask preserves full byte invariant domains and all finite induction values" {
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const aa = arena.allocator();
    const parsed = try parser.parseSource(aa, source);
    const f = parsed.program.findFunction("pattern").?;
    for ([_]u8{ 2, 8, 9, 10, 16 }) |count| {
        const p = try masks.plan(aa, parsed.program, f, count) orelse return error.ExpectedMask;
        for (0..256) |shape| for (0..256) |selected| {
            var inputs = [3]u8{ @intCast(shape), @intCast(selected), 0 };
            const word = p.root.mask(inputs);
            for (0..count) |i| {
                inputs[2] = @intCast(i);
                const expected = if (shape == 0) selected != 0 else if (shape == 1) (i == 0 or i == 2 or i == 4 or i == 6 or i == 8) else i != 4;
                try std.testing.expectEqual(expected, (word & (@as(u16, 1) << @intCast(i))) != 0);
                try std.testing.expectEqual(expected, masks.sourceTruth(parsed.program, f, inputs) orelse return error.ExpectedSourceTruth);
            }
        };
    }
}
test "finite predicate mask handles renamed early return and rejects effects mixed dependencies widths and roots" {
    for ([_][]const u8{ "fn shape(style:u8,k:u8)bool{if(style==3){return k<4;}return k!=5;} export fn main()void{}", "fn shape(style:u8,k:u8)bool{return style!=0;} export fn main()void{}" }) |text| {
        var arena = std.heap.ArenaAllocator.init(a);
        defer arena.deinit();
        const aa = arena.allocator();
        const parsed = try parser.parseSource(aa, text);
        const f = parsed.program.findFunction("shape").?;
        const p = try masks.plan(aa, parsed.program, f, 12) orelse return error.ExpectedMask;
        for (0..256) |style| for (0..12) |i| {
            const v = [3]u8{ @intCast(style), @intCast(i), 0 };
            try std.testing.expectEqual(masks.sourceTruth(parsed.program, f, v).?, (p.root.mask(v) & (@as(u16, 1) << @intCast(i))) != 0);
        };
    }
    for ([_][]const u8{
        "fn shape(style:u8,k:u8)bool{var x:u8=style; x+=1;return k==x;} export fn main()void{}",
        "fn shape(style:u8,k:u8)bool{return style==k;} export fn main()void{}",
        "fn shape(style:u16,k:u8)bool{return k==0;} export fn main()void{}",
        "export fn shape(style:u8,k:u8)bool{return k==0;} export fn main()void{}",
        "fn shape(style:u8,k:u8)bool{return @as(u8,k)==0;} export fn main()void{}",
    }) |text| {
        var arena = std.heap.ArenaAllocator.init(a);
        defer arena.deinit();
        const aa = arena.allocator();
        const parsed = try parser.parseSource(aa, text);
        try std.testing.expect((try masks.plan(aa, parsed.program, parsed.program.findFunction("shape").?, 9)) == null);
    }
}
fn vm(text: []const u8, setup: bool) !?native.Machine {
    const wrapped = try std.fmt.allocPrint(a, "; zeropage_section_begin owner=function:f kind=code\nf:\n{s}; zeropage_section_end owner=function:f kind=code\n", .{text});
    defer a.free(wrapped);
    var graph = try layout.parseForSize(a, wrapped);
    defer graph.deinit(a);
    return native.decode(a, graph, &.{ "a0", "a1", "index" }, if (setup) [2][]const u8{ "low", "high" } else null);
}
test "finite native predicate proof uses actual formal reads and rejects incoming flags effects encodings and loops" {
    const result = try vm(" lda a0\n cmp #3\n bne no\n lda index\n cmp #4\n bcs no\n lda #1\n rts\nno:\n lda #0\n rts\n", false) orelse return error.ExpectedNative;
    defer a.free(result.code);
    for (0..256) |x| for (0..16) |i| try std.testing.expectEqual(x == 3 and i < 4, result.run(.{ @intCast(x), 0, @intCast(i) }).?.truth);
    for ([_][]const u8{ " bcc no\n lda #1\n rts\nno:\n lda #0\n rts\n", " lda @b a0\n rts\n", " lda #1\n sta a0\n rts\n", " lda (a0),y\n rts\n", " lda a0\n pha\n pla\n rts\n", " lda a0\nloop:\n bne loop\n rts\n" }) |text| {
        const r = try vm(text, false);
        defer if (r) |m| a.free(m.code);
        try std.testing.expect(r == null or r.?.run(.{ 0, 0, 0 }) == null);
    }
    const setup = try vm(" sta high\n lda a0\n cmp #3\n bne zero\n lda #5\n sta low\n rts\nzero:\n lda #0\n sta low\n rts\n", true) orelse return error.ExpectedSetup;
    defer a.free(setup.code);
    for (0..256) |x| try std.testing.expectEqual(@as(?u16, if (x == 3) 5 else 0), setup.run(.{ @intCast(x), 0, 0 }).?.mask);
}
