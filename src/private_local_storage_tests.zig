const std = @import("std");
const parser = @import("parser.zig");
const pass = @import("codegen/tass64/private_local_stores.zig");
const a = std.testing.allocator;
const source = "fn f(param:u8) callconv(.static) void {var value:u16=0;_=value;_=param;} export fn main() void {f(1);}";
const head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const tail = "    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_param:\n    .byte 0\nf_value:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
fn check(text: []const u8, body: []const u8, data: []const u8, stores: usize, storage: usize) !void {
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ head, body, data });
    defer a.free(input);
    const result = try pass.rewriteWithStorage(a, parsed.program, input);
    defer if (result) |value| a.free(value);
    if (stores == 0) {
        try std.testing.expect(result == null);
        return;
    }
    const output = result orelse return error.ExpectedRewrite;
    try std.testing.expectEqual(stores, std.mem.count(u8, output, "; zeropage_private_local_store "));
    try std.testing.expectEqual(storage, std.mem.count(u8, output, "; zeropage_elided_static_local "));
    try std.testing.expectEqual(storage, std.mem.count(u8, output, "; zeropage_elided_static_allocation"));
    try std.testing.expect(std.mem.indexOf(u8, output, "f_param:\n    .byte 0") != null);
    try std.testing.expectEqual(storage == 0, std.mem.indexOf(u8, output, "\nf_value:\n") != null);
    // No executable instruction/producer or other object's data may change.
    var old = std.mem.splitScalar(u8, input, '\n');
    var new = std.mem.splitScalar(u8, output, '\n');
    var changes: usize = 0;
    while (old.next()) |line| {
        const after = new.next() orelse return error.MissingLine;
        if (std.mem.eql(u8, line, after)) continue;
        try std.testing.expect(std.mem.startsWith(u8, after, "    ; zeropage_private_local_store ") or
            std.mem.startsWith(u8, after, "    ; zeropage_elided_static_local ") or
            std.mem.eql(u8, after, "    ; zeropage_elided_static_allocation"));
        changes += 1;
    }
    try std.testing.expect(new.next() == null);
    try std.testing.expectEqual(stores + 2 * storage, changes);
}
test "private storage reclaims exact word local preserving parameters producers flags and source records" {
    try check(source, "    lda $c100\n    ldx #$80\n    sta f_value\n    stx f_value+1\n    bmi done\ndone:\n", tail, 2, 1);
}
test "private storage reclaims byte before live neighbor with exact source ownership" {
    const text = "fn f(param:u8) callconv(.static) void {var value:u8=0;var other:u16=1;_=value;_=other;_=param;} export fn main() void {f(1);}";
    const data = try std.mem.replaceOwned(u8, a, tail, "f_value:\n    .word 0", "f_value:\n    .byte 0\nf_other:\n    .word 0");
    defer a.free(data);
    try check(text, "    lda $c100\n    sta f_value\n    lda f_other\n    ldx f_other+1\n", data, 1, 1);
}
test "private storage keeps padding oversized and noncanonical allocations while still eliminating writes" {
    for ([_][]const u8{ ".word 0,0", ".word $0000", ".word 0\n    .byte 0" }) |declaration| {
        const data = try std.mem.replaceOwned(u8, a, tail, ".word 0", declaration);
        defer a.free(data);
        try check(source, "    sta f_value\n    stx f_value+1\n", data, 2, 0);
    }
}
test "private storage retains coalesced aliases and either half's reads RMW or unknown indexing" {
    const alias = try std.mem.replaceOwned(u8, a, tail, "f_value:\n", "f_alias:\nf_value:\n");
    defer a.free(alias);
    try check(source, "    sta f_value\n    stx f_value+1\n", alias, 0, 0);
    for ([_][]const u8{ "    lda f_value\n", "    ldx f_value+1\n", "    inc f_value\n", "    ldy $c100\n    lda f_value,y\n" }) |read| {
        const body = try std.mem.concat(a, u8, &.{ "    sta f_value\n    stx f_value+1\n", read });
        defer a.free(body);
        try check(source, body, tail, 0, 0);
    }
}
test "private storage keeps escaping address and data pointer references" {
    for ([_][]const u8{ "alias = f_value\n", "pointer:\n    .word f_value\n" }) |escape| {
        const data = try std.mem.concat(a, u8, &.{ tail, escape });
        defer a.free(data);
        try check(source, "    sta f_value\n    stx f_value+1\n", data, 0, 0);
    }
    try check(source, "    sta f_value\n    stx f_value+1\n    lda #<f_value\n", tail, 0, 0);
}
test "private storage keeps public interfaces and source image or hardware observers" {
    try check(source ++ " export fn external() void {}", "    sta f_value\n    stx f_value+1\n", tail, 0, 0);
    for ([_][]const u8{ "0x2000", "0x0100" }) |address| {
        const main = try std.fmt.allocPrint(a, "f(1);const p:*volatile u8=@ptrFromInt({s});_=p.*;", .{address});
        defer a.free(main);
        const text = try std.mem.replaceOwned(u8, a, source, "f(1);", main);
        defer a.free(text);
        try check(text, "    sta f_value\n    stx f_value+1\n", tail, 0, 0);
    }
}
test "private storage does not infer locals from a compiler looking label" {
    const no_local = "fn f(param:u8) callconv(.static) void {_=param;} export fn main() void {f(1);}";
    try check(no_local, "    sta f_value\n    stx f_value+1\n", tail, 0, 0);
}
