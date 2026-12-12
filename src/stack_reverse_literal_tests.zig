const std = @import("std");
const parser = @import("parser.zig");
const emitter = @import("codegen/tass64/emitter.zig");
const frames = @import("codegen/tass64/frame_layout.zig");
const a = std.testing.allocator;
const prefix = "memory { region frames:c64 at 0xc800 size 256; stack in frames; image prg { address_limit=0xc000; } }\n";

fn emit(source: []const u8) ![]u8 {
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    return emitter.emitProgram(a, parsed.program);
}

test "reverse literal stack math selects word byte and widened operations once" {
    const text = try emit(prefix ++
        "fn word(v:u16) callconv(.stack) u16 { return v; }" ++
        "fn byte(v:u8) callconv(.stack) u8 { return v; }" ++
        "fn flip(v:u16) callconv(.stack) u16 { return 0x8103-word(v); }" ++
        "fn narrow(v:u8) callconv(.stack) u8 { return 17-byte(v); }" ++
        "fn mixed(v:u8) callconv(.stack) u16 { return 256-byte(v); }" ++
        "export fn main() void { _=flip(65535);_=narrow(255);_=mixed(255); }");
    defer a.free(text);
    try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, text, "op=rsub"));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, text, "jsr word\n"));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, text, "jsr byte\n"));
    try std.testing.expect(std.mem.indexOf(u8, text, "    sec\n    eor #$ff\n    adc #$03\n    tay\n    txa\n    eor #$ff\n    adc #$81\n    tax\n    tya\n") != null);
    // The old byte ALU used relative scratch even with a known frame base.
    try std.testing.expect(std.mem.indexOf(u8, text, "    ldy #$01\n    sec\n    eor #$ff\n    adc #$11\n") != null);
}

test "reverse literal zero low byte still performs complement plus carry" {
    const text = try emit(prefix ++
        "fn flip(v:u16) callconv(.stack) u16 { return 256-v; }" ++
        "export fn main() void { _=flip(255); }");
    defer a.free(text);
    try std.testing.expect(std.mem.indexOf(u8, text, "    sec\n    eor #$ff\n    adc #$00\n") != null);
}

test "reverse literal stack allocation omits only unused math cells" {
    const parsed = try parser.parseSource(a, prefix ++
        "fn word(v:u16) callconv(.stack) u16 { return v; }" ++
        "fn flip(v:u16) callconv(.stack) u16 { return 256-word(v); }" ++
        "fn other(v:u16) callconv(.stack) u16 { return word(v)-word(v); }" ++
        "export fn main() void { _=flip(255);_=other(255); }");
    defer parsed.deinit(a);
    for ([_]struct { name: []const u8, size: u16, scratch: bool }{
        .{ .name = "flip", .size = 2, .scratch = false },
        .{ .name = "other", .size = 4, .scratch = true },
    }) |row| {
        const layout = try frames.planFunction(a, parsed.program, parsed.program.findFunction(row.name).?, .stack);
        defer layout.deinit(a);
        try std.testing.expectEqual(@as(u16, 0), layout.findSlot("v").?.offset);
        try std.testing.expectEqual(row.scratch, layout.findSlot("zeropage_math_tmp") != null);
        try std.testing.expectEqual(row.size, layout.byte_size);
    }
}

test "reverse literal recursive unknown FP retains offset Y convention" {
    const text = try emit(prefix ++
        "fn rec(v:u16,n:u8) callconv(.stack) u16 { if(n==0){return v;}return 0x8103-rec(v,n-1); }" ++
        "export fn main() void { _=rec(65535,3); }");
    defer a.free(text);
    try std.testing.expect(std.mem.indexOf(u8, text, "    sec\n    eor #$ff\n    adc #$03\n    tay\n    txa\n    eor #$ff\n    adc #$81\n    tax\n    tya\n    ldy #$07\n    ora #$00\n") != null);
}

test "reverse literal keeps frame code physical stack and public observers staged" {
    const body = "fn flip(v:u16) callconv(.stack) u16 { return 256-v; }";
    for ([_][]const u8{ "0x0100", "0xc800", "0x00f7", "0x081c" }) |address| {
        const source = try std.fmt.allocPrint(a, "{s}{s}export fn main() void {{_=flip(7);const p:*volatile u8=@ptrFromInt({s});_=p.*;}}", .{ prefix, body, address });
        defer a.free(source);
        const text = try emit(source);
        defer a.free(text);
        try std.testing.expect(std.mem.indexOf(u8, text, "op=rsub") == null);
    }
    const text = try emit(prefix ++ body ++ "export fn public(v:u16)u16{return v;}export fn main()void{_=flip(7);}");
    defer a.free(text);
    try std.testing.expect(std.mem.indexOf(u8, text, "op=rsub") == null);
}
