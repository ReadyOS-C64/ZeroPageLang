const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const cfg = @import("cfg_dead_values.zig");
const image = @import("unreachable_code.zig");
const private = @import("private_stack_memory.zig");
const frames = @import("frame_layout.zig");

fn trim(line: []const u8) []const u8 {
    return std.mem.trim(u8, line, " \t\r");
}
fn literal(inst: machine.Instruction) ?u8 {
    if (inst.operand != .immediate) return null;
    return std.math.cast(u8, machine.integer(inst.operand.immediate) orelse return null);
}
fn constantMask(inst: machine.Instruction) ?u8 {
    const byte = literal(inst) orelse return null;
    if (inst.op == .@"and" and byte == 0) return 0;
    if (inst.op == .ora and byte == 255) return 255;
    return null;
}
fn ordinaryRead(model: storage.Model, inst: machine.Instruction) bool {
    if (literal(inst) != null) return true;
    if (inst.operand != .direct) return false;
    const cell = model.resolve(inst.operand.direct, 1) orelse return false;
    const frame = model.frames.items[cell.frame];
    return frame.valid and frame.ordinary_ram and
        ((frame.lower >= 0x200 and frame.upper <= 0xa000) or
            (frame.lower >= 0xc000 and frame.upper <= 0xd000));
}

// These stages deliberately rebuild source-aware liveness after replacements.
// No value ID or old kill instruction can authorize a later removal.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or
        std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    for (program.functions) |function| if (function.exported and !std.mem.eql(u8, function.name, "main")) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    var stack = options.abi.default_frame != .static;
    for (program.functions) |function| if (frames.effectivePolicy(program, function.name) != .static) {
        stack = true;
    };
    if (stack) {
        if ((try private.prove(a, program, graph.raw.items)) == null or
            !try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    } else if (!try image.permitsPrivateStackRewrite(a, graph, program)) return null;

    var constants: std.Io.Writer.Allocating = .init(a);
    defer constants.deinit();
    var owner: ?[]const u8 = null;
    for (graph.raw.items, 0..) |raw, i| {
        const line = trim(raw);
        if (storage.sectionOwner(line, "code")) |name| owner = name;
        if (std.mem.startsWith(u8, line, "; zeropage_section_end ")) owner = null;
        const inst = if (owner != null) machine.Instruction.parse(line) else null;
        if (inst) |op| {
            if (constantMask(op)) |value| {
                // All registers/flags are identical, including C/V/D/I. No
                // memory read disappears at this stage, even for volatile LHS.
                try constants.writer.print("    lda #{d}", .{value});
            } else try constants.writer.writeAll(raw);
        } else try constants.writer.writeAll(raw);
        if (i + 1 < graph.raw.items.len) try constants.writer.writeByte('\n');
    }

    var selected = try layout.parseForSize(a, constants.written());
    defer selected.deinit(a);
    var folded: std.Io.Writer.Allocating = .init(a);
    defer folded.deinit();
    var index: usize = 0;
    var drops: usize = 0;
    owner = null;
    while (index < selected.raw.items.len) {
        const raw = selected.raw.items[index];
        const line = trim(raw);
        if (storage.sectionOwner(line, "code")) |name| owner = name;
        if (std.mem.startsWith(u8, line, "; zeropage_section_end ")) owner = null;
        // No label, source assignment or flag consumer can intervene. PLA
        // immediately overwrites A/NZ without consuming A. Keep the actual
        // pop and its SP/memory effects; only the destination gets constant.
        if (owner != null and index + 2 < selected.raw.items.len) {
            const first = machine.Instruction.parse(line);
            const next = trim(selected.raw.items[index + 1]);
            if (first != null and first.?.op == .lda and literal(first.?) != null and
                (std.mem.eql(u8, next, "tax") or std.mem.eql(u8, next, "tay")) and
                std.mem.eql(u8, trim(selected.raw.items[index + 2]), "pla"))
            {
                try folded.writer.print("    {s} #{d}\n", .{ if (std.mem.eql(u8, next, "tax")) "ldx" else "ldy", literal(first.?).? });
                drops += 1;
                index += 2;
                continue;
            }
        }
        try folded.writer.writeAll(raw);
        if (index + 1 < selected.raw.items.len) try folded.writer.writeByte('\n');
        index += 1;
    }
    const copies = try cfg.rewriteSourceTransfers(a, folded.written());
    defer a.free(copies.assembly);
    drops += copies.stats.removed;
    var reduced = try layout.parseForSize(a, copies.assembly);
    defer reduced.deinit(a);
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(copies.assembly, reduced.raw.items);
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, copies.assembly);
    defer query.deinit();
    owner = null;
    const owned = try a.alloc(bool, reduced.raw.items.len);
    defer a.free(owned);
    for (reduced.raw.items, 0..) |raw, i| {
        const line = trim(raw);
        if (storage.sectionOwner(line, "code")) |name| owner = name;
        if (std.mem.startsWith(u8, line, "; zeropage_section_end ")) owner = null;
        owned[i] = owner != null;
    }
    index = reduced.raw.items.len;
    while (index > 0) {
        index -= 1;
        if (!owned[index]) continue;
        const inst = machine.Instruction.parse(trim(reduced.raw.items[index])) orelse continue;
        if (inst.op != .lda and inst.op != .ldx and inst.op != .ldy) continue;
        if (!ordinaryRead(model, inst)) continue;
        // Close the candidate's own backedge kill before asking the query.
        query.markRemoved(index);
        if (try query.deadAfterLine(index, inst.effects().writes)) {
            drops += 1;
        } else query.restoreLine(index);
    }
    if (drops == 0) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (reduced.raw.items, 0..) |raw, i| {
        if (query.removed[i]) continue;
        try out.writer.writeAll(raw);
        if (i + 1 < reduced.raw.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const text_source = "fn f(v:u16)u16{var seen:u16=v;return seen;}export fn main()void{_=f(7);}";
const test_head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const test_tail = "    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_v:\n    .word 0\nf_seen:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
fn expectBody(body: []const u8, expected: ?[]const u8) !void {
    const parsed = try parser.parseSource(ta, text_source);
    defer parsed.deinit(ta);
    const input = try std.mem.concat(ta, u8, &.{ test_head, body, test_tail });
    defer ta.free(input);
    const result = try rewrite(ta, parsed.program, input);
    defer if (result) |v| ta.free(v);
    if (expected) |middle| {
        const wanted = try std.mem.concat(ta, u8, &.{ test_head, middle, test_tail });
        defer ta.free(wanted);
        try std.testing.expectEqualStrings(wanted, result orelse return error.ExpectedConstantMaskRewrite);
        try std.testing.expectEqual(std.mem.count(u8, input, "    pha\n"), std.mem.count(u8, result.?, "    pha\n"));
        try std.testing.expectEqual(std.mem.count(u8, input, "    pla\n"), std.mem.count(u8, result.?, "    pla\n"));
    } else try std.testing.expect(result == null);
}
test "byte constants fold high masks and dead ordinary loads retaining stack events" {
    try expectBody("    ldx f_v+1\n    lda f_v\n    pha\n    txa\n    and #0\n    tax\n    pla\n", "    lda f_v\n    pha\n    ldx #0\n    pla\n");
    try expectBody("    ldx f_v+1\n    lda f_v\n    pha\n    txa\n    ora #255\n    tax\n    pla\n", "    lda f_v\n    pha\n    ldx #255\n    pla\n");
    try expectBody("    lda f_v\n    and #0\n    pha\n    pla\n", "    lda #0\n    pha\n    pla\n");
}
test "byte constants specialize both destination registers with arbitrary literal bytes" {
    for ([_]u8{ 0, 1, 127, 128, 255 }) |value| {
        for ([_][]const u8{ "tax", "tay" }) |copy| {
            const input = try std.fmt.allocPrint(ta, "    lda #{d}\n    {s}\n    pla\n", .{ value, copy });
            defer ta.free(input);
            const expected = try std.fmt.allocPrint(ta, "    {s} #{d}\n    pla\n", .{ if (std.mem.eql(u8, copy, "tax")) "ldx" else "ldy", value });
            defer ta.free(expected);
            try expectBody(input, expected);
        }
    }
}
test "byte constants retain logical source consumers before later physical kills" {
    const event = "    ; zeropage_private_local_store owner=f binding=seen label=f_seen byte=1 register=x\n";
    const input = "    ldx f_v+1\n" ++ event ++ "    lda f_v\n    pha\n    txa\n    and #0\n    tax\n    pla\n";
    try expectBody(input, "    ldx f_v+1\n" ++ event ++ "    lda f_v\n    pha\n    ldx #0\n    pla\n");
    // The elided high publication is a real consumer, even if no machine read
    // of that formal's high byte remains afterward.
    const high = "    ; zeropage_private_parameter_store caller=main owner=f binding=v label=f_v byte=1 register=x\n";
    try expectBody("    ldx f_v+1\n    lda f_v\n    pha\n    txa\n    and #0\n    tax\n    pla\n" ++ high, "    lda f_v\n    pha\n    ldx #0\n    pla\n" ++ high);
    try expectBody("    ldx f_v+1\n    ; zeropage_future_assignment register=x\n    lda f_v\n    pha\n    txa\n    and #0\n    tax\n    pla\n", "    ldx f_v+1\n    ; zeropage_future_assignment register=x\n    lda f_v\n    pha\n    ldx #0\n    pla\n");
}
test "byte constants do not cross entries consumers or arbitrary masks" {
    for ([_][]const u8{ "and #1", "ora #254", "and #256", "and #<f_v" }) |op| {
        const body = try std.fmt.allocPrint(ta, "    ldx f_v+1\n    lda f_v\n    pha\n    txa\n    {s}\n    tax\n    pla\n", .{op});
        defer ta.free(body);
        try expectBody(body, null);
    }
    try expectBody("    lda #17\nentry:\n    tax\n    pla\n", null);
    try expectBody("    lda #17\n    sta f_seen\n    tax\n    pla\n", null);
    try expectBody("    lda #17\n    ; zeropage_private_local_store owner=f binding=seen label=f_seen byte=0 register=a\n    tax\n    pla\n", null);
    try expectBody("    lda #17\n    tax\n    php\n    pla\n", null);
}
test "byte constants retain MMIO numeric indirect and indexed memory reads" {
    for ([_][]const u8{ "$d020", "$c100", "(zeropage_ptr_tmp),y", "f_v,x" }) |operand| {
        const body = try std.fmt.allocPrint(ta, "    lda {s}\n    and #0\n    pha\n    pla\n", .{operand});
        defer ta.free(body);
        // The constant spelling alone is not a byte/cycle gain, and its LHS
        // access is never authorized by an ordinary symbolic-cell proof.
        try expectBody(body, null);
    }
}
test "byte constants retain public module placement and hardware image observers" {
    const parsed = try parser.parseSource(ta, text_source);
    defer parsed.deinit(ta);
    const input = test_head ++ "    lda f_v\n    and #0\n    pha\n    pla\n" ++ test_tail;
    var functions = try ta.dupe(ast.Function, parsed.program.functions);
    defer ta.free(functions);
    var program = parsed.program;
    program.functions = functions;
    functions[0].exported = true;
    try std.testing.expect((try rewrite(ta, program, input)) == null);
    program = parsed.program;
    program.zeropage_module = .{ .id = "test", .abi = 1 };
    try std.testing.expect((try rewrite(ta, program, input)) == null);
    program = parsed.program;
    var placements = [_]ast.MemoryPlacement{.{ .name = "cold", .region_name = "window", .functions = &.{"f"} }};
    program.zeropage_options.memory.placements = &placements;
    try std.testing.expect((try rewrite(ta, program, input)) == null);
    for ([_][]const u8{ "0x100", "0x2000" }) |address| {
        const source = try std.fmt.allocPrint(ta, "fn f(v:u16)u16{{return v;}}export fn main()void{{const p:*volatile u8=@ptrFromInt({s});_=p.*;_=f(7);}}", .{address});
        defer ta.free(source);
        const observed = try parser.parseSource(ta, source);
        defer observed.deinit(ta);
        try std.testing.expect((try rewrite(ta, observed.program, input)) == null);
    }
    try std.testing.expect((try rewrite(ta, parsed.program, test_head ++ "; inline asm\n    lda f_v\n    and #0\n; end inline asm\n" ++ test_tail)) == null);
}
