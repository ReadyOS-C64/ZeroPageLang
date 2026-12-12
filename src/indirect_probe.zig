// Host-only diagnostic. No CLI flag or dependency from the optimizer.
const std = @import("std");
const source = @import("source.zig");
const cli = @import("cli.zig");
const audit = @import("codegen/tass64/indirect_origins.zig");

pub fn main(init: std.process.Init) !void {
    var arena = std.heap.ArenaAllocator.init(init.gpa);
    defer arena.deinit();
    const a = arena.allocator();
    var args = std.process.Args.Iterator.init(init.minimal.args);
    defer args.deinit();
    _ = args.next();
    const src = try source.load(a, args.next() orelse return error.ExpectedSource);
    const assembly = try source.load(a, args.next() orelse return error.ExpectedAssembly);
    const labels = try source.load(a, args.next() orelse return error.ExpectedLabels);
    if (args.next() != null) return error.ExtraArguments;
    var stderr_buffer: [4096]u8 = undefined;
    var err = std.Io.File.stderr().writer(init.io, &stderr_buffer);
    defer err.interface.flush() catch {};
    const p = try cli.loadForAnalysis(a, src.path, src.bytes, &err.interface);
    const rows = try audit.inspect(a, p, assembly.bytes, labels.bytes);
    var buffer: [8192]u8 = undefined;
    var out = std.Io.File.stdout().writer(init.io, &buffer);
    try std.json.Stringify.value(rows, .{}, &out.interface);
    try out.interface.writeByte('\n');
    try out.interface.flush();
}
