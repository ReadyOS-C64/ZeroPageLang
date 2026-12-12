const std = @import("std");
const parser = @import("parser.zig");
const pass = @import("codegen/tass64/byte_bound_induction.zig");
const a = std.testing.allocator;
const source =
    \\memory { region frames:c64 at 0xc800 size 256; stack in frames; image prg { address_limit=0xc000; } }
    \\fn leaf() callconv(.stack) void {}
    \\fn f(count:u8) callconv(.static) u16 { var i:u16=0;while(i<count){leaf();i+=1;}return i; }
    \\export fn main() void {_=f(7);}
;
const prefix =
    "zeropage_stack_sp = $f7\nzeropage_stack_fp = $f9\n* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n" ++
    "    ldx #0\n    lda #0\n    sta f_i\n    stx f_i+1\n" ++
    "while_1_top:\n    ldx f_i+1\n    lda f_i\n    cpx #0\n    bne cmp_word_2_done\n    cmp f_count\ncmp_word_2_done:\n    bcs while_1_done\nwhile_1_body:\n";
const suffix =
    "    ldx #0\n    lda #1\n    clc\n    adc f_i\n    sta f_i\n    txa\n    adc f_i+1\n    sta f_i+1\n    jmp while_1_top\nwhile_1_done:\n    ldx f_i+1\n    lda f_i\n    rts\n" ++
    "; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_i:\n    .word 0\nf_count:\n    .byte 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
const leaf = "; zeropage_section_begin owner=function:leaf kind=code\nleaf:\n    lda $c800\n    sta $c801\n    rts\n; zeropage_section_end owner=function:leaf kind=code\n";

fn check(program_source: []const u8, assembly: []const u8, accept: bool) !void {
    const parsed = try parser.parseSource(a, program_source);
    defer parsed.deinit(a);
    const result = try pass.rewrite(a, parsed.program, assembly);
    defer if (result) |text| a.free(text);
    try std.testing.expectEqual(accept, result != null);
    if (result) |text| {
        try std.testing.expect(std.mem.indexOf(u8, text, "    stx f_i+1\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, text, "    inc f_i\n    clv\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, text, "    sta $c801\n") != null);
    }
}

test "mixed induction accepts fixed private arena and exact pointer fields" {
    try check(source, prefix ++ "    lda #7\n    sta zeropage_stack_sp\n    jsr leaf\n    ldy zeropage_stack_fp+1\n    sty zeropage_stack_sp+1\n" ++ suffix ++ leaf, true);
    // The removed high-byte load also supplied X=0 to the body. A private
    // callee is allowed to observe that register before defining it.
    const input = prefix ++ "    stx $c802\n    jsr leaf\n" ++ suffix ++ leaf;
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const result = (try pass.rewrite(a, parsed.program, input)).?;
    defer a.free(result);
    try std.testing.expect(std.mem.indexOf(u8, result, "while_1_top:\n; zeropage_byte_bound counter=f_i high=0\n    ldx #0\n") != null);
}

test "mixed induction declines forged bindings aliases and outside accesses" {
    const input = prefix ++ "    jsr leaf\n" ++ suffix ++ leaf;
    for ([_][2][]const u8{
        .{ "zeropage_stack_sp = $f7", "zeropage_stack_sp = $f8" },
        .{ "zeropage_stack_sp = $f7", "zeropage_stack_sp = $f7\nzeropage_stack_sp = $f7" },
        .{ "    lda $c800\n", "    lda $c900\n" },
        .{ "    sta $c801\n", "    sta f_i+1\n" },
        .{ "    lda $c800\n", "    lda $dc04\n" },
        .{ "    sta $c801\n", "    sta (zeropage_stack_fp),y\n" },
        .{ "    sta $c801\n", "    sta zeropage_stack_sp+2\n" },
        .{ "    sta $c801\n", "    sta $f7\n" },
    }) |edit| {
        const text = try std.mem.replaceOwned(u8, a, input, edit[0], edit[1]);
        defer a.free(text);
        try check(source, text, false);
    }
}

test "mixed induction retains code hardware and ABI observers" {
    const input = prefix ++ "    jsr leaf\n" ++ suffix ++ leaf;
    for ([_][]const u8{ "0xc800", "0x00f7", "0x0100", "0x2000" }) |address| {
        const tail = try std.fmt.allocPrint(a, "export fn main() void {{_=f(7);const p:*volatile u8=@ptrFromInt({s});_=p.*;}}", .{address});
        defer a.free(tail);
        const text = try std.mem.concat(a, u8, &.{ source[0..std.mem.indexOf(u8, source, "export fn main()").?], tail });
        defer a.free(text);
        try check(text, input, false);
    }
    try check(source ++ "\nexport fn public() void {}", input, false);
}

test "mixed induction accepts alternative source owned pointer pair" {
    const configured = try std.mem.replaceOwned(u8, a, source, "stack in frames;", "stack in frames zp sp 0xe0 fp 0xe2;");
    defer a.free(configured);
    const first = try std.mem.replaceOwned(u8, a, prefix ++ "    jsr leaf\n" ++ suffix ++ leaf, "$f7", "$e0");
    defer a.free(first);
    const second = try std.mem.replaceOwned(u8, a, first, "$f9", "$e2");
    defer a.free(second);
    try check(configured, second, true);
}
