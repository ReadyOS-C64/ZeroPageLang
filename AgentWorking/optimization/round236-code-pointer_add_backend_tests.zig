const std = @import("std");
const parser = @import("../../parser.zig");
const pipeline = @import("pipeline.zig");
const a = std.testing.allocator;

test "regional pointer forwarding preserves original complete application and physical call prefix" {
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe_idiomatic.zp64", a, .limited(65536));
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeRegionalPointerForTest(a, parsed.program);
    defer a.free(before);
    const result = try @import("pointer_add_forwarding.zig").rewriteApplicationRegions(a, parsed.program, before) orelse return error.ExpectedRegionalPointers;
    defer a.free(result);
    try has(result, "; fixed-extent regional pointer forwarding owner=drawCell bytes=52\n    .fill 52,0\n");
    const entry = "drawCell:\n";
    const old_start = std.mem.indexOf(u8, before, entry).?;
    const new_start = std.mem.indexOf(u8, result, entry).?;
    const first_setup = "    ldx drawCell_screen+1\n    lda drawCell_screen\n    sta zeropage_ptr_tmp\n";
    const prefix_end = std.mem.indexOfPos(u8, before, old_start, first_setup).?;
    try std.testing.expectEqualStrings(before[0..prefix_end], result[0 .. new_start + prefix_end - old_start]);
    const frame = "; zeropage_section_begin owner=function:drawCell kind=static_frame";
    const old_end = std.mem.indexOf(u8, before, frame).?;
    const new_end = std.mem.indexOf(u8, result, frame).?;
    try std.testing.expectEqualStrings(std.mem.trimEnd(u8, before[old_end..], "\n"), std.mem.trimEnd(u8, result[new_end..], "\n"));
    try std.testing.expectEqual(std.mem.count(u8, before, "jsr pixelOffset\n"), std.mem.count(u8, result, "jsr pixelOffset\n"));
    const final = try pipeline.emitProgram(a, parsed.program);
    defer a.free(final);
    try has(final, "; zeropage_selector_word_add ");
    try has(final, "; fixed-extent regional pointer forwarding owner=drawCell bytes=52\n");
}

test "regional pointer forwarding rejects moved calls interior entries pointer aliases and wrong arithmetic" {
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe_idiomatic.zp64", a, .limited(65536));
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeRegionalPointerForTest(a, parsed.program);
    defer a.free(before);
    for ([_][2][]const u8{
        .{ "for_8_done:\n", "for_8_done:\n    jsr glyphFilled\n" },
        .{ "    jsr drawCell\n", "    jsr if_35_then\n" },
        .{ "    jsr drawCell\n", "    lda #<for_8_next\n    jsr drawCell\n" },
        .{ "zeropage_ptr_tmp = $fb", "zeropage_ptr_tmp = $fc" },
        .{ "    adc zeropage_ptr_value\n", "    sbc zeropage_ptr_value\n" },
        .{ "    stx zeropage_ptr_value+1\n", "    sta zeropage_ptr_value+1\n" },
        .{ "drawCell_offset:\n    .word 0", "drawCell_offset:\n    .byte 0" },
    }) |pair| {
        try has(before, pair[0]);
        const changed = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        defer a.free(changed);
        const result = try @import("pointer_add_forwarding.zig").rewriteApplicationRegions(a, parsed.program, changed);
        defer if (result) |text| a.free(text);
        if (std.mem.startsWith(u8, pair[0], "drawCell_offset:")) {
            // An incomplete source word cannot justify moving its loads. The
            // old register-only packet still forwards the exact captured AX
            // and retains every P/V write, independent of those prior loads.
            try has(result orelse return error.ExpectedRegisterOnlyFallback, "; fixed-extent regional pointer forwarding owner=drawCell bytes=20\n");
        } else if (result) |text| try lacks(text, "; fixed-extent regional pointer forwarding owner=drawCell ");
    }
    // Original full Board values remain. A physical indexed-origin proof,
    // rather than an assumed array/copy bound, can certify following storage.
    const original = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "sampleapps/tictactoe/tictactoe.zp64", a, .limited(65536));
    defer a.free(original);
    const value_app = try parser.parseSource(a, original);
    defer value_app.deinit(a);
    const text = try pipeline.emitProgram(a, value_app.program);
    defer a.free(text);
    try has(text, "; fixed-extent regional pointer forwarding owner=drawCell bytes=52\n");
    const value_before = try pipeline.emitBeforeRegionalPointerForTest(a, value_app.program);
    defer a.free(value_before);
    for ([_][]const u8{ "    lda #<drawBoard_board_cells\n    lda drawBoard_board_cells,y", "    lda drawBoard_board_cells-1,y", "    lda pixelOffset_offset,y" }) |origin| {
        try has(value_before, "    lda drawBoard_board_cells,y");
        const changed = try std.mem.replaceOwned(u8, a, value_before, "    lda drawBoard_board_cells,y", origin);
        defer a.free(changed);
        const result = try @import("pointer_add_forwarding.zig").rewriteApplicationRegions(a, value_app.program, changed);
        defer if (result) |bytes| a.free(bytes);
        if (result) |bytes| try lacks(bytes, "; fixed-extent regional pointer forwarding owner=drawCell ");
    }
}
const body =
    \\fn readIndexed(pointer: [*]volatile u8, index: u16) u8 { return pointer[index]; }
    \\fn writeIndexed(pointer: [*]volatile u8, index: u16, value: u8) void { pointer[index] = value; }
    \\export fn main() void {
    \\    const pointer: [*]volatile u8 = @ptrFromInt(0xc1ff);
    \\    writeIndexed(pointer, 0x0101, 0x81);
    \\    _ = readIndexed(pointer, 0x0101);
    \\}
;
const old_setup =
    \\    sta zeropage_ptr_value
    \\    stx zeropage_ptr_value+1
    \\    clc
    \\    lda zeropage_ptr_tmp
    \\    adc zeropage_ptr_value
    \\    sta zeropage_ptr_tmp
    \\    lda zeropage_ptr_tmp+1
    \\    adc zeropage_ptr_value+1
    \\    sta zeropage_ptr_tmp+1
;
const new_setup =
    \\    sta zeropage_ptr_value
    \\    stx zeropage_ptr_value+1
    \\    clc
    \\    adc zeropage_ptr_tmp
    \\    sta zeropage_ptr_tmp
    \\    txa
    \\    adc zeropage_ptr_tmp+1
    \\    sta zeropage_ptr_tmp+1
;
fn emitted(prefix: []const u8, source_body: []const u8) ![]u8 {
    const text = try std.mem.concat(a, u8, &.{ prefix, "\n", source_body });
    defer a.free(text);
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    return pipeline.emitProgram(a, parsed.program);
}
fn has(text: []const u8, needle: []const u8) !void {
    try std.testing.expect(std.mem.indexOf(u8, text, needle) != null);
}
fn lacks(text: []const u8, needle: []const u8) !void {
    try std.testing.expect(std.mem.indexOf(u8, text, needle) == null);
}

test "pointer addition backend uses held index while retaining scratch writes and volatile accesses" {
    for ([_][]const u8{ "", "pub const zeropage_options = .{ .zero_page = .{ .profile = .kernal, .allocation = .off } };", "pub const zeropage_options = .{ .zero_page = .{ .profile = .kernal, .allocation = .scratch } };", "pub const zeropage_options = .{ .zero_page = .{ .profile = .kernal, .allocation = .scalars } };" }) |prefix| {
        const assembly = try emitted(prefix, body);
        defer a.free(assembly);
        try has(assembly, "    adc readIndexed_pointer\n    sta zeropage_ptr_tmp\n    txa\n    adc readIndexed_pointer+1\n");
        try has(assembly, "    adc writeIndexed_pointer\n    sta zeropage_ptr_tmp\n    txa\n    adc writeIndexed_pointer+1\n");
        try lacks(assembly, old_setup);
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, assembly, "    lda (zeropage_ptr_tmp),y\n"));
        try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, assembly, "    sta (zeropage_ptr_tmp),y\n"));
    }
}

test "pointer addition backend respects source selected pointer pairs and full pool" {
    const prefix = "pub const zeropage_options = .{ .zero_page = .{ .profile = .kernal, .allocation = .scalars, .ranges = .{ .{ .addr = 0x20, .size = 4 } } } };";
    const assembly = try emitted(prefix, body);
    defer a.free(assembly);
    try has(assembly, "    adc readIndexed_pointer\n");
    try has(assembly, "    adc writeIndexed_pointer\n");
    try lacks(assembly, old_setup);
    try has(assembly, "zeropage_ptr_tmp = address($20)");
    try has(assembly, "zeropage_ptr_value:\n    .word 0");
}

test "pointer addition backend retained asm and ROM shadow keep original setup" {
    const asm_body =
        \\fn readIndexed(pointer: [*]volatile u8, index: u16) u8 { return pointer[index]; }
        \\export fn main() void {
        \\    const pointer: [*]volatile u8 = @ptrFromInt(0xc1ff);
        \\    _ = readIndexed(pointer, 0x0101);
        \\    asm {
        \\        nop
        \\    }
        \\}
    ;
    const assembly = try emitted("", asm_body);
    defer a.free(assembly);
    try has(assembly, old_setup);
    try lacks(assembly, new_setup);
    const shadow = try emitted("pub const zeropage_options = .{ .image = .{ .basic_stub = false, .load_addr = 0xa000, .entry_addr = 0xa000 } };", body);
    defer a.free(shadow);
    try has(shadow, old_setup);
    try lacks(shadow, new_setup);
}

test "pointer addition backend module and fixed placement keep original setup" {
    const module_prefix =
        \\pub const zeropage_options = .{ .stack = .{ .base = 0xc800, .size = 0x400 }, .abi = .{ .functions = .{ .entry = .{ .frame = .stack } } } };
        \\pub const zeropage_module = .{ .id = "pointer_guard", .abi = 1, .exports = .{ .entry = entry }, .deps = .{} };
        \\fn entry(value: u8) u8 { return value; }
    ;
    const placement_prefix =
        \\pub const zeropage_options = .{ .memory = .{ .regions = .{ .fixed = .{ .addr = 0x2000, .size = 0x100 } }, .placements = .{ .fixed = .{ .region = .fixed, .load = .direct, .functions = .{ placed } } } } };
        \\fn placed() u8 { return 7; }
    ;
    for ([_][]const u8{ module_prefix, placement_prefix }) |prefix| {
        const assembly = try emitted(prefix, body);
        defer a.free(assembly);
        try has(assembly, old_setup);
        try lacks(assembly, new_setup);
    }
}
