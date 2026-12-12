const std = @import("std");
const parser = @import("parser.zig");

test "rejected test6502 postfix expression releases the already parsed assertion" {
    const a = std.testing.allocator;
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "tests/fixtures/emu/lang/fail_compile/array_address_of.zp64", a, .limited(65536));
    defer a.free(source);
    // Valid Zig syntax, unsupported ZeroPage postfix expression. The parsed
    // dereference expression already owns a child before ')' is rejected.
    try std.testing.expectError(error.UnexpectedToken, parser.parseSource(a, source));
}
