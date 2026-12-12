const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");

const a = std.testing.allocator;
const sample =
    \\fn sum(count: u8, seed: u16) u16 {
    \\    var index: u16 = 0;
    \\    var total: u16 = seed;
    \\    while (index < count) { total += index * 3 + 7; index += 1; }
    \\    return total;
    \\}
    \\export fn main() void {
    \\    const count: *volatile u8 = @ptrFromInt(0xc100);
    \\    const seed: *volatile u16 = @ptrFromInt(0xc102);
    \\    const out: *volatile u16 = @ptrFromInt(0xc110);
    \\    out.* = sum(count.*, seed.*);
    \\}
;

fn emit(source: []const u8) ![]u8 {
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    // Inspect the supported running-term fallback through the same pipeline;
    // the ordinary CLI/new tests below always use its final closed selection.
    return pipeline.emitRunningAffineForTest(a, parsed.program);
}

test "closed affine reduction selects ordinary bounded products without extra RAM or Y" {
    for ([_][]const u8{ "index * 3 + 7", "index * 7 + 509", "index * 256 + 65535" }) |term| {
        const source = try std.mem.replaceOwned(u8, a, sample, "index * 3 + 7", term);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const assembly = try pipeline.emitProgram(a, parsed.program);
        defer a.free(assembly);
        try std.testing.expect(std.mem.indexOf(u8, assembly, "; zeropage_affine_closed_summary owner=sum ") != null);
        try std.testing.expect(std.mem.indexOf(u8, assembly, "sum_index:\n    .word 0\n") != null);
        try std.testing.expect(parsed.program.findFunction("sum").?.params[1].ty == .u16);
        try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_affine_closed_product_while_0_top:") != null);
    }
}

test "closed affine parity factors preserve full modular slopes biases and word seeds" {
    for ([_]u16{ 2, 3, 7, 9, 10, 128, 256, 32768, 65535 }) |slope| {
        for ([_]u16{ 0, 1, 7, 255, 256, 509, 32767, 32768, 65535 }) |bias| {
            var delta: u16 = 0;
            for (0..256) |nn| {
                const n: u16 = @intCast(nn);
                const factor = if (n & 1 != 0) slope *% (n / 2) +% bias else slope *% (n -% 1) +% bias *% 2;
                const product = factor *% (if (n & 1 != 0) n else n / 2);
                try std.testing.expectEqual(delta, product);
                for ([_]u16{ 0, 1, 255, 256, 32767, 32768, 65535 }) |seed| try std.testing.expectEqual(seed +% delta, seed +% product);
                delta +%= slope *% n +% bias;
            }
        }
    }
}

test "closed affine keeps the compact INC fallback when full flag reconstruction exceeds growth" {
    const source = try std.mem.replaceOwned(u8, a, sample, "    return total;", "    total += 1;\n    return total;");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const assembly = try pipeline.emitProgram(a, parsed.program);
    defer a.free(assembly);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_affine_closed_") == null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_affine_reduce_while_0_top:") != null);
}

test "closed affine retains unsupported shapes public ABI observers and its growth fallback" {
    for ([_][2][]const u8{
        .{ "index += 1;", "index += 1; if (index == 10) { break; }" },
        .{ "count: u8, seed", "count: u16, seed" },
        .{ "var index: u16 = 0", "var index: u16 = 1" },
        .{ "fn sum", "export fn sum" },
        .{ "0xc110", "0xd020" },
        .{ "0xc110", "0x0805" },
        .{ "0xc110", "0x0105" },
    }) |edit| {
        const source = try std.mem.replaceOwned(u8, a, sample, edit[0], edit[1]);
        defer a.free(source);
        try std.testing.expect(!std.mem.eql(u8, source, sample));
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const assembly = try pipeline.emitProgram(a, parsed.program);
        defer a.free(assembly);
        try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_affine_closed_") == null);
    }
}

test "closed affine inverse word subtraction reconstructs the last ADC overflow" {
    for (0..256) |left| for (0..256) |right| for (0..2) |carry| {
        const sum: u16 = @intCast(left + right + carry);
        const result: u8 = @truncate(sum);
        const original = ((~(left ^ right) & (left ^ result)) & 128) != 0;
        const difference: u8 = result -% @as(u8, @intCast(right)) -% @as(u8, @intCast(carry));
        const restored = (((@as(usize, result) ^ right) & (@as(usize, result) ^ difference)) & 128) != 0;
        try std.testing.expectEqual(@as(u8, @intCast(left)), difference);
        try std.testing.expectEqual(original, restored);
    };
}

test "closed affine keeps preexisting generated namespace labels on the fallback" {
    const name = "zeropage_affine_closed_init_while_0_top";
    const source = try std.mem.replaceOwned(u8, a, sample, "sum", name);
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const assembly = try pipeline.emitProgram(a, parsed.program);
    defer a.free(assembly);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "; zeropage_affine_closed_summary ") == null);
    const inspection = try pipeline.emitBeforeSingleCallLeaf(a, parsed.program);
    defer a.free(inspection);
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, inspection, "\n" ++ name ++ ":\n"));
}

test "closed affine aggregate growth retains the running loop at a declared image limit" {
    const parsed = try parser.parseSource(a, sample);
    defer parsed.deinit(a);
    const running = try pipeline.emitRunningAffineForTest(a, parsed.program);
    defer a.free(running);
    const upper = (try @import("codegen/tass64/unreachable_code.zig").residentLayoutUpperBound(a, running)).?;
    const source = try std.fmt.allocPrint(a, "memory {{ image prg {{ address_limit = 0x{x}; }} }}\n{s}", .{ upper + 8, sample });
    defer a.free(source);
    const limited = try parser.parseSource(a, source);
    defer limited.deinit(a);
    const assembly = try pipeline.emitProgram(a, limited.program);
    defer a.free(assembly);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "; zeropage_affine_closed_summary ") == null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_affine_reduce_while_0_top:") != null);
}

// Agreed managed-load values may forward saved Y and invariant low terms.
// These checks retain zero-trip/exit effects and the kernel sequence. A late
// inlined result need not keep Y=1 when the caller overwrites it before a read.
test "affine reduction keeps the zero trip and reconstructs the original exit" {
    const assembly = try emit(sample);
    defer a.free(assembly);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "while_0_top:\n    ldx sum_count\n    txa\n    sec\n    beq while_0_done\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "    lda sum_count\n    sta sum_index\n    stx sum_index+1\n    cpx #0\n    clv\nwhile_0_done:\n") != null);
}

test "affine reduction recognizes signed digit multiplication and a wide bias" {
    const source = try std.mem.replaceOwned(u8, a, sample, "index * 3 + 7", "index * 7 + 509");
    defer a.free(source);
    const assembly = try emit(source);
    defer a.free(assembly);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "    sty sum_index\n    ldy #$fd\n    lda #$01\n    sta sum_index+1\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "    tya\n    clc\n    adc #$07\n    tay\n") != null);
}

test "affine reduction preserves overflow for the INC backedge" {
    const source = try std.mem.replaceOwned(u8, a, sample, "    return total;", "    total += 1;\n    return total;");
    defer a.free(source);
    const assembly = try emit(source);
    defer a.free(assembly);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_word_increment_0:\nzeropage_affine_reduce_while_0_top:\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "    stx sum_index+1\nwhile_0_done:\n") != null);
}

test "affine reduction keeps its fallback for side effects, wide counts and unproved memory" {
    for ([_][2][]const u8{
        .{ "index += 1;", "index += 1; if (index == 10) { break; }" },
        .{ "count: u8, seed", "count: u16, seed" },
        .{ "0xc110", "0xd020" },
        .{ "var index: u16 = 0", "var index: u16 = 1" },
    }) |edit| {
        const source = try std.mem.replaceOwned(u8, a, sample, edit[0], edit[1]);
        defer a.free(source);
        const assembly = try emit(source);
        defer a.free(assembly);
        try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_affine_reduce_") == null);
    }
}

const grouped =
    \\fn sum(count: u8, seed: u16) u16 {
    \\    var index: u16 = 0;
    \\    var total: u16 = seed;
    \\    while (index + 3 <= count) {
    \\        total += index * 3 + 7;
    \\        total += (index + 1) * 3 + 7;
    \\        total += (index + 2) * 3 + 7;
    \\        index += 3;
    \\    }
    \\    while (index < count) { total += index * 3 + 7; index += 1; }
    \\    return total;
    \\}
    \\export fn main() void {
    \\    const count: *volatile u8 = @ptrFromInt(0xc100);
    \\    const seed: *volatile u16 = @ptrFromInt(0xc102);
    \\    const out: *volatile u16 = @ptrFromInt(0xc110);
    \\    out.* = sum(count.*, seed.*);
    \\}
;

test "grouped affine reduction sums three terms and replays the failed header" {
    const assembly = try emit(grouped);
    defer a.free(assembly);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "    cpx #3\n    bcs zeropage_affine_group_init_while_0_top\n" ++
        "    lda #3\n    clv\n    cmp sum_count\n    jmp while_0_done\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_affine_group_init_while_0_top:\n    sty sum_index\n    ldy #30\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "    tya\n    clc\n    adc #27\n    tay\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_affine_group_exit_while_0_top:\n    txa\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "    txa\n    eor #$ff\n" ++
        "    adc sum_count\n    sta zeropage_mul_lhs\n    adc #0\n    sta sum_index\n" ++
        "    ldx #0\n    stx zeropage_mul_lhs+1\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "    cmp sum_count\nzeropage_affine_group_compared_while_0_top:\nwhile_0_done:\nwhile_1_top:\n") != null);
}

test "grouped affine reduction keeps unequal terms and partial groups on the fallback" {
    for ([_][2][]const u8{
        .{ "(index + 2) * 3", "(index + 1) * 3" },
        .{ "(index + 1) * 3 + 7", "(index + 1) * 3 + 8" },
        .{ "index += 3;", "index += 2;" },
        .{ "index + 3 <= count", "index + 2 <= count" },
    }) |edit| {
        const source = try std.mem.replaceOwned(u8, a, grouped, edit[0], edit[1]);
        defer a.free(source);
        const assembly = try emit(source);
        defer a.free(assembly);
        try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_affine_group_") == null);
    }
}

test "grouped affine reduction restores a managed multiply capture" {
    const options = "pub const zeropage_options = .{ .zero_page = .{ .profile = .kernal, .allocation = .scratch } };\n";
    const assembly = try emit(options ++ grouped);
    defer a.free(assembly);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_mul_lhs = address($") != null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_affine_group_exit_while_0_top:\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "    ldy sum_index\n    txa\n    eor #$ff\n" ++
        "    adc sum_count\n    sta zeropage_mul_lhs\n    adc #0\n    sta sum_index\n" ++
        "    ldx #0\n    stx zeropage_mul_lhs+1\n") != null);
}

test "grouped affine reduction handles powers of two without a capture" {
    const source = try std.mem.replaceOwned(u8, a, grouped, "* 3 + 7", "* 256 + 65535");
    defer a.free(source);
    const assembly = try emit(source);
    defer a.free(assembly);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_affine_group_exit_while_0_top:\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "    adc #9\n    sta sum_index+1\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "    txa\n    eor #$ff\n    sec\n    adc sum_count\n    sta sum_index\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "zeropage_mul_lhs") == null);
}

test "affine reduction carries a zero initial low byte in Y when the low term changes" {
    const source = try std.mem.replaceOwned(u8, a, sample, "index * 3 + 7", "index * 3 + 256");
    defer a.free(source);
    const assembly = try emit(source);
    defer a.free(assembly);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "    beq while_0_done\n    sty sum_index\n    ldy #$00\n    lda #$01\n") != null);
}

test "affine reduction keeps the compact memory kernel when the low term is invariant" {
    const source = try std.mem.replaceOwned(u8, a, sample, "index * 3 + 7", "index * 256 + 7");
    defer a.free(source);
    const assembly = try emit(source);
    defer a.free(assembly);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "    beq while_0_done\n    lda #$07\n    sta sum_index\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "while_0_body:\n    clc\n    lda #$07\n") != null);
}

test "closed affine recognizes full word addition chains with private explicit static policy" {
    for ([_][]const u8{ "index * 3 + 7", "index * 7 + 509", "index * 256 + 65535", "index + index + 7", "index + index + index + 7", "index + index + index + index + index + index + index + 509" }) |term| {
        const expression = try std.mem.replaceOwned(u8, a, sample, "index * 3 + 7", term);
        defer a.free(expression);
        const source = try std.mem.replaceOwned(u8, a, expression, "fn sum(count: u8, seed: u16) u16", "fn sum(count: u8, seed: u16) callconv(.static) u16");
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const assembly = try pipeline.emitProgram(a, parsed.program);
        defer a.free(assembly);
        try std.testing.expect(std.mem.indexOf(u8, assembly, "; zeropage_affine_closed_summary owner=sum ") != null);
        for ([_][]const u8{ "sum_count:\n    .byte 0\n", "sum_seed:\n    .word 0\n", "sum_index:\n    .word 0\n", "sum_total:\n    .word 0\n" }) |slot| try std.testing.expect(std.mem.indexOf(u8, assembly, slot) != null);
    }
}

test "closed affine addition chains retain casts reordered terms and non-index values" {
    for ([_][]const u8{ "index + 7 + index", "index + @as(u16, index) + 7", "index + seed + 7" }) |term| {
        const source = try std.mem.replaceOwned(u8, a, sample, "index * 3 + 7", term);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const assembly = try pipeline.emitProgram(a, parsed.program);
        defer a.free(assembly);
        try std.testing.expect(std.mem.indexOf(u8, assembly, "; zeropage_affine_closed_summary ") == null);
    }
}

test "closed affine new addition and configured forms retain physical register observers" {
    for ([_][]const u8{ "index * 3 + 7", "index + index + index + 7" }) |term| {
        const expression = try std.mem.replaceOwned(u8, a, sample, "index * 3 + 7", term);
        defer a.free(expression);
        const explicit = try std.mem.replaceOwned(u8, a, expression, "fn sum(count: u8, seed: u16) u16", "fn sum(count: u8, seed: u16) callconv(.static) u16");
        defer a.free(explicit);
        const observed = try std.mem.replaceOwned(u8, a, explicit, "out.* = sum(count.*, seed.*);", "out.* = sum(count.*, seed.*); test6502.expectY(1, 0);");
        defer a.free(observed);
        const source = try std.mem.concat(a, u8, &.{ "const test6502=@import(\"test6502\");\n", observed });
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const assembly = try pipeline.emitProgram(a, parsed.program);
        defer a.free(assembly);
        try std.testing.expect(std.mem.indexOf(u8, assembly, "; zeropage_affine_closed_summary ") == null);
    }
}

fn temporaryAffineSample(doublings: usize) ![]u8 {
    var body: std.Io.Writer.Allocating = .init(a);
    defer body.deinit();
    try body.writer.writeAll("var term: u16 = index; ");
    for (0..doublings) |_| try body.writer.writeAll("term = term + term; ");
    try body.writer.writeAll("total += term + 65535; index += 1;");
    const plain = try std.mem.replaceOwned(u8, a, sample, "total += index * 3 + 7; index += 1;", body.written());
    defer a.free(plain);
    return std.mem.replaceOwned(u8, a, plain, "fn sum(count: u8, seed: u16) u16", "fn sum(count: u8, seed: u16) callconv(.static) u16");
}

test "closed affine recognizes original word temporary self doublings" {
    for ([_]usize{ 1, 3, 8, 15 }) |doublings| {
        const source = try temporaryAffineSample(doublings);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const function = parsed.program.findFunction("sum").?;
        try std.testing.expect(function.body[2].while_stmt.body[0].var_decl.ty.? == .u16);
        const assembly = try pipeline.emitProgram(a, parsed.program);
        defer a.free(assembly);
        const marker = try std.fmt.allocPrint(a, "count=sum_count index_factor={d} addend=65535", .{@as(u16, 1) << @as(u4, @intCast(doublings))});
        defer a.free(marker);
        try std.testing.expect(std.mem.indexOf(u8, assembly, marker) != null);
        for ([_][]const u8{ "sum_count:\n    .byte 0\n", "sum_seed:\n    .word 0\n", "sum_index:\n    .word 0\n", "sum_total:\n    .word 0\n" }) |slot| try std.testing.expect(std.mem.indexOf(u8, assembly, slot) != null);
    }
}

test "closed affine temporary form retains non doubling or observable storage" {
    const original = try temporaryAffineSample(8);
    defer a.free(original);
    for ([_][2][]const u8{
        .{ "var term: u16 = index", "var term: u16 = seed" },
        .{ "term = term + term", "term = term + index" },
        .{ "term + 65535", "@as(u16, term) + 65535" },
        .{ "term + 65535", "term + seed" },
        .{ "term = term + term;", "term = term + term; total += 1;" },
        .{ "var term: u16 = index;", "var term: u16 = index; const observed = &term;" },
    }) |edit| {
        const source = try std.mem.replaceOwned(u8, a, original, edit[0], edit[1]);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const assembly = try pipeline.emitProgram(a, parsed.program);
        defer a.free(assembly);
        try std.testing.expect(std.mem.indexOf(u8, assembly, "; zeropage_affine_closed_summary ") == null);
    }
}

test "stack affine uses closed sums with original full word frames and real calls" {
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/loops/affine_sum_additions_stack.zp64", a, .limited(1024 * 1024));
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const assembly = try pipeline.emitProgram(a, parsed.program);
    defer a.free(assembly);
    for ([_][]const u8{ "sum3", "sum7", "sum256" }, [_]u16{ 9, 9, 11 }) |name, bytes| {
        const marker = try std.fmt.allocPrint(a, "; zeropage_stack_affine_closed_summary owner={s} ", .{name});
        defer a.free(marker);
        try std.testing.expect(std.mem.indexOf(u8, assembly, marker) != null);
        const function = parsed.program.findFunction(name).?;
        try std.testing.expect(function.params[0].ty == .u8 and function.params[1].ty == .u16);
        var frame = try @import("codegen/tass64/frame_layout.zig").planFunction(a, parsed.program, function, .stack);
        defer frame.deinit(a);
        try std.testing.expectEqual(bytes, frame.byte_size);
        const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{name});
        defer a.free(call);
        try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, assembly, call));
    }
}

test "stack affine keeps physical observers and all context unknown frames" {
    const original = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/loops/affine_sum_additions_stack.zp64", a, .limited(1024 * 1024));
    defer a.free(original);
    const observed = try std.mem.replaceOwned(u8, a, original, "benchmark(); }", "benchmark(); test6502.expectY(1,0); }");
    defer a.free(observed);
    const source = try std.mem.concat(a, u8, &.{ "const test6502=@import(\"test6502\");\n", observed });
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const assembly = try pipeline.emitProgram(a, parsed.program);
    defer a.free(assembly);
    try std.testing.expect(std.mem.indexOf(u8, assembly, "; zeropage_stack_affine_closed_summary ") == null);
    const calls = try std.mem.replaceOwned(u8, a, original, "benchmark(); }", "benchmark(); _ = through(1,2); }");
    defer a.free(calls);
    const joined = try std.mem.concat(a, u8, &.{ calls, "\nfn through(n:u8,s:u16) callconv(.stack) u16 {var extra:u16=s;return sum3(n,extra);}\n" });
    defer a.free(joined);
    const unknown = try parser.parseSource(a, joined);
    defer unknown.deinit(a);
    const retained = try pipeline.emitProgram(a, unknown.program);
    defer a.free(retained);
    try std.testing.expect(std.mem.indexOf(u8, retained, "; zeropage_stack_affine_closed_summary owner=sum3 ") == null);
}

test "stack affine requires original complete native word and actual SP packets" {
    const source = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/loops/affine_sum_additions_stack.zp64", a, .limited(1024 * 1024));
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeStackAffineForTest(a, parsed.program);
    defer a.free(before);
    for ([_][2][]const u8{
        .{ "    adc $c8fc\n", "    adc $c8fa\n" },
        .{ "    cmp $c8f9\n", "    cmp $c8fa\n" },
        .{ "    lda #$02\n    sta zeropage_stack_sp\n", "    lda #$03\n    sta zeropage_stack_sp\n" },
    }) |change| {
        const altered = try std.mem.replaceOwned(u8, a, before, change[0], change[1]);
        defer a.free(altered);
        try std.testing.expect(!std.mem.eql(u8, altered, before));
        const rewritten = try @import("codegen/tass64/affine_reduction.zig").rewriteStack(a, parsed.program, altered);
        defer if (rewritten) |text| a.free(text);
        const result = rewritten orelse altered;
        try std.testing.expect(std.mem.indexOf(u8, result, "; zeropage_stack_affine_closed_summary owner=sum3 ") == null);
    }
}

test "stack affine keeps full word count interfaces and unchanged fallback image limit" {
    const original = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/loops/affine_sum_additions_stack.zp64", a, .limited(1024 * 1024));
    defer a.free(original);
    const source = try std.mem.replaceOwned(u8, a, original, "count: u8", "count: u16");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    // Isolate the stack-affine fallback; later transient-pointer DSE may
    // independently shorten argument setup without changing the word count.
    const actual = try pipeline.emitBeforeTransientStackForTest(a, parsed.program);
    defer a.free(actual);
    const retained = try pipeline.emitBeforeStackAffineForTest(a, parsed.program);
    defer a.free(retained);
    try std.testing.expectEqualStrings(retained, actual);
    const plain = try parser.parseSource(a, original);
    defer plain.deinit(a);
    const old = try pipeline.emitBeforeStackAffineForTest(a, plain.program);
    defer a.free(old);
    const upper = (try @import("codegen/tass64/unreachable_code.zig").residentLayoutUpperBound(a, old)).?;
    const configured = try std.fmt.allocPrint(a, "address_limit = 0x{x}", .{upper});
    defer a.free(configured);
    const limited = try std.mem.replaceOwned(u8, a, original, "address_limit = 0xc000", configured);
    defer a.free(limited);
    const bounded = try parser.parseSource(a, limited);
    defer bounded.deinit(a);
    const kept = try pipeline.emitBeforeStackAffineForTest(a, bounded.program);
    defer a.free(kept);
    const output = try pipeline.emitProgram(a, bounded.program);
    defer a.free(output);
    const scoped = try pipeline.emitBeforeTransientStackForTest(a, bounded.program);
    defer a.free(scoped);
    // The affine pass retains its fallback; final private stack DSE can shrink it.
    if (std.mem.indexOf(u8, output, "; zeropage_stack_affine_closed_summary ") == null)
        try std.testing.expectEqualStrings(kept, scoped);
    try std.testing.expect(((try @import("codegen/tass64/unreachable_code.zig").residentLayoutUpperBound(a, output)).?) <= upper);
}
