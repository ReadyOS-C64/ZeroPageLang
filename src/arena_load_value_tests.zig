const std = @import("std");
const parser = @import("parser.zig");
const pass = @import("codegen/tass64/stack_pointer_constants.zig");
const a = std.testing.allocator;
const source =
    \\memory {region frames:c64 at 0xc800 size 256;stack in frames;image prg {address_limit=0xc000;}}
    \\fn f() callconv(.stack) void {}
    \\export fn main() void {f();}
;
const prefix = "zeropage_stack_sp = $f7\nzeropage_stack_fp = $f9\n* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n" ++
    "    lda #0\n    sta zeropage_stack_sp\n    sta zeropage_stack_fp\n    lda #$c8\n    sta zeropage_stack_sp+1\n    sta zeropage_stack_fp+1\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const suffix = "    rts\n; zeropage_section_end owner=function:f kind=code\n";

fn check(text: []const u8, head: []const u8, body: []const u8, expected: ?[]const u8) !void {
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ head, body, suffix });
    defer a.free(input);
    const result = try pass.rewrite(a, parsed.program, input);
    defer if (result) |value| a.free(value);
    if (expected) |want| {
        const output = try std.mem.concat(a, u8, &.{ head, want, suffix });
        defer a.free(output);
        try std.testing.expectEqualStrings(output, result orelse return error.ExpectedArenaValue);
    } else try std.testing.expect(result == null);
}

test "arena load values forward known bytes in all load registers preserving stores and flags" {
    try check(source, prefix, "    lda #$80\n    sta $c820\n    lda $c820\n    ldx $c820\n    ldy $c820\n    bmi done\ndone:\n", "    lda #$80\n    sta $c820\n    lda #$80\n    ldx #$80\n    ldy #$80\n    bmi done\ndone:\n");
}

test "arena load values reject uninitialized unknown and changed caller bytes" {
    try check(source, prefix, "    lda $c820\n", null);
    try check(source, prefix, "    lda $c100\n    sta $c820\n    lda $c820\n", null);
    // The widened byte plus three can carry into its high byte. An unknown
    // low value must not make that high byte look like a constant zero.
    try check(source, prefix, "    ldx #0\n    lda $c100\n    clc\n    adc #3\n    sta $c820\n    txa\n    adc #0\n    sta $c821\n    lda $c821\n", null);
    const callers = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n    rts\n", "    lda #0\n    sta $c820\n    jsr f\n    lda #1\n    sta $c820\n    jsr f\n    rts\n");
    defer a.free(callers);
    try check(source, callers, "    lda $c820\n", null);
    const poisoned = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n    rts\n", "    lda $c100\n    sta $c820\n    jsr f\n    lda #0\n    sta $c820\n    jsr f\n    rts\n");
    defer a.free(poisoned);
    try check(source, poisoned, "    lda $c820\n", null);
}

test "arena load values respect control joins and actual intervening writes" {
    try check(source, prefix, "    lda $c100\n    beq zero\n    lda #1\n    jmp store\nzero:\n    lda #0\nstore:\n    sta $c820\n    lda $c820\n", null);
    try check(source, prefix, "    lda #0\n    sta $c820\n    lda $c820\n    lda #1\n    sta $c820\n    lda $c820\n", "    lda #0\n    sta $c820\n    lda #$00\n    lda #1\n    sta $c820\n    lda #$01\n");
}

test "arena load values certify agreeing values across different indirect addresses" {
    const callers = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n    rts\n", "    lda #7\n    sta $c800\n    sta $c802\n    jsr f\n    lda #2\n    sta zeropage_stack_fp\n    jsr f\n    rts\n");
    defer a.free(callers);
    try check(source, callers, "    ldy #0\n    lda (zeropage_stack_fp),y\n", "    ldy #0\n    lda #$07\n");
    const disagree = try std.mem.replaceOwned(u8, a, callers, "    sta $c802", "    lda #8\n    sta $c802");
    defer a.free(disagree);
    try check(source, disagree, "    ldy #0\n    lda (zeropage_stack_fp),y\n", null);
    try check(source, prefix, "    ldy $c100\n    lda (zeropage_stack_fp),y\n", null);
}

test "arena load values reject outside arena indexed and unreachable operands" {
    try check(source, prefix, "    lda #1\n    sta $c100\n    lda $c100\n", null);
    try check(source, prefix, "    lda #1\n    sta $c820\n    lda $c820,x\n", null);
    try check(source, prefix, "    jmp done\n    lda #1\n    sta $c820\n    lda $c820\ndone:\n", null);
}

test "arena load values preserve exported physical memory and binding observer fallbacks" {
    const body = "    lda #1\n    sta $c820\n    lda $c820\n";
    try check(source ++ "\nexport fn public() void {}", prefix, body, null);
    for ([_][]const u8{ "0xc800", "0x0100", "0x2000", "0x00f7" }) |address| {
        const main = try std.fmt.allocPrint(a, "f();const p:*volatile u8=@ptrFromInt({s});_=p.*;", .{address});
        defer a.free(main);
        const text = try std.mem.replaceOwned(u8, a, source, "f();", main);
        defer a.free(text);
        try check(text, prefix, body, null);
    }
    const forged = try std.mem.replaceOwned(u8, a, prefix, "zeropage_stack_fp = $f9", "zeropage_stack_fp = $fa");
    defer a.free(forged);
    try check(source, forged, body, null);
}
