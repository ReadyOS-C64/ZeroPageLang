const std = @import("std");
const parser = @import("parser.zig");
const frames = @import("codegen/tass64/frame_layout.zig");
const states = @import("codegen/tass64/stack_states.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
fn parse(a: std.mem.Allocator, body: []const u8, capacity: u16) !parser.ParseResult {
    return parser.parseSource(a, try std.fmt.allocPrint(a, "memory {{ region frames: c64 at 0xc800 size {d}; stack in frames; }}\n{s}", .{ capacity, body }));
}
test "register word scratch plans omit only compiler storage with symbolic stable frame contexts" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const p = try parse(a,
        \\fn leaf(a: u16, b: u16) callconv(.stack) u16 { const extra: u16 = b + 773; return a + extra; }
        \\fn worker(a: u16, b: u16) callconv(.stack) u16 { const left: u16 = a + b; const right: u16 = leaf(left,b); return right + left; }
        \\export fn main() void { _ = worker(33025,65535); }
    , 256);
    const saved = try std.json.Stringify.valueAlloc(a, p.program, .{});
    for ([_][]const u8{ "leaf", "worker" }) |name| {
        try std.testing.expect(try states.canKeepWordMathInRegisters(a, p.program, name));
        const old = try frames.planFunctionWithReservedWordScratch(a, p.program, p.program.findFunction(name).?, .stack);
        const new = try frames.planFunction(a, p.program, p.program.findFunction(name).?, .stack);
        try std.testing.expectEqual(old.byte_size - 1, new.byte_size);
        try std.testing.expect(old.findSlot("zeropage_math_tmp") != null);
        try std.testing.expect(new.findSlot("zeropage_math_tmp") == null);
        try std.testing.expectEqual(old.math_result_offset, new.math_result_offset);
        for (old.slots) |slot| {
            if (std.mem.eql(u8, slot.name, "zeropage_math_tmp")) continue;
            const after = new.findSlot(slot.name).?;
            try std.testing.expectEqualDeep(slot, after);
        }
    }
    const offsets = try states.knownFrameOffsets(a, p.program);
    try std.testing.expect(offsets[0] != null and offsets[1] != null);
    const out = try pipeline.emitProgram(a, p.program);
    try std.testing.expect(std.mem.indexOf(u8, out, "jsr leaf") != null);
    try std.testing.expectEqualStrings(saved, try std.json.Stringify.valueAlloc(a, p.program, .{}));
}
test "register word scratch preserves other numeric coincidences and rejects stack recursion" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const p = try parse(a,
        \\fn leaf(a: u16,b: u16) callconv(.stack) u16 { return a + b; }
        \\fn left(a: u16,b: u16) callconv(.stack) u16 { return leaf(a+b,7); }
        \\fn right(a: u16,b: u16) callconv(.stack) u16 { var p: u16=7; var q: u16=9; var r: u8=1; return leaf(a,b); }
        \\fn independent(a: u16,b: u16) callconv(.stack) u16 { return a-b; }
        \\export fn main() void { _ = left(33025,7); _ = right(65535,9); _ = independent(1,65535); }
    , 256);
    const offsets = try states.knownFrameOffsets(a, p.program);
    try std.testing.expect(offsets[0] != null);
    const old_left = try frames.planFunctionWithReservedWordScratch(a, p.program, p.program.findFunction("left").?, .stack);
    const old_right = try frames.planFunctionWithReservedWordScratch(a, p.program, p.program.findFunction("right").?, .stack);
    try std.testing.expectEqual(old_left.byte_size, old_right.byte_size);
    try std.testing.expect(!try states.canKeepWordMathInRegisters(a, p.program, "left"));
    try std.testing.expect(try states.canKeepWordMathInRegisters(a, p.program, "leaf"));
    try std.testing.expect(try states.canKeepWordMathInRegisters(a, p.program, "independent"));
    const planned = try frames.planFunction(a, p.program, p.program.findFunction("left").?, .stack);
    try std.testing.expect(planned.findSlot("zeropage_math_tmp") != null);
    const after_offsets = try states.knownFrameOffsets(a, p.program);
    try std.testing.expectEqual(offsets[0], after_offsets[0]);
    const recursive = try parse(a,
        \\fn leaf(a: u16,b: u16) callconv(.stack) u16 { return a + b; }
        \\fn recurse(a: u16) callconv(.stack) u16 { if (a > 0) { _ = recurse(a-1); } return leaf(a,7); }
        \\export fn main() void { _ = recurse(3); }
    , 256);
    try std.testing.expect(!try states.canKeepWordMathInRegisters(a, recursive.program, "leaf"));
}
test "register word scratch accepts equal symbolic static paths and validates capacity" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const body =
        \\fn leaf(a: u16,b: u16) callconv(.stack) u16 { return a + b; }
        \\fn left(a: u16) u16 { return leaf(a,7); }
        \\fn right(a: u16) u16 { return leaf(a,9); }
        \\export fn main() void { _ = left(33025); _ = right(65535); }
    ;
    const p = try parse(a, body, 256);
    try std.testing.expect(try states.canKeepWordMathInRegisters(a, p.program, "leaf"));
    const tight = try parse(a, body, 4);
    try std.testing.expect(try states.canKeepWordMathInRegisters(a, tight.program, "leaf"));
    const layout = try frames.planFunction(a, tight.program, tight.program.findFunction("leaf").?, .stack);
    try std.testing.expectEqual(@as(u16, 4), layout.byte_size);
    const short = try parse(a, body, 3);
    try std.testing.expect(!try states.canKeepWordMathInRegisters(a, short.program, "leaf"));
    const retained = try frames.planFunction(a, short.program, short.program.findFunction("leaf").?, .stack);
    try std.testing.expectEqual(@as(u16, 5), retained.byte_size);
}
test "register word scratch preserves public module code arena and hardware observers" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{
        "export fn leaf(a: u16,b: u16) callconv(.stack) u16 { return a+b; } export fn main() void { _ = leaf(1,2); }",
        "fn leaf(a: u16,b: u16) callconv(.stack) u16 { return a+b; } export fn main() void { const p:*volatile u8=@ptrFromInt(0xc800); _ = p.*; _ = leaf(1,2); }",
        "fn leaf(a: u16,b: u16) callconv(.stack) u16 { return a+b; } export fn main() void { const p:*volatile u8=@ptrFromInt(0x0105); _ = p.*; _ = leaf(1,2); }",
        "fn leaf(a: u16,b: u16) callconv(.stack) u16 { return a+b; } export fn main() void { const p:*volatile u8=@ptrFromInt(0x080e); _ = p.*; _ = leaf(1,2); }",
        "module library abi 1 { export leaf; } fn leaf(a: u16,b: u16) callconv(.stack) u16 { return a+b; } export fn main() void {}",
    }) |body| {
        const p = try parse(a, body, 256);
        try std.testing.expect(!try states.canKeepWordMathInRegisters(a, p.program, "leaf"));
    }
}
