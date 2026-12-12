const std = @import("std");
const parser = @import("parser.zig");
const pass = @import("codegen/tass64/stack_guard_elision.zig");
const a = std.testing.allocator;
const source =
    \\memory { region frames:c64 at 0xc800 size 256; stack in frames; image prg { address_limit=0xc000; } }
    \\fn f() callconv(.stack) void {}
    \\export fn main() void {f();}
;
const prefix = "zeropage_stack_sp = $f7\nzeropage_stack_fp = $f9\n* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n" ++
    "    lda #0\n    sta zeropage_stack_sp\n    sta zeropage_stack_fp\n    lda #$c8\n    sta zeropage_stack_sp+1\n    sta zeropage_stack_fp+1\n    lda #11\n    sta zeropage_stack_sp\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const packet = "    lda zeropage_stack_sp\n    clc\n    adc #9\n    tax\n    lda zeropage_stack_sp+1\n    adc #0\n    cmp #$c9\n    bcc zeropage_stack_guard_0_ok\n    bne zeropage_stack_guard_0_overflow\n    cpx #0\n    beq zeropage_stack_guard_0_ok\nzeropage_stack_guard_0_overflow:\n    jmp zeropage_stack_overflow_trap\nzeropage_stack_guard_0_ok:\n";
const labels = "zeropage_stack_guard_0_overflow:\nzeropage_stack_guard_0_ok:\n";
const kill = "    lda #0\n    ldx #0\n    clc\n    adc #0\n";
const suffix = "    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=runtime kind=code\nzeropage_stack_overflow_trap:\n    brk\n    jmp zeropage_stack_overflow_trap\n; zeropage_section_end owner=runtime kind=code\n";

fn check(text: []const u8, input: []const u8, expected: ?[]const u8) !void {
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const result = try pass.rewrite(a, parsed.program, input);
    defer if (result) |value| a.free(value);
    if (expected) |want| {
        try std.testing.expectEqualStrings(want, result orelse return error.ExpectedGuardElision);
    } else try std.testing.expect(result == null);
}

test "capacity guard removes only safe dead output packet and retains labels trap" {
    try check(source, prefix ++ packet ++ kill ++ suffix, prefix ++ labels ++ kill ++ suffix);
}

test "capacity guard retains every live register and flag output" {
    for ([_][]const u8{ "    sta $c820\n", "    stx $c820\n", "    adc #1\n", "    php\n    pla\n" }) |observer| {
        const input = try std.mem.concat(a, u8, &.{ prefix, packet, observer, kill, suffix });
        defer a.free(input);
        try check(source, input, null);
    }
}

test "capacity guard rejects unknown overflowing and wrapping pointers" {
    for ([_][2][]const u8{
        .{ "    lda #11\n", "    lda $c100\n" },
        .{ "    lda #11\n", "    lda #249\n" },
        .{ "    lda #$c8\n", "    lda #$ff\n" },
    }) |edit| {
        const input = try std.mem.replaceOwned(u8, a, prefix ++ packet ++ kill ++ suffix, edit[0], edit[1]);
        defer a.free(input);
        try check(source, input, null);
    }
}

test "capacity guard requires exact add comparison and entry packet" {
    for ([_][2][]const u8{
        .{ "    clc\n    adc #9", "    sec\n    adc #9" },
        .{ "    cmp #$c9", "    cmp #$ca" },
        .{ "    tax\n", "    tax\nextra_entry:\n" },
        .{ "    beq zeropage_stack_guard_0_ok", "    bne zeropage_stack_guard_0_ok" },
        .{ "    brk\n", "    brk\n    nop\n" },
        .{ "zeropage_stack_guard_0_ok", "zeropage_stack_guard_ok" },
    }) |edit| {
        const input = try std.mem.replaceOwned(u8, a, prefix ++ packet ++ kill ++ suffix, edit[0], edit[1]);
        defer a.free(input);
        try check(source, input, null);
    }
    try check(source, prefix ++ packet ++ kill ++ "    bne zeropage_stack_guard_0_overflow\n" ++ suffix, null);
}

test "capacity guard accepts exact fit while insufficient capacity retains check" {
    for ([_]u16{ 19, 20, 21 }) |capacity| {
        const region = try std.fmt.allocPrint(a, "size {d};", .{capacity});
        defer a.free(region);
        const text = try std.mem.replaceOwned(u8, a, source, "size 256;", region);
        defer a.free(text);
        const cmp = try std.fmt.allocPrint(a, "    cmp #$c8\n", .{});
        defer a.free(cmp);
        const first = try std.mem.replaceOwned(u8, a, prefix ++ packet ++ kill ++ suffix, "    cmp #$c9\n", cmp);
        defer a.free(first);
        const low = try std.fmt.allocPrint(a, "    cpx #{d}\n", .{capacity});
        defer a.free(low);
        const missing_branch = try std.mem.replaceOwned(u8, a, first, "    cpx #0\n", low);
        defer a.free(missing_branch);
        // Especially at capacity 21, omitting the lower-than branch would
        // change a trapping original packet into a successful call.
        try check(text, missing_branch, null);
        const input = try std.mem.replaceOwned(u8, a, missing_branch, "    beq zeropage_stack_guard_0_ok\n", "    beq zeropage_stack_guard_0_ok\n    bcc zeropage_stack_guard_0_ok\n");
        defer a.free(input);
        try check(text, input, if (capacity >= 20) prefix ++ labels ++ kill ++ suffix else null);
    }
}

test "capacity guard preserves observers public roots and actual pointer bindings" {
    try check(source ++ "\nexport fn public() void {}", prefix ++ packet ++ kill ++ suffix, null);
    const observed = try std.mem.replaceOwned(u8, a, source, "f();", "f();const p:*volatile u8=@ptrFromInt(0xc800);_=p.*;");
    defer a.free(observed);
    try check(observed, prefix ++ packet ++ kill ++ suffix, null);
    const forged = try std.mem.replaceOwned(u8, a, prefix ++ packet ++ kill ++ suffix, "zeropage_stack_sp = $f7", "zeropage_stack_sp = $f8");
    defer a.free(forged);
    try check(source, forged, null);
}

test "capacity guard intersects every reached caller including a trapping context" {
    const safe_prefix = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n    rts\n", "    jsr f\n    lda #12\n    sta zeropage_stack_sp\n    jsr f\n    rts\n");
    defer a.free(safe_prefix);
    const safe_input = try std.mem.concat(a, u8, &.{ safe_prefix, packet, kill, suffix });
    defer a.free(safe_input);
    const safe_output = try std.mem.concat(a, u8, &.{ safe_prefix, labels, kill, suffix });
    defer a.free(safe_output);
    try check(source, safe_input, safe_output);
    // The unknown input explores both callers. The unsafe branch terminates
    // at the trap; a later safe context must not erase its guard-entry bound.
    const mixed_prefix = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n    rts\n", "    lda $c100\n    cmp #0\n    beq main_safe\n    lda #249\n    sta zeropage_stack_sp\n    jsr f\n    jmp main_done\nmain_safe:\n    lda #11\n    sta zeropage_stack_sp\n    jsr f\nmain_done:\n    rts\n");
    defer a.free(mixed_prefix);
    const mixed_input = try std.mem.concat(a, u8, &.{ mixed_prefix, packet, kill, suffix });
    defer a.free(mixed_input);
    try check(source, mixed_input, null);
}
