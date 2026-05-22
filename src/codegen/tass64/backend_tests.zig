const std = @import("std");
const ast = @import("../../ast.zig");
const parser = @import("../../parser.zig");
const module_sidecars = @import("module_sidecars.zig");
const pipeline = @import("pipeline.zig");
const runtime = @import("runtime.zig");

const emitProgram = pipeline.emitProgram;
const emitProgramWithOptions = pipeline.emitProgramWithOptions;
const screenCode = runtime.screenCode;

fn expectContainsInOrder(haystack: []const u8, needles: []const []const u8) !void {
    var cursor: usize = 0;
    for (needles) |needle| {
        const found = std.mem.indexOfPos(u8, haystack, cursor, needle) orelse {
            std.debug.print("missing ordered assembly text: {s}\n", .{needle});
            return error.TestExpectedEqual;
        };
        cursor = found + needle.len;
    }
}

test "emits parsed border program" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void { c64.vic.border = 6; }
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta $d020") != null);
}

test "emits parsed text program with calls branch and loop" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\fn drawFrame() void {
        \\    var x: u8 = 0;
        \\    while (x < 22) {
        \\        x += 1;
        \\        if (x == 3) { continue; }
        \\        c64.screen.putAt(3 + x, 4, '*');
        \\        if (x == 10) { break; }
        \\    }
        \\}
        \\fn drawStatus() void {
        \\    var row: u8 = 7;
        \\    if (row == 7) { c64.screen.putsAt(5, 11, "IF BRANCH OK"); } else { c64.screen.putsAt(5, 11, "BAD"); }
        \\}
        \\export fn main() void {
        \\    c64.screen.clear();
        \\    c64.screen.putsAt(3, 2, "ZAG64 TEXT DEMO");
        \\    drawFrame();
        \\    drawStatus();
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "while_0_top") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "if_1_else") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr drawFrame") != null);
}

test "emits section ownership markers for code storage scratch runtime and rodata" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\const greeting = "VALUE";
        \\const table = [_]u8{ 2, 3 };
        \\fn helper(a: u8) u8 {
        \\    var local: u8 = a;
        \\    local *= table[0];
        \\    return local;
        \\}
        \\export fn main() void {
        \\    c64.console.clear();
        \\    c64.console.puts(greeting);
        \\    c64.console.print(" {x}\n", .{helper(3)});
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);

    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=function:main kind=code lifetime=static address=near") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=function:helper kind=code lifetime=static address=near") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=function:helper kind=static_frame lifetime=static address=near") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "helper_a:\n    .byte 0") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=compiler kind=scratch lifetime=static address=near") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_mul_lhs:\n    .word 0") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=runtime kind=data lifetime=static address=near") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_console_x:\n    .byte 0") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=module:main kind=rodata lifetime=static address=near") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "owner=module:flattened") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_str_greeting:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_arr_table:") != null);
    try expectContainsInOrder(asm_text, &.{
        "; zag64_section_begin owner=function:main kind=code lifetime=static address=near",
        "; zag64_section_end owner=function:main kind=code",
        "; zag64_section_begin owner=function:main kind=static_frame lifetime=static address=near",
        "; zag64_section_end owner=function:main kind=static_frame",
        "; zag64_section_begin owner=function:helper kind=code lifetime=static address=near",
        "; zag64_section_end owner=function:helper kind=code",
        "; zag64_section_begin owner=function:helper kind=static_frame lifetime=static address=near",
        "helper_a:\n    .byte 0",
        "helper_local:\n    .byte 0",
        "; zag64_section_end owner=function:helper kind=static_frame",
        "; zag64_section_begin owner=compiler kind=scratch lifetime=static address=near",
    });
}

test "emits raw REU runtime helpers and ownership markers" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\const test6502 = @import("test6502");
        \\export fn main() void {
        \\    z64.reu.copyC64ToReu(0x0400, 0x010000, 3);
        \\    z64.reu.copyReuToC64(0x010000, 0x0420, 3);
        \\    z64.reu.swap(0x0420, 0x010010, 2);
        \\    z64.reu.fill(0x010020, 0xaa, 4);
        \\    test6502.expectEqualBool(1, true, z64.reu.present());
        \\    test6502.expectEqualBool(2, true, z64.reu.compare(0x0420, 0x010010, 2));
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);

    try expectContainsInOrder(asm_text, &.{
        "lda #$00\n    sta zag64_reu_addr\n    lda #$00\n    sta zag64_reu_addr+1\n    lda #$01\n    sta zag64_reu_addr+2",
        "jsr zag64_reu_copy_c64_to_reu",
        "jsr zag64_reu_copy_reu_to_c64",
        "jsr zag64_reu_swap",
        "jsr zag64_reu_fill",
        "jsr zag64_reu_present",
        "jsr zag64_reu_compare",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=runtime kind=code lifetime=static address=near\nzag64_reu_present:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta $df02") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta $df06") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta $df01") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_reu_fill_byte:\n    .byte 0") != null);
}

test "unused raw REU runtime does not change static assembly" {
    const src =
        \\const c64 = @import("c64");
        \\export fn main() void { c64.vic.border = 6; }
    ;
    const parsed_a = try parser.parseSource(std.testing.allocator, src);
    defer parsed_a.deinit(std.testing.allocator);
    const parsed_b = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\const c64 = @import("c64");
        \\export fn main() void { c64.vic.border = 6; }
    );
    defer parsed_b.deinit(std.testing.allocator);

    const asm_a = try emitProgram(std.testing.allocator, parsed_a.program);
    defer std.testing.allocator.free(asm_a);
    const asm_b = try emitProgram(std.testing.allocator, parsed_b.program);
    defer std.testing.allocator.free(asm_b);

    try std.testing.expectEqualStrings(asm_a, asm_b);
}

test "groups module rodata by source owner" {
    var parsed_import = try parser.parseSourceWithPrefix(std.testing.allocator,
        \\const title = "IMPORTED";
        \\const table = [_]u8{ 4, 5 };
    , "assets");
    defer parsed_import.deinit(std.testing.allocator);
    var parsed_main = try parser.parseSource(std.testing.allocator,
        \\const title = "MAIN";
        \\const table = [_]u8{ 1, 2 };
        \\export fn main() void {}
    );
    defer parsed_main.deinit(std.testing.allocator);

    var string_constants = [_]ast.StringConstant{
        parsed_import.program.string_constants[0],
        parsed_main.program.string_constants[0],
    };
    var array_constants = [_]ast.ArrayConstant{
        parsed_import.program.array_constants[0],
        parsed_main.program.array_constants[0],
    };
    const program = ast.Program{
        .string_constants = &string_constants,
        .array_constants = &array_constants,
        .functions = parsed_main.program.functions,
    };

    const asm_text = try emitProgram(std.testing.allocator, program);
    defer std.testing.allocator.free(asm_text);

    try expectContainsInOrder(asm_text, &.{
        "; zag64_section_begin owner=module:assets kind=rodata lifetime=static address=near",
        "zag64_str_assets_title:",
        "zag64_arr_assets_table:",
        "; zag64_section_end owner=module:assets kind=rodata",
        "; zag64_section_begin owner=module:main kind=rodata lifetime=static address=near",
        "zag64_str_title:",
        "zag64_arr_table:",
        "; zag64_section_end owner=module:main kind=rodata",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "owner=module:flattened") == null);
}

test "colocates function static frames after each function code section" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\const test6502 = @import("test6502");
        \\const Pair = struct { left: u8, right: u16 };
        \\fn pairValue(seed: u8) u16 {
        \\    var pair = Pair{ .left = seed, .right = 0x1234 };
        \\    var bytes = [_]u8{ 1, 2, 3 };
        \\    var name = c64.string.buffer(6);
        \\    for (bytes) |item| {
        \\        _ = item;
        \\    }
        \\    bytes[1] = 4;
        \\    return pair.right + bytes[1];
        \\}
        \\fn optionalValue(flag: bool) ?u8 {
        \\    if (flag) { return 7; }
        \\    return null;
        \\}
        \\export fn main() void {
        \\    const value = pairValue(2);
        \\    const maybe = optionalValue(true);
        \\    test6502.expectEqualU16(1, 0x1238, value);
        \\    test6502.expectSomeU8(2, 7, maybe);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);

    try expectContainsInOrder(asm_text, &.{
        "; zag64_section_begin owner=function:main kind=code lifetime=static address=near",
        "; zag64_section_end owner=function:main kind=code",
        "; zag64_section_begin owner=function:main kind=static_frame lifetime=static address=near",
        "main_value:\n    .word 0",
        "main_maybe:\n    .byte 0\n    .byte 0",
        "; zag64_section_end owner=function:main kind=static_frame",
        "; zag64_section_begin owner=function:pairValue kind=code lifetime=static address=near",
        "; zag64_section_end owner=function:pairValue kind=code",
        "; zag64_section_begin owner=function:pairValue kind=static_frame lifetime=static address=near",
        "pairValue_seed:\n    .byte 0",
        "pairValue_pair:\n",
        "pairValue_pair_left:\n    .byte 0",
        "pairValue_pair_right:\n    .word 0",
        "pairValue_bytes:\n    .byte 0,0,0",
        "pairValue_name_len:\n    .byte 0",
        "pairValue_name_data:\n    .byte 0,0,0,0,0,0",
        "pairValue_for_0_index:\n    .word 0",
        "pairValue_item:\n    .byte 0",
        "; zag64_section_end owner=function:pairValue kind=static_frame",
        "; zag64_section_begin owner=function:optionalValue kind=code lifetime=static address=near",
        "; zag64_section_end owner=function:optionalValue kind=code",
        "; zag64_section_begin owner=function:optionalValue kind=static_frame lifetime=static address=near",
        "optionalValue_flag:\n    .byte 0",
        "optionalValue_return:\n    .byte 0\n    .byte 0",
        "; zag64_section_end owner=function:optionalValue kind=static_frame",
    });
}

test "emits leaf main on Zag64 software stack" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400, .zp = .{ .sp = 0xf3, .fp = 0xf5 } },
        \\    .abi = .{ .functions = .{ .main = .{ .frame = .stack } } },
        \\};
        \\export fn main() void {
        \\    var border: u8 = 2;
        \\    var total: u16 = 0x0100;
        \\    total += 5;
        \\    if (total > 0) {
        \\        border = 5;
        \\    }
        \\    c64.vic.border = border;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);

    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_sp = $f3") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_fp = $f5") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda #$00\n    sta zag64_stack_sp") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda #$c8\n    sta zag64_stack_sp+1") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta (zag64_stack_fp),y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda (zag64_stack_fp),y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta $d020") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_border:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=function:main kind=static_frame") == null);
}

test "emits static caller to Zag64 software stack helper bridge" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400, .zp = .{ .sp = 0xf3, .fp = 0xf5 } },
        \\    .abi = .{ .functions = .{ .add8 = .{ .frame = .stack }, .add16 = .{ .frame = .stack } } },
        \\};
        \\fn add8(a: u8, b: u8) u8 {
        \\    var total: u8 = a + b;
        \\    return total;
        \\}
        \\fn add16(a: u16, b: u16) u16 {
        \\    var total: u16 = a + b;
        \\    return total;
        \\}
        \\export fn main() void {
        \\    var byte: u8 = add8(2, 3);
        \\    var word: u16 = add16(0x0100, 5);
        \\    _ = byte;
        \\    _ = word;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);

    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_sp = $f3") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_fp = $f5") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta (zag64_stack_fp),y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr add8") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr add16") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_ret_lo:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_ret_hi:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=function:add8 kind=code lifetime=static address=near") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=function:add8 kind=static_frame") == null);
    try expectContainsInOrder(asm_text, &.{
        "main:",
        "sta zag64_stack_fp",
        "sta (zag64_stack_fp),y",
        "adc #$05",
        "jsr add8",
        "sta zag64_stack_ret_lo",
        "sta zag64_stack_sp",
        "lda zag64_stack_ret_lo",
        "jsr add16",
        "stx zag64_stack_ret_hi",
    });
}

test "emits Zag64 software stack caller to static helper bridge" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400, .zp = .{ .sp = 0xf3, .fp = 0xf5 } },
        \\    .abi = .{ .functions = .{ .main = .{ .frame = .stack } } },
        \\};
        \\fn add8(a: u8, b: u8) u8 {
        \\    return a + b;
        \\}
        \\fn add16(a: u16, b: u16) u16 {
        \\    return a + b;
        \\}
        \\export fn main() void {
        \\    var byte: u8 = add8(2, 3);
        \\    var word: u16 = add16(0x0100, 5);
        \\    _ = byte;
        \\    _ = word;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);

    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_sp = $f3") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_fp = $f5") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta add8_a") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta add16_a\n    stx add16_a+1") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta (zag64_stack_sp),y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda (zag64_stack_sp),y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr add8") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr add16") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_ret_lo:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_ret_hi:") != null);
    try expectContainsInOrder(asm_text, &.{
        "main:",
        "sta add8_a",
        "sta add8_b",
        "sta (zag64_stack_sp),y",
        "adc #$02",
        "jsr add8",
        "sta zag64_stack_ret_lo",
        "sbc #$02",
        "lda (zag64_stack_sp),y",
        "sta zag64_stack_fp",
        "lda zag64_stack_ret_lo",
        "sta add16_a",
        "jsr add16",
        "stx zag64_stack_ret_hi",
        "lda zag64_stack_ret_lo",
        "ldx zag64_stack_ret_hi",
    });
}

test "emits stack caller to imported static helper label" {
    var parsed_import = try parser.parseSourceWithPrefix(std.testing.allocator,
        \\fn add8(a: u8, b: u8) u8 {
        \\    return a + b;
        \\}
    , "math");
    defer parsed_import.deinit(std.testing.allocator);
    var parsed_main = try parser.parseSource(std.testing.allocator,
        \\const math = @import("math.zag64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .abi = .{ .functions = .{ .main = .{ .frame = .stack } } },
        \\};
        \\export fn main() void {
        \\    var value: u8 = math.add8(2, 3);
        \\    _ = value;
        \\}
    );
    defer parsed_main.deinit(std.testing.allocator);

    var functions = [_]ast.Function{
        parsed_import.program.functions[0],
        parsed_main.program.functions[0],
    };
    const program = ast.Program{
        .zag64_options = parsed_main.program.zag64_options,
        .functions = &functions,
    };

    const asm_text = try emitProgram(std.testing.allocator, program);
    defer std.testing.allocator.free(asm_text);

    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta math_add8_a") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr math_add8") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=function:math_add8 kind=static_frame") != null);
}

test "emits Zag64 software stack caller to stack helper bridge" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400, .zp = .{ .sp = 0xf3, .fp = 0xf5 } },
        \\    .abi = .{ .functions = .{ .main = .{ .frame = .stack }, .add8 = .{ .frame = .stack }, .add16 = .{ .frame = .stack } } },
        \\};
        \\fn add8(a: u8, b: u8) u8 {
        \\    return a + b;
        \\}
        \\fn add16(a: u16, b: u16) u16 {
        \\    return a + b;
        \\}
        \\export fn main() void {
        \\    var byte: u8 = add8(2, 3);
        \\    var word: u16 = add16(0x0100, 5);
        \\    _ = byte;
        \\    _ = word;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);

    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_sp = $f3") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_fp = $f5") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta (zag64_stack_sp),y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr add8") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr add16") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_ret_lo:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_ret_hi:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=function:add8 kind=static_frame") == null);
    try expectContainsInOrder(asm_text, &.{
        "main:",
        "sta (zag64_stack_fp),y",
        "lda (zag64_stack_fp),y",
        "sta (zag64_stack_sp),y",
        "sta zag64_stack_fp",
        "adc #$04",
        "jsr add8",
        "sta zag64_stack_ret_lo",
        "sta zag64_stack_sp",
        "sbc #$02",
        "lda (zag64_stack_sp),y",
        "sta zag64_stack_fp",
        "lda zag64_stack_ret_lo",
        "jsr add16",
        "stx zag64_stack_ret_hi",
    });
}

test "emits stack caller to imported stack helper label" {
    var parsed_import = try parser.parseSourceWithPrefix(std.testing.allocator,
        \\fn add8(a: u8, b: u8) u8 {
        \\    return a + b;
        \\}
    , "math");
    defer parsed_import.deinit(std.testing.allocator);
    var parsed_main = try parser.parseSource(std.testing.allocator,
        \\const math = @import("math.zag64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .abi = .{ .functions = .{ .main = .{ .frame = .stack }, .math_add8 = .{ .frame = .stack } } },
        \\};
        \\export fn main() void {
        \\    var value: u8 = math.add8(2, 3);
        \\    _ = value;
        \\}
    );
    defer parsed_main.deinit(std.testing.allocator);

    var functions = [_]ast.Function{
        parsed_import.program.functions[0],
        parsed_main.program.functions[0],
    };
    const program = ast.Program{
        .zag64_options = parsed_main.program.zag64_options,
        .functions = &functions,
    };

    const asm_text = try emitProgram(std.testing.allocator, program);
    defer std.testing.allocator.free(asm_text);

    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr math_add8") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta (zag64_stack_sp),y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=function:math_add8 kind=static_frame") == null);
}

test "emits recursive Zag64 software stack calls with overflow guards" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0010, .zp = .{ .sp = 0xf3, .fp = 0xf5 } },
        \\    .abi = .{ .functions = .{
        \\        .main = .{ .frame = .stack },
        \\        .countdown = .{ .frame = .stack },
        \\        .isEven = .{ .frame = .stack },
        \\        .isOdd = .{ .frame = .stack },
        \\    } },
        \\};
        \\fn countdown(value: u8) u8 {
        \\    if (value == 0) {
        \\        return 5;
        \\    }
        \\    return countdown(value - 1);
        \\}
        \\fn isEven(value: u8) bool {
        \\    if (value == 0) {
        \\        return true;
        \\    }
        \\    return isOdd(value - 1);
        \\}
        \\fn isOdd(value: u8) bool {
        \\    if (value == 0) {
        \\        return false;
        \\    }
        \\    return isEven(value - 1);
        \\}
        \\export fn main() void {
        \\    var value: u8 = countdown(3);
        \\    var ok: bool = isEven(4);
        \\    _ = value;
        \\    _ = ok;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);

    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_sp = $f3") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "cmp #$c8") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "cpx #$10") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "bcs zag64_stack_guard_") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_overflow_trap:\n    brk") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr countdown") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr isOdd") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr isEven") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "unsupported stack frame recursion") == null);
}

test "static-only output does not emit Zag64 software stack overflow trap" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\export fn main() void {
        \\    var value: u8 = 5;
        \\    _ = value;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);

    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_overflow_trap") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_guard_") == null);
}

test "emits fixed array for loops with stable labels" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const test6502 = @import("test6502");
        \\const values = [_]u8{ 1, 2, 3 };
        \\export fn main() void {
        \\    var sum: u8 = 0;
        \\    for (values) |item| {
        \\        sum += item;
        \\    }
        \\    for (values, 0..) |value, index| {
        \\        sum += value + index;
        \\        continue;
        \\    }
        \\    for (0..values.len) |i| {
        \\        if (i == 2) { break; }
        \\        sum += values[i];
        \\    }
        \\    test6502.expectEqualU8(1, 18, sum);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "for_0_top") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "for_1_next") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "for_2_done") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_for_0_index") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_index:\n    .word 0") != null);
}

test "emits scalar pointer address-of and dereference stores" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const test6502 = @import("test6502");
        \\export fn main() void {
        \\    var byte: u8 = 1;
        \\    var word: u16 = 0;
        \\    const byte_ptr: *u8 = &byte;
        \\    const word_ptr: *u16 = &word;
        \\    byte_ptr.* = 7;
        \\    word_ptr.* = 0x1234;
        \\    test6502.expectEqualU8(1, 7, byte);
        \\    test6502.expectEqualU16(2, 0x1234, word);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "#<main_byte") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta (zag64_ptr_tmp),y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_ptr_value") != null);
}

test "emits volatile pointer from integer for MMIO stores" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\export fn main() void {
        \\    const border: *volatile u8 = @ptrFromInt(0xd020);
        \\    border.* = 6;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_border") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta (zag64_ptr_tmp),y") != null);
}

test "emits many-item pointer indexing loads and stores" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\export fn main() void {
        \\    const bytes: [*]volatile u8 = @ptrFromInt(0x0400);
        \\    const words: [*]u16 = @ptrFromInt(0x0800);
        \\    bytes[2] = 7;
        \\    words[1] = 0x1234;
        \\    const b: u8 = bytes[2];
        \\    const w: u16 = words[1];
        \\    _ = b;
        \\    _ = w;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_bytes") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_words") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta (zag64_ptr_tmp),y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda (zag64_ptr_tmp),y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta zag64_ptr_value") != null);
}

test "emits struct pointer field and nested array mutation" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const test6502 = @import("test6502");
        \\const Cell = enum(u8) { empty, x, o };
        \\const Board = struct { cells: [3]Cell, score: u16, turn: Cell };
        \\fn mutate(board: *Board, index: u8) void {
        \\    board.cells[index] = .x;
        \\    board.score += 3;
        \\    board.turn = .o;
        \\}
        \\export fn main() void {
        \\    var board = Board{ .cells = [_]Cell{ .empty, .empty, .empty }, .score = 10, .turn = .x };
        \\    mutate(&board, 1);
        \\    test6502.expectEqualU8(1, 1, board.cells[1]);
        \\    test6502.expectEqualU16(2, 13, board.score);
        \\    test6502.expectEqualU8(3, 2, board.turn);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_board:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "mutate_board:\n    .word 0") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_ptr_tmp") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta (zag64_ptr_tmp),y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "ldy #3\n    lda (zag64_ptr_tmp),y") != null);
}

test "emits limited scalar as casts" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const test6502 = @import("test6502");
        \\export fn main() void {
        \\    const byte: u8 = @as(u8, 3);
        \\    const word: u16 = @as(u16, byte);
        \\    const screen: [*]volatile u8 = @as([*]volatile u8, @ptrFromInt(0x0400));
        \\    screen[@as(u8, 1)] = byte;
        \\    test6502.expectEqualU16(1, 3, word);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_screen") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "ldx #4") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta (zag64_ptr_tmp),y") != null);
}

test "emits layout comptime builtins as immediate values" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const test6502 = @import("test6502");
        \\const Cell = enum(u8) { empty, x, o };
        \\const Header = struct { tag: u8, word: u16, cell: Cell, ok: bool };
        \\const Nested = struct { a: u8, header: Header, tail: u16 };
        \\const Event = union(enum) { none, key: u8, word: u16 };
        \\export fn main() void {
        \\    var bytes: [@sizeOf(Header) + @alignOf(Header)]u8 = .{ 0, 1, 2, 3, 4, 5 };
        \\    test6502.expectEqualU16(1, 5, @sizeOf(Header));
        \\    test6502.expectEqualU16(2, 3, @sizeOf(Event));
        \\    test6502.expectEqualU16(3, 4, @offsetOf(Header, "ok"));
        \\    test6502.expectEqualU16(4, 2, @offsetOf(Nested, "header.word"));
        \\    test6502.expectEqualU8(5, 5, bytes[5]);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_bytes:\n    .byte 0,0,0,0,0,0") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "    ldx #$00\n    lda #$05") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "    ldx #$00\n    lda #$03") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "    ldx #$00\n    lda #$04") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "    ldx #$00\n    lda #$02") != null);
}

test "emits functions with params returns bools and struct fields" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\const Marker = struct { x: u8, ch: u8 };
        \\fn add8(a: u8, b: u8) u8 { return a + b; }
        \\fn isFive(v: u8) bool { return v == 5; }
        \\export fn main() void {
        \\    var total: u8 = add8(2, 3);
        \\    var ok: bool = isFive(total);
        \\    var base: u16 = 1024;
        \\    var delta: i8 = 1;
        \\    var signed_base: i16 = 2048;
        \\    var screen_ptr: usize = 1024;
        \\    var marker = Marker{ .x = 12, .ch = '*' };
        \\    c64.screen.hexAt(2, 2, total);
        \\    c64.screen.hex16At(5, 2, base);
        \\    if (ok == true) { c64.screen.putAt(marker.x, 10, marker.ch); }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr add8") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_marker_x") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "hexNibbleToScreen") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, ".word 0") != null);
}

test "emits enum tags and flattened nested composite storage" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const test6502 = @import("test6502");
        \\const Cell = enum(u8) { empty = 0, x = 1, o };
        \\const Board = struct { cells: [9]Cell };
        \\const Game = struct { board: Board, history: [9]u8, move_count: u8 };
        \\fn winner(cell: Cell) Cell { return cell; }
        \\export fn main() void {
        \\    var game = Game{
        \\        .board = Board{ .cells = [_]Cell{ .empty, .empty, .empty, .empty, .empty, .empty, .empty, .empty, .empty } },
        \\        .history = [_]u8{ 0, 0, 0, 0, 0, 0, 0, 0, 0 },
        \\        .move_count = 0,
        \\    };
        \\    game.board.cells[0] = Cell.x;
        \\    game.history[0] = 4;
        \\    const chosen: Cell = if (game.board.cells[0] == .x) .o else .empty;
        \\    const from_switch: Cell = switch (winner(chosen)) {
        \\        Cell.o => .x,
        \\        else => .empty,
        \\    };
        \\    test6502.expectEqualU8(1, 1, game.board.cells[0]);
        \\    test6502.expectEqualU8(2, 4, game.history[0]);
        \\    test6502.expectEqualU8(3, 1, from_switch);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_game_board_cells:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_game_history:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_game_move_count:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_chosen:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "switch_expr_") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda #1") != null);
}

test "emits fixed arrays of struct field loads and stores" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const test6502 = @import("test6502");
        \\const Point = struct { x: u8, y: u8 };
        \\const WordPoint = struct { x: u16, y: u16 };
        \\const points_const = [_]Point{ Point{ .x = 1, .y = 2 }, Point{ .x = 3, .y = 4 } };
        \\export fn main() void {
        \\    var points: [2]Point = .{ Point{ .x = 5, .y = 6 }, Point{ .x = 7, .y = 8 } };
        \\    var words: [2]WordPoint = .{ WordPoint{ .x = 256, .y = 511 }, WordPoint{ .x = 1024, .y = 2048 } };
        \\    var idx: u8 = 1;
        \\    points[idx].x = points_const[0].y;
        \\    words[idx].y = words[0].x + 1;
        \\    test6502.expectEqualU8(1, 2, points[1].x);
        \\    test6502.expectEqualU16(2, 257, words[1].y);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_arr_points_const:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_points:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_words:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr zag64_mul16") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta (zag64_ptr_tmp),y") != null);
}

test "emits limited struct value copies params and returns" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const test6502 = @import("test6502");
        \\const Cell = enum(u8) { empty, x, o };
        \\const Board = struct { cells: [3]Cell, count: u8 };
        \\fn makeBoard(mark: Cell) Board {
        \\    return Board{ .cells = [_]Cell{ mark, .empty, .o }, .count = 2 };
        \\}
        \\fn score(board: Board) u8 {
        \\    return board.count + board.cells[0] + board.cells[2];
        \\}
        \\export fn main() void {
        \\    var board = makeBoard(.x);
        \\    const snap = board;
        \\    var other: Board = Board{ .cells = [_]Cell{ .empty, .empty, .empty }, .count = 0 };
        \\    other = board;
        \\    test6502.expectEqualU8(1, 5, score(other));
        \\    test6502.expectEqualU8(2, 1, snap.cells[0]);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "makeBoard_return_cells:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "score_board_cells:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_snap_cells:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda main_board_cells+0\n    sta main_other_cells+0") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda main_other_cells+0\n    sta score_board_cells+0") != null);
}

test "compacts large struct value copies with generated copy loops" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const test6502 = @import("test6502");
        \\const Cell = enum(u8) { empty, x, o };
        \\const Board = struct { cells: [9]Cell };
        \\const Game = struct { board: Board, history: [9]u8, move_count: u8 };
        \\fn makeGame() Game {
        \\    return Game{
        \\        .board = Board{ .cells = [_]Cell{ .empty, .empty, .empty, .empty, .empty, .empty, .empty, .empty, .empty } },
        \\        .history = [_]u8{ 0, 1, 2, 3, 4, 5, 6, 7, 8 },
        \\        .move_count = 9,
        \\    };
        \\}
        \\fn score(game: Game) u8 { return game.history[8] + game.move_count; }
        \\export fn main() void {
        \\    var game = makeGame();
        \\    const snap = game;
        \\    test6502.expectEqualU8(1, 17, score(snap));
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_game:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_snap:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_copy_") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda makeGame_return,x") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta main_game,x") != null);
}

test "prunes unused clear screen and hex helpers" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    c64.vic.border = 6;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "clearScreen:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "consolePutHexByte:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "hexNibbleToScreen:") == null);
}

test "emits only needed console and hex helpers" {
    const console_only = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    c64.console.print("HELLO\n", .{});
        \\}
    );
    defer console_only.deinit(std.testing.allocator);
    const console_asm = try emitProgram(std.testing.allocator, console_only.program);
    defer std.testing.allocator.free(console_asm);
    try std.testing.expect(std.mem.indexOf(u8, console_asm, "consolePutChar:") != null);
    try std.testing.expect(std.mem.indexOf(u8, console_asm, "consolePutHexByte:") == null);
    try std.testing.expect(std.mem.indexOf(u8, console_asm, "hexNibbleToScreen:") == null);

    const hex_at = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    c64.screen.hexAt(0, 0, 15);
        \\}
    );
    defer hex_at.deinit(std.testing.allocator);
    const hex_asm = try emitProgram(std.testing.allocator, hex_at.program);
    defer std.testing.allocator.free(hex_asm);
    try std.testing.expect(std.mem.indexOf(u8, hex_asm, "hexNibbleToScreen:") != null);
    try std.testing.expect(std.mem.indexOf(u8, hex_asm, "consolePutHexByte:") == null);
}

test "emits console print newline scroll runtime and CIA sleep" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    c64.console.clear();
        \\    var i: u8 = 30;
        \\    c64.console.print("HELLO {s} {x}\n", .{ "WORLD", i });
        \\    c64.time.sleepTicks(add(0, 1));
        \\    c64.time.sleepFrames(add(0, 1));
        \\}
        \\fn add(a: u8, b: u8) u8 { return a + b; }
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "consolePutChar") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "consoleScroll") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sleepTicks") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "$dc04") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sleepFrames") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "$d012") != null);
}

test "emits PETSCII string constants and length-counted console and KERNAL calls" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\const greeting = "hello";
        \\const kernal_line = "kernal\n";
        \\const file_name = "demo,s,w";
        \\export fn main() void {
        \\    c64.console.clear();
        \\    c64.console.print("{s}\n", .{greeting});
        \\    c64.console.puts(greeting);
        \\    c64.kernal.puts(kernal_line);
        \\    c64.kernal.setName(file_name);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_str_greeting:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, ".byte $48,$45,$4c,$4c,$4f") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "$00") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr consolePutString") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "petsciiToScreen") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr $ffd2") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr $ffbd") != null);
}

test "rejects scalar for string formatter and string for hex formatter" {
    const bad_string_arg = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    c64.console.print("{s}", .{1});
        \\}
    );
    defer bad_string_arg.deinit(std.testing.allocator);
    try std.testing.expectError(error.UnsupportedFormatArgument, emitProgram(std.testing.allocator, bad_string_arg.program));

    const bad_hex_arg = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\const msg = "nope";
        \\export fn main() void {
        \\    c64.console.print("{x}", .{msg});
        \\}
    );
    defer bad_hex_arg.deinit(std.testing.allocator);
    try std.testing.expectError(error.UnsupportedFormatArgument, emitProgram(std.testing.allocator, bad_hex_arg.program));
}

test "emits mutable string buffer assignment append and output" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\const prefix = "hello, ";
        \\const subject = "mutable";
        \\export fn main() void {
        \\    var msg = c64.string.buffer(32);
        \\    msg = prefix ++ subject;
        \\    c64.string.append(msg, " ok\n");
        \\    c64.console.puts(msg);
        \\    c64.kernal.setName(msg);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_msg_len") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_msg_data") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "stringAppend") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_string_dst_cap") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "ldx #<main_msg_data") != null);
}

test "emits PETSCII controls as inline bytes without extra labels" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\const title = c64.petscii.clear ++ c64.petscii.home ++ "go";
        \\export fn main() void {
        \\    c64.console.puts(title);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, ".byte $93,$13,$47,$4f") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_str_clear") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_str_home") == null);
}

test "emits C64 PETSCII keyboard reads and key constants as scalar bytes" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    var key = c64.keyboard.readPetscii();
        \\    var waited = c64.keyboard.waitPetscii();
        \\    if (key == c64.key.return_ or waited == c64.key.cursor_down) {
        \\        c64.vic.border = c64.key.yellow;
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr $ffe4") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr keyboardWaitPetscii") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "keyboardWaitPetscii:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_keyboard_key") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda #13") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda #17") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda #158") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_str_return") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_str_yellow") == null);
}

test "emits scalar switch dispatch and expression results" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    var key: u8 = c64.key.return_;
        \\    const value = switch (key) {
        \\        c64.key.return_ => 1,
        \\        c64.key.cursor_down, c64.key.cursor_up => 2,
        \\        else => 3,
        \\    };
        \\    switch (value) {
        \\        1 => { c64.vic.border = 5; },
        \\        else => { c64.vic.border = 2; },
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_switch_value:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "switch_expr_") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "switch_") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "cmp #13") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "cmp #17") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta $d020") != null);
}

test "does not emit keyboard wait helper for nonblocking keyboard read" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    var key = c64.keyboard.readPetscii();
        \\    c64.vic.border = key;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr $ffe4") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "keyboardWaitPetscii:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_keyboard_key") == null);
}

test "emits inline asm with block-local labels and preservation" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    asm {
        \\loop:
        \\        lda #$00
        \\        sta $d020
        \\        bne loop
        \\    }
        \\    asm {
        \\loop:
        \\        inc $d021
        \\        bne loop
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_asm_0_loop") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_asm_1_loop") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "bne zag64_asm_0_loop") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "    php\n    pha\n") != null);
}

test "external inline asm jsr forces full preservation" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    asm {
        \\        lda #65
        \\        jsr $ffd2
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "    php\n    pha\n    txa\n    pha\n    tya\n    pha\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "    jsr $ffd2\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "    pla\n    tay\n    pla\n    tax\n    pla\n    plp\n") != null);
}

test "inline asm can read params and write byte locals" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\fn copy(input: u8, signed: i8, ok: bool) void {
        \\    var out: u8 = 0;
        \\    var signed_out: i8 = 0;
        \\    var ok_out: bool = false;
        \\    asm {
        \\        lda @input
        \\        sta @out
        \\        lda @signed
        \\        sta @signed_out
        \\        lda @ok
        \\        sta @ok_out
        \\    }
        \\}
        \\export fn main() void {
        \\    copy(7, 255, true);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda copy_input") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta copy_out") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda copy_signed") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta copy_ok_out") != null);
}

test "inline asm rejects non-byte Zag64 variables" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    var word: u16 = 1024;
        \\    asm {
        \\        lda @word
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    try std.testing.expectError(error.UnsupportedInlineAsmVariableType, emitProgram(std.testing.allocator, parsed.program));
}

test "inline asm rewrites string data and length operands" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\const source = "abc";
        \\export fn main() void {
        \\    var msg = c64.string.buffer(8);
        \\    asm {
        \\        ldx #<@source.data
        \\        ldy #>@source.data
        \\        lda #@source.len
        \\        sta @msg.len
        \\        ldy #0
        \\        lda @source.data,y
        \\        sta @msg.data,y
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "ldx #<zag64_str_source") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "ldy #>zag64_str_source") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda #3") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta main_msg_len") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda zag64_str_source,y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta main_msg_data,y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "stringAppend:") == null);
}

test "inline asm rejects unsafe string operand forms" {
    {
        const parsed = try parser.parseSource(std.testing.allocator,
            \\const c64 = @import("c64");
            \\const source = "abc";
            \\export fn main() void {
            \\    asm {
            \\        sta @source.data
            \\    }
            \\}
        );
        defer parsed.deinit(std.testing.allocator);
        try std.testing.expectError(error.UnsupportedInlineAsmConstStringWrite, emitProgram(std.testing.allocator, parsed.program));
    }

    {
        const parsed = try parser.parseSource(std.testing.allocator,
            \\const c64 = @import("c64");
            \\const source = "abc";
            \\export fn main() void {
            \\    asm {
            \\        lda @source
            \\    }
            \\}
        );
        defer parsed.deinit(std.testing.allocator);
        try std.testing.expectError(error.UnsupportedInlineAsmStringOperand, emitProgram(std.testing.allocator, parsed.program));
    }

    {
        const parsed = try parser.parseSource(std.testing.allocator,
            \\const c64 = @import("c64");
            \\export fn main() void {
            \\    var msg = c64.string.buffer(8);
            \\    asm {
            \\        lda #@msg.len
            \\    }
            \\}
        );
        defer parsed.deinit(std.testing.allocator);
        try std.testing.expectError(error.UnsupportedInlineAsmRuntimeStringLenImmediate, emitProgram(std.testing.allocator, parsed.program));
    }

    {
        const parsed = try parser.parseSource(std.testing.allocator,
            \\const c64 = @import("c64");
            \\export fn main() void {
            \\    var msg = c64.string.buffer(8);
            \\    asm {
            \\        lda @msg.ptr
            \\    }
            \\}
        );
        defer parsed.deinit(std.testing.allocator);
        try std.testing.expectError(error.UnsupportedInlineAsmStringOperand, emitProgram(std.testing.allocator, parsed.program));
    }

    {
        const parsed = try parser.parseSource(std.testing.allocator,
            \\const c64 = @import("c64");
            \\export fn main() void {
            \\    asm {
            \\        lda @missing.data
            \\    }
            \\}
        );
        defer parsed.deinit(std.testing.allocator);
        try std.testing.expectError(error.UnknownInlineAsmStringOperand, emitProgram(std.testing.allocator, parsed.program));
    }
}

test "emits tagged union storage and switch payload capture" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const test6502 = @import("test6502");
        \\const Event = union(enum) { none, key: u8, word: u16 };
        \\fn makeKey(code: u8) Event {
        \\    return Event{ .key = code };
        \\}
        \\fn score(event: Event) u8 {
        \\    return switch (event) {
        \\        .none => 0,
        \\        .key => |key| key,
        \\        .word => |value| if (value == 0x1234) 1 else 2,
        \\    };
        \\}
        \\export fn main() void {
        \\    var event: Event = makeKey(7);
        \\    test6502.expectEqualU8(1, 7, score(event));
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_event:\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "score_event:\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "score_key:\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_union_switch_payload:\n") != null);
}

test "screen code conversion handles uppercase text" {
    try std.testing.expectEqual(@as(u8, 26), screenCode('Z'));
    try std.testing.expectEqual(@as(u8, 9), screenCode('I'));
    try std.testing.expectEqual(@as(u8, 32), screenCode(' '));
}

test "near arena heap metadata and helpers are emitted on demand" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .heaps = .{
        \\        .main = .{ .region = .{ .addr = 0x9000, .size = 0x0100 }, .kind = .arena },
        \\        .scratch = .{ .region = .{ .addr = 0x9100, .size = 0x0100 }, .kind = .arena },
        \\    },
        \\};
        \\export fn main() void {
        \\    _ = z64.heap("main").allocBytes(16);
        \\    z64.heap("scratch").reset();
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    try std.testing.expectEqual(@as(usize, 2), parsed.program.zag64_options.heaps.len);
    try std.testing.expectEqualStrings("main", parsed.program.zag64_options.heaps[0].name);
    try std.testing.expectEqual(@as(u16, 0x9000), parsed.program.zag64_options.heaps[0].addr);
    try std.testing.expectEqual(@as(u16, 0x0100), parsed.program.zag64_options.heaps[0].size);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_heap_main_alloc_bytes",
        "jsr zag64_heap_scratch_reset",
        "; zag64_section_begin owner=runtime kind=code lifetime=static address=near",
        "zag64_heap_main_alloc_bytes:",
        "zag64_heap_scratch_reset:",
        "; zag64_section_begin owner=runtime kind=data lifetime=static address=near",
        "zag64_heap_main_cursor:",
        "zag64_heap_scratch_cursor:",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_heap_scratch_alloc_bytes:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_heap_main_reset:") == null);
}

test "fixed near heap metadata and helpers are emitted on demand" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .heaps = .{
        \\        .sprites = .{ .region = .{ .addr = 0x9200, .size = 0x0040 }, .kind = .fixed, .block = 16 },
        \\        .unused = .{ .region = .{ .addr = 0x9300, .size = 0x0040 }, .kind = .fixed, .block = 16 },
        \\        .main = .{ .region = .{ .addr = 0x9400, .size = 0x0040 }, .kind = .arena },
        \\    },
        \\};
        \\export fn main() void {
        \\    const block = z64.heap("sprites").allocBytes(8);
        \\    if (block) |ptr| {
        \\        z64.heap("sprites").free(ptr);
        \\    }
        \\    z64.heap("sprites").reset();
        \\    _ = z64.heap("main").allocBytes(4);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    try std.testing.expectEqual(@as(usize, 3), parsed.program.zag64_options.heaps.len);
    try std.testing.expectEqual(.fixed, parsed.program.zag64_options.heaps[0].kind);
    try std.testing.expectEqual(@as(?u16, 16), parsed.program.zag64_options.heaps[0].block);
    try std.testing.expectEqual(.arena, parsed.program.zag64_options.heaps[2].kind);
    try std.testing.expectEqual(@as(?u16, null), parsed.program.zag64_options.heaps[2].block);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_heap_sprites_alloc_bytes",
        "jsr zag64_heap_sprites_free",
        "jsr zag64_heap_sprites_reset",
        "jsr zag64_heap_main_alloc_bytes",
        "; zag64_section_begin owner=runtime kind=code lifetime=static address=near",
        "zag64_heap_sprites_alloc_bytes:",
        "zag64_heap_sprites_reset:",
        "zag64_heap_sprites_free:",
        "zag64_heap_main_alloc_bytes:",
        "; zag64_section_begin owner=runtime kind=data lifetime=static address=near",
        "zag64_heap_sprites_cursor:",
        "zag64_heap_sprites_free_head:",
        "zag64_heap_main_cursor:",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_heap_unused_alloc_bytes:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_heap_unused_cursor:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_heap_main_free_head:") == null);
}

test "far REU arena heap metadata and helpers are emitted on demand" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .reu = .{
        \\        .heaps = .{
        \\            .assets = .{ .region = .{ .addr = 0x010000, .size = 0x0100 }, .kind = .arena },
        \\            .scratch = .{ .region = .{ .addr = 0x020000, .size = 0x0100 }, .kind = .arena },
        \\            .unused = .{ .region = .{ .addr = 0x030000, .size = 0x0100 }, .kind = .arena },
        \\        },
        \\    },
        \\};
        \\export fn main() void {
        \\    const maybe_far = z64.reu.heap("assets").allocBytes(16);
        \\    if (maybe_far) |far| {
        \\        z64.reu.copyFromC64(far, 0x0400, 16);
        \\        z64.reu.copyToC64(far, 0x0500, 16);
        \\    }
        \\    z64.reu.heap("scratch").reset();
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    try std.testing.expectEqual(@as(usize, 3), parsed.program.zag64_options.reu.heaps.len);
    try std.testing.expectEqualStrings("assets", parsed.program.zag64_options.reu.heaps[0].name);
    try std.testing.expectEqual(@as(u32, 0x010000), parsed.program.zag64_options.reu.heaps[0].addr);
    try std.testing.expectEqual(@as(u32, 0x0100), parsed.program.zag64_options.reu.heaps[0].size);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_reu_heap_assets_alloc_bytes",
        "jsr zag64_reu_copy_c64_to_reu",
        "jsr zag64_reu_copy_reu_to_c64",
        "jsr zag64_reu_heap_scratch_reset",
        "; zag64_section_begin owner=runtime kind=code lifetime=static address=near",
        "zag64_reu_copy_c64_to_reu:",
        "zag64_reu_heap_assets_alloc_bytes:",
        "zag64_reu_heap_scratch_reset:",
        "; zag64_section_begin owner=runtime kind=data lifetime=static address=near",
        "zag64_reu_heap_len:",
        "zag64_reu_heap_assets_cursor:",
        "zag64_reu_heap_scratch_cursor:",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_reu_heap_unused_alloc_bytes:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_reu_heap_unused_cursor:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda #$00\n    sta zag64_reu_addr\n    lda #$00\n    sta zag64_reu_addr+1\n    lda #$01\n    sta zag64_reu_addr+2") == null);
}

test "far REU struct views lower to staged get and set transfers" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\const Enemy = struct {
        \\    hp: u8,
        \\    score: u16,
        \\};
        \\pub const zag64_options = .{
        \\    .reu = .{
        \\        .heaps = .{
        \\            .assets = .{ .region = .{ .addr = 0x010000, .size = 0x0100 }, .kind = .arena },
        \\        },
        \\    },
        \\};
        \\export fn main() void {
        \\    const maybe_far = z64.reu.heap("assets").allocBytes(@sizeOf(Enemy) * 2);
        \\    if (maybe_far) |far| {
        \\        var enemies = z64.reu.view(Enemy, far, 2);
        \\        enemies.set(0, Enemy{ .hp = 1, .score = 0x0203 });
        \\        var idx: u8 = 1;
        \\        const loaded = enemies.get(idx);
        \\        _ = loaded;
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_reu_heap_assets_alloc_bytes",
        "main_enemies:",
        "; zag64_section_begin owner=runtime kind=code lifetime=static address=near",
        "zag64_reu_copy_c64_to_reu:",
        "zag64_reu_copy_reu_to_c64:",
        "; zag64_section_begin owner=runtime kind=data lifetime=static address=near",
        "zag64_reu_view_offset:",
        "zag64_reu_view_record:",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_reu_view_record") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_reu_view_offset") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr zag64_mul16") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr zag64_reu_copy_c64_to_reu") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr zag64_reu_copy_reu_to_c64") != null);
}

test "far REU struct views materialize and flush through near arena heaps" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\const Enemy = struct {
        \\    hp: u8,
        \\    score: u16,
        \\};
        \\pub const zag64_options = .{
        \\    .heaps = .{
        \\        .main = .{ .region = .{ .addr = 0x9000, .size = 0x0100 }, .kind = .arena },
        \\        .fixed = .{ .region = .{ .addr = 0x9100, .size = 0x0100 }, .kind = .fixed, .block = 16 },
        \\    },
        \\    .reu = .{
        \\        .heaps = .{
        \\            .assets = .{ .region = .{ .addr = 0x010000, .size = 0x0100 }, .kind = .arena },
        \\        },
        \\    },
        \\};
        \\export fn main() void {
        \\    const maybe_far = z64.reu.heap("assets").allocBytes(@sizeOf(Enemy) * 2);
        \\    if (maybe_far) |far| {
        \\        var enemies = z64.reu.view(Enemy, far, 2);
        \\        enemies.set(0, Enemy{ .hp = 1, .score = 0x0203 });
        \\        if (enemies.materialize("main")) |local| {
        \\            const loaded = local.get(0);
        \\            local.set(1, loaded);
        \\            enemies.flush(local);
        \\        }
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_reu_heap_assets_alloc_bytes",
        "jsr zag64_heap_main_alloc_bytes",
        "jsr zag64_reu_copy_reu_to_c64",
        "sta (zag64_ptr_tmp),y",
        "jsr zag64_reu_copy_c64_to_reu",
        "; zag64_section_begin owner=runtime kind=data lifetime=static address=near",
        "zag64_heap_main_cursor:",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_reu_view_record:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_heap_fixed_alloc_bytes:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_heap_fixed_cursor:") == null);
}

test "far REU struct views materialize and flush ranges through near arena heaps" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\const Enemy = struct {
        \\    hp: u8,
        \\    x: u8,
        \\    score: u16,
        \\};
        \\pub const zag64_options = .{
        \\    .heaps = .{
        \\        .main = .{ .region = .{ .addr = 0x9000, .size = 0x0100 }, .kind = .arena },
        \\    },
        \\    .reu = .{
        \\        .heaps = .{
        \\            .assets = .{ .region = .{ .addr = 0x010000, .size = 0x0100 }, .kind = .arena },
        \\        },
        \\    },
        \\};
        \\export fn main() void {
        \\    const maybe_far = z64.reu.heap("assets").allocBytes(@sizeOf(Enemy) * 6);
        \\    if (maybe_far) |far| {
        \\        var start: u8 = 2;
        \\        var enemies = z64.reu.view(Enemy, far, 6);
        \\        if (enemies.materializeRange("main", start, 2)) |local| {
        \\            const loaded = local.get(1);
        \\            local.set(0, loaded);
        \\            enemies.flushRange(start, local);
        \\        }
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_reu_heap_assets_alloc_bytes",
        "cmp #5",
        "jsr zag64_heap_main_alloc_bytes",
        "jsr zag64_mul16",
        "jsr zag64_reu_copy_reu_to_c64",
        "sta (zag64_ptr_tmp),y",
        "jsr zag64_reu_copy_c64_to_reu",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "far_materialize_range_") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda #<8") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_heap_main_cursor:") != null);
}

test "far REU struct view metadata-only programs keep assembly identical" {
    const no_options = try parser.parseSource(std.testing.allocator,
        \\export fn main() void {
        \\}
    );
    defer no_options.deinit(std.testing.allocator);
    const with_reu_heap = try parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .reu = .{
        \\        .heaps = .{
        \\            .assets = .{ .region = .{ .addr = 0x010000, .size = 0x0100 }, .kind = .arena },
        \\        },
        \\    },
        \\};
        \\export fn main() void {}
    );
    defer with_reu_heap.deinit(std.testing.allocator);

    const no_options_asm = try emitProgram(std.testing.allocator, no_options.program);
    defer std.testing.allocator.free(no_options_asm);
    const with_reu_heap_asm = try emitProgram(std.testing.allocator, with_reu_heap.program);
    defer std.testing.allocator.free(with_reu_heap_asm);

    try std.testing.expectEqualStrings(no_options_asm, with_reu_heap_asm);
}

test "near arena heap metadata-only programs keep assembly identical" {
    const no_options = try parser.parseSource(std.testing.allocator,
        \\export fn main() void {}
    );
    defer no_options.deinit(std.testing.allocator);
    const with_heap = try parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .heaps = .{
        \\        .main = .{ .region = .{ .addr = 0x9000, .size = 0x0100 }, .kind = .arena },
        \\    },
        \\};
        \\export fn main() void {}
    );
    defer with_heap.deinit(std.testing.allocator);

    const no_options_asm = try emitProgram(std.testing.allocator, no_options.program);
    defer std.testing.allocator.free(no_options_asm);
    const with_heap_asm = try emitProgram(std.testing.allocator, with_heap.program);
    defer std.testing.allocator.free(with_heap_asm);

    try std.testing.expectEqualStrings(no_options_asm, with_heap_asm);
}

test "far REU arena heap metadata-only programs keep assembly identical" {
    const no_options = try parser.parseSource(std.testing.allocator,
        \\export fn main() void {}
    );
    defer no_options.deinit(std.testing.allocator);
    const with_reu_heap = try parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .reu = .{
        \\        .heaps = .{
        \\            .assets = .{ .region = .{ .addr = 0x010000, .size = 0x0100 }, .kind = .arena },
        \\        },
        \\    },
        \\};
        \\export fn main() void {}
    );
    defer with_reu_heap.deinit(std.testing.allocator);

    const no_options_asm = try emitProgram(std.testing.allocator, no_options.program);
    defer std.testing.allocator.free(no_options_asm);
    const with_reu_heap_asm = try emitProgram(std.testing.allocator, with_reu_heap.program);
    defer std.testing.allocator.free(with_reu_heap_asm);

    try std.testing.expectEqualStrings(no_options_asm, with_reu_heap_asm);
}

test "near arena heap invalid metadata and names fail clearly" {
    try std.testing.expectError(error.DuplicateZag64HeapOption, parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .heaps = .{
        \\        .main = .{ .region = .{ .addr = 0x9000, .size = 0x0100 }, .kind = .arena },
        \\        .main = .{ .region = .{ .addr = 0x9100, .size = 0x0100 }, .kind = .arena },
        \\    },
        \\};
        \\export fn main() void {}
    ));
    try std.testing.expectError(error.InvalidZag64HeapBlock, parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .heaps = .{
        \\        .main = .{ .region = .{ .addr = 0x9000, .size = 0x0100 }, .kind = .fixed },
        \\    },
        \\};
        \\export fn main() void {}
    ));

    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .heaps = .{
        \\        .main = .{ .region = .{ .addr = 0x9000, .size = 0x0100 }, .kind = .arena },
        \\    },
        \\};
        \\export fn main() void {
        \\    _ = z64.heap("missing").allocBytes(1);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);
    try std.testing.expectError(error.UnknownHeap, emitProgram(std.testing.allocator, parsed.program));
}

test "fixed near heap invalid metadata and free calls fail clearly" {
    try std.testing.expectError(error.InvalidZag64HeapBlock, parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .heaps = .{
        \\        .sprites = .{ .region = .{ .addr = 0x9200, .size = 0x0040 }, .kind = .fixed },
        \\    },
        \\};
        \\export fn main() void {}
    ));
    try std.testing.expectError(error.InvalidZag64HeapBlock, parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .heaps = .{
        \\        .sprites = .{ .region = .{ .addr = 0x9200, .size = 0x0040 }, .kind = .fixed, .block = 1 },
        \\    },
        \\};
        \\export fn main() void {}
    ));
    try std.testing.expectError(error.InvalidZag64HeapBlock, parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .heaps = .{
        \\        .sprites = .{ .region = .{ .addr = 0x9200, .size = 0x0030 }, .kind = .fixed, .block = 32 },
        \\    },
        \\};
        \\export fn main() void {}
    ));
    try std.testing.expectError(error.InvalidZag64HeapBlock, parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .heaps = .{
        \\        .main = .{ .region = .{ .addr = 0x9200, .size = 0x0040 }, .kind = .arena, .block = 16 },
        \\    },
        \\};
        \\export fn main() void {}
    ));

    const arena_free = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .heaps = .{
        \\        .main = .{ .region = .{ .addr = 0x9200, .size = 0x0040 }, .kind = .arena },
        \\    },
        \\};
        \\export fn main() void {
        \\    const ptr: [*]u8 = @ptrFromInt(0x9200);
        \\    z64.heap("main").free(ptr);
        \\}
    );
    defer arena_free.deinit(std.testing.allocator);
    try std.testing.expectError(error.UnsupportedHeapFunction, emitProgram(std.testing.allocator, arena_free.program));

    const non_pointer_free = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .heaps = .{
        \\        .sprites = .{ .region = .{ .addr = 0x9200, .size = 0x0040 }, .kind = .fixed, .block = 16 },
        \\    },
        \\};
        \\export fn main() void {
        \\    z64.heap("sprites").free(1);
        \\}
    );
    defer non_pointer_free.deinit(std.testing.allocator);
    try std.testing.expectError(error.UnsupportedPointerType, emitProgram(std.testing.allocator, non_pointer_free.program));
}

test "far REU arena heap invalid metadata and opaque handle misuse fail clearly" {
    try std.testing.expectError(error.DuplicateZag64HeapOption, parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .reu = .{
        \\        .heaps = .{
        \\            .assets = .{ .region = .{ .addr = 0x010000, .size = 0x0100 }, .kind = .arena },
        \\            .assets = .{ .region = .{ .addr = 0x020000, .size = 0x0100 }, .kind = .arena },
        \\        },
        \\    },
        \\};
        \\export fn main() void {}
    ));
    try std.testing.expectError(error.UnsupportedZag64Options, parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .reu = .{
        \\        .heaps = .{
        \\            .assets = .{ .region = .{ .addr = 0x010000, .size = 0x0100 }, .kind = .fixed },
        \\        },
        \\    },
        \\};
        \\export fn main() void {}
    ));
    try std.testing.expectError(error.InvalidZag64ReuHeapRegion, parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .reu = .{
        \\        .heaps = .{
        \\            .assets = .{ .region = .{ .addr = 0x00fffff0, .size = 0x0020 }, .kind = .arena },
        \\        },
        \\    },
        \\};
        \\export fn main() void {}
    ));

    const unknown_name = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .reu = .{
        \\        .heaps = .{
        \\            .assets = .{ .region = .{ .addr = 0x010000, .size = 0x0100 }, .kind = .arena },
        \\        },
        \\    },
        \\};
        \\export fn main() void {
        \\    const maybe_far = z64.reu.heap("missing").allocBytes(1);
        \\    if (maybe_far) |far| {
        \\        z64.reu.copyToC64(far, 0x0400, 1);
        \\    }
        \\}
    );
    defer unknown_name.deinit(std.testing.allocator);
    try std.testing.expectError(error.UnknownHeap, emitProgram(std.testing.allocator, unknown_name.program));

    const far_deref = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .reu = .{
        \\        .heaps = .{
        \\            .assets = .{ .region = .{ .addr = 0x010000, .size = 0x0100 }, .kind = .arena },
        \\        },
        \\    },
        \\};
        \\export fn main() void {
        \\    const maybe_far = z64.reu.heap("assets").allocBytes(1);
        \\    if (maybe_far) |far| {
        \\        _ = far.*;
        \\    }
        \\}
    );
    defer far_deref.deinit(std.testing.allocator);
    try std.testing.expectError(error.UnsupportedPointerTarget, emitProgram(std.testing.allocator, far_deref.program));
}

test "emits runtime module load window helper on demand" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\const table = [_]u8{ 1, 2, 3 };
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        \\    },
        \\    .abi = .{ .functions = .{
        \\        .tick = .{ .frame = .stack },
        \\        .ptr = .{ .frame = .stack },
        \\        .bump = .{ .frame = .stack },
        \\    } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_runtime",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick, .ptr = ptr },
        \\    .deps = .{},
        \\};
        \\fn bump(v: u8) u8 { return v + 1; }
        \\fn tick(v: u8) u8 { return bump(v); }
        \\fn ptr() usize { return @intFromPtr(&table[1]); }
        \\export fn main() void { _ = z64.module.load("enemy_runtime"); }
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_load_current",
        "zag64_module_payload_range_start:",
        "; zag64_relocation kind=abs16",
        "; zag64_relocation kind=hi8",
        "; zag64_relocation kind=lo8",
        "zag64_module_load_current:",
        "lda zag64_module_registry_loaded",
        "beq zag64_module_load_current_not_loaded",
        "jsr zag64_reu_present",
        "jsr zag64_reu_copy_c64_to_reu",
        "jsr zag64_reu_copy_reu_to_c64",
        "sta $c001",
        "sta $c002",
        "sta $c000+6+(zag64_module_reloc_0+1-zag64_module_payload_range_start)",
        "sta zag64_module_registry_loaded",
        "sta zag64_module_registry_refcount",
        "zag64_module_is_loaded_current:",
        "zag64_module_payload_jump_table:",
        "    jmp tick",
        "    jmp ptr",
        "zag64_module_payload_range_end:",
    });
}

test "current module BASIC bank window wraps load and dispatch" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xa000, .size = 0x0800, .bank = .ram_under_basic },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_basic_current",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{},
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    _ = z64.module.load("enemy_basic_current");
        \\    if (z64.module.call("enemy_basic_current", "tick", .{4})) |value| { _ = value; }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_load_current",
        "lda $0001",
        "sta zag64_module_bank_saved_port",
        "and #$fe",
        "sta $0001",
        "jsr $a000",
        "sta zag64_module_bank_saved_a",
        "stx zag64_module_bank_saved_x",
        "lda zag64_module_bank_saved_port",
        "sta $0001",
        "ldx zag64_module_bank_saved_x",
        "lda zag64_module_bank_saved_a",
        "zag64_module_load_current:",
        "jsr zag64_reu_copy_reu_to_c64",
        "sta $a001",
        "sta $a002",
        "lda zag64_module_bank_saved_port",
        "sta $0001",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_bank_saved_port:\n    .byte 0") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_bank_saved_a:\n    .byte 0") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_bank_saved_x:\n    .byte 0") != null);
}

test "current module KERNAL bank window wraps load and dispatch" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xe000, .size = 0x0800, .bank = .ram_under_kernal },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_kernal_current",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{},
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    _ = z64.module.load("enemy_kernal_current");
        \\    if (z64.module.call("enemy_kernal_current", "tick", .{4})) |value| { _ = value; }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_load_current",
        "php",
        "sei",
        "lda $0001",
        "sta zag64_module_bank_saved_port",
        "and #$fd",
        "sta $0001",
        "jsr $e000",
        "sta zag64_module_bank_saved_a",
        "stx zag64_module_bank_saved_x",
        "lda zag64_module_bank_saved_port",
        "sta $0001",
        "plp",
        "ldx zag64_module_bank_saved_x",
        "lda zag64_module_bank_saved_a",
        "zag64_module_load_current:",
        "jsr zag64_reu_copy_reu_to_c64",
        "sta $e001",
        "sta $e002",
        "lda zag64_module_bank_saved_port",
        "sta $0001",
        "plp",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_bank_saved_port:\n    .byte 0") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_bank_saved_a:\n    .byte 0") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_bank_saved_x:\n    .byte 0") != null);
}

test "module isLoaded emits registry state without loader payload seed" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_runtime",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{},
        \\};
        \\fn tick(v: u8) u8 { return v; }
        \\export fn main() void { _ = z64.module.isLoaded("enemy_runtime"); }
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_is_loaded_current",
        "; zag64_section_begin owner=runtime kind=code",
        "zag64_module_is_loaded_current:",
        "lda zag64_module_registry_loaded",
        "; zag64_section_begin owner=runtime kind=data",
        "zag64_module_registry_load_window = $c000",
        "zag64_module_registry_reu_cache = $030000",
        "zag64_module_registry_payload_size = 0",
        "zag64_module_registry_loaded:",
        "zag64_module_registry_refcount:",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_current:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_payload_jump_table:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_reu_copy_c64_to_reu") == null);
}

test "module isLoaded observes dependency registry rows without enabling dependency loading" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x001800 },
        \\        .registry = .{ .capacity = 3 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{
        \\                .math_core = "mathcore",
        \\                .pathing = "pathing",
        \\            },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_runtime",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core", "pathing" },
        \\};
        \\fn tick(v: u8) u8 { return v; }
        \\export fn main() void {
        \\    _ = z64.module.isLoaded("enemy_runtime");
        \\    _ = z64.module.isLoaded("math_core");
        \\    _ = z64.module.isLoaded("pathing");
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_is_loaded_current",
        "lda zag64_module_registry_row1_loaded",
        "lda zag64_module_registry_row2_loaded",
        "; zag64_section_begin owner=runtime kind=data",
        "zag64_module_registry_capacity = 3",
        "zag64_module_registry_entry_count = 3",
        "zag64_module_registry_row_size = 2",
        "; zag64_module_registry_row 0 id=enemy_runtime role=current",
        "zag64_module_registry_row0_reu_cache = $030000",
        "zag64_module_registry_row0_loaded:",
        "zag64_module_registry_loaded:",
        "zag64_module_registry_row1_reu_cache = $030800",
        "zag64_module_registry_row1_loaded:",
        "zag64_module_registry_row2_reu_cache = $031000",
        "zag64_module_registry_row2_loaded:",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_current:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_from_disk_current:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_payload_jump_table:") == null);
}

test "module unload emits registry clear helper without loader payload seed" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_runtime",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{},
        \\};
        \\fn tick(v: u8) u8 { return v; }
        \\export fn main() void { z64.module.unload("enemy_runtime"); }
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_unload_current",
        "; zag64_section_begin owner=runtime kind=code",
        "zag64_module_is_loaded_current:",
        "zag64_module_unload_current:",
        "lda #0",
        "sta zag64_module_registry_loaded",
        "sta zag64_module_registry_refcount",
        "; zag64_section_begin owner=runtime kind=data",
        "zag64_module_registry_payload_size = 0",
        "zag64_module_registry_loaded:",
        "zag64_module_registry_refcount:",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_current:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_payload_jump_table:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_reu_copy_c64_to_reu") == null);
}

test "module load after unload emits full loader and clear helper" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\const table = [_]u8{ 1, 2, 3 };
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        \\    },
        \\    .abi = .{ .functions = .{
        \\        .tick = .{ .frame = .stack },
        \\        .ptr = .{ .frame = .stack },
        \\        .bump = .{ .frame = .stack },
        \\    } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_runtime",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick, .ptr = ptr },
        \\    .deps = .{},
        \\};
        \\fn bump(v: u8) u8 { return v + 1; }
        \\fn tick(v: u8) u8 { return bump(v); }
        \\fn ptr() usize { return @intFromPtr(&table[1]); }
        \\export fn main() void {
        \\    _ = z64.module.load("enemy_runtime");
        \\    z64.module.unload("enemy_runtime");
        \\    _ = z64.module.load("enemy_runtime");
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_load_current",
        "jsr zag64_module_unload_current",
        "jsr zag64_module_load_current",
        "zag64_module_load_current:",
        "zag64_module_load_current_not_loaded:",
        "jsr zag64_reu_copy_c64_to_reu",
        "jsr zag64_reu_copy_reu_to_c64",
        "sta zag64_module_registry_loaded",
        "sta zag64_module_registry_refcount",
        "zag64_module_unload_current:",
        "sta zag64_module_registry_loaded",
        "sta zag64_module_registry_refcount",
        "zag64_module_payload_jump_table:",
    });
}

test "module load rejects missing metadata and dependency graphs" {
    const missing_module = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\export fn main() void { _ = z64.module.load("missing"); }
    );
    defer missing_module.deinit(std.testing.allocator);
    try std.testing.expectError(error.UnknownZag64Module, emitProgram(std.testing.allocator, missing_module.program));

    const missing_loader = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_runtime",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{},
        \\};
        \\fn tick(v: u8) u8 { return v; }
        \\export fn main() void { _ = z64.module.load("enemy_runtime"); }
    );
    defer missing_loader.deinit(std.testing.allocator);
    try std.testing.expectError(error.MissingZag64ModuleLoader, emitProgram(std.testing.allocator, missing_loader.program));

    const deps = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_runtime",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math" },
        \\};
        \\fn tick(v: u8) u8 { return v; }
        \\export fn main() void { _ = z64.module.load("enemy_runtime"); }
    );
    defer deps.deinit(std.testing.allocator);
    try std.testing.expectError(error.UnsupportedZag64ModuleDependencyLoad, emitProgram(std.testing.allocator, deps.program));
}

test "module dynamic call emits loaded guard and jump-table dispatch" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack }, .wide = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_runtime",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick, .wide = wide },
        \\    .deps = .{},
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\fn wide(v: u16) u16 { return v + 1; }
        \\export fn main() void {
        \\    _ = z64.module.load("enemy_runtime");
        \\    const maybe = z64.module.call("enemy_runtime", "wide", .{0x1234});
        \\    _ = maybe;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_load_current",
        "lda zag64_module_registry_loaded",
        "beq module_call_",
        "sta zag64_stack_fp",
        "sta (zag64_stack_fp),y",
        "jsr zag64_module_registry_jump_table+3",
        "sta zag64_stack_ret_lo",
        "stx zag64_stack_ret_hi",
        "sta main_maybe",
        "lda zag64_stack_ret_lo",
        "sta main_maybe+1",
        "lda zag64_stack_ret_hi",
        "sta main_maybe+2",
        "module_call_",
        "zag64_module_payload_jump_table:",
    });
}

test "module dynamic call only emits registry state without loader payload seed" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_runtime",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{},
        \\};
        \\fn tick(v: u8) u8 { return v; }
        \\export fn main() void {
        \\    const maybe = z64.module.call("enemy_runtime", "tick", .{5});
        \\    _ = maybe;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "lda zag64_module_registry_loaded",
        "jsr zag64_module_registry_jump_table+0",
        "zag64_module_is_loaded_current:",
        "zag64_module_registry_payload_size = 0",
        "zag64_module_registry_loaded:",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_current:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_payload_jump_table:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_reu_copy_c64_to_reu") == null);
}

test "module disk load emits KERNAL staging path and reuses module loader patching" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_runtime",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{},
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    _ = z64.module.loadFromDisk("enemy_runtime", "enemyrt");
        \\}
    );
    defer parsed.deinit(std.testing.allocator);
    try std.testing.expect(parsed.program.zag64_options.modules.?.disk_staging != null);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_load_from_disk_current",
        "zag64_module_load_from_disk_current:",
        "jsr $ffbd",
        "jsr $ffba",
        "jsr $ffd5",
        "bcc zag64_module_load_from_disk_loaded",
        "zag64_module_load_from_disk_loaded:",
        "jsr zag64_reu_copy_c64_to_reu",
        "jsr zag64_reu_copy_reu_to_c64",
        "sta zag64_module_registry_loaded",
        "zag64_module_disk_filename:",
        ".byte $45",
        ".byte $4e",
    });
}

test "module preload policy emits startup disk load before main" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .policy = .{ .current = .{ .mode = .preload, .filename = "enemyrt" } },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_runtime",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{},
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    _ = z64.module.isLoaded("enemy_runtime");
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "* = $080d",
        "zag64_module_preload_start:",
        "jsr zag64_module_load_from_disk_current",
        "main:",
        "jsr zag64_module_is_loaded_current",
        "zag64_module_load_from_disk_current:",
        "zag64_module_disk_filename:",
        ".byte $45",
    });
}

test "manual module load policy does not emit startup preload" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .policy = .{ .current = .{ .mode = .manual, .filename = "enemyrt" } },
        \\    },
        \\};
        \\export fn main() void {}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_preload_start:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_from_disk_current:") == null);
}

test "on-demand module load policy emits disk load at dynamic call site" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .policy = .{ .current = .{ .mode = .on_demand, .filename = "enemyrt" } },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_runtime",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{},
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    const maybe = z64.module.call("enemy_runtime", "tick", .{5});
        \\    _ = maybe;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "main:",
        "lda zag64_module_registry_loaded",
        "bne module_call_",
        "jsr zag64_module_load_from_disk_current",
        "lda zag64_module_registry_loaded",
        "beq module_call_",
        "jsr zag64_module_registry_jump_table+0",
        "zag64_module_load_from_disk_current:",
        "zag64_module_disk_filename:",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_preload_start:") == null);
}

test "dependency disk loader emits manifest filename row cache and registry writes" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x001800 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 3 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{ .math_core = "mathcore", .pathing = "pathing" },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_deps",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core", "pathing" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    _ = z64.module.loadDependency("pathing");
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "main:",
        "jsr zag64_module_load_dependency_row2",
        "zag64_module_registry_row2_reu_cache = $031000",
    });
    const required = [_][]const u8{
        "zag64_module_dependency_row2_filename:",
        ".byte $50",
        ".byte $41",
        "zag64_module_load_dependency_row2:",
        "lda zag64_module_registry_row2_loaded",
        "jsr $ffbd",
        "jsr $ffba",
        "jsr $ffd5",
        "bcc zag64_module_load_dependency_row2_loaded",
        "sta zag64_reu_len",
        "sta zag64_reu_len+1",
        "jsr zag64_reu_copy_c64_to_reu",
        "sta zag64_module_registry_row2_loaded",
        "sta zag64_module_registry_row2_refcount",
    };
    for (required) |needle| {
        if (std.mem.indexOf(u8, asm_text, needle) == null) {
            std.debug.print("missing dependency call assembly text: {s}\n", .{needle});
            return error.TestExpectedEqual;
        }
    }
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_from_disk_current:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_payload_jump_table:") == null);
}

test "dependency acquire emits explicit refcount helper" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x001800 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 2 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{ .math_core = "mathcore" },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_deps",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    _ = z64.module.acquireDependency("math_core");
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_acquire_dependency_row1",
        "zag64_module_acquire_dependency_row1:",
        "lda zag64_module_registry_row1_refcount",
        "cmp #$ff",
        "inc zag64_module_registry_row1_refcount",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_dependency_row1:") != null);
}

test "module dependency call uses compile-time sidecar ordinal and activation" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x001000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 2 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{ .math_core = "mathcore" },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_dep_call",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    if (z64.module.call("math_core", "add", .{3})) |value| {
        \\        _ = value;
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const params = [_]module_sidecars.DependencyParam{.{ .ty = .u8, .offset = 0 }};
    const exports = [_]module_sidecars.DependencyExport{.{
        .name = "add",
        .ordinal = 2,
        .target_original = 0x2400,
        .return_type = .u8,
        .params = &params,
        .frame_size = 3,
    }};
    const relocs = [_]module_sidecars.RelocationPatch{.{
        .payload_offset = 9,
        .kind = .abs16,
        .after = .{ 0x34, 0xc0 },
        .size = 2,
    }};
    const deps = [_]module_sidecars.DependencyModule{.{
        .id = "math_core",
        .payload_start = 0x2400,
        .jump_table_bytes = 9,
        .load_window_addr = 0xc000,
        .load_window_size = 0x0800,
        .payload_length = 0x0100,
        .exports = &exports,
        .relocations = &relocs,
    }};

    const asm_text = try emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &deps });
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "lda zag64_module_registry_row1_loaded",
        "jsr zag64_module_activate_dependency_row1",
        "jsr zag64_module_registry_jump_table+6",
        "zag64_module_activate_dependency_row1:",
    });
    const required = [_][]const u8{
        "zag64_module_registry_row1_reu_cache = $030800",
        "sta $c007",
        "sta $c009",
        "lda #1",
        "sta zag64_module_registry_active_row",
    };
    for (required) |needle| {
        if (std.mem.indexOf(u8, asm_text, needle) == null) {
            std.debug.print("missing dependency call assembly text: {s}\n", .{needle});
            return error.TestExpectedEqual;
        }
    }
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_dependency_row1_filename:") == null);
}

test "typed dependency binding call lowers to known ordinal dispatch" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\const MathCore = z64.module.import(.math_core, .{
        \\    .add = fn (u8) u8,
        \\});
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x001000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 2 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{ .math_core = "mathcore" },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_dep_call",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    if (MathCore.add(3)) |value| {
        \\        _ = value;
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const params = [_]module_sidecars.DependencyParam{.{ .ty = .u8, .offset = 0 }};
    const exports = [_]module_sidecars.DependencyExport{.{
        .name = "add",
        .ordinal = 2,
        .target_original = 0x2400,
        .return_type = .u8,
        .params = &params,
        .frame_size = 3,
    }};
    const deps = [_]module_sidecars.DependencyModule{.{
        .id = "math_core",
        .payload_start = 0x2400,
        .jump_table_bytes = 9,
        .load_window_addr = 0xc000,
        .load_window_size = 0x0800,
        .payload_length = 0x0100,
        .exports = &exports,
        .relocations = &.{},
    }};

    const asm_text = try emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &deps });
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "lda zag64_module_registry_row1_loaded",
        "jsr zag64_module_activate_dependency_row1",
        "jsr zag64_module_registry_jump_table+6",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "MathCore") == null);
}

test "typed dependency lifecycle methods lower to dependency helpers" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\const MathCore = z64.module.import(.math_core, .{
        \\    .add = fn (u8) u8,
        \\});
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x001000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 2 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{ .math_core = "mathcore" },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_dep_lifecycle",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    const loaded = MathCore.load();
        \\    const present = MathCore.isLoaded();
        \\    MathCore.unload();
        \\    _ = loaded;
        \\    _ = present;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const params = [_]module_sidecars.DependencyParam{.{ .ty = .u8, .offset = 0 }};
    const exports = [_]module_sidecars.DependencyExport{.{
        .name = "add",
        .ordinal = 0,
        .target_original = 0x2400,
        .return_type = .u8,
        .params = &params,
        .frame_size = 3,
    }};
    const deps = [_]module_sidecars.DependencyModule{.{
        .id = "math_core",
        .payload_start = 0x2400,
        .jump_table_bytes = 3,
        .load_window_addr = 0xc000,
        .load_window_size = 0x0800,
        .payload_length = 0x0100,
        .exports = &exports,
        .relocations = &.{},
    }};

    const asm_text = try emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &deps });
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_load_dependency_row1",
        "lda zag64_module_registry_row1_loaded",
        "jsr zag64_module_unload_dependency_row1",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_dependency_row1:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_unload_dependency_row1:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "MathCore") == null);
}

test "typed dependency loadGraph lowers to graph loader sequence" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\const MathCore = z64.module.import(.math_core, .{
        \\    .add = fn (u8) u8,
        \\});
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x002000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 4 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{
        \\                .math_core = "mathcore",
        \\                .pathing = "pathing",
        \\                .fixed_math = "fixedmath",
        \\            },
        \\        },
        \\        .dependency_graph = .{
        \\            .math_core = .{ .deps = .{ .fixed_math } },
        \\            .pathing = .{ .deps = .{} },
        \\            .fixed_math = .{ .deps = .{} },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_dep_graph_binding",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core", "pathing" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    const ok = MathCore.loadGraph();
        \\    _ = ok;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const params = [_]module_sidecars.DependencyParam{.{ .ty = .u8, .offset = 0 }};
    const exports = [_]module_sidecars.DependencyExport{.{
        .name = "add",
        .ordinal = 0,
        .target_original = 0x2400,
        .return_type = .u8,
        .params = &params,
        .frame_size = 3,
    }};
    const deps = [_]module_sidecars.DependencyModule{.{
        .id = "math_core",
        .payload_start = 0x2400,
        .jump_table_bytes = 3,
        .load_window_addr = 0xc000,
        .load_window_size = 0x0800,
        .payload_length = 0x0100,
        .exports = &exports,
        .relocations = &.{},
    }};

    const asm_text = try emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &deps });
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_load_dependency_row3",
        "jsr zag64_module_load_dependency_row1",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_graph_load_") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "MathCore") == null);
}

test "typed dependency graph ownership methods lower to acquire and release helpers" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\const MathCore = z64.module.import(.math_core, .{
        \\    .add = fn (u8) u8,
        \\});
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x002000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 4 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{
        \\                .math_core = "mathcore",
        \\                .pathing = "pathing",
        \\                .fixed_math = "fixedmath",
        \\            },
        \\        },
        \\        .dependency_graph = .{
        \\            .math_core = .{ .deps = .{ .fixed_math } },
        \\            .pathing = .{ .deps = .{} },
        \\            .fixed_math = .{ .deps = .{} },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_dep_graph_binding",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core", "pathing" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    const ok = MathCore.acquireGraph();
        \\    if (ok) {
        \\        MathCore.releaseGraph();
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const params = [_]module_sidecars.DependencyParam{.{ .ty = .u8, .offset = 0 }};
    const exports = [_]module_sidecars.DependencyExport{.{
        .name = "add",
        .ordinal = 0,
        .target_original = 0x2400,
        .return_type = .u8,
        .params = &params,
        .frame_size = 3,
    }};
    const deps = [_]module_sidecars.DependencyModule{.{
        .id = "math_core",
        .payload_start = 0x2400,
        .jump_table_bytes = 3,
        .load_window_addr = 0xc000,
        .load_window_size = 0x0800,
        .payload_length = 0x0100,
        .exports = &exports,
        .relocations = &.{},
    }};

    const asm_text = try emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &deps });
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_acquire_dependency_row3",
        "jsr zag64_module_acquire_dependency_row1",
        "jsr zag64_module_unload_dependency_row1",
        "jsr zag64_module_unload_dependency_row3",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_dependency_row3:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_unload_dependency_row3:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "MathCore") == null);
}

test "typed current binding lifecycle methods lower to current helpers" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\const EnemyRuntime = z64.module.import(.enemy_runtime, .{
        \\    .border = fn (u8) u8,
        \\});
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\    },
        \\    .abi = .{ .functions = .{ .borderColor = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_runtime",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .border = borderColor },
        \\    .deps = .{},
        \\};
        \\fn borderColor(v: u8) u8 { return v + 2; }
        \\export fn main() void {
        \\    const embedded = EnemyRuntime.load();
        \\    const disk = EnemyRuntime.loadFromDisk("enemyrt");
        \\    const present = EnemyRuntime.isLoaded();
        \\    EnemyRuntime.unload();
        \\    const border = EnemyRuntime.border(3);
        \\    _ = embedded;
        \\    _ = disk;
        \\    _ = present;
        \\    _ = border;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_load_current",
        "jsr zag64_module_load_from_disk_current",
        "jsr zag64_module_is_loaded_current",
        "jsr zag64_module_unload_current",
        "jsr zag64_module_registry_jump_table+0",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_dependency_row") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "EnemyRuntime") == null);
}

test "module dependency unload clears row and active owner without loader payload" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x001000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 2 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{ .math_core = "mathcore" },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_dep_unload",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    z64.module.unloadDependency("math_core");
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "main:",
        "jsr zag64_module_unload_dependency_row1",
        "zag64_module_unload_dependency_row1:",
        "lda zag64_module_registry_row1_refcount",
        "cmp #1",
        "dec zag64_module_registry_row1_refcount",
        "zag64_module_unload_dependency_row1_final_release:",
        "sta zag64_module_registry_row1_loaded",
        "sta zag64_module_registry_row1_refcount",
        "lda zag64_module_registry_active_row",
        "cmp #1",
        "sta zag64_module_registry_active_row",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_dependency_row1:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_activate_dependency_row1:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_payload_jump_table:") == null);
}

test "current module state runtime saves before unload and restores after load" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x002000 },
        \\        .state = .{
        \\            .current = .{
        \\                .mode = .persist_in_reu,
        \\                .ranges = .{
        \\                    .{ .offset = 0x0100, .size = 2 },
        \\                },
        \\            },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_state",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{},
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    _ = z64.module.load("enemy_state");
        \\    z64.module.unload("enemy_state");
        \\    _ = z64.module.load("enemy_state");
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_state_current_snapshot_reu = $030800") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_state_current_saved:") != null);
    try expectContainsInOrder(asm_text, &.{
        "zag64_module_load_current:",
        "jsr zag64_module_state_restore_current",
        "zag64_module_state_save_current:",
        "jsr zag64_reu_copy_c64_to_reu",
        "zag64_module_state_restore_current:",
        "jsr zag64_reu_copy_reu_to_c64",
        "zag64_module_unload_current:",
        "jsr zag64_module_state_save_current",
    });
}

test "dependency activation saves active current module state before switching rows" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x003000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 2 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{ .math_core = "mathcore" },
        \\        },
        \\        .state = .{
        \\            .current = .{
        \\                .mode = .persist_in_reu,
        \\                .ranges = .{ .{ .offset = 0x0100, .size = 2 } },
        \\            },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_state_dep",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    if (z64.module.call("math_core", "add", .{4})) |value| {
        \\        _ = value;
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const params = [_]module_sidecars.DependencyParam{.{ .ty = .u8, .offset = 0 }};
    const exports = [_]module_sidecars.DependencyExport{.{
        .name = "add",
        .ordinal = 0,
        .params = &params,
        .return_type = .u8,
        .frame_size = 1,
        .target_original = 0x0813,
    }};
    const deps = [_]module_sidecars.DependencyModule{.{
        .id = "math_core",
        .load_window_addr = 0xc000,
        .load_window_size = 0x0800,
        .payload_length = 8,
        .payload_start = 0x0810,
        .jump_table_bytes = 3,
        .exports = &exports,
        .relocations = &.{},
    }};

    const asm_text = try emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &deps });
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_state_current_snapshot_reu = $031000") != null);
    try expectContainsInOrder(asm_text, &.{
        "zag64_module_activate_dependency_row1:",
        "lda zag64_module_registry_active_row",
        "cmp #0",
        "jsr zag64_module_state_save_current",
        "zag64_module_activate_dependency_row1_skip_state_save:",
        "sta zag64_module_registry_active_row",
    });
}

test "dependency state runtime saves and restores persistent dependency rows" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x004000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 3 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{ .math_core = "mathcore", .pathing = "pathing" },
        \\        },
        \\        .state = .{
        \\            .current = .{ .mode = .discard_on_unload },
        \\            .deps = .{
        \\                .math_core = .{
        \\                    .mode = .persist_in_reu,
        \\                    .ranges = .{ .{ .offset = 0x0040, .size = 2 } },
        \\                },
        \\                .pathing = .{
        \\                    .mode = .persist_in_reu,
        \\                    .ranges = .{ .{ .offset = 0x0060, .size = 2 } },
        \\                },
        \\            },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_state_dep_runtime",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core", "pathing" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    _ = z64.module.loadDependency("math_core");
        \\    _ = z64.module.loadDependency("pathing");
        \\    if (z64.module.call("math_core", "add", .{4})) |value| { _ = value; }
        \\    if (z64.module.call("pathing", "step", .{4})) |value| { _ = value; }
        \\    z64.module.unloadDependency("pathing");
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const params = [_]module_sidecars.DependencyParam{.{ .ty = .u8, .offset = 0 }};
    const math_exports = [_]module_sidecars.DependencyExport{.{
        .name = "add",
        .ordinal = 0,
        .params = &params,
        .return_type = .u8,
        .frame_size = 1,
        .target_original = 0x0813,
    }};
    const path_exports = [_]module_sidecars.DependencyExport{.{
        .name = "step",
        .ordinal = 0,
        .params = &params,
        .return_type = .u8,
        .frame_size = 1,
        .target_original = 0x0913,
    }};
    const deps = [_]module_sidecars.DependencyModule{
        .{
            .id = "math_core",
            .load_window_addr = 0xc000,
            .load_window_size = 0x0800,
            .payload_length = 8,
            .payload_start = 0x0810,
            .jump_table_bytes = 3,
            .exports = &math_exports,
            .relocations = &.{},
        },
        .{
            .id = "pathing",
            .load_window_addr = 0xc000,
            .load_window_size = 0x0800,
            .payload_length = 8,
            .payload_start = 0x0910,
            .jump_table_bytes = 3,
            .exports = &path_exports,
            .relocations = &.{},
        },
    };

    const asm_text = try emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &deps });
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_state_dep1_snapshot_reu = $032000") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_state_dep2_snapshot_reu = $032800") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_state_dep1_saved:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_state_dep2_saved:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_state_save_active_dependency:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr zag64_module_state_save_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr zag64_module_state_save_dependency_row2") != null);
    try expectContainsInOrder(asm_text, &.{
        "zag64_module_activate_dependency_row1:",
        "jsr zag64_module_state_save_active_dependency",
        "jsr zag64_module_state_restore_dependency_row1",
        "zag64_module_activate_dependency_row2:",
        "jsr zag64_module_state_save_active_dependency",
        "jsr zag64_module_state_restore_dependency_row2",
        "zag64_module_unload_dependency_row2:",
        "jsr zag64_module_state_save_dependency_row2",
    });
}

test "dependency preload policy emits startup row loads in dependency order" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x002000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 3 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{ .math_core = "mathcore", .pathing = "pathing" },
        \\        },
        \\        .policy = .{
        \\            .current = .{ .mode = .manual },
        \\            .deps = .{
        \\                .pathing = .{ .mode = .preload },
        \\                .math_core = .{ .mode = .preload },
        \\            },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_dep_preload",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core", "pathing" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "zag64_module_dependency_preload_start:",
        "jsr zag64_module_load_dependency_row1",
        "jsr zag64_module_load_dependency_row2",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_dependency_row1:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_dependency_row1_filename:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_from_disk_current:") == null);
}

test "dependency on-demand policy emits lazy row load at dependency call site" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\const MathCore = z64.module.import(.math_core, .{
        \\    .add = fn (u8) u8,
        \\});
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x001000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 2 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{ .math_core = "mathcore" },
        \\        },
        \\        .policy = .{
        \\            .current = .{ .mode = .manual },
        \\            .deps = .{ .math_core = .{ .mode = .on_demand } },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_dep_on_demand",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    if (MathCore.add(3)) |value| { _ = value; }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const params = [_]module_sidecars.DependencyParam{.{ .ty = .u8, .offset = 0 }};
    const exports = [_]module_sidecars.DependencyExport{.{
        .name = "add",
        .ordinal = 2,
        .target_original = 0x2400,
        .return_type = .u8,
        .params = &params,
        .frame_size = 3,
    }};
    const deps = [_]module_sidecars.DependencyModule{.{
        .id = "math_core",
        .payload_start = 0x2400,
        .jump_table_bytes = 9,
        .load_window_addr = 0xc000,
        .load_window_size = 0x0800,
        .payload_length = 0x0100,
        .exports = &exports,
        .relocations = &.{},
    }};

    const asm_text = try emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &deps });
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "lda zag64_module_registry_row1_loaded",
        "bne module_call_",
        "jsr zag64_module_load_dependency_row1",
        "lda zag64_module_registry_row1_loaded",
        "beq module_call_",
        "jsr zag64_module_activate_dependency_row1",
        "jsr zag64_module_registry_jump_table+6",
        "zag64_module_load_dependency_row1:",
        "zag64_module_dependency_row1_filename:",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_dependency_preload_start:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "MathCore") == null);
}

test "dependency graph load emits topological row loads and rollback" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x002000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 4 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{
        \\                .math_core = "mathcore",
        \\                .pathing = "pathing",
        \\                .fixed_math = "fixedmath",
        \\            },
        \\        },
        \\        .dependency_graph = .{
        \\            .math_core = .{ .deps = .{ .fixed_math } },
        \\            .pathing = .{ .deps = .{} },
        \\            .fixed_math = .{ .deps = .{} },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_graph_load",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core", "pathing" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    const ok = z64.module.loadDependencyGraph("math_core");
        \\    _ = ok;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "lda zag64_module_registry_row3_loaded",
        "jsr zag64_module_load_dependency_row3",
        "beq module_dependency_graph_load_0_fail_0",
        "sta zag64_module_graph_load_0_row0_new",
        "lda zag64_module_registry_row1_loaded",
        "jsr zag64_module_load_dependency_row1",
        "beq module_dependency_graph_load_0_fail_1",
        "module_dependency_graph_load_0_fail_1:",
        "lda zag64_module_graph_load_0_row0_new",
        "jsr zag64_module_unload_dependency_row3",
        "zag64_module_load_dependency_row3:",
        "zag64_module_dependency_row3_filename:",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_unload_dependency_row3:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_registry_entry_count = 4") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_registry_row3_reu_cache = $031800") != null);
}

test "dependency graph acquire emits topological row acquires and rollback" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x002000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 4 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{
        \\                .math_core = "mathcore",
        \\                .pathing = "pathing",
        \\                .fixed_math = "fixedmath",
        \\            },
        \\        },
        \\        .dependency_graph = .{
        \\            .math_core = .{ .deps = .{ .fixed_math } },
        \\            .pathing = .{ .deps = .{} },
        \\            .fixed_math = .{ .deps = .{} },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_graph_acquire",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core", "pathing" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    const ok = z64.module.acquireDependencyGraph("math_core");
        \\    _ = ok;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_acquire_dependency_row3",
        "beq module_dependency_graph_acquire_0_fail_0",
        "sta zag64_module_graph_load_0_row0_new",
        "jsr zag64_module_acquire_dependency_row1",
        "beq module_dependency_graph_acquire_0_fail_1",
        "module_dependency_graph_acquire_0_fail_1:",
        "lda zag64_module_graph_load_0_row0_new",
        "jsr zag64_module_unload_dependency_row3",
        "zag64_module_acquire_dependency_row3:",
        "inc zag64_module_registry_row3_refcount",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_dependency_row3:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_unload_dependency_row3:") != null);
}

test "dependency graph release emits reverse topological row releases" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x002000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 4 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{
        \\                .math_core = "mathcore",
        \\                .pathing = "pathing",
        \\                .fixed_math = "fixedmath",
        \\            },
        \\        },
        \\        .dependency_graph = .{
        \\            .math_core = .{ .deps = .{ .fixed_math } },
        \\            .pathing = .{ .deps = .{} },
        \\            .fixed_math = .{ .deps = .{} },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_graph_release",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core", "pathing" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    z64.module.releaseDependencyGraph("math_core");
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "jsr zag64_module_unload_dependency_row1",
        "jsr zag64_module_unload_dependency_row3",
        "zag64_module_unload_dependency_row1:",
        "zag64_module_unload_dependency_row3:",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_dependency_row1:") == null);
}

test "graph node dependency sidecars validate without making transitive nodes callable" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x002000 },
        \\        .registry = .{ .capacity = 4 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{
        \\                .math_core = "mathcore",
        \\                .pathing = "pathing",
        \\                .fixed_math = "fixedmath",
        \\            },
        \\        },
        \\        .dependency_graph = .{
        \\            .math_core = .{ .deps = .{ .fixed_math } },
        \\            .pathing = .{ .deps = .{} },
        \\            .fixed_math = .{ .deps = .{} },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_graph_sidecars",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core", "pathing" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {}
    );
    defer parsed.deinit(std.testing.allocator);

    const params = [_]module_sidecars.DependencyParam{.{ .ty = .u8, .offset = 0 }};
    const math_exports = [_]module_sidecars.DependencyExport{.{
        .name = "add",
        .ordinal = 0,
        .target_original = 0x2400,
        .return_type = .u8,
        .params = &params,
        .frame_size = 3,
    }};
    const fixed_exports = [_]module_sidecars.DependencyExport{.{
        .name = "bias",
        .ordinal = 0,
        .target_original = 0x2500,
        .return_type = .u8,
        .params = &params,
        .frame_size = 3,
    }};
    const deps = [_]module_sidecars.DependencyModule{
        .{
            .id = "math_core",
            .payload_start = 0x2400,
            .jump_table_bytes = 3,
            .load_window_addr = 0xc000,
            .load_window_size = 0x0800,
            .payload_length = 0x0100,
            .exports = &math_exports,
            .relocations = &.{},
        },
        .{
            .id = "fixed_math",
            .payload_start = 0x2500,
            .jump_table_bytes = 3,
            .load_window_addr = 0xc000,
            .load_window_size = 0x0800,
            .payload_length = 0x0100,
            .exports = &fixed_exports,
            .relocations = &.{},
        },
    };

    const asm_text = try emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &deps });
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_activate_dependency_row3:") == null);

    const ghost = [_]module_sidecars.DependencyModule{.{
        .id = "ghost_math",
        .payload_start = 0x2500,
        .jump_table_bytes = 3,
        .load_window_addr = 0xc000,
        .load_window_size = 0x0800,
        .payload_length = 0x0100,
        .exports = &fixed_exports,
        .relocations = &.{},
    }};
    try std.testing.expectError(error.UnknownZag64Module, emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &ghost }));
}

test "assigned dependency sidecars may target an extra load window" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .extra_load_windows = .{
        \\            .aux = .{ .addr = 0x6000, .size = 0x0800 },
        \\        },
        \\        .window_assignments = .{
        \\            .math_core = .aux,
        \\        },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x001000 },
        \\        .registry = .{ .capacity = 2 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{ .math_core = "mathcore" },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_window_sidecar",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    if (z64.module.call("math_core", "add", .{3})) |value| {
        \\        _ = value;
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const params = [_]module_sidecars.DependencyParam{.{ .ty = .u8, .offset = 0 }};
    const exports = [_]module_sidecars.DependencyExport{.{
        .name = "add",
        .ordinal = 0,
        .target_original = 0x2400,
        .return_type = .u8,
        .params = &params,
        .frame_size = 3,
    }};
    const deps = [_]module_sidecars.DependencyModule{.{
        .id = "math_core",
        .payload_start = 0x2400,
        .jump_table_bytes = 3,
        .load_window_addr = 0xc000,
        .load_window_size = 0x0800,
        .payload_length = 0x0100,
        .exports = &exports,
        .relocations = &.{},
    }};

    const asm_text = try emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &deps });
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "lda zag64_module_registry_active_row_aux",
        "jsr zag64_module_activate_dependency_row1",
        "jsr $6000",
        "sta zag64_module_registry_active_row_aux",
        "zag64_module_registry_row1_reu_cache = $030800",
    });

    const too_large = [_]module_sidecars.DependencyModule{.{
        .id = "math_core",
        .payload_start = 0x2400,
        .jump_table_bytes = 3,
        .load_window_addr = 0xc000,
        .load_window_size = 0x0800,
        .payload_length = 0x0900,
        .exports = &exports,
        .relocations = &.{},
    }};
    try std.testing.expectError(error.Zag64ModulePayloadTooLarge, emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &too_large }));
}

test "assigned dependency sidecars may target a BASIC banked load window" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .extra_load_windows = .{
        \\            .basic = .{ .addr = 0xa000, .size = 0x0800, .bank = .ram_under_basic },
        \\        },
        \\        .window_assignments = .{
        \\            .math_core = .basic,
        \\        },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x001000 },
        \\        .registry = .{ .capacity = 2 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{ .math_core = "mathcore" },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_basic_window_sidecar",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    if (z64.module.call("math_core", "add", .{3})) |value| {
        \\        _ = value;
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const params = [_]module_sidecars.DependencyParam{.{ .ty = .u8, .offset = 0 }};
    const exports = [_]module_sidecars.DependencyExport{.{
        .name = "add",
        .ordinal = 0,
        .target_original = 0x2400,
        .return_type = .u8,
        .params = &params,
        .frame_size = 3,
    }};
    const deps = [_]module_sidecars.DependencyModule{.{
        .id = "math_core",
        .payload_start = 0x2400,
        .jump_table_bytes = 3,
        .load_window_addr = 0xc000,
        .load_window_size = 0x0800,
        .payload_length = 0x0100,
        .exports = &exports,
        .relocations = &.{},
    }};

    const asm_text = try emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &deps });
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "lda zag64_module_registry_active_row_basic",
        "jsr zag64_module_activate_dependency_row1",
        "zag64_module_activate_dependency_row1:",
        "lda $0001",
        "sta zag64_module_bank_saved_port",
        "and #$fe",
        "sta $0001",
        "jsr zag64_reu_copy_reu_to_c64",
        "sta $a001",
        "lda zag64_module_bank_saved_port",
        "sta $0001",
        "sta zag64_module_registry_active_row_basic",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr $a000") != null);
}

test "assigned dependency sidecars may target a KERNAL banked load window" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .extra_load_windows = .{
        \\            .kernal = .{ .addr = 0xe000, .size = 0x0800, .bank = .ram_under_kernal },
        \\        },
        \\        .window_assignments = .{
        \\            .math_core = .kernal,
        \\        },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x001000 },
        \\        .registry = .{ .capacity = 2 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{ .math_core = "mathcore" },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_kernal_window_sidecar",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    if (z64.module.call("math_core", "add", .{3})) |value| {
        \\        _ = value;
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const params = [_]module_sidecars.DependencyParam{.{ .ty = .u8, .offset = 0 }};
    const exports = [_]module_sidecars.DependencyExport{.{
        .name = "add",
        .ordinal = 0,
        .target_original = 0x2400,
        .return_type = .u8,
        .params = &params,
        .frame_size = 3,
    }};
    const deps = [_]module_sidecars.DependencyModule{.{
        .id = "math_core",
        .payload_start = 0x2400,
        .jump_table_bytes = 3,
        .load_window_addr = 0xc000,
        .load_window_size = 0x0800,
        .payload_length = 0x0100,
        .exports = &exports,
        .relocations = &.{},
    }};

    const asm_text = try emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &deps });
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "lda zag64_module_registry_active_row_kernal",
        "jsr zag64_module_activate_dependency_row1",
        "zag64_module_activate_dependency_row1:",
        "php",
        "sei",
        "lda $0001",
        "sta zag64_module_bank_saved_port",
        "and #$fd",
        "sta $0001",
        "jsr zag64_reu_copy_reu_to_c64",
        "sta $e001",
        "lda zag64_module_bank_saved_port",
        "sta $0001",
        "plp",
        "sta zag64_module_registry_active_row_kernal",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr $e000") != null);
}

test "low-level graph node calls dispatch through transitive registry rows" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x002000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 4 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{
        \\                .math_core = "mathcore",
        \\                .pathing = "pathing",
        \\                .fixed_math = "fixedmath",
        \\            },
        \\        },
        \\        .dependency_graph = .{
        \\            .math_core = .{ .deps = .{ .fixed_math } },
        \\            .pathing = .{ .deps = .{} },
        \\            .fixed_math = .{ .deps = .{} },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_graph_calls",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core", "pathing" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    if (z64.module.call("fixed_math", "bias", .{4})) |value| { _ = value; }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const params = [_]module_sidecars.DependencyParam{.{ .ty = .u8, .offset = 0 }};
    const fixed_exports = [_]module_sidecars.DependencyExport{.{
        .name = "bias",
        .ordinal = 0,
        .target_original = 0x2500,
        .return_type = .u8,
        .params = &params,
        .frame_size = 3,
    }};
    const deps = [_]module_sidecars.DependencyModule{.{
        .id = "fixed_math",
        .payload_start = 0x2500,
        .jump_table_bytes = 3,
        .load_window_addr = 0xc000,
        .load_window_size = 0x0800,
        .payload_length = 0x0100,
        .exports = &fixed_exports,
        .relocations = &.{},
    }};

    const asm_text = try emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &deps });
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "lda zag64_module_registry_row3_loaded",
        "jsr zag64_module_activate_dependency_row3",
        "jsr zag64_module_registry_jump_table+0",
        "zag64_module_activate_dependency_row3:",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_load_dependency_row3:") == null);

    try std.testing.expectError(error.MissingZag64DependencySidecar, emitProgramWithOptions(std.testing.allocator, parsed.program, .{}));
}

test "typed graph node binding calls lower to transitive registry rows" {
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const z64 = @import("z64");
        \\const FixedMath = z64.module.import(.fixed_math, .{
        \\    .bias = fn (u8) u8,
        \\});
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .modules = .{
        \\        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        \\        .reu_cache = .{ .addr = 0x030000, .size = 0x002000 },
        \\        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        \\        .registry = .{ .capacity = 4 },
        \\        .disk_manifest = .{
        \\            .current = "enemyrt",
        \\            .deps = .{
        \\                .math_core = "mathcore",
        \\                .pathing = "pathing",
        \\                .fixed_math = "fixedmath",
        \\            },
        \\        },
        \\        .dependency_graph = .{
        \\            .math_core = .{ .deps = .{ .fixed_math } },
        \\            .pathing = .{ .deps = .{} },
        \\            .fixed_math = .{ .deps = .{} },
        \\        },
        \\    },
        \\    .abi = .{ .functions = .{ .tick = .{ .frame = .stack } } },
        \\};
        \\pub const zag64_module = .{
        \\    .id = "enemy_typed_graph_node",
        \\    .abi = 1,
        \\    .flags = .{},
        \\    .exports = .{ .tick = tick },
        \\    .deps = .{ "math_core", "pathing" },
        \\};
        \\fn tick(v: u8) u8 { return v + 1; }
        \\export fn main() void {
        \\    if (FixedMath.bias(4)) |value| { _ = value; }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const params = [_]module_sidecars.DependencyParam{.{ .ty = .u8, .offset = 0 }};
    const fixed_exports = [_]module_sidecars.DependencyExport{.{
        .name = "bias",
        .ordinal = 0,
        .target_original = 0x2500,
        .return_type = .u8,
        .params = &params,
        .frame_size = 3,
    }};
    const deps = [_]module_sidecars.DependencyModule{.{
        .id = "fixed_math",
        .payload_start = 0x2500,
        .jump_table_bytes = 3,
        .load_window_addr = 0xc000,
        .load_window_size = 0x0800,
        .payload_length = 0x0100,
        .exports = &fixed_exports,
        .relocations = &.{},
    }};

    const asm_text = try emitProgramWithOptions(std.testing.allocator, parsed.program, .{ .dependency_modules = &deps });
    defer std.testing.allocator.free(asm_text);
    try expectContainsInOrder(asm_text, &.{
        "lda zag64_module_registry_row3_loaded",
        "jsr zag64_module_activate_dependency_row3",
        "jsr zag64_module_registry_jump_table+0",
    });
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "FixedMath") == null);
    try std.testing.expectError(error.MissingZag64DependencySidecar, emitProgramWithOptions(std.testing.allocator, parsed.program, .{}));
}
