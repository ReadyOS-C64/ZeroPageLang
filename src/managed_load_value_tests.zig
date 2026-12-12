const std = @import("std");
const parser = @import("parser.zig");
const pass = @import("codegen/tass64/stack_pointer_constants.zig");
const a = std.testing.allocator;
const source = "fn f() callconv(.static) void {} export fn main() void {f();}";
const prefix = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const suffix = "    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_value:\n    .byte 0,0\n; zeropage_section_end owner=function:f kind=static_frame\n";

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
        try std.testing.expectEqualStrings(output, result orelse return error.ExpectedManagedValue);
    } else try std.testing.expect(result == null);
}

test "managed values propagate all load registers retaining stores and status consumers" {
    try check(source, prefix, "    lda #$80\n    sta f_value\n    lda f_value\n    ldx f_value\n    ldy f_value\n    bmi done\ndone:\n", "    lda #$80\n    sta f_value\n    lda #$80\n    ldx #$80\n    ldy #$80\n    bmi done\ndone:\n");
}

test "managed values preserve uninitialized unknown carry and indexed fallbacks" {
    try check(source, prefix, "    lda f_value\n", null);
    try check(source, prefix, "    lda $c100\n    sta f_value\n    lda f_value\n", null);
    try check(source, prefix, "    ldx #0\n    lda $c100\n    clc\n    adc #3\n    sta f_value\n    txa\n    adc #0\n    sta f_value+1\n    lda f_value+1\n", null);
    try check(source, prefix, "    lda #1\n    sta f_value\n    lda f_value,x\n", null);
}

test "managed values merge callers and loop joins without reviving unknown" {
    const callers = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n", "    lda #1\n    sta f_value\n    jsr f\n    lda #2\n    sta f_value\n    jsr f\n");
    defer a.free(callers);
    try check(source, callers, "    lda f_value\n", null);
    const unknown = try std.mem.replaceOwned(u8, a, callers, "    lda #1", "    lda $c100");
    defer a.free(unknown);
    try check(source, unknown, "    lda f_value\n", null);
    try check(source, prefix, "    lda #0\n    sta f_value\nloop:\n    lda f_value\n    inc f_value\n    lda $c100\n    bne loop\n", null);
}

test "managed values respect cross-call stores and full loaded byte agreement" {
    const callers = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n", "    lda #$ff\n    sta f_value\n    jsr f\n    lda #$ff\n    sta f_value\n    jsr f\n");
    defer a.free(callers);
    try check(source, callers, "    lda f_value\n    lda #0\n    sta f_value\n    lda f_value\n", "    lda #$ff\n    lda #0\n    sta f_value\n    lda #$00\n");
    try check(source, prefix, "    lda $c100\n    beq zero\n    lda #1\n    jmp store\nzero:\n    lda #0\nstore:\n    sta f_value\n    lda f_value\n", null);
}

test "managed values reject public image hardware alias and opaque effects" {
    const body = "    lda #1\n    sta f_value\n    lda f_value\n";
    try check(source ++ " export fn external() void {}", prefix, body, null);
    for ([_][]const u8{ "0x2000", "0x0100" }) |address| {
        const main = try std.fmt.allocPrint(a, "f();const p:*volatile u8=@ptrFromInt({s});_=p.*;", .{address});
        defer a.free(main);
        const text = try std.mem.replaceOwned(u8, a, source, "f();", main);
        defer a.free(text);
        try check(text, prefix, body, null);
    }
    // The numeric address lies within the storage model's conservative frame
    // bounds. It cannot be assigned a separate symbolic identity.
    try check(source, prefix, "    lda #1\n    sta f_value\n    sta $200a\n    lda f_value\n", null);
    try check(source, prefix, "    lda #1\n    sta f_value\n    jsr opaque\n    lda f_value\n", null);
    try check(source, prefix, "    lda #1\n    sta f_value\n    tsx\n    lda f_value\n", null);
}

test "managed values traverse only known absolute indexed external RAM without forwarding that read" {
    const body = "    ldy #0\n    lda $c100,y\n    sta f_value\n    lda #0\n    sta f_value+1\n    lda f_value+1\n";
    try check(source, prefix, body, "    ldy #0\n    lda $c100,y\n    sta f_value\n    lda #0\n    sta f_value+1\n    lda #$00\n");
    for ([_][]const u8{ "    ldy $c100\n    lda $c100,y\n", "    ldy #1\n    lda $ffff,y\n", "    ldy #0\n    lda $d000,y\n", "    ldy #0\n    lda $ff,y\n", "    ldy #0\n    lda @b $c100,y\n" }) |read| {
        const input = try std.mem.concat(a, u8, &.{read, "    lda #0\n    sta f_value\n    lda f_value\n"});
        defer a.free(input);
        try check(source, prefix, input, null);
    }
}
