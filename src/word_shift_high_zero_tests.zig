const std = @import("std");
const parser = @import("parser.zig");
const pass = @import("codegen/tass64/word_shift_high_zero.zig");
const a = std.testing.allocator;
const source = "fn f() void {} export fn main() void {f();}";
const head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const shift = "    asl\n    tay\n    txa\n    rol\n    tax\n    tya\n";
const tail = "    rts\n; zeropage_section_end owner=function:f kind=code\n";
fn check(text: []const u8, body: []const u8, count: usize) !void {
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ head, body, tail });
    defer a.free(input);
    const result = try pass.rewrite(a, parsed.program, input);
    defer if (result) |v| a.free(v);
    if (count == 0) {
        try std.testing.expect(result == null);
        return;
    }
    const output = result orelse return error.ExpectedWordShift;
    try std.testing.expectEqual(count, std.mem.count(u8, output, "    bcc zeropage_shift_high_zero_"));
    try std.testing.expect(std.mem.indexOf(u8, output, "    asl\n    tay\n    bcc zeropage_shift_high_zero_") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "    inx\nzeropage_shift_high_zero_") != null);
}
test "zero high word shift keeps AX Y and source records when C NZ are dead" {
    try check(source, "    ldx #0\n    lda $c100\n; zeropage_private_local_store owner=f binding=value label=f_value byte=0 register=a\n" ++ shift ++ "; zeropage_private_local_store owner=f binding=value label=f_value byte=1 register=x\n    clc\n    ora #0\n", 1);
}
test "zero high word shift accepts an exported function without fixed input assumptions" {
    try check("export fn f() void {} export fn main() void {f();}", "    ldx #0\n    lda $c100\n" ++ shift ++ "    clc\n    ora #0\n", 1);
}
test "zero high word shift requires a zero reaching X definition across every entry" {
    for ([_][]const u8{ "    ldx #1\n    lda $c100\n", "    lda $c100\n", "    ldx #0\njoined:\n    lda $c100\n", "    ldx #0\n    inx\n    lda $c100\n", "    ldx #0\n    lda $c100\n    tax\n", "    ldx #0\n    jsr g\n    lda $c100\n" }) |setup| {
        const body = try std.mem.concat(a, u8, &.{ setup, shift, "    clc\n    ora #0\n" });
        defer a.free(body);
        try check(source, body, 0);
    }
}
test "zero high word shift retains live C NZ status snapshots and raw return flags" {
    for ([_][]const u8{ "", "    php\n    pla\n    clc\n    ora #0\n", "    bcs done\ndone:\n    clc\n    ora #0\n", "    beq done\ndone:\n    clc\n    ora #0\n", "    clc\n", "    ora #0\n" }) |suffix| {
        const body = try std.mem.concat(a, u8, &.{ "    ldx #0\n    lda $c100\n", shift, suffix });
        defer a.free(body);
        try check(source, body, 0);
    }
}
test "zero high word shift requires flags dead on both CFG continuations" {
    try check(source, "    ldx #0\n    lda $c100\n" ++ shift ++ "    bvc other\n    clc\n    ora #0\n    jmp done\nother:\n    clc\n    ora #0\ndone:\n", 1);
    try check(source, "    ldx #0\n    lda $c100\n" ++ shift ++ "    bvc other\n    clc\n    ora #0\n    jmp done\nother:\n    clc\ndone:\n", 0);
}
test "zero high word shift rejects interior control entries and intermediate source observations" {
    for ([_][]const u8{ "mid:\n", "; zeropage_private_local_store owner=f binding=value label=f_value byte=0 register=a\n" }) |event| {
        const insertion = try std.mem.concat(a, u8, &.{ event, "    rol\n" });
        defer a.free(insertion);
        const packet = try std.mem.replaceOwned(u8, a, shift, "    rol\n", insertion);
        defer a.free(packet);
        const body = try std.mem.concat(a, u8, &.{ "    ldx #0\n    lda $c100\n", packet, "    clc\n    ora #0\n" });
        defer a.free(body);
        try check(source, body, 0);
    }
}
test "zero high word shift preserves V and source labels through consecutive packets" {
    try check(source, "    ldx #0\n    lda $c100\n" ++ shift ++ shift ++ "    bvs done\ndone:\n    clc\n    ora #0\n", 1);
}
test "zero high word shift declines physical image stack observers and label collisions" {
    const body = "    ldx #0\n    lda $c100\n" ++ shift ++ "    clc\n    ora #0\n";
    for ([_][]const u8{ "0x2000", "0x0100" }) |addr| {
        const text = try std.fmt.allocPrint(a, "fn f() void {{}} export fn main() void {{const p:*volatile u8=@ptrFromInt({s});_=p.*;f();}}", .{addr});
        defer a.free(text);
        try check(text, body, 0);
    }
    try check(source, body ++ "zeropage_shift_high_zero_0_done:\n", 0);
}

test "zero high word shift invalidates X across a real call and can prove a later reload" {
    const call = "    ldx #0\n    jsr helper\n    lda $c100\n";
    const suffix = "    clc\n    ora #0\n    rts\nhelper:\n    inx\n    rts\n";
    try check(source, call ++ shift ++ suffix, 0);
    try check(source, call ++ "    ldx #0\n" ++ shift ++ suffix, 1);
}

const stack_shift = "    asl\n    pha\n    txa\n    rol\n    tax\n    pla\n";
fn checkStack(text: []const u8, body: []const u8, count: usize) !void {
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ head, body, tail });
    defer a.free(input);
    const result = try pass.rewrite(a, parsed.program, input);
    defer if (result) |v| a.free(v);
    if (count == 0) {
        try std.testing.expect(result == null);
        return;
    }
    const output = result orelse return error.ExpectedStackShift;
    try std.testing.expectEqual(count, std.mem.count(u8, output, "    bcc zeropage_shift_stack_high_zero_"));
    try std.testing.expect(std.mem.indexOf(u8, output, "    asl\n    pha\n    bcc zeropage_shift_stack_high_zero_") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "_done:\n    pla\n") != null);
    try std.testing.expectEqual(std.mem.count(u8, input, "    pha\n"), std.mem.count(u8, output, "    pha\n"));
    try std.testing.expectEqual(std.mem.count(u8, input, "    pla\n"), std.mem.count(u8, output, "    pla\n"));
    try std.testing.expectEqual(std.mem.count(u8, input, "\n"), std.mem.count(u8, output, "\n"));
}
test "zero high hardware shift preserves every push pop with live NZ and dead C" {
    try checkStack(source, "    ldx #0\n    lda $c100\n" ++ stack_shift ++ "    clc\n", 1);
}
test "zero high hardware shift supports exported functions without private caller assumptions" {
    try checkStack("export fn f() void {} export fn main() void {f();}", "    ldx #0\n    lda $c100\n" ++ stack_shift ++ "    clc\n", 1);
}
test "zero high hardware shift keeps live carry status snapshots and unknown high bytes" {
    try checkStack(source, "    ldx #0\n    lda $c100\n" ++ stack_shift, 0);
    try checkStack(source, "    ldx #0\n    lda $c100\n" ++ stack_shift ++ "    php\n    pla\n    clc\n", 0);
    try checkStack(source, "    ldx #1\n    lda $c100\n" ++ stack_shift ++ "    clc\n", 0);
    try checkStack(source, "    ldx $c101\n    lda $c100\n" ++ stack_shift ++ "    clc\n", 0);
}
test "zero high hardware shift can retain a live NZ branch while proving C dead" {
    try checkStack(source, "    ldx #0\n    lda $c100\n" ++ stack_shift ++ "    beq other\n    clc\n    jmp done\nother:\n    clc\ndone:\n", 1);
    try checkStack(source, "    ldx #0\n    lda $c100\n" ++ stack_shift ++ "    beq other\n    clc\n    jmp done\nother:\n    nop\ndone:\n", 0);
}
test "zero high hardware shift rejects intermediate source events and control entries" {
    for ([_][]const u8{ "mid:\n", "; zeropage_private_local_store owner=f binding=value label=f_value byte=0 register=a\n" }) |event| {
        const insertion = try std.mem.concat(a, u8, &.{ event, "    rol\n" });
        defer a.free(insertion);
        const packet = try std.mem.replaceOwned(u8, a, stack_shift, "    rol\n", insertion);
        defer a.free(packet);
        const body = try std.mem.concat(a, u8, &.{ "    ldx #0\n    lda $c100\n", packet, "    clc\n" });
        defer a.free(body);
        try checkStack(source, body, 0);
    }
}
test "zero high hardware shift invalidates high X at a real call and accepts a new reload" {
    const call = "    ldx #0\n    jsr helper\n    lda $c100\n";
    const suffix = "    clc\n    rts\nhelper:\n    inx\n    rts\n";
    try checkStack(source, call ++ stack_shift ++ suffix, 0);
    try checkStack(source, call ++ "    ldx #0\n" ++ stack_shift ++ suffix, 1);
}
test "zero high hardware shift has a separate counter preserving Y packet labels" {
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const input = head ++ "    ldx #0\n    lda $c100\n" ++ stack_shift ++ "    clc\n    ldx #0\n    lda $c101\n" ++ shift ++ "    clc\n    ora #0\n" ++ tail;
    const output = (try pass.rewrite(a, parsed.program, input)) orelse return error.ExpectedBothShifts;
    defer a.free(output);
    try std.testing.expect(std.mem.indexOf(u8, output, "zeropage_shift_stack_high_zero_0_done:") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "zeropage_shift_high_zero_0_done:") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "zeropage_shift_high_zero_1_done:") == null);
}
test "zero high hardware shift keeps physical stack observers and namespace collisions" {
    const body = "    ldx #0\n    lda $c100\n" ++ stack_shift ++ "    clc\n";
    try checkStack("fn f() void {} export fn main() void {const p:*volatile u8=@ptrFromInt(0x0100);_=p.*;f();}", body, 0);
    try checkStack(source, body ++ "zeropage_shift_stack_high_zero_0_done:\n", 0);
    try checkStack(source, body ++ "zeropage_shift_high_zero_9_done:\n", 1);
}

fn checkBounded(setup: []const u8, hardware: bool, suffix: []const u8) !void {
    const parsed = try parser.parseSource(a, "export fn f() void {} export fn main() void {f();}");
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ head, setup, if (hardware) stack_shift else shift, suffix, tail });
    defer a.free(input);
    const expected = try std.mem.concat(a, u8, &.{ head, setup, if (hardware) "    asl\n    pha\n    pla\n" else "    asl\n    tay\n", suffix, tail });
    defer a.free(expected);
    const result = (try pass.rewrite(a, parsed.program, input)) orelse return error.ExpectedBoundedShift;
    defer a.free(result);
    try std.testing.expectEqualStrings(expected, result);
}
test "bounded zero-high shifts preserve live return C NZ for every packet kind" {
    for ([_]bool{ false, true }) |hardware| {
        for ([_][]const u8{ "0", "1", "63", "64", "127", "$7f" }) |literal| {
            const setup = try std.fmt.allocPrint(a, "    ldx #0\n    lda #{s}\n", .{literal});
            defer a.free(setup);
            try checkBounded(setup, hardware, "");
        }
    }
}
test "bounded zero-high shifts learn runtime AND masks and accumulator right shifts" {
    for ([_]bool{ false, true }) |hardware| {
        try checkBounded("    ldx #0\n    lda $c100\n    and #127\n", hardware, "");
        try checkBounded("    lda $c100\n    and #63\n    ldx #0\n", hardware, "");
        try checkBounded("    ldx #0\n    lda $c100\n    lsr\n", hardware, "");
        try checkBounded("    ldx #0\n    txa\n", hardware, "");
    }
}
test "bounded zero-high shifts retain physical stack operations and flag snapshots" {
    for ([_]bool{ false, true }) |hardware| try checkBounded("    ldx #0\n    lda $c100\n    and #127\n", hardware, "    php\n    pla\n");
}
test "bounded zero-high shifts preserve all live branch flag consumers" {
    for ([_][]const u8{ "bcc", "bcs", "beq", "bne", "bmi", "bpl", "bvs", "bvc" }) |branch| {
        const suffix = try std.fmt.allocPrint(a, "    {s} done\ndone:\n", .{branch});
        defer a.free(suffix);
        for ([_]bool{ false, true }) |hardware| try checkBounded("    ldx #0\n    lda $c100\n    and #127\n", hardware, suffix);
    }
}
test "bounded zero-high shifts do not infer low A from high immediates or high masks" {
    for ([_][]const u8{ "    ldx #0\n    lda #128\n", "    ldx #0\n    lda #255\n", "    ldx #0\n    lda $c100\n    and #128\n", "    ldx #0\n    lda $c100\n    and #255\n" }) |setup| {
        const body = try std.mem.concat(a, u8, &.{ setup, shift });
        defer a.free(body);
        try check(source, body, 0);
        const hardware_body = try std.mem.concat(a, u8, &.{ setup, stack_shift });
        defer a.free(hardware_body);
        try checkStack(source, hardware_body, 0);
    }
}
test "bounded zero-high shifts invalidate low A at unknown definitions calls and entries" {
    for ([_][]const u8{ "    lda $c100\n", "    pla\n", "    tya\n", "    adc #0\n", "    rol\n", "    sed\n", "    cld\n", "    jsr helper\n    ldx #0\n", "joined:\n    ldx #0\n", "    lsr tmp\n    lda tmp\n" }) |barrier| {
        const body = try std.mem.concat(a, u8, &.{ "    ldx #0\n    lda #1\n", barrier, shift });
        defer a.free(body);
        try check(source, body, 0);
        const hardware_body = try std.mem.concat(a, u8, &.{ "    ldx #0\n    lda #1\n", barrier, stack_shift });
        defer a.free(hardware_body);
        try checkStack(source, hardware_body, 0);
    }
}
test "bounded zero-high shifts retain unknown high bytes despite a low A bound" {
    try check(source, "    lda $c100\n    and #127\n" ++ shift, 0);
    try checkStack(source, "    ldx #1\n    lda $c100\n    and #127\n" ++ stack_shift, 0);
}
test "bounded zero-high shifts preserve general packet scratch serials" {
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const input = head ++ "    ldx #0\n    lda #1\n" ++ shift ++ "    clc\n    ora #0\n    ldx #0\n    lda $c100\n" ++ shift ++ "    clc\n    ora #0\n" ++ tail;
    const result = (try pass.rewrite(a, parsed.program, input)) orelse return error.ExpectedBoth;
    defer a.free(result);
    try std.testing.expect(std.mem.indexOf(u8, result, "zeropage_shift_high_zero_0_done") == null);
    try std.testing.expect(std.mem.indexOf(u8, result, "zeropage_shift_high_zero_1_done:") != null);
}
test "bounded zero-high shifts require no free scratch namespace" {
    for ([_]bool{ false, true }) |hardware| try checkBounded("    ldx #0\n    lda #1\n", hardware, "zeropage_shift_high_zero_0_done:\nzeropage_shift_stack_high_zero_0_done:\n");
}
test "bounded zero-high shifts retain source image and physical stack observers" {
    for ([_][]const u8{ "0x2000", "0x0100" }) |addr| {
        const text = try std.fmt.allocPrint(a, "fn f() void {{}} export fn main() void {{const p:*volatile u8=@ptrFromInt({s});_=p.*;f();}}", .{addr});
        defer a.free(text);
        try check(text, "    ldx #0\n    lda #1\n" ++ shift, 0);
        try checkStack(text, "    ldx #0\n    lda #1\n" ++ stack_shift, 0);
    }
}

const mask_bridge = "    pha\n    txa\n    and #0\n    tax\n    pla\n";
test "bounded zero-high shifts preserve bounds through the actual widened mask bridge" {
    const setup = "    ldx #0\n    lda $c100\n    and #127\n" ++ mask_bridge;
    for ([_]bool{ false, true }) |hardware| try checkBounded(setup, hardware, "");
}
test "bounded mask bridge demands exact zero high and no interior entry or record" {
    for ([_][]const u8{ "    and #1\n", "inside:\n    and #0\n", "; zeropage_private_local_store owner=f binding=x label=f_x byte=0 register=a\n    and #0\n" }) |replacement| {
        const bridge = try std.mem.replaceOwned(u8, a, mask_bridge, "    and #0\n", replacement);
        defer a.free(bridge);
        const body = try std.mem.concat(a, u8, &.{ "    ldx #0\n    lda $c100\n    and #127\n", bridge, shift });
        defer a.free(body);
        try check(source, body, 0);
    }
    try checkBounded("    lda $c100\n    and #127\n" ++ mask_bridge, false, "");
    try check(source, "    ldx #0\n    lda $c100\n    and #255\n" ++ mask_bridge ++ shift, 0);
    try check(source, "    ldx #0\n    lda $c100\n    and #127\n" ++ mask_bridge ++ "    pla\n" ++ shift, 0);
}
test "new mask bridge facts do not consume original general scratch serials" {
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const input = head ++ "    ldx #0\n    lda $c100\n    and #127\n" ++ mask_bridge ++ shift ++ "    ldx #0\n    lda $c101\n" ++ shift ++ "    clc\n    ora #0\n" ++ tail;
    const result = (try pass.rewrite(a, parsed.program, input)) orelse return error.ExpectedBoth;
    defer a.free(result);
    try std.testing.expect(std.mem.indexOf(u8, result, "zeropage_shift_high_zero_0_done:") != null);
    try std.testing.expect(std.mem.indexOf(u8, result, "zeropage_shift_high_zero_1_done:") == null);
}

fn checkMasks(text: []const u8, body: []const u8, expected: ?[]const u8) !void {
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ head, body, tail });
    defer a.free(input);
    const result = try pass.rewriteZeroHighMasks(a, parsed.program, input);
    defer if (result) |v| a.free(v);
    if (expected) |want| {
        const output = try std.mem.concat(a, u8, &.{ head, want, tail });
        defer a.free(output);
        try std.testing.expectEqualStrings(output, result orelse return error.ExpectedMaskCleanup);
    } else try std.testing.expect(result == null);
}
test "zero high masks retain PHA PLA and every live register and flag output" {
    try checkMasks("export fn f() void {} export fn main() void {f();}", "    ldx #0\n    lda $c100\n" ++ mask_bridge, "    ldx #0\n    lda $c100\n    pha\n    pla\n");
    try checkMasks(source, "    ldx #0\n    lda $c100\n" ++ mask_bridge ++ "    php\n    pla\n", "    ldx #0\n    lda $c100\n    pha\n    pla\n    php\n    pla\n");
}
test "zero high masks do not remove high clearing for unknown or nonzero X" {
    try checkMasks(source, "    lda $c100\n" ++ mask_bridge, null);
    try checkMasks(source, "    ldx #1\n    lda $c100\n" ++ mask_bridge, null);
    try checkMasks(source, "    ldx $c101\n    lda $c100\n" ++ mask_bridge, null);
}
test "retained unknown high mask proves zero for a later mask" {
    try checkMasks(source, "    ldx $c101\n    lda $c100\n" ++ mask_bridge ++ mask_bridge, "    ldx $c101\n    lda $c100\n" ++ mask_bridge ++ "    pha\n    pla\n");
}
test "zero high masks reject source events entries high bits and X clobbers" {
    for ([_][]const u8{ "    jsr helper\n", "    inx\n", "joined:\n", "    sei\n", "    cld\n" }) |barrier| {
        const body = try std.mem.concat(a, u8, &.{ "    ldx #0\n    lda $c100\n", barrier, mask_bridge });
        defer a.free(body);
        try checkMasks(source, body, null);
    }
    for ([_][]const u8{ "    and #1\n", "inside:\n    and #0\n", "; zeropage_private_local_store owner=f binding=x label=f_x byte=0 register=a\n    and #0\n" }) |replacement| {
        const bridge = try std.mem.replaceOwned(u8, a, mask_bridge, "    and #0\n", replacement);
        defer a.free(bridge);
        const body = try std.mem.concat(a, u8, &.{ "    ldx #0\n    lda $c100\n", bridge });
        defer a.free(body);
        try checkMasks(source, body, null);
    }
}
test "zero high masks keep image and physical stack observers" {
    for ([_][]const u8{ "0x2000", "0x0100" }) |address| {
        const text = try std.fmt.allocPrint(a, "fn f() void {{}} export fn main() void {{const p:*volatile u8=@ptrFromInt({s});_=p.*;f();}}", .{address});
        defer a.free(text);
        try checkMasks(text, "    ldx #0\n    lda $c100\n" ++ mask_bridge, null);
    }
}
test "widened word masks prove X zero independently of every incoming high byte" {
    for ([_]bool{ false, true }) |hardware| {
        try checkBounded("    ldx $c101\n    lda $c100\n    and #127\n" ++ mask_bridge, hardware, "");
        try checkBounded("    ldx #255\n    lda $c100\n    and #127\n" ++ mask_bridge, hardware, "");
        try checkBounded("    ldx $c101\n    lda $c100\n" ++ mask_bridge ++ "    lsr\n", hardware, "");
    }
}
