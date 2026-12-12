const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const selector_add = @import("codegen/tass64/selector_word_add.zig");
const a = std.testing.allocator;

test "selector word addition uses the complete unchanged application source" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe_idiomatic.zp64", "sampleapps/tictactoe/tictactoe.zp64" }) |path| {
        const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const function = parsed.program.findFunction("pixelOffset").?;
        try std.testing.expect(function.params[0].ty == .u16 and function.params[1].ty == .u8);
        const before = try pipeline.emitBeforeSelectorWordAddForTest(a, parsed.program);
        defer a.free(before);
        // This test isolates the selector pass's unchanged following frames
        // and routines. Later regional control rewrites have their own full
        // pipeline/source/ABI tests and may change those routine bodies.
        const after = try pipeline.emitBeforeRegionalControlForTest(a, parsed.program);
        defer a.free(after);
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, after, "; zeropage_selector_word_add "));
        try std.testing.expect(std.mem.indexOf(u8, after, ".byte 0,1,2,0,1,2,0,1,2\n") != null);
        const own = "; zeropage_section_begin owner=function:pixelOffset kind=static_frame";
        const old_frame = std.mem.indexOf(u8, before, own).?;
        const new_frame = std.mem.indexOf(u8, after, own).?;
        try std.testing.expectEqualStrings(std.mem.trimEnd(u8, before[old_frame..], "\n"), std.mem.trimEnd(u8, after[new_frame..], "\n"));
        try std.testing.expect(std.mem.indexOf(u8, after, "zeropage_selector_add_") != null);
        // No source/caller rewrite or narrowed word parameter replaces the
        // actual physical calls or the original full two-byte formal object.
        try std.testing.expectEqual(std.mem.count(u8, before, "jsr pixelOffset\n"), std.mem.count(u8, after, "jsr pixelOffset\n"));
        try std.testing.expect(std.mem.indexOf(u8, after, "pixelOffset_base:\n    .word 0\n") != null);
    }
}

test "selector word addition rejects malformed original native packets and entry observations" {
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe_idiomatic.zp64", a, .limited(65536));
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeSelectorWordAddForTest(a, parsed.program);
    defer a.free(before);
    for ([_][2][]const u8{
        .{ "    stx pixelOffset_offset+1\n", "    stx pixelOffset_offset\n" },
        .{ "    cmp #8\n    beq if_29_then", "    cmp #7\n    beq if_29_then" },
        .{ "    adc #2\n    pha\n", "    adc #3\n    pha\n" },
        .{ "    ldx pixelOffset_base+1\n", "    ldx pixelOffset_base\n" },
        .{ "pixelOffset_base:\n    .word 0", "pixelOffset_base:\n    .byte 0" },
        .{ "    jsr pixelOffset\n", "    jsr if_28_then\n" },
        .{ "    jsr pixelOffset\n", "    lda #<if_28_then\n    jsr pixelOffset\n" },
        .{ "pixelOffset:\n", "zeropage_selector_add_0_table:\npixelOffset:\n" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const altered = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        defer a.free(altered);
        const result = try selector_add.rewrite(a, parsed.program, altered);
        defer if (result) |text| a.free(text);
        try std.testing.expect(result == null);
    }
}

const fixture =
    \\fn badge(value:u8)void { asm {
    \\    lda @value
    \\    sta $d020
    \\}
    \\}
    \\fn locate(base:u16,selector:u8)u16 {
    \\    var result=base;
    \\    if(selector>=3){result=result+40;}
    \\    if(selector>=6){result=result+40;}
    \\    if(selector==1 or selector==4 or selector==7){result=result+1;}
    \\    else if(selector==2 or selector==5 or selector==8){result=result+2;}
    \\    return result;
    \\}
    \\export fn main()void {badge(1);_=locate(65535,255);_=locate(256,1);}
;

test "selector word addition is structural with conservative source and observer fallbacks" {
    const parsed = try parser.parseSource(a, fixture);
    defer parsed.deinit(a);
    const good = try pipeline.emitProgram(a, parsed.program);
    defer a.free(good);
    try std.testing.expect(std.mem.indexOf(u8, good, "; zeropage_selector_word_add ") != null);
    for ([_][2][]const u8{
        .{ "fn locate(", "export fn locate(" },
        .{ "selector:u8", "selector:u16" },
        .{ "result=result+2", "result=result+0" },
        .{ "selector==8", "selector==6" },
        .{ "selector==8", "selector==40" },
        .{ "selector==8", "selector==7" },
        .{ "sta $d020", "sta $01" },
        .{ "lda @value", "lda $0100" },
        .{ "_=locate(256,1);", "_=locate(256,1);const p:*volatile u8=@ptrFromInt(0x081c);_=p.*;" },
    }) |pair| {
        const altered = try std.mem.replaceOwned(u8, a, fixture, pair[0], pair[1]);
        defer a.free(altered);
        const changed = try parser.parseSource(a, altered);
        defer changed.deinit(a);
        const text = try pipeline.emitProgram(a, changed.program);
        defer a.free(text);
        try std.testing.expect(std.mem.indexOf(u8, text, "; zeropage_selector_word_add ") == null);
    }
}
