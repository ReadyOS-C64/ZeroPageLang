const std = @import("std");

/// Joint unsigned interval and known-bit facts for one actual native byte.
/// Four bytes per cell keeps forward memory analysis bounded. These facts
/// enclose values; they grant no alias, source, flag, or rewrite permission.
pub const Values = struct {
    lo: u8 = 0,
    hi: u8 = 255,
    known: u8 = 0,
    value: u8 = 0,

    pub const Operation = enum { bit_and, bit_or, bit_xor, increment, decrement, shift_left, shift_right };
    pub const Relation = enum { less, at_least, equal, unequal };

    pub fn literal(n: u8) Values {
        return .{ .lo = n, .hi = n, .known = 255, .value = n };
    }

    pub fn contains(self: Values, n: u8) bool {
        return n >= self.lo and n <= self.hi and n & self.known == self.value;
    }

    pub fn join(self: Values, other: Values) Values {
        const common = self.known & other.known & ~(self.value ^ other.value);
        return .{ .lo = @min(self.lo, other.lo), .hi = @max(self.hi, other.hi), .known = common, .value = self.value & common };
    }

    fn include(result: *?Values, n: u8) void {
        if (result.*) |*out| {
            out.lo = @min(out.lo, n);
            out.hi = @max(out.hi, n);
            out.known &= ~(out.value ^ n);
            out.value &= out.known;
        } else result.* = literal(n);
    }

    /// Refine the same byte read by a real comparison, including known bits.
    /// An empty result means this conditional edge cannot be reached.
    pub fn filter(self: Values, relation: Relation, byte: u8) ?Values {
        var result: ?Values = null;
        var n: u16 = self.lo;
        while (n <= self.hi) : (n += 1) {
            const v: u8 = @intCast(n);
            if (!self.contains(v)) continue;
            const selected = switch (relation) {
                .less => v < byte,
                .at_least => v >= byte,
                .equal => v == byte,
                .unequal => v != byte,
            };
            if (selected) include(&result, v);
        }
        return result;
    }

    /// Exact native byte operations followed by a sound joint enclosure.
    /// None of these value results depends on decimal mode or incoming carry.
    /// CPU flag effects remain the instruction model's separate responsibility.
    pub fn map(self: Values, operation: Operation, operand: u8) Values {
        var result: ?Values = null;
        var n: u16 = self.lo;
        while (n <= self.hi) : (n += 1) {
            const v: u8 = @intCast(n);
            if (!self.contains(v)) continue;
            const out = switch (operation) {
                .bit_and => v & operand,
                .bit_or => v | operand,
                .bit_xor => v ^ operand,
                .increment => v +% 1,
                .decrement => v -% 1,
                .shift_left => v << 1,
                .shift_right => v >> 1,
            };
            include(&result, out);
        }
        return result orelse unreachable;
    }
};

test "native byte facts combine a real mask and comparison without narrowing the input domain" {
    const masked = (Values{}).map(.bit_and, 8);
    try std.testing.expectEqual(@as(usize, 4), @sizeOf(Values));
    try std.testing.expectEqual(@as(u8, 0), masked.lo);
    try std.testing.expectEqual(@as(u8, 8), masked.hi);
    try std.testing.expectEqualDeep(@as(?Values, Values.literal(0)), masked.filter(.unequal, 8));
    try std.testing.expectEqualDeep(@as(?Values, Values.literal(8)), masked.filter(.at_least, 1));
    try std.testing.expect(masked.filter(.equal, 4) == null);
    for (0..256) |input| try std.testing.expect(masked.contains(@as(u8, @intCast(input)) & 8));
}

test "native byte facts retain union alternatives and wrap boundaries" {
    const joined = Values.literal(3).join(Values.literal(5));
    try std.testing.expect(joined.contains(3) and joined.contains(5));
    try std.testing.expect(!joined.contains(4));
    try std.testing.expectEqualDeep(Values.literal(0), Values.literal(255).map(.increment, 0));
    try std.testing.expectEqualDeep(Values.literal(255), Values.literal(0).map(.decrement, 0));
    const boundary = (Values{ .lo = 254, .hi = 255 }).map(.increment, 0);
    try std.testing.expect(boundary.contains(255) and boundary.contains(0));
    try std.testing.expectEqual(@as(u8, 0), boundary.lo);
    try std.testing.expectEqual(@as(u8, 255), boundary.hi);
}

test "native byte facts retain shifted zero bits through later comparisons" {
    const left = (Values{}).map(.shift_left, 0);
    const right = (Values{}).map(.shift_right, 0);
    try std.testing.expectEqual(@as(u8, 254), left.hi);
    try std.testing.expectEqual(@as(u8, 127), right.hi);
    try std.testing.expect(left.filter(.equal, 3) == null);
    try std.testing.expectEqualDeep(@as(?Values, Values.literal(2)), left.filter(.equal, 2));
    const selected = (Values{ .lo = 0x70, .hi = 0x7f }).map(.bit_xor, 0x80);
    try std.testing.expectEqual(@as(u8, 0xf0), selected.lo);
    try std.testing.expectEqual(@as(u8, 0xff), selected.hi);
}

test "native byte facts enclose every byte and mask for all three logical operations" {
    for (0..256) |mask| {
        const m: u8 = @intCast(mask);
        const and_values = (Values{}).map(.bit_and, m);
        const or_values = (Values{}).map(.bit_or, m);
        const xor_values = (Values{}).map(.bit_xor, m);
        for (0..256) |input| {
            const n: u8 = @intCast(input);
            try std.testing.expect(and_values.contains(n & m));
            try std.testing.expect(or_values.contains(n | m));
            try std.testing.expect(xor_values.contains(n ^ m));
        }
    }
}
