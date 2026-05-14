const std = @import("std");
const ast = @import("../../ast.zig");
const emitter = @import("emitter.zig");
const optimizer = @import("optimizer.zig");

pub fn emitProgram(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    const assembly = try emitUnoptimizedAssembly(allocator, program);
    errdefer allocator.free(assembly);
    return try finalizeAssembly(allocator, assembly);
}

pub fn emitUnoptimizedAssembly(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitter.emitProgram(allocator, program);
}

pub fn finalizeAssembly(allocator: std.mem.Allocator, assembly: []u8) ![]u8 {
    return optimizer.finalizeAssembly(allocator, assembly);
}
