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
    const result = try pass.rewritePackets(a, parsed.program, input);
    defer if (result) |value| a.free(value);
    if (expected) |want| {
        const output = try std.mem.concat(a, u8, &.{ head, want, suffix });
        defer a.free(output);
        try std.testing.expectEqualStrings(output, result orelse return error.ExpectedPointerConstants);
    } else try std.testing.expect(result == null);
}

const add = "    clc\n    lda zeropage_stack_sp\n    adc #2\n    sta zeropage_stack_sp\n    lda zeropage_stack_sp+1\n    adc #0\n    sta zeropage_stack_sp+1\n";
const folded = "    clc\n    clv\n    lda #$02\n    sta zeropage_stack_sp\n    lda #$c8\n    sta zeropage_stack_sp+1\n";

test "constant stack pointer retains exact stores and live A carry overflow flags" {
    try check(source, prefix, add, folded);
    try check(source, prefix, add ++ "    lda #0\n    clc\n    clv\n", "    lda #$02\n    sta zeropage_stack_sp\n    lda #$c8\n    sta zeropage_stack_sp+1\n    lda #0\n    clc\n    clv\n");
}

test "constant stack pointer handles low carry and frame subtraction borrow" {
    const h = try std.mem.replaceOwned(u8, a, prefix, "    lda #0\n    sta zeropage_stack_sp", "    lda #$ff\n    sta zeropage_stack_sp");
    defer a.free(h);
    const wide = try std.mem.replaceOwned(u8, a, source, "size 256", "size 512");
    defer a.free(wide);
    try check(wide, h, add, "    clc\n    clv\n    lda #$01\n    sta zeropage_stack_sp\n    lda #$c9\n    sta zeropage_stack_sp+1\n");
    try check(source, h, "    sec\n    lda zeropage_stack_fp\n    sbc #2\n    sta zeropage_stack_sp\n    lda zeropage_stack_fp+1\n    sbc #0\n    sta zeropage_stack_sp+1\n", "    sec\n    clv\n    lda #$fd\n    sta zeropage_stack_sp\n    lda #$c8\n    sta zeropage_stack_sp+1\n");
    const borrow_head = try std.mem.replaceOwned(u8, a, prefix, "lda #$c8", "lda #$c9");
    defer a.free(borrow_head);
    try check(wide, borrow_head, "    sec\n    lda zeropage_stack_fp\n    sbc #2\n    sta zeropage_stack_sp\n    lda zeropage_stack_fp+1\n    sbc #0\n    sta zeropage_stack_sp+1\n", "    sec\n    clv\n    lda #$fe\n    sta zeropage_stack_sp\n    lda #$c8\n    sta zeropage_stack_sp+1\n");
}

test "constant stack pointer rejects malformed packets and interior entries" {
    for ([_][2][]const u8{ .{ "adc #0", "sbc #0" }, .{ "sta zeropage_stack_sp\n", "sta zeropage_stack_fp\n" }, .{ "adc #2", "adc #256" }, .{ "    lda zeropage_stack_sp+1", "inside:\n    lda zeropage_stack_sp+1" } }) |pair| {
        const body = try std.mem.replaceOwned(u8, a, add, pair[0], pair[1]);
        defer a.free(body);
        try check(source, prefix, body, null);
    }
}

test "constant stack pointer rejects unknown ambiguous and out of arena values" {
    const callers = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n    rts\n", "    jsr f\n    lda #1\n    sta zeropage_stack_sp\n    jsr f\n    rts\n");
    defer a.free(callers);
    try check(source, callers, add, null);
    const unknown = try std.mem.replaceOwned(u8, a, prefix, "    lda #0\n    sta zeropage_stack_sp", "    lda $c100\n    sta zeropage_stack_sp");
    defer a.free(unknown);
    try check(source, unknown, add, null);
    const outside = try std.mem.replaceOwned(u8, a, add, "adc #2", "adc #255");
    defer a.free(outside);
    const beyond = try std.mem.replaceOwned(u8, a, outside, "adc #0", "adc #1");
    defer a.free(beyond);
    try check(source, prefix, beyond, null);
}

test "constant stack pointer preserves public source and binding observer fallback" {
    try check(source ++ "\nexport fn public() void {}", prefix, add, null);
    for ([_][]const u8{ "0xc800", "0x0100", "0x2000", "0x00f7" }) |address| {
        const main = try std.fmt.allocPrint(a, "f();const p:*volatile u8=@ptrFromInt({s});_=p.*;", .{address});
        defer a.free(main);
        const text = try std.mem.replaceOwned(u8, a, source, "f();", main);
        defer a.free(text);
        try check(text, prefix, add, null);
    }
    const forged = try std.mem.replaceOwned(u8, a, prefix, "zeropage_stack_fp = $f9", "zeropage_stack_fp = $fa");
    defer a.free(forged);
    try check(source, forged, add, null);
}

test "constant stack pointer permits one past end but rejects wrapping and unreachable packets" {
    const exact = try std.mem.replaceOwned(u8, a, add, "adc #2", "adc #0");
    defer a.free(exact);
    const end = try std.mem.replaceOwned(u8, a, exact, "adc #0\n    sta zeropage_stack_sp+1", "adc #1\n    sta zeropage_stack_sp+1");
    defer a.free(end);
    try check(source, prefix, end, "    clc\n    clv\n    lda #$00\n    sta zeropage_stack_sp\n    lda #$c9\n    sta zeropage_stack_sp+1\n");
    const wrap = try std.mem.replaceOwned(u8, a, add, "adc #0", "adc #255");
    defer a.free(wrap);
    try check(source, prefix, wrap, null);
    try check(source, prefix, "    jmp done\n" ++ add ++ "done:\n", null);
}

test "constant stack pointer preserves independently demanded carry and overflow" {
    try check(source, prefix, add ++ "    clc\n", "    clv\n    lda #$02\n    sta zeropage_stack_sp\n    lda #$c8\n    sta zeropage_stack_sp+1\n    clc\n");
    try check(source, prefix, add ++ "    clv\n", "    clc\n    lda #$02\n    sta zeropage_stack_sp\n    lda #$c8\n    sta zeropage_stack_sp+1\n    clv\n");
}

test "constant stack pointer requires agreement for actual frame pointer callers" {
    const callers = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n    rts\n", "    jsr f\n    lda #1\n    sta zeropage_stack_fp\n    jsr f\n    rts\n");
    defer a.free(callers);
    const fp = try std.mem.replaceOwned(u8, a, add, "lda zeropage_stack_sp", "lda zeropage_stack_fp");
    defer a.free(fp);
    try check(source, callers, fp, null);
}
