const std = @import("std");
const parser = @import("parser.zig");
const emitter = @import("codegen/tass64/emitter.zig");
const high_load = @import("codegen/tass64/word_high_load.zig");
const a = std.testing.allocator;

fn emit(source: []const u8) ![]u8 {
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    return emitter.emitProgram(a, parsed.program);
}

test "word low zero immediate preserves low value and binary high carry" {
    const text = try emit(
        \\fn add(v:u16) callconv(.static) u16 { return v + 0x8100; }
        \\fn sub(v:u16) callconv(.static) u16 { return v - 0xff00; }
        \\fn left(v:u16) callconv(.static) u16 { return 0x100 + v; }
        \\export fn main() void { _=add(255); _=sub(0); _=left(65535); }
    );
    defer a.free(text);
    try std.testing.expect(std.mem.indexOf(u8, text, "    clc\n    pha\n    txa\n    adc #129\n    tax\n    pla\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "    sec\n    pha\n    txa\n    sbc #255\n    tax\n    pla\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "    clc\n    pha\n    txa\n    adc #1\n") != null);
}

test "word low zero immediate keeps byte and nonzero-low recipes" {
    const text = try emit(
        \\fn add(v:u16) u16 { return v + 257; }
        \\fn sub(v:u16) u16 { return v - 1; }
        \\fn byte(v:u8) u8 { return v + 0; }
        \\export fn main() void { _=add(0); _=sub(0); _=byte(7); }
    );
    defer a.free(text);
    try std.testing.expect(std.mem.indexOf(u8, text, "    clc\n    adc #1\n    pha\n    txa\n    adc #1\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "    sec\n    sbc #1\n    pha\n    txa\n    sbc #0\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "    clc\n    adc #0\n    rts\n") != null);
}

test "word low zero immediate retains code observer and foreign assembly fallback" {
    const math = "fn add(v:u16) u16 { return v+256; } ";
    for ([_][]const u8{
        "export fn main() void { _=add(0); const p:*volatile u8=@ptrFromInt(0x081c); _=p.*; }",
        "export fn main() void { _=add(0);\nasm {\n    nop\n}\n}",
    }) |tail| {
        const source = try std.mem.concat(a, u8, &.{ math, tail });
        defer a.free(source);
        const text = try emit(source);
        defer a.free(text);
        try std.testing.expect(std.mem.indexOf(u8, text, "    clc\n    adc #0\n    pha\n") != null);
    }
}

test "word low zero stack general expression retains staged scratch publication" {
    const text = try emit(
        \\const test6502 = @import("test6502");
        \\memory { region frames:c64 at 0xc800 size 256; stack in frames; image prg { address_limit=0xc000; } }
        \\fn identity(v:u16) callconv(.stack) u16 { return v; }
        \\fn add(v:u16) callconv(.stack) u16 { return identity(v)+256; }
        \\fn sub(v:u16) callconv(.stack) u16 { return identity(v)-0x8000; }
        \\export fn main() void { _=add(65535); _=sub(0); test6502.expectMemU8(1,0x100,0); }
    );
    defer a.free(text);
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, text, "; zeropage_word_low_zero scratch="));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, text, "jsr identity\n"));
    // The physical-stack observer excludes later staging elimination, keeping
    // this earlier phase's retained-publication proof independently exercised.
    try std.testing.expect(std.mem.count(u8, text, "    sta $c8") +
        std.mem.count(u8, text, "    sta (zeropage_stack_fp),y") >= 4);
}

test "word low zero high load composes with shortened arithmetic bridge" {
    const parsed = try parser.parseSource(a, "export fn main() void {}");
    defer parsed.deinit(a);
    const input = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n" ++
        "    ldx main_word+1\n    lda main_word\n    clc\n    pha\n    txa\n    adc #129\n    tax\n    pla\n    rts\n" ++
        "; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:main kind=static_frame\nmain_word:\n.word 0\n; zeropage_section_end owner=function:main kind=static_frame\n";
    const result = (try high_load.rewrite(a, parsed.program, input)) orelse return error.ExpectedHighLoad;
    defer a.free(result);
    try std.testing.expect(std.mem.indexOf(u8, result, "    lda main_word\n    clc\n    pha\n    lda main_word+1\n    adc #129\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, result, "    ldx main_word+1\n") == null);
}
