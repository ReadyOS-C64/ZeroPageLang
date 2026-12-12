const std = @import("std");
const parser = @import("parser.zig");
const emitter = @import("codegen/tass64/emitter.zig");
const frames = @import("codegen/tass64/frame_layout.zig");
const states = @import("codegen/tass64/stack_states.zig");
const a = std.testing.allocator;
const prefix = "memory { region frames:c64 at 0xc8fc size 256; stack in frames; image prg { address_limit=0xc000; } }\n";
const functions =
    \\fn add(a:u16,b:u16,n:u8) callconv(.stack) u16 { if(n>0){_=add(a,b,n-1);} return a+b; }
    \\fn sub(a:u16,b:u16,n:u8) callconv(.stack) u16 { if(n>0){_=sub(a,b,n-1);} return a-b; }
    \\fn general(a:u16,b:u16,n:u8) callconv(.stack) u16 { if(n>0){_=general(a,b,n-1);} return (a+b)+(a-b); }
;
const main = "export fn main() void { _=add(65535,1,1); _=sub(0,1,1); _=general(256,255,1); }";

test "relative word arithmetic uses a balanced hardware temporary with exact return Y" {
    const parsed = try parser.parseSource(a, prefix ++ functions ++ main);
    defer parsed.deinit(a);
    const offsets = try states.knownFrameOffsets(a, parsed.program);
    defer a.free(offsets);
    try std.testing.expect(offsets[0] == null and offsets[1] == null and offsets[2] == null);
    const text = try emitter.emitProgram(a, parsed.program);
    defer a.free(text);
    try std.testing.expect(std.mem.indexOf(u8, text, "    adc (zeropage_stack_fp),y\n    pha\n    txa\n    ldy #$03\n    adc (zeropage_stack_fp),y\n    tax\n    ldy #$0b\n    pla\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "    sbc (zeropage_stack_fp),y\n    pha\n    txa\n    ldy #$03\n    sbc (zeropage_stack_fp),y\n    tax\n    ldy #$0b\n    pla\n") != null);
    // A general RHS still has its full published two-byte scratch operand.
    // Only overwriting that operand's low byte with the result is omitted.
    try std.testing.expect(std.mem.indexOf(u8, text, "    adc (zeropage_stack_fp),y\n    pha\n    txa\n    iny\n    adc (zeropage_stack_fp),y\n    tax\n    dey\n    pla\n") != null);
    for (parsed.program.functions[0..3]) |function| {
        const layout = try frames.planFunction(a, parsed.program, function, .stack);
        defer layout.deinit(a);
        const reserved = try frames.planFunctionWithReservedWordScratch(a, parsed.program, function, .stack);
        defer reserved.deinit(a);
        try std.testing.expectEqual(reserved.byte_size, layout.byte_size);
        try std.testing.expectEqualDeep(reserved.findSlot("a"), layout.findSlot("a"));
        try std.testing.expectEqualDeep(reserved.findSlot("b"), layout.findSlot("b"));
        try std.testing.expect(layout.findSlot("zeropage_math_tmp") != null);
    }
}

test "relative word temporary retains software writes for hardware arena code and foreign observers" {
    for ([_][]const u8{ "0x0100", "0xc8fc", "0x081c", "0x00f7" }) |address| {
        const tail = try std.fmt.allocPrint(a, "export fn main() void {{ _=add(7,3,1);const p:*volatile u8=@ptrFromInt({s});_=p.*; }}", .{address});
        defer a.free(tail);
        const source = try std.mem.concat(a, u8, &.{ prefix, functions, tail });
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        try std.testing.expect(!try frames.canElideLiteralMathScratch(a, parsed.program));
        const text = try emitter.emitProgram(a, parsed.program);
        defer a.free(text);
        try std.testing.expect(std.mem.indexOf(u8, text, "    adc (zeropage_stack_fp),y\n    sta (zeropage_stack_fp),y\n    txa\n") != null);
    }
}
