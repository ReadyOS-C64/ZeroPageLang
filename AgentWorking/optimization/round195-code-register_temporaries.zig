const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const cfg = @import("cfg_dead_values.zig");
const image = @import("unreachable_code.zig");
const private = @import("private_stack_memory.zig");
const frames = @import("frame_layout.zig");
const word_y = @import("word_y_bridge.zig");

fn trim(line: []const u8) []const u8 {
    return std.mem.trim(u8, line, " \t\r");
}
fn same(line: []const u8, text: []const u8) bool {
    return std.mem.eql(u8, trim(line), text);
}
const Function = struct { name: []const u8, first: usize, scope: usize, root: bool, other_entry: bool, dead: bool = false };
const Call = struct { caller: usize, target: usize, line: usize };
fn inScope(functions: []const Function, scope: usize) ?usize {
    for (functions, 0..) |f, i| if (f.scope == scope) return i;
    return null;
}
fn terminates(line: []const u8) bool {
    const inst = machine.Instruction.parse(trim(line)) orelse return false;
    return inst.op == .rts or inst.op == .jmp;
}

// Return liveness is a least fixed point over ALL actual callers. An explicit
// frame policy is still a retention/ABI root; here it grants no exemption from
// caller proofs and does not make a caller-clobbered Y a source return value.
fn deadReturnScopes(a: std.mem.Allocator, graph: layout.Analysis, program: ast.Program, query: *cfg.OutputQuery) ![]usize {
    var functions: std.ArrayList(Function) = .empty;
    defer functions.deinit(a);
    for (program.functions) |function| {
        const first = graph.target(function.name) orelse continue;
        const node = graph.nodes.items[first];
        if (node.zone != .code or node.scope == 0 or node.index == 0 or
            !same(storage.sectionOwner(trim(graph.raw.items[node.index - 1]), "code") orelse continue, function.name)) continue;
        const other_entry = first == 0 or (graph.nodes.items[first - 1].zone != .data and !terminates(graph.nodes.items[first - 1].text));
        try functions.append(a, .{ .name = function.name, .first = first, .scope = node.scope, .root = function.exported or same(function.name, "main"), .other_entry = other_entry });
    }
    var calls: std.ArrayList(Call) = .empty;
    defer calls.deinit(a);
    for (graph.nodes.items) |node| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (inst.op != .jsr and inst.op != .jmp and !layout.conditional(inst.op)) continue;
        if (inst.operand != .direct or inst.operand.direct.offset != 0) continue;
        const target = graph.target(inst.operand.direct.name) orelse continue;
        const callee = inScope(functions.items, graph.nodes.items[target].scope) orelse continue;
        if (node.scope == functions.items[callee].scope and inst.op != .jsr) continue;
        const caller = inScope(functions.items, node.scope);
        if (node.zone != .code or inst.op != .jsr or target != functions.items[callee].first or caller == null) {
            functions.items[callee].other_entry = true;
            continue;
        }
        try calls.append(a, .{ .caller = caller.?, .target = callee, .line = node.index });
    }
    var changed = true;
    while (changed) {
        changed = false;
        for (functions.items, 0..) |*f, i| {
            if (f.root or f.other_entry or f.dead) continue;
            var seen = false;
            var safe = true;
            for (calls.items) |call| {
                if (call.target != i) continue;
                seen = true;
                query.setDeadAtReturn(if (functions.items[call.caller].dead) machine.y else 0);
                if (!try query.deadAfterLine(call.line, machine.y)) {
                    safe = false;
                    break;
                }
            }
            if (seen and safe) {
                f.dead = true;
                changed = true;
            }
        }
    }
    var result: std.ArrayList(usize) = .empty;
    errdefer result.deinit(a);
    for (functions.items) |f| if (f.dead) try result.append(a, f.scope);
    query.setDeadAtReturn(0);
    return result.toOwnedSlice(a);
}

pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "    pha\n") == null) return null;
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or
        std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    for (program.functions) |f| if (f.exported and !same(f.name, "main")) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    const lines = graph.raw.items;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, lines);
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    defer query.deinit();
    query.allowUnreadCycles();
    var return_scopes: ?[]usize = null;
    defer if (return_scopes) |scopes| a.free(scopes);
    var pairs: std.ArrayList(usize) = .empty;
    defer pairs.deinit(a);
    var consumed: usize = 0;
    for (graph.nodes.items) |node| {
        const start = node.index;
        if (node.zone != .code or start < consumed or start + 4 >= lines.len or
            !same(lines[start], "pha") or
            !same(lines[start + 3], "tax") or !same(lines[start + 4], "pla")) continue;
        const first = machine.Instruction.parse(trim(lines[start + 1])) orelse continue;
        if (!same(lines[start + 1], "txa") and
            !(first.op == .lda and word_y.ordinaryByte(first.operand, lines, model, options.zero_page.declared))) continue;
        const inst = machine.Instruction.parse(trim(lines[start + 2])) orelse continue;
        switch (inst.op) {
            .adc, .sbc, .@"and", .ora, .eor => if (!word_y.ordinaryByte(inst.operand, lines, model, options.zero_page.declared)) continue,
            .asl, .lsr, .rol, .ror => if (inst.operand != .none) continue,
            else => continue,
        }
        query.setDeadAtReturn(0);
        if (!try query.deadAfterLine(start + 4, machine.y)) {
            if (return_scopes == null) return_scopes = try deadReturnScopes(a, graph, program, &query);
            if (std.mem.indexOfScalar(usize, return_scopes.?, node.scope) == null) continue;
            query.setDeadAtReturn(machine.y);
            if (!try query.deadAfterLine(start + 4, machine.y)) continue;
        }
        try pairs.append(a, start);
        consumed = start + 5;
    }
    if (pairs.items.len == 0) return null;
    var stack = options.abi.default_frame != .static;
    for (program.functions) |function| if (frames.effectivePolicy(program, function.name) != .static) {
        stack = true;
    };
    if (stack) {
        if ((try private.prove(a, program, lines)) == null or
            !try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    } else if (!try image.permitsPrivateStackRewrite(a, graph, program)) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    var from: usize = 0;
    for (pairs.items) |start| {
        for (lines[from..start]) |line| try out.writer.print("{s}\n", .{line});
        try out.writer.print("    tay\n{s}\n{s}\n{s}\n    tya\n", .{ lines[start + 1], lines[start + 2], lines[start + 3] });
        from = start + 5;
    }
    for (lines[from..], from..) |line, i| {
        try out.writer.writeAll(line);
        if (i + 1 < lines.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const source = "fn leaf(v:u16)u16{return v;}fn wrapper(v:u16)callconv(.static)u16{return leaf(v);}export fn main()void{_=wrapper(7);}";
const head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr wrapper\n    ldy #9\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:wrapper kind=code\nwrapper:\n    jsr leaf\n    rts\n; zeropage_section_end owner=function:wrapper kind=code\n; zeropage_section_begin owner=function:leaf kind=code\nleaf:\n";
const tail = "    rts\n; zeropage_section_end owner=function:leaf kind=code\n; zeropage_section_begin owner=function:leaf kind=static_frame\nleaf_v:\n    .word 0\n; zeropage_section_end owner=function:leaf kind=static_frame\n";
const packet = "    pha\n    txa\n    adc leaf_v+1\n    tax\n    pla\n";
const loan = "    tay\n    txa\n    adc leaf_v+1\n    tax\n    tya\n";
test "register temporaries follow all callers through explicit static frame policy" {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const result = (try rewrite(ta, parsed.program, head ++ packet ++ tail)) orelse return error.ExpectedRegisterTemporary;
    defer ta.free(result);
    try std.testing.expectEqualStrings(head ++ loan ++ tail, result);
}
test "register temporaries loan Y for ordinary high-byte loads and rotates" {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const input = head ++ "    pha\n    lda leaf_v+1\n    rol\n    tax\n    pla\n" ++ tail;
    const result = (try rewrite(ta, parsed.program, input)) orelse return error.ExpectedLoadedHighLoan;
    defer ta.free(result);
    try std.testing.expectEqualStrings(head ++ "    tay\n    lda leaf_v+1\n    rol\n    tax\n    tya\n" ++ tail, result);
}
test "register temporaries retain every physical and virtual Y consumer and alternate entry" {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    for ([_][2][]const u8{
        .{ "    ldy #9\n", "    tya\n    ldy #9\n" },
        .{ "    ldy #9\n", "" },
        .{ "    jsr leaf\n", "    jmp leaf\n" },
        .{ "    jsr leaf\n", "    jsr inside\n" },
        .{ "    adc leaf_v+1\n", "    adc leaf_v,y\n" },
        .{ "    tax\n", "inside:\n    tax\n" },
        .{ "    tax\n", "    ; zeropage_private_local_store owner=leaf binding=v label=leaf_v byte=1 register=y\n    tax\n" },
        .{ "    jsr leaf\n", "    jsr leaf\n    ; zeropage_private_local_store owner=wrapper binding=v label=wrapper_v byte=1 register=y\n" },
    }) |edit| {
        const input = try std.mem.replaceOwned(u8, ta, head ++ packet ++ tail, edit[0], edit[1]);
        defer ta.free(input);
        try std.testing.expect((try rewrite(ta, parsed.program, input)) == null);
    }
}
test "register temporaries keep Y live through joins loops and multiple callers" {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    for ([_][]const u8{
        "    bcc end\n    ldy #9\nend:\n",
        "loop:\n    bcc loop\n    sty leaf_v\n    ldy #9\n",
        "    ldy #9\n    jsr leaf\n    sty leaf_v\n",
    }) |after| {
        const input = try std.mem.replaceOwned(u8, ta, head ++ packet ++ tail, "    ldy #9\n", after);
        defer ta.free(input);
        try std.testing.expect((try rewrite(ta, parsed.program, input)) == null);
    }
}
test "register temporaries traverse unread cycles but retain a source use on an exit" {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const input = try std.mem.replaceOwned(u8, ta, head ++ packet ++ tail, "    ldy #9\n", "loop:\n    bcc loop\n    ldy #9\n");
    defer ta.free(input);
    const result = (try rewrite(ta, parsed.program, input)) orelse return error.ExpectedUnreadCycleLoan;
    defer ta.free(result);
    try std.testing.expect(std.mem.indexOf(u8, result, loan) != null);
}
test "register temporaries retain hardware public module placement and image observers" {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const input = head ++ packet ++ tail;
    const functions = try ta.dupe(ast.Function, parsed.program.functions);
    defer ta.free(functions);
    var program = parsed.program;
    program.functions = functions;
    functions[0].exported = true;
    try std.testing.expect((try rewrite(ta, program, input)) == null);
    program = parsed.program;
    program.zeropage_module = .{ .id = "test", .abi = 1 };
    try std.testing.expect((try rewrite(ta, program, input)) == null);
    program = parsed.program;
    var placements = [_]ast.MemoryPlacement{.{ .name = "cold", .region_name = "window", .functions = &.{"leaf"} }};
    program.zeropage_options.memory.placements = &placements;
    try std.testing.expect((try rewrite(ta, program, input)) == null);
    for ([_][]const u8{ "0x100", "0x2000" }) |address| {
        const text = try std.fmt.allocPrint(ta, "fn leaf(v:u16)u16{{return v;}}fn wrapper(v:u16)callconv(.static)u16{{return leaf(v);}}export fn main()void{{const p:*volatile u8=@ptrFromInt({s});_=p.*;_=wrapper(7);}}", .{address});
        defer ta.free(text);
        const observed = try parser.parseSource(ta, text);
        defer observed.deinit(ta);
        try std.testing.expect((try rewrite(ta, observed.program, input)) == null);
    }
    try std.testing.expect((try rewrite(ta, parsed.program, head ++ "; inline asm\n" ++ packet ++ tail)) == null);
}
