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
    \\fn left(v:u16) callconv(.stack) u16 { return 256+word(v); }
    \\fn narrow(v:u8) callconv(.stack) u8 { return byte(v)+17; }
    \\fn mixed(v:u8) callconv(.stack) u16 { return byte(v)+256; }
    \\fn chain(v:u16) callconv(.stack) u16 { return (v+v)+1; }
    \\fn nonliteral(v:u16) callconv(.stack) u16 { return word(v)+word(v); }
    \\fn subtract(v:u16) callconv(.stack) u16 { return 256-word(v); }
    \\fn constant() callconv(.stack) u16 { return 1+2; }
;

test "literal scratch allocation follows every operand width and remaining use" {
    const parsed = try parser.parseSource(a, prefix ++ functions ++ "export fn main() void {}");
    defer parsed.deinit(a);
    for ([_]struct { name: []const u8, size: u16, scratch: u16 }{
        .{ .name = "add", .size = 2, .scratch = 0 },
        .{ .name = "left", .size = 2, .scratch = 0 },
        .{ .name = "narrow", .size = 1, .scratch = 0 },
        .{ .name = "mixed", .size = 1, .scratch = 0 },
        .{ .name = "chain", .size = 3, .scratch = 1 },
        .{ .name = "nonliteral", .size = 4, .scratch = 2 },
        .{ .name = "subtract", .size = 2, .scratch = 0 },
        .{ .name = "constant", .size = 0, .scratch = 0 },
    }) |row| {
        const layout = try frames.planFunction(a, parsed.program, parsed.program.findFunction(row.name).?, .stack);
        defer layout.deinit(a);
        try std.testing.expectEqual(row.size, layout.byte_size);
        try std.testing.expectEqual(row.scratch, if (layout.findSlot("zeropage_math_tmp")) |slot| slot.size else @as(u16, 0));
        try std.testing.expect(layout.had_reservation);
        if (!std.mem.eql(u8, row.name, "constant")) try std.testing.expectEqual(@as(u16, 0), layout.findSlot("v").?.offset);
    }
}

test "literal scratch removal leaves other branches and arguments fully staged" {
    const parsed = try parser.parseSource(a, prefix ++
        "fn word(v:u16) callconv(.stack) u16 { return v; }" ++
        "fn branch(v:u16) callconv(.stack) u16 { if(v==0){return word(v)+1;} return v-word(v); }" ++
        "fn args(v:u16) callconv(.stack) u16 { return word(word(v)+word(v))+1; }" ++
        "export fn main() void {}");
    defer parsed.deinit(a);
    for ([_][]const u8{ "branch", "args" }) |name| {
        const layout = try frames.planFunction(a, parsed.program, parsed.program.findFunction(name).?, .stack);
        defer layout.deinit(a);
        try std.testing.expectEqual(@as(u16, 2), layout.findSlot("zeropage_math_tmp").?.size);
    }
}

test "literal scratch layout and emission keep observer and public fallback" {
    for ([_]struct { address: []const u8, size: u16 }{
        .{ .address = "0x0100", .size = 4 },
        .{ .address = "0xc800", .size = 6 },
        .{ .address = "0x00f7", .size = 6 },
        .{ .address = "0x081c", .size = 4 },
    }) |row| {
        const source = try std.fmt.allocPrint(a, "{s}{s}export fn main() void {{_=add(7);const p:*volatile u8=@ptrFromInt({s});_=p.*;}}", .{ prefix, functions, row.address });
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const layout = try frames.planFunction(a, parsed.program, parsed.program.findFunction("add").?, .stack);
        defer layout.deinit(a);
        try std.testing.expectEqual(row.size, layout.byte_size);
        const text = try emitter.emitProgram(a, parsed.program);
        defer a.free(text);
        try std.testing.expect(std.mem.indexOf(u8, text, "; zeropage_stack_literal") == null);
    }
    const parsed = try parser.parseSource(a, prefix ++ functions ++ "export fn public(v:u16) u16 { return v; } export fn main() void { _=add(7); }");
    defer parsed.deinit(a);
    const layout = try frames.planFunction(a, parsed.program, parsed.program.findFunction("add").?, .stack);
    defer layout.deinit(a);
    try std.testing.expectEqual(@as(u16, 6), layout.byte_size);
}

test "literal scratch removal recomputes actual callee frame addresses" {
    const parsed = try parser.parseSource(a, prefix ++
        "fn word(v:u16) callconv(.stack) u16 { return v; }" ++
        "fn add(v:u16) callconv(.stack) u16 { return word(v)+1; }" ++
        "export fn main() void { _=add(65535); }");
    defer parsed.deinit(a);
    const text = try emitter.emitProgram(a, parsed.program);
    defer a.free(text);
    try std.testing.expect(std.mem.indexOf(u8, text, "    ldx $c805\n    lda $c804\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "; zeropage_stack_literal owner=add offset=2 size=2") != null);
}

test "literal scratch zero frame keeps guard label identities" {
    const parsed = try parser.parseSource(a, "const test6502=@import(\"test6502\");" ++ prefix ++
        "fn constant() callconv(.stack) u16 { return 1+2; }" ++
        "fn consume(v:u16) callconv(.stack) u16 { test6502.hit(91); return v; }" ++
        "export fn main() void { _=constant(); _=consume(3); }");
    defer parsed.deinit(a);
    const layout = try frames.planFunction(a, parsed.program, parsed.program.findFunction("constant").?, .stack);
    defer layout.deinit(a);
    try std.testing.expectEqual(@as(u16, 0), layout.byte_size);
    try std.testing.expect(layout.had_reservation);
    const text = try emitter.emitProgram(a, parsed.program);
    defer a.free(text);
    try std.testing.expect(std.mem.indexOf(u8, text, "; zeropage_stack_literal owner=constant offset=0 size=2") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "zeropage_stack_guard_0_ok:") == null);
    try std.testing.expect(std.mem.indexOf(u8, text, "zeropage_stack_guard_1_ok:") != null);
}
