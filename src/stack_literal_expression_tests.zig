const std = @import("std");
const parser = @import("parser.zig");
const emitter = @import("codegen/tass64/emitter.zig");
const frames = @import("codegen/tass64/frame_layout.zig");
const a = std.testing.allocator;
const prefix = "memory { region frames:c64 at 0xc800 size 256; stack in frames; image prg { address_limit=0xc000; } }\n";
const functions =
    \\fn word(v:u16) callconv(.stack) u16 { return v; }
    \\fn byte(v:u8) callconv(.stack) u8 { return v; }
    \\fn add(v:u16) callconv(.stack) u16 { return word(v)+0x8103; }
    \\fn sub(v:u16) callconv(.stack) u16 { return word(v)-0x8103; }
    \\fn left(v:u16) callconv(.stack) u16 { return 0x100+word(v); }
    \\fn narrow(v:u8) callconv(.stack) u8 { return byte(v)+17; }
    \\fn mixed(v:u8) callconv(.stack) u16 { return byte(v)+256; }
;
const main = "export fn main() void { _=add(65535); _=sub(0); _=left(255); _=narrow(255); _=mixed(255); }";

fn emit(source: []const u8) ![]u8 {
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    return emitter.emitProgram(a, parsed.program);
}

test "stack literal expression selects word byte mixed and commuted immediate arithmetic" {
    const text = try emit(prefix ++ functions ++ main);
    defer a.free(text);
    try std.testing.expectEqual(@as(usize, 5), std.mem.count(u8, text, "; zeropage_stack_literal owner="));
    try std.testing.expect(std.mem.indexOf(u8, text, "    adc #$03\n    tay\n    txa\n    adc #$81\n    tax\n    tya\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "    sbc #$03\n    tay\n    txa\n    sbc #$81\n    tax\n    tya\n") != null);
    try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, text, "jsr word\n"));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, text, "jsr byte\n"));
}

test "stack literal expression omits unused compiler scratch and retains parameter offsets" {
    const parsed = try parser.parseSource(a, prefix ++ functions ++ main);
    defer parsed.deinit(a);
    for ([_]struct { name: []const u8, bytes: u16, scratch: u16 }{
        .{ .name = "add", .bytes = 2, .scratch = 0 },
        .{ .name = "left", .bytes = 2, .scratch = 0 },
        .{ .name = "narrow", .bytes = 1, .scratch = 0 },
        .{ .name = "mixed", .bytes = 1, .scratch = 0 },
    }) |expected| {
        var layout = try frames.planFunction(a, parsed.program, parsed.program.findFunction(expected.name).?, .stack);
        defer layout.deinit(a);
        try std.testing.expectEqual(expected.bytes, layout.byte_size);
        try std.testing.expectEqual(@as(u16, 0), layout.findSlot("v").?.offset);
        try std.testing.expectEqual(expected.scratch, if (layout.findSlot("zeropage_math_tmp")) |slot| slot.size else @as(u16, 0));
    }
    const text = try emitter.emitProgram(a, parsed.program);
    defer a.free(text);
    try std.testing.expect(std.mem.indexOf(u8, text, "; zeropage_stack_literal owner=add") != null);
}

test "stack literal expression unknown recursive FP preserves relative result Y" {
    const text = try emit(prefix ++
        "fn rec(v:u16,n:u8) callconv(.stack) u16 { if(n==0){return v;} return rec(v,n-1)+0x8103; }" ++
        "export fn main() void { _=rec(255,3); }");
    defer a.free(text);
    try std.testing.expect(std.mem.indexOf(u8, text, "; zeropage_stack_literal owner=rec") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "    adc #$03\n    pha\n    txa\n    ldy #$07\n    adc #$81\n    tax\n    pla\n") != null);
}

test "stack literal expression specializes literal LHS subtraction and keeps nonliteral fallback" {
    const text = try emit(prefix ++
        "fn word(v:u16) callconv(.stack) u16 { return v; }" ++
        "fn left(v:u16) callconv(.stack) u16 { return 256-word(v); }" ++
        "fn other(v:u16) callconv(.stack) u16 { return word(v)+word(v); }" ++
        "export fn main() void { _=left(7); _=other(7); }");
    defer a.free(text);
    try std.testing.expect(std.mem.indexOf(u8, text, "; zeropage_stack_literal owner=left") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "; zeropage_stack_literal owner=other") == null);
    try std.testing.expect(std.mem.indexOf(u8, text, "    pha\n    txa\n    pha\n") != null);
}

test "stack literal expression declines physical software and code observers" {
    for ([_][]const u8{ "0x0100", "0xc800", "0x081c", "0x00f7" }) |address| {
        const tail = try std.fmt.allocPrint(a, "export fn main() void {{ _=add(7);const p:*volatile u8=@ptrFromInt({s});_=p.*; }}", .{address});
        defer a.free(tail);
        const source = try std.mem.concat(a, u8, &.{ prefix, functions, tail });
        defer a.free(source);
        const text = try emit(source);
        defer a.free(text);
        try std.testing.expect(std.mem.indexOf(u8, text, "; zeropage_stack_literal owner=") == null);
    }
    const text = try emit(prefix ++ functions ++ "export fn main() void { _=add(7);\nasm {\n nop\n}\n}");
    defer a.free(text);
    try std.testing.expect(std.mem.indexOf(u8, text, "; zeropage_stack_literal owner=") == null);
}
