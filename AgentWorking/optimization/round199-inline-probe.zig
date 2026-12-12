const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const leaf = @import("codegen/tass64/single_call_leaf.zig");
pub fn main(init: std.process.Init) !void {
    const a = init.gpa;
    const source = try std.Io.Dir.cwd().readFileAlloc(init.io, "examples/benchmarks/calls/nested_static.zp64", a, .limited(1024 * 1024));
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    var assembly = try pipeline.emitBeforeSingleCallLeaf(a, parsed.program);
    defer a.free(assembly);
    try std.Io.Dir.cwd().writeFile(init.io, .{ .sub_path = "build/opt-after/round199/inline-stage-0.asm", .data = assembly });
    for (1..6) |i| {
        const rewritten = (try leaf.rewrite(a, parsed.program, assembly)) orelse break;
        a.free(assembly);
        assembly = rewritten;
        const path = try std.fmt.allocPrint(a, "build/opt-after/round199/inline-stage-{d}.asm", .{i});
        defer a.free(path);
        try std.Io.Dir.cwd().writeFile(init.io, .{ .sub_path = path, .data = assembly });
    }
}
