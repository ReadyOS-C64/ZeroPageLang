const std = @import("std");
const parser = @import("parser.zig");
const pass = @import("codegen/tass64/register_values.zig");
const a = std.testing.allocator;
const source =
    \\memory { region frames:c64 at 0xc800 size 256; stack in frames; image prg { address_limit=0xc000; } }
    \\fn f() callconv(.stack) void {}
    \\export fn main() void { f(); }
;
const header = "zeropage_stack_sp = $f7\nzeropage_stack_fp = $f9\n* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const end = "    rts\n; zeropage_section_end owner=function:f kind=code\n" ++
    "; zeropage_section_begin owner=function:f kind=static_frame\nf_a:\n    .byte 0\nf_hi:\n    .byte 0\n; zeropage_section_end owner=function:f kind=static_frame\n";

fn check(program_source: []const u8, prefix: []const u8, body: []const u8, suffix: []const u8, expected: ?[]const u8) !void {
    const parsed = try parser.parseSource(a, program_source);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ prefix, body, suffix });
    defer a.free(input);
    const result = try pass.rewrite(a, parsed.program, input);
    defer if (result) |text| a.free(text);
    if (expected) |want| {
        const output = try std.mem.concat(a, u8, &.{ prefix, want, suffix });
        defer a.free(output);
        try std.testing.expectEqualStrings(output, result orelse return error.ExpectedForwarding);
    } else try std.testing.expect(result == null);
}

test "stack register values retain stores and forward fixed arena bytes" {
    try check(source, header, "    ldx $c803\n    lda $c802\n    sta $c804\n    stx $c805\n    ldx $c805\n    lda $c804\n    clc\n    adc $c804\n", end, "    ldx $c803\n    lda $c802\n    sta $c804\n    stx $c805\n    clc\n    adc $c804\n");
    try check(source, header, "    ldx $c800\n    stx $c801\n    lda $c801\n", end, "    ldx $c800\n    stx $c801\n    txa\n");
    try check(source, header, "    lda #37\n    sta $c800\n    lda #8\n    ldy $c800\n", end, "    lda #37\n    sta $c800\n    lda #8\n    ldy #37\n");
}

test "stack register values separate resident arena and overlapping bytes" {
    try check(source, header, "    ldx $c800\n    inc $c801\n    lda $c800\n", end, "    ldx $c800\n    inc $c801\n    txa\n");
    try check(source, header, "    ldx $c800\n    inc $c800\n    lda $c800\n", end, null);
    try check(source, header, "    ldx $c800\n    inc f_a\n    lda $c800\n", end, "    ldx $c800\n    inc f_a\n    txa\n");
    try check(source, header, "    ldx f_hi\n    inc $c800\n    lda f_hi\n", end, "    ldx f_hi\n    inc $c800\n    txa\n");
    const overlapping = try std.mem.replaceOwned(u8, a, end, "f_a:\n", "* = $c800\nf_a:\n");
    defer a.free(overlapping);
    try check(source, header, "    ldx $c800\n    inc f_a\n    lda $c800\n", overlapping, null);
}

test "stack register values clear facts at indirect unknown and control effects" {
    for ([_][]const u8{
        "    sta (zeropage_stack_fp),y\n", "    lda (zeropage_stack_fp),y\n",
        "    sta $c800,x\n",               "    lda $c800,x\n",
        "    sta $c900\n",                 "    lda $dc04\n",
        "    sta zeropage_stack_sp\n",     "    jsr helper\n",
        "again:\n",                        "    sed\n",
        "    pha\n    pla\n",
    }) |barrier| {
        const body = try std.mem.concat(a, u8, &.{ "    ldx $c800\n", barrier, "    lda $c800\n" });
        defer a.free(body);
        try check(source, header, body, end, null);
    }
}

test "stack register values retain final NZ and invalidate overwritten aliases" {
    try check(source, header, "    ldx $c800\n    lda $c801\n    ldx $c800\n    lda $c801\n", end, null);
    try check(source, header, "    ldx $c800\n    lda #9\n    sta $c800\n    lda #8\n    lda $c800\n", end, "    ldx $c800\n    lda #9\n    sta $c800\n    lda #8\n    lda #9\n");
}

test "stack register values retain source hardware arena pointer and public observers" {
    for ([_][]const u8{ "0xc800", "0x00f7", "0x0100", "0x2000" }) |address| {
        const tail = try std.fmt.allocPrint(a, "export fn main() void {{f();const p:*volatile u8=@ptrFromInt({s});_=p.*;}}", .{address});
        defer a.free(tail);
        const text = try std.mem.concat(a, u8, &.{ source[0..std.mem.indexOf(u8, source, "export fn main()").?], tail });
        defer a.free(text);
        try check(text, header, "    ldx $c800\n    lda $c800\n", end, null);
    }
    try check(source ++ "\nexport fn public() void {}", header, "    ldx $c800\n    lda $c800\n", end, null);
    const forged = try std.mem.replaceOwned(u8, a, header, "$f7", "$f8");
    defer a.free(forged);
    try check(source, forged, "    ldx $c800\n    lda $c800\n", end, null);
}

test "stack register values accept alternate pointer fields without forwarding them" {
    const configured = try std.mem.replaceOwned(u8, a, source, "stack in frames;", "stack in frames zp sp 0xe0 fp 0xe2;");
    defer a.free(configured);
    const prefix = "zeropage_stack_sp = $e0\nzeropage_stack_fp = $e2\n* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
    try check(configured, prefix, "    ldx $c800\n    lda $c800\n", end, "    ldx $c800\n    txa\n");
}

test "stack register values accept only the complete unchanged runtime overflow packet" {
    const trap = "; zeropage_section_begin owner=runtime kind=code\nzeropage_stack_overflow_trap:\n    brk\n    jmp zeropage_stack_overflow_trap\n; zeropage_section_end owner=runtime kind=code\n";
    try check(source, header, "    ldx $c800\n    lda $c800\n", end ++ trap, "    ldx $c800\n    txa\n");
    for ([_][2][]const u8{
        .{ "owner=runtime", "owner=function:f" },
        .{ "    brk\n", "extra_entry:\n    brk\n" },
        .{ "    brk\n", "    brk\n    nop\n" },
        .{ "    brk\n", "    rti\n" },
        .{ "zeropage_stack_overflow_trap", "arbitrary_trap" },
    }) |edit| {
        const changed = try std.mem.replaceOwned(u8, a, end ++ trap, edit[0], edit[1]);
        defer a.free(changed);
        try check(source, header, "    ldx $c800\n    lda $c800\n", changed, null);
    }
    try check(source, header, "    ldx $c800\n    brk\n    lda $c800\n", end ++ trap, null);
}
