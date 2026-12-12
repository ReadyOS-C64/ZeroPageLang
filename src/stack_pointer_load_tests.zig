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
        try std.testing.expectEqualStrings(output, result orelse return error.ExpectedPointerLoad);
    } else try std.testing.expect(result == null);
}

test "pointer byte loads preserve all three registers flags and pointer stores" {
    try check(source, prefix, "    lda zeropage_stack_sp\n    ldx zeropage_stack_sp+1\n    ldy zeropage_stack_fp\n    sta zeropage_stack_sp\n    stx zeropage_stack_sp+1\n", "    lda #$00\n    ldx #$c8\n    ldy #$00\n    sta zeropage_stack_sp\n    stx zeropage_stack_sp+1\n");
    try check(source, prefix, "    lda zeropage_stack_fp+1\n    bmi neg\nneg:\n    adc #0\n", "    lda #$c8\n    bmi neg\nneg:\n    adc #0\n");
}

test "pointer byte loads retain varying low byte but specialize agreed high" {
    const callers = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n    rts\n", "    jsr f\n    lda #7\n    sta zeropage_stack_fp\n    jsr f\n    rts\n");
    defer a.free(callers);
    try check(source, callers, "    lda zeropage_stack_fp\n    ldx zeropage_stack_fp+1\n", "    lda zeropage_stack_fp\n    ldx #$c8\n");
}

test "pointer byte loads reject equal low endpoints across pages" {
    const wide = try std.mem.replaceOwned(u8, a, source, "size 256", "size 1024");
    defer a.free(wide);
    const callers = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n    rts\n", "    jsr f\n    lda #$ca\n    sta zeropage_stack_fp+1\n    jsr f\n    rts\n");
    defer a.free(callers);
    try check(wide, callers, "    lda zeropage_stack_fp\n    ldx zeropage_stack_fp+1\n", null);
}

test "pointer byte loads reject unknown pointers unreachable code and malformed operands" {
    const unknown = try std.mem.replaceOwned(u8, a, prefix, "    lda #0\n    sta zeropage_stack_sp", "    lda $c100\n    sta zeropage_stack_sp");
    defer a.free(unknown);
    try check(source, unknown, "    lda zeropage_stack_sp\n    ldx zeropage_stack_sp+1\n", null);
    const poisoned = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n    rts\n", "    jsr f\n    lda $c100\n    sta zeropage_stack_fp\n    jsr f\n    lda #7\n    sta zeropage_stack_fp\n    jsr f\n    rts\n");
    defer a.free(poisoned);
    try check(source, poisoned, "    lda zeropage_stack_fp\n    ldx zeropage_stack_fp+1\n", null);
    try check(source, prefix, "    jmp done\n    lda zeropage_stack_fp\ndone:\n", null);
    try check(source, prefix, "    lda zeropage_stack_sp+2\n    lda zeropage_stack_sp,x\n    cmp zeropage_stack_fp\n", null);
}

test "pointer byte loads preserve public source observers and exact bindings" {
    const body = "    lda zeropage_stack_fp\n    ldx zeropage_stack_fp+1\n";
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

test "pointer byte loads and constant packets share their exact immutable input" {
    try check(source, prefix, "    clc\n    lda zeropage_stack_sp\n    adc #2\n    sta zeropage_stack_sp\n    lda zeropage_stack_sp+1\n    adc #0\n    sta zeropage_stack_sp+1\n    lda zeropage_stack_sp\n    ldx zeropage_stack_sp+1\n", "    clc\n    clv\n    lda #$02\n    sta zeropage_stack_sp\n    lda #$c8\n    sta zeropage_stack_sp+1\n    lda #$02\n    ldx #$c8\n");
}
