const std = @import("std");
const machine = @import("instruction.zig");

fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}

/// A conservative constant-address subset of already emitted 64tass syntax.
/// This does not expand the source grammar or normalize an effects operand.
/// Every term and intermediate must fit u16; symbols, locations, parentheses,
/// extraction, multiplication and wrap/cancellation guesses stay unknown.
pub fn address(text: []const u8) ?u16 {
    const s = trim(text);
    if (s.len == 0) return null;
    var cursor: usize = 0;
    var value: u32 = 0;
    var subtract = false;
    while (cursor < s.len) {
        const first = cursor;
        while (cursor < s.len and s[cursor] != '+' and s[cursor] != '-') : (cursor += 1) {}
        const term = trim(s[first..cursor]);
        if (term.len == 0 or (!std.ascii.isDigit(term[0]) and term[0] != '$')) return null;
        const n = machine.integer(term) orelse return null;
        if (n > 65535) return null;
        value = if (subtract) std.math.sub(u32, value, n) catch return null else std.math.add(u32, value, n) catch return null;
        if (value > 65535) return null;
        if (cursor == s.len) break;
        subtract = s[cursor] == '-';
        cursor += 1;
        if (cursor == s.len) return null;
    }
    return @intCast(value);
}

pub const Index = struct { address: u16, register: u16 };

/// Exactly three encoded bytes, independent of any surrounding labels. Only
/// legal absolute indexed NMOS operations enter this proof. Byte-forcing and
/// auto-zero-page results decline; explicit @w preserves absolute encoding.
/// Returning a width is not a memory-alias, control or observer certificate.
pub fn parse(text: []const u8) ?Index {
    const s = trim(text);
    const instruction = machine.Instruction.parse(s) orelse return null;
    const split = std.mem.indexOfAny(u8, s, " \t") orelse return null;
    var operand = trim(s[split..]);
    if (std.mem.startsWith(u8, operand, "@b ") or std.mem.startsWith(u8, operand, "@B ")) return null;
    const absolute = std.mem.startsWith(u8, operand, "@w ");
    if (absolute) operand = trim(operand[3..]);
    const comma = std.mem.indexOfScalar(u8, operand, ',') orelse return null;
    const suffix = trim(operand[comma + 1 ..]);
    const register = if (std.mem.eql(u8, suffix, "x")) machine.x else if (std.mem.eql(u8, suffix, "y")) machine.y else return null;
    const base = address(operand[0..comma]) orelse return null;
    if (!absolute and base < 256) return null;
    switch (instruction.op) {
        .lda, .sta, .adc, .sbc, .cmp, .@"and", .ora, .eor => {},
        .ldx => if (register != machine.y) return null,
        .ldy, .inc, .dec, .asl, .lsr, .rol, .ror => if (register != machine.x) return null,
        else => return null,
    }
    return .{ .address = base, .register = register };
}

test "absolute index bounds evaluate full word endpoint arithmetic without wrap" {
    var buf: [64]u8 = undefined;
    for (0..65536) |n| {
        const plus = try std.fmt.bufPrint(&buf, "${x}+1", .{n});
        try std.testing.expectEqual(if (n == 65535) null else @as(?u16, @intCast(n + 1)), address(plus));
        const minus = try std.fmt.bufPrint(&buf, "${x}-1", .{n});
        try std.testing.expectEqual(if (n == 0) null else @as(?u16, @intCast(n - 1)), address(minus));
        const cancellation = try std.fmt.bufPrint(&buf, "${x}+0-0", .{n});
        try std.testing.expectEqual(@as(?u16, @intCast(n)), address(cancellation));
    }
    try std.testing.expectEqual(@as(?u16, 49151), address(" $c000 - 1 "));
    try std.testing.expectEqual(@as(?u16, 512), address("0x1ff + 0b1"));
    for ([_][]const u8{ "", "-1", "+1", "$ffff+1-1", "0-1+1", "$10000-1", "$c000--1", "$c000+", "$c000+0-", "$c000 / 2", "($c000-1)", "label-1", "*-1", "<$c000", "$c000: nop", "$c000;comment", "$c000\n0" }) |s| try std.testing.expect(address(s) == null);
}

test "absolute index bounds preserve NMOS modes and explicit absolute width" {
    try std.testing.expectEqualDeep(Index{ .address = 0xbfff, .register = machine.x }, parse("lda $c000-1,x").?);
    try std.testing.expectEqualDeep(Index{ .address = 0x200, .register = machine.y }, parse("ldx 0x1ff + 1,y").?);
    try std.testing.expectEqualDeep(Index{ .address = 0xff, .register = machine.x }, parse("lda @w $100-1,x").?);
    for ([_][]const u8{ "lda $100-1,x", "lda @b $c000-1,x", "lda @B $c000-1,x", "lda $ffff+1,x", "lda $0-1,y", "lda (512),y", "lda #512,x", "lda label-1,x", "lda 512,z", "lda 512,x ; observer", "lda 512,x\n nop", "jmp 512,x", "jsr 512,x", "stx 512,y", "sty 512,x", "ldx 512,x", "ldy 512,y", "inc 512,y", "bit 512,x" }) |s| try std.testing.expect(parse(s) == null);
    for ([_][]const u8{ "lda", "sta", "adc", "sbc", "cmp", "and", "ora", "eor" }) |op| {
        var buf: [64]u8 = undefined;
        for ([_][]const u8{ "x", "y" }) |reg| try std.testing.expect(parse(try std.fmt.bufPrint(&buf, "{s} $1234+1,{s}", .{ op, reg })) != null);
    }
}
