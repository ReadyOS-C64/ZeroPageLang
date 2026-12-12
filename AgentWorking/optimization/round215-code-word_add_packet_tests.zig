const std = @import("std");
const parser = @import("parser.zig");
const pass = @import("codegen/tass64/word_add_packets.zig");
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
        try std.testing.expectEqualStrings(output, result orelse return error.ExpectedWordPacket);
    } else try std.testing.expect(result == null);
}

const commute = "    sta $c820\n    stx $c821\n    ldx $c811\n    lda $c810\n    clc\n    adc $c820\n    tay\n    txa\n    adc $c821\n    tax\n    tya\n";
const commuted = "    sta $c820\n    stx $c821\n    clc\n    adc $c810\n    tay\n    txa\n    adc $c811\n    tax\n    tya\n";
const double = "    sta $c820\n    stx $c821\n    clc\n    adc $c820\n    tay\n    txa\n    adc $c821\n    tax\n    tya\n";
const doubled = "    sta $c820\n    stx $c821\n    asl\n    tay\n    txa\n    rol\n    tax\n    tya\n";
const hardware_double = "    sta $c820\n    stx $c821\n    clc\n    adc $c820\n    pha\n    txa\n    adc $c821\n    tax\n    pla\n";
const hardware_doubled = "    sta $c820\n    stx $c821\n    asl\n    pha\n    txa\n    rol\n    tax\n    pla\n";

test "R215 word packets retain actual PHA PLA stores and binary low carry" {
    try check(source, prefix, hardware_double ++ "    clv\n", hardware_doubled ++ "    clv\n");
    try check(source, prefix, hardware_double ++ hardware_double, hardware_doubled ++ hardware_double);
    const input = "    sta $c820\n    stx $c821\n    ldx $c811\n    lda $c810\n    clc\n    adc $c820\n    pha\n    txa\n    adc $c821\n    tax\n    pla\n";
    try check(source, prefix, input, "    sta $c820\n    stx $c821\n    clc\n    adc $c810\n    pha\n    txa\n    adc $c811\n    tax\n    pla\n");
}

test "R215 hardware word packets reject live overflow and interior source events" {
    try check(source, prefix, hardware_double, null);
    try check(source, prefix, hardware_double ++ "    bvs done\ndone:\n", null);
    try check(source, prefix, hardware_double ++ "; zeropage_unknown_source_event\n    clv\n", null);
    const inside = try std.mem.replaceOwned(u8, a, hardware_double, "    pha\n", "; zeropage_private_parameter_store caller=f owner=f binding=v label=f_v byte=1 register=c\n    pha\n");
    defer a.free(inside);
    const inside_body = try std.mem.concat(a, u8, &.{ inside, "    clv\n" });
    defer a.free(inside_body);
    try check(source, prefix, inside_body, null);
}

test "R215 hardware word packets keep hardware observers and alternate entries protected" {
    const observer = try std.mem.replaceOwned(u8, a, source, "f();", "f();const p:*volatile u8=@ptrFromInt(0x01ff);_=p.*;");
    defer a.free(observer);
    try check(observer, prefix, hardware_double ++ "    clv\n", null);
    const alternate = try std.mem.replaceOwned(u8, a, hardware_double, "    pha\n", "inside:\n    pha\n");
    defer a.free(alternate);
    const alternate_body = try std.mem.concat(a, u8, &.{ alternate, "    clv\n" });
    defer a.free(alternate_body);
    try check(source, prefix, alternate_body, null);
}

test "word addition packet commutes private words while retaining stores and all flags" {
    try check(source, prefix, commute, commuted);
    try check(source, prefix, commute ++ "    bvs done\ndone:\n", commuted ++ "    bvs done\ndone:\n");
}

test "word addition packet doubles only with dead overflow preserving carry and low NZ" {
    try check(source, prefix, double ++ "    clv\n", doubled ++ "    clv\n");
    try check(source, prefix, double, null);
    try check(source, prefix, double ++ "    bvc done\ndone:\n", null);
}

test "word addition packet restores final overflow definition before proving earlier doubling" {
    try check(source, prefix, double ++ double, doubled ++ double);
    try check(source, prefix, double ++ double ++ "    clv\n", doubled ++ doubled ++ "    clv\n");
}

test "word addition packet rejects split words mismatched temporaries and alternate entries" {
    for ([_][2][]const u8{ .{ "stx $c821", "stx $c822" }, .{ "adc $c821", "adc $c823" }, .{ "ldx $c811", "ldx $c812" }, .{ "    clc", "inside:\n    clc" }, .{ "adc $c820", "sbc $c820" } }) |pair| {
        const body = try std.mem.replaceOwned(u8, a, commute, pair[0], pair[1]);
        defer a.free(body);
        try check(source, prefix, body, null);
    }
}

test "word addition packet rejects MMIO visible ROM unknown and indexed reads" {
    for ([_][2][]const u8{ .{ "$c811", "$d811" }, .{ "$c810", "$a100" }, .{ "$c810", "unknown" }, .{ "$c810", "$c810,x" } }) |pair| {
        const body = try std.mem.replaceOwned(u8, a, commute, pair[0], pair[1]);
        defer a.free(body);
        try check(source, prefix, body, null);
    }
}

test "word addition packet keeps public memory code and hardware observers protected" {
    try check(source ++ "\nexport fn public() void {}", prefix, commute, null);
    for ([_][]const u8{ "0xc800", "0x0100", "0x2000", "0x00f7" }) |address| {
        const main = try std.fmt.allocPrint(a, "f();const p:*volatile u8=@ptrFromInt({s});_=p.*;", .{address});
        defer a.free(main);
        const text = try std.mem.replaceOwned(u8, a, source, "f();", main);
        defer a.free(text);
        try check(text, prefix, commute, null);
    }
}

test "word addition packet supports literal source words with exact operand flags" {
    const hi = try std.mem.replaceOwned(u8, a, commute, "ldx $c811", "ldx #$80");
    defer a.free(hi);
    const body = try std.mem.replaceOwned(u8, a, hi, "lda $c810", "lda #$ff");
    defer a.free(body);
    try check(source, prefix, body, "    sta $c820\n    stx $c821\n    clc\n    adc #$ff\n    tay\n    txa\n    adc #$80\n    tax\n    tya\n");
}

test "word addition packet supports ordinary static owned words and adjacent alias labels" {
    const parsed = try parser.parseSource(a, "fn f() callconv(.static) void {} export fn main() void {f();}");
    defer parsed.deinit(a);
    const head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
    const data = "; zeropage_section_begin owner=function:f kind=static_frame\nf_tmp:\n    .byte 0\nf_tmp_hi:\n    .byte 0\nf_other:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
    const bodies = [_][2][]const u8{ .{ commute, commuted }, .{ double ++ "    clv\n", doubled ++ "    clv\n" } };
    for (bodies) |b| {
        var values: [2][]u8 = undefined;
        for (b, 0..) |text, index| {
            var value = try a.dupe(u8, text);
            for ([_][2][]const u8{ .{ "$c820", "f_tmp" }, .{ "$c821", "f_tmp_hi" }, .{ "$c810", "f_other" }, .{ "$c811", "f_other+1" } }) |pair| {
                const next = try std.mem.replaceOwned(u8, a, value, pair[0], pair[1]);
                a.free(value);
                value = next;
            }
            values[index] = value;
        }
        defer for (values) |value| a.free(value);
        const input = try std.mem.concat(a, u8, &.{ head, values[0], suffix, data });
        defer a.free(input);
        const expected = try std.mem.concat(a, u8, &.{ head, values[1], suffix, data });
        defer a.free(expected);
        const result = try pass.rewrite(a, parsed.program, input);
        defer if (result) |value| a.free(value);
        try std.testing.expectEqualStrings(expected, result orelse return error.ExpectedStaticWordPacket);
    }
}

test "word addition packet supports one constant half without accepting indexed bytes" {
    const high = try std.mem.replaceOwned(u8, a, commute, "ldx $c811", "ldx #0");
    defer a.free(high);
    try check(source, prefix, high, "    sta $c820\n    stx $c821\n    clc\n    adc $c810\n    tay\n    txa\n    adc #0\n    tax\n    tya\n");
    const low = try std.mem.replaceOwned(u8, a, commute, "lda $c810", "lda #0");
    defer a.free(low);
    try check(source, prefix, low, "    sta $c820\n    stx $c821\n    clc\n    adc #0\n    tay\n    txa\n    adc $c811\n    tax\n    tya\n");
    for ([_][2][]const u8{ .{ "lda $c810", "lda $c810,x" }, .{ "lda $c810", "lda $d810" }, .{ "lda $c810", "lda unknown" } }) |pair| {
        const body = try std.mem.replaceOwned(u8, a, high, pair[0], pair[1]);
        defer a.free(body);
        try check(source, prefix, body, null);
    }
}
