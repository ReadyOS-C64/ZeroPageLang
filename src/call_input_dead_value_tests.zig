const std = @import("std");
const parser = @import("parser.zig");
const pass = @import("codegen/tass64/call_input_dead_values.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const cfg = @import("codegen/tass64/cfg_dead_values.zig");
fn read(a: std.mem.Allocator, path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
test "private call inputs preserve full original static and stack source parameters real calls and storage" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "examples/benchmarks/calls/xor_static.zp64", "examples/benchmarks/calls/xor_stack.zp64", "examples/benchmarks/calls/real_calls/nested_static.zp64", "examples/benchmarks/calls/real_calls/nested_stack.zp64" }) |path| {
        const parsed = try parser.parseSource(a, try read(a, path));
        const saved = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        const before = try pipeline.emitBeforeCallInputsForTest(a, parsed.program);
        const after = (try pass.rewrite(a, parsed.program, before)) orelse before;
        // Already optimized controls remain in the same analysis; only the
        // original XOR pair is required to have this particular opportunity.
        if (std.mem.indexOf(u8, path, "xor_") != null) try std.testing.expect(std.mem.indexOf(u8, after, "; call input dead value ") != null);
        try std.testing.expectEqual(std.mem.count(u8, before, "    jsr "), std.mem.count(u8, after, "    jsr "));
        try std.testing.expectEqual(std.mem.count(u8, before, "    sta "), std.mem.count(u8, after, "    sta "));
        try std.testing.expectEqual(std.mem.count(u8, before, "    stx "), std.mem.count(u8, after, "    stx "));
        try std.testing.expectEqualStrings(saved, try std.json.Stringify.valueAlloc(a, parsed.program, .{}));
        for (parsed.program.functions) |f| for (f.params) |param| {
            if (std.mem.eql(u8, param.name, "state") or std.mem.eql(u8, param.name, "input") or std.mem.eql(u8, param.name, "salt") or std.mem.eql(u8, param.name, "word")) try std.testing.expect(param.ty == .u16);
        };
        if (std.mem.indexOf(u8, path, "xor_stack") != null) {
            try std.testing.expect(std.mem.indexOf(u8, after, "sta zeropage_stack_ret_lo") != null);
            try std.testing.expect(std.mem.indexOf(u8, after, "stx zeropage_stack_ret_hi") != null);
            try std.testing.expect(std.mem.indexOf(u8, after, "jsr workload_xor") != null);
        }
    }
}
const text = "fn leaf(value:u16)u16{return value+1;}fn caller(value:u16)u16{return leaf(value);}export fn main()void{_=caller(7);}";
const head = "* = $2000\n; zeropage_section_begin owner=function:caller kind=code lifetime=static address=near\ncaller:\n";
const tail = "    jsr leaf\n    rts\n; zeropage_section_end owner=function:caller kind=code\n; zeropage_section_begin owner=function:leaf kind=code lifetime=static address=near\nleaf:\n";
const finish = "; zeropage_section_end owner=function:leaf kind=code\n";
test "private call inputs prove all actual callee paths and preserve normal CFG barriers" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const parsed = try parser.parseSource(a, text);
    const assembly = head ++ "    ldy #7\n" ++ tail ++ "    ldy #3\n    tya\n    rts\n" ++ finish;
    var original = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    try std.testing.expect(!try original.deadAfterLine(3, @import("codegen/tass64/instruction.zig").y));
    const after = try pass.rewrite(a, parsed.program, assembly) orelse return error.ExpectedActualEntryKill;
    try std.testing.expect(std.mem.indexOf(u8, after, "    ldy #7") == null);
    try std.testing.expect(std.mem.indexOf(u8, after, "    ldy #3") != null);
    for ([_][]const u8{
        "    tya\n    ldy #3\n    rts\n",
        "    bcc alternate\n    ldy #3\n    rts\nalternate:\n    tya\n    rts\n",
        "    php\n    ldy #3\n    rts\n",
        "    ; zeropage_private_local_store owner=leaf binding=value label=leaf_value byte=0 register=y\n    ldy #3\n    rts\n",
        "    ; zeropage_future_observer register=y\n    ldy #3\n    rts\n",
    }) |body| {
        const input = try std.mem.concat(a, u8, &.{ head, "    ldy #7\n", tail, body, finish });
        const result = try pass.rewrite(a, parsed.program, input);
        try std.testing.expect(result == null or std.mem.indexOf(u8, result.?, "    ldy #7\n") != null);
    }
}
test "private call inputs keep retained real entry kills through recursive and simultaneous removals" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const parsed = try parser.parseSource(a, "fn leaf(value:u16)u16{_=caller(value);return value;}fn caller(value:u16)u16{return leaf(value);}export fn main()void{_=caller(7);}");
    const assembly = head ++ "    ldy #7\n" ++ tail ++ "    ldy #3\n    jsr caller\n    tya\n    rts\n" ++ finish;
    const after = try pass.rewrite(a, parsed.program, assembly) orelse return error.ExpectedCallerEntryProof;
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, after, "    ldy #"));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, after, "    jsr "));
}
test "private call inputs reject source observers public ABI and unbound actual source calls" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const assembly = head ++ "    ldy #7\n" ++ tail ++ "    ldy #3\n    tya\n    rts\n" ++ finish;
    for ([_][]const u8{
        "export fn leaf(value:u16)u16{return value+1;}fn caller(value:u16)u16{return leaf(value);}export fn main()void{_=caller(7);}",
        "fn leaf(value:u16)u16{return value+1;}fn caller(value:u16)u16{return value;}export fn main()void{_=caller(7);}",
        "fn leaf(value:u16)u16{return value+1;}fn caller(value:u16)u16{return leaf(value);}export fn main()void{const p:*volatile u8=@ptrFromInt(0x0105);_=p.*;_=caller(7);}",
        "fn leaf(value:u16)u16{return value+1;}fn caller(value:u16)u16{return leaf(value);}export fn main()void{const p:*volatile u8=@ptrFromInt(0x2005);_=p.*;_=caller(7);}",
    }) |input| {
        const parsed = try parser.parseSource(a, input);
        try std.testing.expect((try pass.rewrite(a, parsed.program, assembly)) == null);
    }
}

test "private call inputs anchor later hot loops without charging earlier loops" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const parsed = try parser.parseSource(a, "fn leaf(value:u16)u16{return value+1;}fn caller(value:u16)u16{return leaf(value);}fn hot()void{var i:u8=2;while(i>0){i-=1;}}export fn main()void{_=caller(7);hot();}");
    const loop = "; zeropage_section_begin owner=function:hot kind=code lifetime=static address=near\nhot:\n    ldx #2\nhot_loop:\n    dex\n    bne hot_loop\n    rts\n; zeropage_section_end owner=function:hot kind=code\n";
    const body = head ++ "    ldy #7\n" ++ tail ++ "    ldy #3\n    tya\n    rts\n" ++ finish;
    const after = try pass.rewrite(a, parsed.program, body ++ loop) orelse return error.ExpectedAnchoredLoop;
    try std.testing.expect(std.mem.indexOf(u8, after, "    ldy #7\n") == null);
    try std.testing.expect(std.mem.indexOf(u8, after, "; call input loop layout padding bytes=2\n    .fill 2,0\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, after, loop) != null);
    const dangling = try std.mem.replaceOwned(u8, a, body, "    rts\n; zeropage_section_end owner=function:caller", "    rts\nlate_entry:\n; zeropage_section_end owner=function:caller");
    const structural = try pass.rewrite(a, parsed.program, try std.mem.concat(a, u8, &.{ dangling, loop })) orelse return error.ExpectedUnreferencedStructuralTail;
    try std.testing.expect(std.mem.indexOf(u8, structural, "    .fill 2,0\n") != null);
    const entered = try std.mem.replaceOwned(u8, a, dangling, "caller:\n", "caller:\n    bne late_entry\n");
    try std.testing.expect((try pass.rewrite(a, parsed.program, try std.mem.concat(a, u8, &.{ entered, loop }))) == null);
    const reordered = "* = $2000\n" ++ loop ++ body["* = $2000\n".len..];
    const early = try pass.rewrite(a, parsed.program, reordered) orelse return error.ExpectedEarlierLoop;
    try std.testing.expect(std.mem.indexOf(u8, early, "; call input loop layout padding ") == null);
}
