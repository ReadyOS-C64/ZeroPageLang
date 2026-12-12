const std = @import("std");
const compiler = @import("compiler");

/// Bind native transport proofs to original parsed scalar types and the real
/// frame planner, including compiler scratch versus source-owned storage.
pub fn main(init: std.process.Init) !void {
    const a = init.gpa;
    var args = std.process.Args.Iterator.init(init.minimal.args);
    defer args.deinit();
    _ = args.next();
    const source = args.next() orelse return error.MissingSource;
    const output = args.next() orelse return error.MissingOutput;
    if (args.next() != null) return error.InvalidArguments;
    const text = try std.Io.Dir.cwd().readFileAlloc(init.io, source, a, .limited(1048576));
    defer a.free(text);
    const parsed = try compiler.parser.parseSource(a, text);
    defer parsed.deinit(a);
    const frames = try compiler.tass64.planStackFrames(a, parsed.program);
    defer {
        for (frames) |frame| frame.deinit(a);
        a.free(frames);
    }
    const json = try std.json.Stringify.valueAlloc(a, .{ .program = parsed.program, .frames = frames }, .{ .whitespace = .indent_2 });
    defer a.free(json);
    try std.Io.Dir.cwd().writeFile(init.io, .{ .sub_path = output, .data = json });
}
