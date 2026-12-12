const std = @import("std");
const parser = @import("parser.zig");
const pass = @import("codegen/tass64/arena_local_stores.zig");
const a = std.testing.allocator;
const source = "memory {region frames:c64 at 0xc800 size 256;stack in frames;image prg {address_limit=0xc000;}}\nfn f(param:u16) callconv(.stack) void {var value:u16=0;_=value;_=param;} export fn main() void {f(1);}";
const prefix = "zeropage_stack_sp = $f7\nzeropage_stack_fp = $f9\n* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    lda #0\n    sta zeropage_stack_fp\n    lda #4\n    sta zeropage_stack_sp\n    lda #$c8\n    sta zeropage_stack_sp+1\n    sta zeropage_stack_fp+1\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const suffix = "    rts\n; zeropage_section_end owner=function:f kind=code\n";
fn check(text: []const u8, head: []const u8, body: []const u8, tail: []const u8, count: usize) !void {
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ head, body, tail });
    defer a.free(input);
    const result = try pass.rewrite(a, parsed.program, input);
    defer if (result) |value| a.free(value);
    if (count == 0) {
        if (result != null) std.debug.print("unexpected arena rewrite: {s}\n", .{body});
        try std.testing.expect(result == null);
        return;
    }
    const output = result orelse return error.ExpectedArenaStoreRemoval;
    try std.testing.expectEqual(count, std.mem.count(u8, output, "; zeropage_private_arena_store owner=f binding=value offset=2 width=2 "));
    // Only the certified numeric stores may differ; every producer, flag
    // consumer, parameter/other write, label and declaration must remain.
    var old = std.mem.splitScalar(u8, input, '\n');
    var new = std.mem.splitScalar(u8, output, '\n');
    var actual: usize = 0;
    while (old.next()) |line| {
        const after = new.next() orelse return error.MissingOutput;
        if (std.mem.eql(u8, line, after)) continue;
        try std.testing.expect(std.mem.startsWith(u8, after, "    ; zeropage_private_arena_store owner=f binding=value offset=2 width=2 "));
        try std.testing.expect(std.mem.startsWith(u8, line, "    sta $c8") or std.mem.startsWith(u8, line, "    stx $c8") or std.mem.startsWith(u8, line, "    sty $c8") or std.mem.startsWith(u8, line, "    stx $c900"));
        actual += 1;
    }
    try std.testing.expect(new.next() == null);
    try std.testing.expectEqual(count, actual);
}

test "arena locals remove only complete unread typed local stores preserving all producers and flags" {
    try check(source, prefix, "    lda $c100\n    ldx #$80\n    sta $c800\n    stx $c801\n    sta $c802\n    stx $c803\n    tay\n    sta $c802\n    sty $c803\n    bmi done\ndone:\n", suffix, 4);
}
test "arena locals preserve both halves for direct indirect RMW and cross helper reads" {
    for ([_][]const u8{ "    lda $c802\n", "    adc $c803\n", "    inc $c802\n", "    ldy #3\n    lda (zeropage_stack_fp),y\n" }) |read| {
        const body = try std.mem.concat(a, u8, &.{ "    sta $c802\n    stx $c803\n", read });
        defer a.free(body);
        try check(source, prefix, body, suffix, 0);
    }
    try check(source ++ " fn g() void {}", prefix, "    sta $c802\n    stx $c803\n    jsr g\n", suffix ++ "; zeropage_section_begin owner=function:g kind=code\ng:\n    lda $c802\n    rts\n; zeropage_section_end owner=function:g kind=code\n", 0);
}
test "arena locals require declared local ownership and actual complete entry allocation" {
    const no_local = try std.mem.replaceOwned(u8, a, source, "var value:u16=0;_=value;", "");
    defer a.free(no_local);
    try check(no_local, prefix, "    sta $c802\n    stx $c803\n", suffix, 0);
    const too_small = try std.mem.replaceOwned(u8, a, prefix, "    lda #4\n", "    lda #2\n");
    defer a.free(too_small);
    try check(source, too_small, "    sta $c802\n    stx $c803\n", suffix, 0);
    try check(source, prefix, "    sta $c800\n    stx $c801\n    sta $c804\n", suffix, 0);
}
test "arena locals decline mixed entry FP and temporary mismatched FP stores" {
    const mixed = try std.mem.replaceOwned(u8, a, prefix, "    jsr f\n    rts\n", "    jsr f\n    lda #16\n    sta zeropage_stack_fp\n    lda #20\n    sta zeropage_stack_sp\n    jsr f\n    rts\n");
    defer a.free(mixed);
    try check(source, mixed, "    sta $c802\n    stx $c803\n", suffix, 0);
    try check(source, prefix, "    lda #4\n    sta zeropage_stack_fp\n    sta $c802\n    stx $c803\n", suffix, 0);
}
test "arena locals preserve unknown addresses other-owner writes and opaque effects" {
    for ([_][]const u8{ "    ldy $c100\n    lda (zeropage_stack_fp),y\n", "    lda $d020\n", "    jsr opaque\n", "    tsx\n" }) |effect| {
        const body = try std.mem.concat(a, u8, &.{ "    sta $c802\n    stx $c803\n", effect });
        defer a.free(body);
        try check(source, prefix, body, suffix, 0);
    }
    try check(source ++ " fn g() void {}", prefix, "    sta $c802\n    stx $c803\n    jsr g\n", suffix ++ "; zeropage_section_begin owner=function:g kind=code\ng:\n    sta $c802\n    rts\n; zeropage_section_end owner=function:g kind=code\n", 0);
}
test "arena locals keep public and source arena image hardware observers" {
    const body = "    sta $c802\n    stx $c803\n";
    try check(source ++ " export fn external() void {}", prefix, body, suffix, 0);
    for ([_][]const u8{ "0xc802", "0x2000", "0x0100", "0x00f7" }) |address| {
        const main = try std.fmt.allocPrint(a, "f(1);const p:*volatile u8=@ptrFromInt({s});_=p.*;", .{address});
        defer a.free(main);
        const text = try std.mem.replaceOwned(u8, a, source, "f(1);", main);
        defer a.free(text);
        try check(text, prefix, body, suffix, 0);
    }
}
test "arena locals support page crossing exact fit and disjoint indirect parameter reads" {
    try check(source, prefix, "    ldy #0\n    lda (zeropage_stack_fp),y\n    sta $c802\n    stx $c803\n", suffix, 2);
    const text = try std.mem.replaceOwned(u8, a, source, "at 0xc800 size 256", "at 0xc8fd size 4");
    defer a.free(text);
    const head = "zeropage_stack_sp = $f7\nzeropage_stack_fp = $f9\n* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    lda #$fd\n    sta zeropage_stack_fp\n    lda #$c8\n    sta zeropage_stack_fp+1\n    lda #1\n    sta zeropage_stack_sp\n    lda #$c9\n    sta zeropage_stack_sp+1\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
    try check(text, head, "    sta $c8ff\n    stx $c900\n", suffix, 2);
    const small = try std.mem.replaceOwned(u8, a, text, "size 4", "size 3");
    defer a.free(small);
    try check(small, head, "    sta $c8ff\n    stx $c900\n", suffix, 0);
}
