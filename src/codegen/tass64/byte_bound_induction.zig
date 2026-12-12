const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const loops = @import("loop_invariants.zig");
const image = @import("unreachable_code.zig");
const cfg = @import("cfg_dead_values.zig");
const frame_layout = @import("frame_layout.zig");
const private_stack_memory = @import("private_stack_memory.zig");
const stack_pointer_proof = @import("stack_pointer_proof.zig");

const Plan = struct { top: usize, body: usize, tail: usize, done: usize, slot: []const u8, location: storage.Location, function: loops.Function };
const Edit = union(enum) { none, drop, zero, header: struct { slot: []const u8, keep_x: bool }, latch: []const u8 };

fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}

fn exact(node: layout.Line, op: machine.Op, name: []const u8, offset: i32) bool {
    const inst = machine.Instruction.parse(node.text) orelse return false;
    return inst.op == op and inst.operand == .direct and inst.operand.direct.offset == offset and same(inst.operand.direct.name, name);
}

fn immediate(node: layout.Line, op: machine.Op, value: u32) bool {
    const inst = machine.Instruction.parse(node.text) orelse return false;
    return inst.op == op and inst.operand == .immediate and machine.integer(inst.operand.immediate) == value;
}

fn target(node: layout.Line, op: machine.Op) ?[]const u8 {
    const inst = machine.Instruction.parse(node.text) orelse return null;
    return if (inst.op == op and inst.operand == .direct and inst.operand.direct.offset == 0) inst.operand.direct.name else null;
}

fn stemLabel(node: layout.Line, stem: []const u8, suffix_: []const u8) bool {
    const name = layout.label(node.text) orelse return false;
    return name.len == stem.len + suffix_.len and std.mem.startsWith(u8, name, stem) and std.mem.endsWith(u8, name, suffix_);
}

fn match(graph: layout.Analysis, model: storage.Model, functions: []const loops.Function, top: usize) ?Plan {
    const nodes = graph.nodes.items;
    const name = layout.label(nodes[top].text) orelse return null;
    if (!std.mem.startsWith(u8, name, "while_") or !std.mem.endsWith(u8, name, "_top") or name.len <= 10 or top < 4 or top + 8 >= nodes.len) return null;
    for (name[6 .. name.len - 4]) |c| if (!std.ascii.isDigit(c)) return null;
    const stem = name[0 .. name.len - 3];
    const function = for (functions) |f| {
        if (nodes[top].index >= f.first and nodes[top].index < f.end) break f;
    } else return null;
    const high = machine.Instruction.parse(nodes[top + 1].text) orelse return null;
    if (high.op != .ldx or high.operand != .direct or high.operand.direct.offset != 1) return null;
    const slot = high.operand.direct.name;
    const location = model.resolveObject(.{ .name = slot }, 2) orelse return null;
    if (!same(model.frames.items[location.frame].owner, function.name)) return null;
    if (!immediate(nodes[top - 4], .ldx, 0) or !immediate(nodes[top - 3], .lda, 0) or
        !exact(nodes[top - 2], .sta, slot, 0) or !exact(nodes[top - 1], .stx, slot, 1) or
        !exact(nodes[top + 2], .lda, slot, 0) or !immediate(nodes[top + 3], .cpx, 0)) return null;
    const join = target(nodes[top + 4], .bne) orelse return null;
    if (!same(layout.label(nodes[top + 6].text) orelse return null, join)) return null;
    const cmp = machine.Instruction.parse(nodes[top + 5].text) orelse return null;
    if (cmp.op != .cmp) return null;
    const byte_bound = switch (cmp.operand) {
        .immediate => |v| (machine.integer(v) orelse return null) <= 255,
        .direct => |ref| model.ordinaryStorage(graph.raw.items, ref, 1, true),
        else => false,
    };
    if (!byte_bound) return null;
    var body_index = top + 8;
    const done_name = target(nodes[top + 7], .bcs) orelse blk: {
        // A runtime BRK keeps the earlier general branch shortener disabled.
        // Accept the equivalent emitted guard before stack-aware shortening.
        body_index = top + 9;
        if (body_index >= nodes.len or !same(target(nodes[top + 7], .bcc) orelse return null, layout.label(nodes[body_index].text) orelse return null)) return null;
        break :blk target(nodes[top + 8], .jmp) orelse return null;
    };
    if (!stemLabel(nodes[body_index], stem, "body")) return null;
    const done = graph.target(done_name) orelse return null;
    if (done <= top + 17 or !stemLabel(nodes[done], stem, "done")) return null;
    const tail = done - 9;
    if (!immediate(nodes[tail], .ldx, 0) or !immediate(nodes[tail + 1], .lda, 1) or !same(nodes[tail + 2].text, "clc") or
        !exact(nodes[tail + 3], .adc, slot, 0) or !exact(nodes[tail + 4], .sta, slot, 0) or !same(nodes[tail + 5].text, "txa") or
        !exact(nodes[tail + 6], .adc, slot, 1) or !exact(nodes[tail + 7], .sta, slot, 1) or
        !same(target(nodes[tail + 8], .jmp) orelse return null, name)) return null;
    for (nodes[top - 4 .. done + 1]) |node| if (node.zone != .code or node.scope != nodes[top].scope) return null;
    return .{ .top = top, .body = body_index, .tail = tail, .done = done, .slot = slot, .location = location, .function = function };
}

fn entriesSafe(graph: layout.Analysis, plan: Plan) bool {
    for (graph.nodes.items, 0..) |node, from| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (inst.op != .jsr and inst.op != .jmp and !layout.conditional(inst.op)) continue;
        if (inst.operand != .direct or inst.operand.direct.offset != 0) return false;
        const to = graph.target(inst.operand.direct.name) orelse return false;
        if (to < plan.top - 4 or to >= plan.done) continue;
        if (inst.op == .jsr or from < plan.body or from >= plan.done) {
            if (from == plan.top + 4 and to == plan.top + 6 and inst.op == .bne) continue;
            if (plan.body == plan.top + 9 and from == plan.top + 7 and to == plan.body and inst.op == .bcc) continue;
            return false;
        }
        if (to == plan.top) continue; // the latch or a body continue
        if (from < plan.tail and to >= plan.body and to < plan.tail) continue;
        return false;
    }
    return true;
}

fn canReadImmediate(op: machine.Op) bool {
    return switch (op) {
        .lda, .ldx, .ldy, .adc, .sbc, .@"and", .ora, .eor, .cmp, .cpx, .cpy => true,
        else => false,
    };
}

/// D-clear source ABI. Entry at the canonical body proves low < byte bound,
/// hence low <= 254. One unit latch preserves a zero high byte. Keep both
/// allocated bytes and initialization; CLV retains the old high ADC's V=0.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or
        std.mem.indexOf(u8, assembly, "while_") == null or
        std.mem.indexOf(u8, assembly, "    cpx #0\n    bne cmp_word_") == null) return null;
    for (program.functions) |function| if (function.exported and !same(function.name, "main")) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null; // the final shrink proof certifies all controls and observers
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    var all_functions = try loops.collectFunctions(a, graph.raw.items);
    defer all_functions.deinit(a);
    var functions: std.ArrayList(loops.Function) = .empty;
    defer functions.deinit(a);
    for (all_functions.items) |function| if (program.findFunction(function.name) != null) try functions.append(a, function);
    var has_stack = false;
    for (functions.items) |function| if (frame_layout.effectivePolicy(program, function.name) == .stack) {
        has_stack = true;
        break;
    };
    const private_stack: ?private_stack_memory.Domain = if (has_stack)
        (try private_stack_memory.prove(a, program, graph.raw.items)) orelse return null
    else
        null;
    const stack_certificate = if (private_stack != null and std.mem.indexOf(u8, assembly, "(zeropage_stack_") != null)
        try stack_pointer_proof.prove(a, graph, &model, private_stack.?, functions.items)
    else
        null;
    defer if (stack_certificate) |certificate| certificate.deinit(a);
    var plans: std.ArrayList(Plan) = .empty;
    defer plans.deinit(a);
    for (graph.nodes.items, 0..) |_, top| {
        const plan = match(graph, model, functions.items, top) orelse continue;
        if (program.findFunction(plan.function.name) == null or frame_layout.effectivePolicy(program, plan.function.name) != .static or !entriesSafe(graph, plan)) continue;
        var proof: loops.Analysis = .{ .allocator = a, .model = &model, .lines = graph.raw.items, .functions = functions.items, .source = plan.location, .source_width = 2, .preserve_decimal_mode = true, .require_closed_calls = true, .require_owned_reads = true, .private_stack = private_stack, .stack_certificate = stack_certificate };
        defer proof.callers.deinit(a);
        var safe = true;
        for (graph.nodes.items[plan.body + 1 .. plan.tail]) |node| {
            if (layout.label(node.text) != null) continue;
            const inst = machine.Instruction.parse(node.text) orelse {
                safe = false;
                break;
            };
            if (!try proof.instructionSafeAt(inst, plan.function, node.index)) {
                safe = false;
                break;
            }
        }
        if (safe) try plans.append(a, plan);
    }
    if (plans.items.len == 0) return null;
    if (has_stack) {
        if (stack_certificate != null) {
            if (!try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
        } else if (!try image.permitsPrivateStackRewrite(a, graph, program)) return null;
    } else if (!try image.permitsLocalShrink(a, graph, program)) return null;
    const edits = try a.alloc(Edit, graph.raw.items.len);
    defer a.free(edits);
    @memset(edits, .none);
    const nodes = graph.nodes.items;
    var query = try cfg.OutputQuery.init(a, assembly);
    defer query.deinit();
    // Do not certify an X kill using any header/latch that may disappear,
    // including on a backedge or in another selected nested loop.
    for (plans.items) |plan| {
        for ([_]usize{ plan.top + 1, plan.top + 3, plan.top + 4 }) |index| query.markRemoved(nodes[index].index);
        for (plan.tail..plan.tail + 8) |index| query.markRemoved(nodes[index].index);
    }
    for (plans.items) |plan| {
        edits[nodes[plan.top + 1].index] = .{ .header = .{ .slot = plan.slot, .keep_x = !try query.deadAfterLine(nodes[plan.top + 5].index, machine.x) } };
        edits[nodes[plan.top + 3].index] = .drop;
        edits[nodes[plan.top + 4].index] = .drop;
        edits[nodes[plan.tail].index] = .{ .latch = plan.slot };
        for (plan.tail + 1..plan.tail + 8) |index| edits[nodes[index].index] = .drop;
    }
    for (plans.items) |plan| {
        for (nodes[plan.top + 1 .. plan.done]) |node| {
            if (edits[node.index] != .none) continue;
            const inst = machine.Instruction.parse(node.text) orelse continue;
            if (!canReadImmediate(inst.op) or inst.operand != .direct) continue;
            const loc = model.resolve(inst.operand.direct, 1) orelse continue;
            if (loc.frame == plan.location.frame and loc.offset == plan.location.offset + 1) edits[node.index] = .zero;
        }
    }
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (graph.raw.items, 0..) |line, index| {
        switch (edits[index]) {
            .none => {
                try out.writer.writeAll(line);
                if (index + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
            },
            .drop => {},
            .header => |header| {
                try out.writer.print("; zeropage_byte_bound counter={s} high=0\n", .{header.slot});
                if (header.keep_x) try out.writer.writeAll("    ldx #0\n");
            },
            .latch => |slot| try out.writer.print("    inc {s}\n    clv\n", .{slot}),
            .zero => try out.writer.print("    {s} #0\n", .{@tagName((machine.Instruction.parse(line) orelse unreachable).op)}),
        }
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const source = "fn f(count: u8) u16 { var i: u16 = 0; while (i < count) { i += 1; } return i; }\nexport fn main() void { _ = f(7); }";
const prefix =
    "* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n" ++
    "    ldx #0\n    lda #0\n    sta f_i\n    stx f_i+1\n" ++
    "while_1_top:\n    ldx f_i+1\n    lda f_i\n    cpx #0\n    bne cmp_word_2_done\n    cmp f_count\ncmp_word_2_done:\n    bcs while_1_done\nwhile_1_body:\n";
const body = "    ldx f_i+1\n    lda f_i\n    sta f_copy\n    stx f_copy+1\n";
const suffix =
    "    ldx #0\n    lda #1\n    clc\n    adc f_i\n    sta f_i\n    txa\n    adc f_i+1\n    sta f_i+1\n    jmp while_1_top\nwhile_1_done:\n    ldx f_i+1\n    lda f_i\n    rts\n" ++
    "; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_i:\n    .word 0\nf_count:\n    .byte 0\nf_copy:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n";

test "byte bound induction keeps word storage and replaces header high loads and latch" {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const result = (try rewrite(a, parsed.program, prefix ++ body ++ suffix)) orelse return error.ExpectedByteInduction;
    defer a.free(result);
    try std.testing.expect(std.mem.indexOf(u8, result, "    inc f_i\n    clv\n    jmp while_1_top\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, result, "    cpx #0\n") == null);
    try std.testing.expect(std.mem.indexOf(u8, result, "    bne cmp_word_2_done\n") == null);
    try std.testing.expect(std.mem.indexOf(u8, result, "cmp_word_2_done:\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, result, "    ldx #0\n    lda f_i\n    sta f_copy\n") != null);
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, result, "    ldx f_i+1\n")); // post-loop load stays ordinary
    try std.testing.expect(std.mem.indexOf(u8, result, "    sta f_i\n    stx f_i+1\nwhile_1_top:\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, result, "f_i:\n    .word 0\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, result, "high=0\n    lda f_i\n    cmp f_count\n") != null);
    const observed_x = prefix ++ "    stx f_copy+1\n" ++ body ++ suffix;
    const live = (try rewrite(a, parsed.program, observed_x)) orelse return error.ExpectedByteInduction;
    defer a.free(live);
    try std.testing.expect(std.mem.indexOf(u8, live, "high=0\n    ldx #0\n    lda f_i\n") != null);
}

test "byte bound induction rejects writes entries and noncanonical bounds" {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    for ([_][2][]const u8{
        .{ "    lda #0\n", "    lda #1\n" },
        .{ "    cpx #0\n", "    cpx f_count\n" },
        .{ "    sta f_copy\n", "    sta f_copy\n    inc f_i+1\n" },
        .{ "    sta f_copy\n", "    sta f_i\n" },
        .{ "    sta f_copy\n", "    sta f_copy,x\n" },
        .{ "    lda #1\n", "    lda #2\n" },
        .{ "    sta f_copy\n", "    sed\n    sta f_copy\n" },
        .{ "    sta f_copy\n", "    txs\n    sta f_copy\n" },
        .{ "    sta f_copy\n", "    ldx f_count\n    lda f_copy,x\n    sta f_copy\n" },
    }) |edit| {
        const input = try std.mem.replaceOwned(u8, a, prefix ++ body ++ suffix, edit[0], edit[1]);
        defer a.free(input);
        const result = try rewrite(a, parsed.program, input);
        defer if (result) |text| a.free(text);
        try std.testing.expect(result == null);
    }
    for ([_][]const u8{ "outside:\n    jmp while_1_top\n", "outside:\n    jsr while_1_body\n    rts\n" }) |extra| {
        const input = try std.mem.concat(a, u8, &.{ prefix, body, suffix, extra });
        defer a.free(input);
        const result = try rewrite(a, parsed.program, input);
        defer if (result) |text| a.free(text);
        try std.testing.expect(result == null);
    }
}

test "byte bound induction follows closed callees and tolerates changing byte bounds" {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, source ++ "\nfn leaf() void {}");
    defer parsed.deinit(a);
    const leaf = "; zeropage_section_begin owner=function:leaf kind=code\nleaf:\n    lda #5\n    sta f_copy\n    rts\n; zeropage_section_end owner=function:leaf kind=code\n";
    const input = prefix ++ "    jsr leaf\n    dec f_count\n" ++ suffix ++ leaf;
    const result = (try rewrite(a, parsed.program, input)) orelse return error.ExpectedByteInduction;
    defer a.free(result);
    try std.testing.expect(std.mem.indexOf(u8, result, "    inc f_i\n    clv\n") != null);
    const foreign = try parser.parseSource(a, source);
    defer foreign.deinit(a);
    try std.testing.expect((try rewrite(a, foreign.program, input)) == null);
    for ([_][2][]const u8{
        .{ "    sta f_copy\n", "    sta f_i+1\n" },
        .{ "    lda #5\n", "    plp\n    lda #5\n" },
        .{ "    rts\n; zeropage_section_end owner=function:leaf", "    nop\n; zeropage_section_end owner=function:leaf" },
        .{ "    lda #5\n", "    jsr leaf\n    lda #5\n" },
    }) |edit| {
        const changed = try std.mem.replaceOwned(u8, a, input, edit[0], edit[1]);
        defer a.free(changed);
        const actual = try rewrite(a, parsed.program, changed);
        defer if (actual) |text| a.free(text);
        try std.testing.expect(actual == null);
    }
}

test "byte bound induction retains static roots and accepts unused reservation" {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, "fn f(count: u8) callconv(.static) u16 { var i: u16 = 0; while (i < count) { i += 1; } return i; } export fn main() void { _ = f(7); }");
    defer parsed.deinit(a);
    const result = (try rewrite(a, parsed.program, prefix ++ body ++ suffix)) orelse return error.ExpectedByteInduction;
    defer a.free(result);
    try std.testing.expect(std.mem.indexOf(u8, result, "\nf:\n") != null);
    var program = parsed.program;
    program.zeropage_options.stack = .{ .base = 0xc800, .size = 256 };
    const reserved = (try rewrite(a, program, prefix ++ body ++ suffix)) orelse return error.ExpectedByteInduction;
    defer a.free(reserved);
    var policies = [_]ast.FunctionFramePolicy{.{ .name = "f", .frame = .stack }};
    program.zeropage_options.abi.functions = &policies;
    try std.testing.expect((try rewrite(a, program, prefix ++ body ++ suffix)) == null);
}

test "byte bound induction composes nested counters and keeps break continue targets" {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const original = prefix ++ body ++ suffix;
    const first = std.mem.indexOf(u8, original, "    ldx #0\n").?;
    const end = std.mem.indexOf(u8, original, "while_1_done:\n").? + "while_1_done:\n".len;
    const inner_index = try std.mem.replaceOwned(u8, a, original[first..end], "f_i", "f_j");
    defer a.free(inner_index);
    const inner_loop = try std.mem.replaceOwned(u8, a, inner_index, "while_1", "while_3");
    defer a.free(inner_loop);
    const inner = try std.mem.replaceOwned(u8, a, inner_loop, "cmp_word_2", "cmp_word_4");
    defer a.free(inner);
    const nested = try std.mem.concat(a, u8, &.{ prefix, inner, body, suffix });
    defer a.free(nested);
    const input = try std.mem.replaceOwned(u8, a, nested, "f_copy:\n", "f_j:\n    .word 0\nf_copy:\n");
    defer a.free(input);
    const result = (try rewrite(a, parsed.program, input)) orelse return error.ExpectedByteInduction;
    defer a.free(result);
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, result, "; zeropage_byte_bound counter="));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, result, "    clv\n"));
    const exits = prefix ++ "    bcc while_1_top\n    bcs while_1_done\n" ++ body ++ suffix;
    const changed = (try rewrite(a, parsed.program, exits)) orelse return error.ExpectedByteInduction;
    defer a.free(changed);
    try std.testing.expect(std.mem.indexOf(u8, changed, "    bcc while_1_top\n    bcs while_1_done\n") != null);
    const table_code = prefix ++ "    ldx f_count\n    lda f_table,x\n" ++ body ++ suffix;
    const table = try std.mem.replaceOwned(u8, a, table_code, "f_copy:\n", "f_table:\n    .byte 0" ++ (",0" ** 255) ++ "\nf_copy:\n");
    defer a.free(table);
    const table_result = (try rewrite(a, parsed.program, table)) orelse return error.ExpectedByteInduction;
    defer a.free(table_result);
}
