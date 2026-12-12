const std = @import("std");
const parser = @import("parser.zig");
const pass = @import("codegen/tass64/stack_fixed_access.zig");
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
        try std.testing.expectEqualStrings(output, result orelse return error.ExpectedFixedAccess);
    } else try std.testing.expect(result == null);
}

test "fixed stack access preserves byte stores and final Y while deleting dead setup" {
    try check(source, prefix, "    ldy #0\n    lda (zeropage_stack_fp),y\n    sta (zeropage_stack_sp),y\n    ldy #1\n", "    lda $c800\n    sta $c800\n    ldy #1\n");
    try check(source, prefix, "    ldy #6\n    lda (zeropage_stack_fp),y\n    ldy #7\n    sta (zeropage_stack_sp),y\n    ldy #1\n", "    lda $c806\n    sta $c807\n    ldy #1\n");
}

test "fixed stack access retains live Y and rejects a growing block" {
    try check(source, prefix, "    ldy #0\n    lda (zeropage_stack_fp),y\n", null);
    try check(source, prefix, "    ldy #0\n    lda (zeropage_stack_fp),y\n    tya\n    sta $c820\n", null);
}

test "fixed stack access restores earlier Y when an increment must supply flags" {
    try check(source, prefix, "    ldy #0\n    lda (zeropage_stack_fp),y\n    iny\n    beq done\ndone:\n    ldy #7\n", null);
    try check(source, prefix, "    ldy #0\n    lda (zeropage_stack_fp),y\n    iny\n    lda (zeropage_stack_fp),y\n    ldy #7\n", "    lda $c800\n    lda $c801\n    ldy #7\n");
}

test "fixed stack access rejects ambiguous caller addresses and unknown index" {
    const callers = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n    rts\n", "    jsr f\n    lda #2\n    sta zeropage_stack_fp\n    jsr f\n    rts\n");
    defer a.free(callers);
    try check(source, callers, "    ldy #0\n    lda (zeropage_stack_fp),y\n    ldy #7\n", null);
    try check(source, prefix, "    ldy $c100\n    lda (zeropage_stack_fp),y\n    ldy #7\n", null);
}

test "fixed stack access keeps public physical source observers and bindings protected" {
    const body = "    ldy #0\n    lda (zeropage_stack_fp),y\n    ldy #7\n";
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

test "fixed stack access computes page crossing addresses from actual pointers" {
    const text = try std.mem.replaceOwned(u8, a, source, "at 0xc800", "at 0xc8fd");
    defer a.free(text);
    const head = try std.mem.replaceOwned(u8, a, prefix, "    lda #0\n    sta zeropage_stack_sp", "    lda #$fd\n    sta zeropage_stack_sp");
    defer a.free(head);
    try check(text, head, "    ldy #3\n    lda (zeropage_stack_fp),y\n    ldy #7\n", "    lda $c900\n    ldy #7\n");
}

test "fixed stack access recomputes Y demand after rejecting a growing successor block" {
    try check(source, prefix, "    ldy #0\n    lda (zeropage_stack_fp),y\n    bne next\nnext:\n    lda (zeropage_stack_fp),y\n    ldy #7\n", null);
}
