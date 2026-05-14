const std = @import("std");

pub fn finalizeAssembly(allocator: std.mem.Allocator, assembly: []u8) ![]u8 {
    _ = allocator;
    return assembly;
}
