const std = @import("std");
const parser = @import("parser.zig");
const pass = @import("codegen/tass64/private_local_stores.zig");
const a = std.testing.allocator;
const source = "fn f(param:u8) callconv(.static) void {var value:u16=0;_=value;_=param;} export fn main() void {f(1);}";
const prefix = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const suffix = "    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_param:\n    .byte 0\nf_value:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n";

fn check(text: []const u8, body: []const u8, tail: []const u8, drops: usize) !void {
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ prefix, body, tail });
    defer a.free(input);
    const result = try pass.rewrite(a, parsed.program, input);
    defer if (result) |value| a.free(value);
    if (drops == 0) {
        if (result != null) std.debug.print("unexpected store rewrite: {s}\n", .{body});
        try std.testing.expect(result == null);
        return;
    }
    const output = result orelse return error.ExpectedPrivateStoreElision;
    try std.testing.expectEqual(drops, std.mem.count(u8, output, "; zeropage_private_local_store owner=f binding=value label=f_value "));
    // Every differing line must be exactly an owned byte store replaced by
    // its matching zero-byte assignment marker. No producer/label/data changes.
    var old = std.mem.splitScalar(u8, input, '\n');
    var new = std.mem.splitScalar(u8, output, '\n');
    var removed: usize = 0;
    while (old.next()) |line| {
        const changed = new.next() orelse return error.MissingOutputLine;
        if (std.mem.eql(u8, line, changed)) continue;
        const low = std.mem.endsWith(u8, line, " f_value");
        const high = std.mem.endsWith(u8, line, " f_value+1");
        try std.testing.expect(low or high);
        const reg: u8 = if (std.mem.startsWith(u8, line, "    sta ")) 'a' else if (std.mem.startsWith(u8, line, "    stx ")) 'x' else if (std.mem.startsWith(u8, line, "    sty ")) 'y' else return error.RemovedNonStore;
        const marker = try std.fmt.allocPrint(a, "    ; zeropage_private_local_store owner=f binding=value label=f_value byte={d} register={c}", .{ @as(u8, if (high) 1 else 0), reg });
        defer a.free(marker);
        try std.testing.expectEqualStrings(marker, changed);
        removed += 1;
    }
    try std.testing.expect(new.next() == null);
    try std.testing.expectEqual(drops, removed);
}

test "private locals remove whole unread scalar writes with producers flags and allocation retained" {
    try check(source, "    lda $c100\n    ldx #$80\n    sta f_value\n    stx f_value+1\n    tay\n    sta f_value\n    sty f_value+1\n    bmi done\ndone:\n", suffix, 4);
}

test "private locals retain both word halves for any low high arithmetic or RMW read" {
    for ([_][]const u8{ "    lda f_value\n", "    ldx f_value+1\n", "    cmp f_value\n", "    adc f_value+1\n", "    inc f_value\n", "    ldy f_value+1\n" }) |read| {
        const body = try std.mem.concat(a, u8, &.{ "    sta f_value\n    stx f_value+1\n", read });
        defer a.free(body);
        try check(source, body, suffix, 0);
    }
}

test "private locals audit cross helper branch loop and address escape reads" {
    const body = "    sta f_value\n    stx f_value+1\n";
    for ([_][]const u8{ "    lda $c100\n    beq later\n    jmp done\nlater:\n    lda f_value\ndone:\n", "loop:\n    lda f_value\n    bne loop\n", "    lda #<f_value\n", "    lda f_value-1,x\n" }) |read| {
        const full = try std.mem.concat(a, u8, &.{ body, read });
        defer a.free(full);
        try check(source, full, suffix, 0);
    }
    const tail = suffix ++ "; zeropage_section_begin owner=function:g kind=code\ng:\n    lda f_value+1\n    rts\n; zeropage_section_end owner=function:g kind=code\n";
    try check(source ++ " fn g() void {}", body, tail, 0);
    try check(source, body, suffix ++ "alias = f_value\n", 0);
    try check(source, body, suffix ++ "pointer:\n    .word f_value\n", 0);
}

test "private locals retain parameters return storage and unproved symbolic slots" {
    try check(source, "    sta f_param\n    sta compiler_tmp\n    sta f_value\n    stx f_value+1\n", suffix ++ "; zeropage_section_begin owner=compiler kind=scratch\ncompiler_tmp:\n    .byte 0\n; zeropage_section_end owner=compiler kind=scratch\n", 2);
    const no_local = "fn f(param:u8) callconv(.static) void {_=param;} export fn main() void {f(1);}";
    try check(no_local, "    sta f_value\n", suffix, 0);
    const short = try std.mem.replaceOwned(u8, a, suffix, "    .word 0\n", "    .byte 0\n");
    defer a.free(short);
    try check(source, "    sta f_value\n", short, 0);
    const wrong_owner = try std.mem.replaceOwned(u8, a, suffix, "owner=function:f kind=static_frame", "owner=function:g kind=static_frame");
    defer a.free(wrong_owner);
    try check(source, "    sta f_value\n", wrong_owner, 0);
}

test "private locals require complete disjoint effective addresses and closed effects" {
    try check(source, "    ldy #0\n    lda $c100,y\n    sta f_value\n    stx f_value+1\n", suffix, 2);
    // Status publication is retained exactly; removing STA/STX changes no flag.
    try check(source, "    php\n    pla\n    sta f_value\n    stx f_value+1\n", suffix, 2);
    for ([_][]const u8{ "    ldy $c100\n    lda $c100,y\n", "    lda (unknown),y\n", "    lda $200a\n", "    jsr opaque\n", "    tsx\n", "    lda $d020\n" }) |effect| {
        const body = try std.mem.concat(a, u8, &.{ effect, "    sta f_value\n    stx f_value+1\n" });
        defer a.free(body);
        try check(source, body, suffix, 0);
    }
}

test "private locals preserve exported module and source observer domains" {
    const body = "    sta f_value\n    stx f_value+1\n";
    try check(source ++ " export fn external() void {}", body, suffix, 0);
    for ([_][]const u8{ "0x2000", "0x0100" }) |address| {
        const main = try std.fmt.allocPrint(a, "f(1);const p:*volatile u8=@ptrFromInt({s});_=p.*;", .{address});
        defer a.free(main);
        const text = try std.mem.replaceOwned(u8, a, source, "f(1);", main);
        defer a.free(text);
        try check(text, body, suffix, 0);
    }
}

test "private locals require an unambiguous source object rather than coalesced label aliases" {
    const tail = try std.mem.replaceOwned(u8, a, suffix, "f_value:\n", "alias:\nf_value:\n");
    defer a.free(tail);
    try check(source, "    sta f_value\n    stx f_value+1\n", tail, 0);
}
