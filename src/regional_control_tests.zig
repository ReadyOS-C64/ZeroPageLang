const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/regional_control.zig");
const a = std.testing.allocator;
fn read(path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, a, .limited(65536));
}
test "regional control pure source admission preserves full declarations and actual calls" {
    const source = try read("tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const inventory = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
    defer a.free(inventory);
    const before = try pipeline.emitBeforeRegionalControlForTest(a, parsed.program);
    defer a.free(before);
    try std.testing.expect(std.mem.indexOf(u8, before, "; inline asm") == null);
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    try std.testing.expect(try pass.prepare(arena.allocator(), parsed.program, before) == null);
    try std.testing.expect(try pass.prepareSourceApplication(arena.allocator(), parsed.program, before) != null);
    const after = (try pass.rewrite(a, parsed.program, before)) orelse return error.MissingPureRegionOptimization;
    defer a.free(after);
    try std.testing.expect(std.mem.indexOf(u8, after, "; fixed-extent regional jump threading owner=classifyWord ") != null);
    try std.testing.expect(std.mem.indexOf(u8, after, "; fixed-extent regional control owner=classifyWord ") != null);
    for (parsed.program.functions) |f| {
        const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{f.name});
        defer a.free(call);
        try std.testing.expectEqual(std.mem.count(u8, before, call), std.mem.count(u8, after, call));
    }
    const unchanged = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
    defer a.free(unchanged);
    try std.testing.expectEqualStrings(inventory, unchanged);
}
test "regional control pure source retains public configured and physical observation exclusions" {
    const source = try read("tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64");
    defer a.free(source);
    for ([_][2][]const u8{
        .{ "fn classifyWord(", "export fn classifyWord(" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x081c);_=watch.*;" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x0100);_=watch.*;" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x00fb);_=watch.*;" },
    }) |pair| {
        const altered = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        defer a.free(altered);
        const parsed = try parser.parseSource(a, altered);
        defer parsed.deinit(a);
        const before = try pipeline.emitBeforeRegionalControlForTest(a, parsed.program);
        defer a.free(before);
        var arena = std.heap.ArenaAllocator.init(a);
        defer arena.deinit();
        try std.testing.expect(try pass.prepareSourceApplication(arena.allocator(), parsed.program, before) == null);
    }
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeRegionalControlForTest(a, parsed.program);
    defer a.free(before);
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    var configured = parsed.program;
    configured.zeropage_options.zero_page.declared = true;
    try std.testing.expect(try pass.prepareSourceApplication(arena.allocator(), configured, before) == null);
    configured = parsed.program;
    configured.zeropage_options.abi.default_frame = .stack;
    try std.testing.expect(try pass.prepareSourceApplication(arena.allocator(), configured, before) == null);
}
test "regional control pure native input retains entry and unknown annotation exclusions" {
    const source = try read("tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeRegionalControlForTest(a, parsed.program);
    defer a.free(before);
    for ([_][]const u8{
        "    jsr classifyWord+1\n",
        "    jsr $2000\n",
        "    jmp (classifyWord)\n",
        "; zeropage_future_physical_observer\n    jsr classifyWord\n",
    }) |replacement| {
        try std.testing.expect(std.mem.indexOf(u8, before, "    jsr classifyWord\n") != null);
        const altered = try std.mem.replaceOwned(u8, a, before, "    jsr classifyWord\n", replacement);
        defer a.free(altered);
        var arena = std.heap.ArenaAllocator.init(a);
        defer arena.deinit();
        try std.testing.expect(try pass.prepareSourceApplication(arena.allocator(), parsed.program, altered) == null);
    }
}
test "regional control pure admission also exposes certified store scheduling without source changes" {
    for ([_][]const u8{
        "tests/fixtures/emu/lang/pass/parity/pointers/volatile_pointer_indexing.zp64",
        "tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_invariants.zp64",
    }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const inventory = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(inventory);
        const before = try pipeline.emitBeforeStoreSchedulingForTest(a, parsed.program);
        defer a.free(before);
        const after = try pipeline.emitProgram(a, parsed.program);
        defer a.free(after);
        try std.testing.expect(std.mem.indexOf(u8, before, "; inline asm") == null);
        try std.testing.expect(std.mem.indexOf(u8, before, "; store value scheduling ") == null);
        try std.testing.expect(std.mem.indexOf(u8, after, "; store value scheduling ") != null);
        try std.testing.expectEqual(std.mem.count(u8, before, "    pha\n") - 1, std.mem.count(u8, after, "    pha\n"));
        try std.testing.expectEqual(std.mem.count(u8, before, "    pla\n") - 1, std.mem.count(u8, after, "    pla\n"));
        const unchanged = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
        defer a.free(unchanged);
        try std.testing.expectEqualStrings(inventory, unchanged);
    }
}
test "regional control simplifies actual application leaves loops and real calling functions" {
    for ([_][]const u8{ "sampleapps/tictactoe/tictactoe.zp64", "sampleapps/tictactoe/tictactoe_idiomatic.zp64" }) |path| {
        const source = try read(path);
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const ast_before = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(ast_before);
        const before = try pipeline.emitBeforeRegionalControlForTest(a, parsed.program);
        defer a.free(before);
        // Verify this call-preserving pass before the separately tested private inliner.
        const after = try pipeline.emitBeforeRegionalInlineForTest(a, parsed.program);
        defer a.free(after);
        for ([_][]const u8{ "pixelOffset", "glyphFilled", "drawBoard" }) |owner| {
            const marker = try std.fmt.allocPrint(a, "; fixed-extent regional control owner={s} ", .{owner});
            defer a.free(marker);
            try std.testing.expect(std.mem.indexOf(u8, after, marker) != null);
        }
        for (parsed.program.functions) |f| {
            const call = try std.fmt.allocPrint(a, "    jsr {s}\n", .{f.name});
            defer a.free(call);
            try std.testing.expectEqual(std.mem.count(u8, before, call), std.mem.count(u8, after, call));
        }
        const ast_after = try std.json.Stringify.valueAlloc(a, parsed.program.functions, .{});
        defer a.free(ast_after);
        try std.testing.expectEqualStrings(ast_before, ast_after);
    }
}
test "regional control retains lookup guards global controls and unknown source observations" {
    const source = try read("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(source);
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const before = try pipeline.emitBeforeRegionalControlForTest(a, parsed.program);
    defer a.free(before);
    for ([_][2][]const u8{
        .{ "    cmp #9\n    bcs zeropage_selector_add_20_done", "    cmp #8\n    bcs zeropage_selector_add_20_done" },
        .{ "    bcs zeropage_selector_add_20_done", "    bcc zeropage_selector_add_20_done" },
        .{ "    .byte 0,1,2,0,1,2,0,1,2", "    .byte 1,1,2,0,1,2,0,1,2" },
        .{ "    tax\n    lda @w zeropage_selector_add_20_table,x", "unsafe_entry:\n    tax\n    lda @w zeropage_selector_add_20_table,x" },
        .{ "    jsr pixelOffset", "    jsr pixelOffset+3" },
        .{ "    jsr pixelOffset", "    jsr $2000" },
        .{ "pixelOffset:\n", "pixelOffset:\n; zeropage_future_physical_observer\n" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, before, pair[0]) != null);
        const altered = try std.mem.replaceOwned(u8, a, before, pair[0], pair[1]);
        defer a.free(altered);
        const result = try pass.rewrite(a, parsed.program, altered);
        defer if (result) |text| a.free(text);
        try std.testing.expect(result == null);
    }
}
test "regional control preserves complete source observer and public interface fallbacks" {
    const source = try read("sampleapps/tictactoe/tictactoe.zp64");
    defer a.free(source);
    for ([_][2][]const u8{
        .{ "fn glyphColor(", "export fn glyphColor(" },
        .{ "    lda @color", "    lda $0100" },
        .{ "    lda @color", "    nop" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x081c);_=watch.*;" },
        .{ "export fn main() void {", "export fn main() void {const watch:*volatile u8=@ptrFromInt(0x00fb);_=watch.*;" },
    }) |pair| {
        try std.testing.expect(std.mem.indexOf(u8, source, pair[0]) != null);
        const altered = try std.mem.replaceOwned(u8, a, source, pair[0], pair[1]);
        defer a.free(altered);
        const parsed = try parser.parseSource(a, altered);
        defer parsed.deinit(a);
        const final = try pipeline.emitProgram(a, parsed.program);
        defer a.free(final);
        try std.testing.expect(std.mem.indexOf(u8, final, "; fixed-extent regional control ") == null);
    }
}
