const std = @import("std");
const Values = @import("byte_values").Values;

fn append(a: std.mem.Allocator, rows: *std.ArrayList(u8), code: u8, operand: u8, before: Values, after: ?Values) !void {
    const out = after orelse Values{ .lo = 1, .hi = 0 };
    try rows.appendSlice(a, &.{ code, operand, before.lo, before.hi, before.known, before.value, out.lo, out.hi, out.known, out.value });
}

pub fn main(init: std.process.Init) !void {
    const a = init.gpa;
    var args = std.process.Args.Iterator.init(init.minimal.args);
    defer args.deinit();
    _ = args.next();
    const output = args.next() orelse "build/native-byte-values/records.bin";
    if (args.next() != null) return error.InvalidArguments;
    var rows: std.ArrayList(u8) = .empty;
    defer rows.deinit(a);
    const operations = [_]Values.Operation{ .bit_and, .bit_or, .bit_xor, .increment, .decrement, .shift_left, .shift_right };
    for (operations, 0..) |op, code| {
        if (code < 3) {
            for (0..256) |operand| try append(a, &rows, @intCast(code), @intCast(operand), .{}, (Values{}).map(op, @intCast(operand)));
        } else try append(a, &rows, @intCast(code), 0, .{}, (Values{}).map(op, 0));
    }
    const endpoints = [_]u8{ 0, 1, 7, 8, 15, 16, 63, 127, 128, 129, 254, 255 };
    const masks = [_]u8{ 0, 1, 3, 7, 8, 15, 0x55, 0x80, 0xaa, 0xff };
    for (endpoints, 0..) |lo, i| for (endpoints[i..]) |hi| {
        const input = Values{ .lo = lo, .hi = hi };
        for (operations, 0..) |op, code| {
            if (code < 3) {
                for (masks) |operand| try append(a, &rows, @intCast(code), operand, input, input.map(op, operand));
            } else try append(a, &rows, @intCast(code), 0, input, input.map(op, 0));
        }
    };
    // All actual comparison edges, including predicates declared impossible by
    // the joint domain. Native CMP+branch execution decides which inputs reach.
    const relations = [_]Values.Relation{ .less, .at_least, .equal, .unequal };
    for (masks) |mask| {
        const input = (Values{}).map(.bit_and, mask);
        for (0..256) |operand| for (relations, 0..) |relation, r| {
            try append(a, &rows, @intCast(7 + r), @intCast(operand), input, input.filter(relation, @intCast(operand)));
        };
    }
    if (std.fs.path.dirname(output)) |parent| try std.Io.Dir.cwd().createDirPath(init.io, parent);
    const file = try std.Io.Dir.cwd().createFile(init.io, output, .{});
    defer file.close(init.io);
    try file.writeStreamingAll(init.io, rows.items);
}
