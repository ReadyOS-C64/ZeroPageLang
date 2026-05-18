const std = @import("std");
const ast = @import("../../ast.zig");
const emitter = @import("emitter.zig");
const module_sidecars = @import("module_sidecars.zig");
const optimizer = @import("optimizer.zig");

pub const EmitOptions = module_sidecars.EmitOptions;

pub fn emitProgram(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    const assembly = try emitUnoptimizedAssembly(allocator, program);
    errdefer allocator.free(assembly);
    return try finalizeAssembly(allocator, assembly);
}

pub fn emitProgramWithOptions(allocator: std.mem.Allocator, program: ast.Program, options: EmitOptions) ![]u8 {
    const assembly = try emitUnoptimizedAssemblyWithOptions(allocator, program, options);
    errdefer allocator.free(assembly);
    return try finalizeAssembly(allocator, assembly);
}

pub fn emitUnoptimizedAssembly(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    return emitter.emitProgram(allocator, program);
}

pub fn emitUnoptimizedAssemblyWithOptions(allocator: std.mem.Allocator, program: ast.Program, options: EmitOptions) ![]u8 {
    return emitter.emitProgramWithOptions(allocator, program, options);
}

pub fn finalizeAssembly(allocator: std.mem.Allocator, assembly: []u8) ![]u8 {
    return optimizer.finalizeAssembly(allocator, assembly);
}
