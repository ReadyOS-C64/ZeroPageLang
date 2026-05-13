const std = @import("std");

pub fn encodeLiteral(allocator: std.mem.Allocator, literal: []const u8) ![]u8 {
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(allocator);

    var i: usize = 0;
    while (i < literal.len) {
        const ch = literal[i];
        if (ch == '\\') {
            if (i + 1 >= literal.len) return error.UnsupportedStringEscape;
            const escaped = literal[i + 1];
            switch (escaped) {
                'n', 'r' => try out.append(allocator, 0x0d),
                't' => try out.append(allocator, 0x09),
                '\\' => try out.append(allocator, '\\'),
                '"' => try out.append(allocator, '"'),
                '0' => try out.append(allocator, 0),
                else => return error.UnsupportedStringEscape,
            }
            i += 2;
            continue;
        }

        try out.append(allocator, asciiToPetscii(ch));
        i += 1;
    }

    return try out.toOwnedSlice(allocator);
}

pub fn asciiToPetscii(ch: u8) u8 {
    return switch (ch) {
        'a'...'z' => ch - 'a' + 'A',
        '\n', '\r' => 0x0d,
        else => ch,
    };
}

pub fn petsciiToScreenCode(ch: u8) u8 {
    return switch (ch) {
        'A'...'Z' => ch - 'A' + 1,
        'a'...'z' => ch - 'a' + 1,
        else => ch,
    };
}

test "encodes ASCII source text as uppercase PETSCII without sentinel" {
    const bytes = try encodeLiteral(std.testing.allocator, "hello world");
    defer std.testing.allocator.free(bytes);

    try std.testing.expectEqualStrings("HELLO WORLD", bytes);
    try std.testing.expectEqual(@as(usize, 11), bytes.len);
}

test "encodes newlines and carriage returns as PETSCII carriage return" {
    const bytes = try encodeLiteral(std.testing.allocator, "a\\nb\\rc");
    defer std.testing.allocator.free(bytes);

    try std.testing.expectEqualSlices(u8, &.{ 'A', 0x0d, 'B', 0x0d, 'C' }, bytes);
}

test "does not append a null terminator" {
    const bytes = try encodeLiteral(std.testing.allocator, "ok");
    defer std.testing.allocator.free(bytes);

    try std.testing.expectEqualSlices(u8, &.{ 'O', 'K' }, bytes);
}
