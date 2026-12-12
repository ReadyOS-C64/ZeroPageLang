const std = @import("std");
const ast = @import("../../ast.zig");

const image = @import("unreachable_code.zig");
const layout = @import("branch_layout.zig");
const machine = @import("instruction.zig");
const storage = @import("storage_model.zig");
const reachability = @import("reachability.zig");

const Edit = struct { save: usize, restore: usize };

fn trim(line: []const u8) []const u8 {
    return std.mem.trim(u8, line, " \t\r");
}

fn same(line: []const u8, expected: []const u8) bool {
    return std.mem.eql(u8, trim(line), expected);
}

fn byteLiteral(operand: machine.Operand) bool {
    return operand == .immediate and (machine.integer(operand.immediate) orelse return false) <= 255;
}

pub fn ordinaryByte(operand: machine.Operand, lines: []const []const u8, model: storage.Model, managed: bool) bool {
    return byteLiteral(operand) or (operand == .direct and
        (model.ordinaryStorage(lines, operand.direct, 1, managed) or
            (managed and storage.claimedScratch(lines, operand.direct))));
}

fn restoreOffset(tail: []const []const u8, lines: []const []const u8, model: storage.Model, managed: bool) ?usize {
    if (tail.len < 3) return null;
    const load = machine.Instruction.parse(tail[1]) orelse return null;
    if (load.op == .ldx and byteLiteral(load.operand) and same(tail[2], "pla")) return 2;
    if (tail.len < 5 or !same(tail[3], "tax") or !same(tail[4], "pla")) return null;
    if (!same(tail[1], "txa") and !(load.op == .lda and ordinaryByte(load.operand, lines, model, managed))) return null;
    const operation = machine.Instruction.parse(tail[2]) orelse return null;
    const valid = switch (operation.op) {
        .adc, .sbc, .@"and", .ora, .eor => ordinaryByte(operation.operand, lines, model, managed),
        .asl, .lsr, .rol, .ror => same(tail[2], @tagName(operation.op)),
        else => false,
    };
    return if (valid) 4 else null;
}

pub fn yOverwrittenBeforeRead(lines: []const []const u8) bool {
    for (lines) |raw| {
        const line = trim(raw);
        if (line.len == 0) continue;
        if (std.mem.startsWith(u8, line, "; zeropage_section_")) return false;
        if (line[0] == ';') continue;
        const inst = machine.Instruction.parse(line) orelse return false;
        const effects = inst.effects();
        if (effects.barrier or effects.reads & machine.y != 0) return false;
        if (effects.writes & machine.y != 0) return true;
    }
    return false;
}

const Function = struct {
    first: usize,
    end: usize,
    scope: usize,
    root: bool,
    no_y_consumer: bool = false,
    return_y_dead: bool = false,
    alternate_entry: bool = false,
};
const Call = struct { target: usize, caller: usize, killed_locally: bool };

fn terminates(text: []const u8) bool {
    const inst = machine.Instruction.parse(text) orelse return false;
    return same(text, "rts") or (inst.op == .jmp and inst.operand == .direct and inst.operand.direct.offset == 0);
}

fn functionAtScope(functions: []const Function, scope: usize) ?usize {
    for (functions, 0..) |function, index| if (function.scope == scope) return index;
    return null;
}

// This deliberately stronger-than-necessary property needs no loop range or
// path assumption: no instruction anywhere consumes Y, and every called body
// has the same property. Recursive effect cycles and unknown calls decline.
fn noYConsumer(graph: layout.Analysis, functions: []const Function, function: Function) bool {
    if (function.end <= function.first + 1 or !terminates(graph.nodes.items[function.end - 1].text)) return false;
    for (graph.nodes.items[function.first..function.end]) |node| {
        if (layout.label(node.text) != null) continue;
        const inst = machine.Instruction.parse(node.text) orelse return false;
        if (same(node.text, "rts")) continue;
        if (inst.op == .jsr or inst.op == .jmp or layout.conditional(inst.op)) {
            if (inst.operand != .direct or inst.operand.direct.offset != 0) return false;
            const target = graph.target(inst.operand.direct.name) orelse return false;
            if (inst.op == .jsr) {
                const callee = functionAtScope(functions, graph.nodes.items[target].scope) orelse return false;
                if (functions[callee].first != target or !functions[callee].no_y_consumer) return false;
            } else if (target < function.first or target >= function.end) return false;
            continue;
        }
        const effects = inst.effects();
        if (effects.barrier or effects.reads & machine.y != 0) return false;
        if (effects.writes & machine.sp != 0 and inst.op != .pha and inst.op != .pla) return false;
    }
    return true;
}

fn privateReturnScopes(a: std.mem.Allocator, graph: layout.Analysis, program: ast.Program) ![]usize {
    var functions: std.ArrayList(Function) = .empty;
    defer functions.deinit(a);
    for (program.functions) |function| {
        const entry = graph.target(function.name) orelse continue;
        const head = graph.nodes.items[entry];
        if (head.zone != .code or head.scope == 0 or head.index == 0 or
            !same(storage.sectionOwner(trim(graph.raw.items[head.index - 1]), "code") orelse continue, function.name)) continue;
        var end = entry + 1;
        while (end < graph.nodes.items.len and graph.nodes.items[end].scope == head.scope) : (end += 1) {}
        // Labels or raw bytes before the section can alias its first PC.
        // A predecessor in code must terminate rather than fall through.
        const alternate = entry == 0 or (graph.nodes.items[entry - 1].zone != .data and !terminates(graph.nodes.items[entry - 1].text));
        try functions.append(a, .{ .first = entry, .end = end, .scope = head.scope, .root = reachability.rootReason(program, function) != null, .alternate_entry = alternate });
    }
    var changed = true;
    while (changed) {
        changed = false;
        for (functions.items) |*function| {
            if (!function.no_y_consumer and noYConsumer(graph, functions.items, function.*)) {
                function.no_y_consumer = true;
                changed = true;
            }
        }
    }
    var calls: std.ArrayList(Call) = .empty;
    defer calls.deinit(a);
    for (graph.nodes.items) |node| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        if (inst.op != .jsr and inst.op != .jmp and !layout.conditional(inst.op)) continue;
        if (inst.operand != .direct or inst.operand.direct.offset != 0) continue; // global control proof still applies
        const target = graph.target(inst.operand.direct.name) orelse continue;
        const callee = functionAtScope(functions.items, graph.nodes.items[target].scope) orelse continue;
        if (node.scope == functions.items[callee].scope and inst.op != .jsr) continue;
        const caller = functionAtScope(functions.items, node.scope);
        if (node.zone != .code or inst.op != .jsr or target != functions.items[callee].first or caller == null) {
            functions.items[callee].alternate_entry = true;
            continue;
        }
        try calls.append(a, .{ .target = callee, .caller = caller.?, .killed_locally = yOverwrittenBeforeRead(graph.raw.items[node.index + 1 ..]) });
    }
    changed = true;
    while (changed) {
        changed = false;
        for (functions.items, 0..) |*function, index| {
            if (function.root or function.return_y_dead or function.alternate_entry) continue;
            var seen = false;
            var safe = true;
            for (calls.items) |call| {
                if (call.target != index) continue;
                seen = true;
                const caller = functions.items[call.caller];
                if (!call.killed_locally and !(caller.no_y_consumer and caller.return_y_dead)) safe = false;
            }
            if (seen and safe) {
                function.return_y_dead = true;
                changed = true;
            }
        }
    }
    var scopes: std.ArrayList(usize) = .empty;
    errdefer scopes.deinit(a);
    for (functions.items) |function| {
        if (function.no_y_consumer and function.return_y_dead) try scopes.append(a, function.scope);
    }
    return scopes.toOwnedSlice(a);
}

/// TAY changes N/Z where PHA does not. The first high-byte load
/// or transfer overwrites those flags before any read, while TYA
/// supplies the same A and N/Z as PLA at the end of the bridge.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.stack != null or
        options.memory.placements.len != 0 or options.abi.default_frame != .static or
        std.mem.indexOf(u8, assembly, "    pha\n") == null or
        std.mem.indexOf(u8, assembly, "zeropage_test6502_expect_stack_") != null) return null;
    for (options.abi.functions) |policy| {
        if (policy.frame != .static) return null;
    }
    for (program.functions) |function| {
        if (function.exported and !same(function.name, "main")) return null;
    }
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    const lines = graph.raw.items;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, lines);
    var edits: std.ArrayList(Edit) = .empty;
    defer edits.deinit(a);
    var private_scopes: ?[]usize = null;
    defer if (private_scopes) |scopes| a.free(scopes);
    for (graph.nodes.items) |node| {
        if (node.zone != .code or !same(node.text, "pha")) continue;
        const offset = restoreOffset(lines[node.index..], lines, model, options.zero_page.declared) orelse continue;
        const restore = node.index + offset;
        if (!yOverwrittenBeforeRead(lines[restore + 1 ..])) {
            if (private_scopes == null) private_scopes = try privateReturnScopes(a, graph, program);
            if (std.mem.indexOfScalar(usize, private_scopes.?, node.scope) == null) continue;
        }
        try edits.append(a, .{ .save = node.index, .restore = restore });
    }
    if (edits.items.len == 0 or !try image.permitsPrivateStackRewrite(a, graph, program)) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    const w = &out.writer;
    var copied: usize = 0;
    for (edits.items) |edit| {
        for (lines[copied..edit.save]) |line| try w.print("{s}\n", .{line});
        try w.writeAll("    tay\n");
        for (lines[edit.save + 1 .. edit.restore]) |line| try w.print("{s}\n", .{line});
        try w.writeAll("    tya\n");
        copied = edit.restore + 1;
    }
    for (lines[copied..], copied..) |line, index| {
        try w.writeAll(line);
        if (index + 1 < lines.len) try w.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const test_allocator = std.testing.allocator;
const test_header = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n";
const test_tail = "    rts\n; zeropage_section_end owner=function:main kind=code\n" ++
    "; zeropage_section_begin owner=function:main kind=static_frame\nmain_word:\n    .word 0\n" ++
    "; zeropage_section_end owner=function:main kind=static_frame\n";
const test_add = "    pha\n    txa\n    adc main_word+1\n    tax\n    pla\n";
const test_shift = "    pha\n    lda main_word+1\n    rol\n    tax\n    pla\n";
const test_immediate = "    pha\n    ldx #0\n    pla\n";

test "word Y bridge preserves word ALU and shift packets until Y is written" {
    const parsed = try parser.parseSource(test_allocator, "export fn main() void {}");
    defer parsed.deinit(test_allocator);
    const text = test_header ++ test_add ++ test_shift ++ test_immediate ++ "    ldy #0\n" ++ test_tail;
    const output = (try rewrite(test_allocator, parsed.program, text)) orelse return error.ExpectedYBridge;
    defer test_allocator.free(output);
    const expected = test_header ++
        "    tay\n    txa\n    adc main_word+1\n    tax\n    tya\n" ++
        "    tay\n    lda main_word+1\n    rol\n    tax\n    tya\n" ++
        "    tay\n    ldx #0\n    tya\n    ldy #0\n" ++ test_tail;
    try std.testing.expectEqualStrings(expected, output);
}

test "word Y bridge rejects live Y, alternate entries and stack-page operands" {
    const parsed = try parser.parseSource(test_allocator, "export fn main() void {}");
    defer parsed.deinit(test_allocator);
    for ([_][]const u8{
        test_add ++ "    sta main_word,y\n    ldy #0\n",
        test_add ++ "    tya\n    ldy #0\n",
        test_add ++ "    lda $01ff\n    ldy #0\n",
        test_add ++ "    ldy #0\n    lda @w $24,x\n",
        test_add ++ "    ldy #0\n    lda $24,y\n",
        test_add ++ "    bcc skip\n    ldy #0\nskip:\n",
        test_add ++ "    jsr helper\n    ldy #0\n",
        "    pha\nalternate:\n    txa\n    adc main_word+1\n    tax\n    pla\n    ldy #0\n",
        "    pha\n    lda $01ff\n    rol\n    tax\n    pla\n    ldy #0\n",
    }) |body| {
        const text = try std.mem.concat(test_allocator, u8, &.{ test_header, body, test_tail });
        defer test_allocator.free(text);
        try std.testing.expect((try rewrite(test_allocator, parsed.program, text)) == null);
    }
    const observed = try parser.parseSource(test_allocator,
        \\const test6502 = @import("test6502");
        \\export fn main() void { test6502.expectMemU8(1, 0x1ff, 0); }
    );
    defer observed.deinit(test_allocator);
    try std.testing.expect((try rewrite(test_allocator, observed.program, test_header ++ test_add ++ "    ldy #0\n" ++ test_tail)) == null);
}

test "word Y bridge accepts compiler scratch only with an allocation claim" {
    const parsed = try parser.parseSource(test_allocator, "pub const zeropage_options = .{ .zero_page = .{ .profile = .kernal, .allocation = .scratch } };\n" ++
        "export fn main() void {}");
    defer parsed.deinit(test_allocator);
    const text = test_header ++ "    pha\n    txa\n    sbc zeropage_math_tmp+1\n    tax\n    pla\n    tay\n    lda $24,x\n" ++ test_tail ++
        "zeropage_math_tmp = address($24)\n";
    const claim = "; zeropage_zp_claim label=zeropage_math_tmp addr=36 size=2 kind=scratch benefit=2\n";
    const output = (try rewrite(test_allocator, parsed.program, text ++ claim)) orelse return error.ExpectedYBridge;
    defer test_allocator.free(output);
    try std.testing.expect(std.mem.indexOf(u8, output, "    tay\n    txa\n    sbc zeropage_math_tmp+1\n    tax\n    tya\n") != null);
    try std.testing.expect((try rewrite(test_allocator, parsed.program, text)) == null);
}

const return_source =
    "fn leaf() u16 { return 3; }\n" ++
    "fn outer() u16 { return leaf(); }\n" ++
    "export fn main() callconv(.static) void { _ = outer(); }";
const return_caller =
    "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n" ++
    "    jsr outer\n    ldy #9\n    rts\n; zeropage_section_end owner=function:main kind=code\n";
const return_outer =
    "; zeropage_section_begin owner=function:outer kind=code\nouter:\n" ++
    "again:\n    jsr leaf\n    bcc again\n    rts\n; zeropage_section_end owner=function:outer kind=code\n";
const return_leaf =
    "; zeropage_section_begin owner=function:leaf kind=code\nleaf:\n    ldx #0\n    lda #3\n" ++
    "    pha\n    txa\n    adc #0\n    tax\n    pla\n    rts\n; zeropage_section_end owner=function:leaf kind=code\n";

test "word Y bridge follows unobserved private returns through a caller loop" {
    const parsed = try parser.parseSource(test_allocator, return_source);
    defer parsed.deinit(test_allocator);
    const result = (try rewrite(test_allocator, parsed.program, return_caller ++ return_outer ++ return_leaf)) orelse
        return error.ExpectedPrivateReturnBridge;
    defer test_allocator.free(result);
    const expected = try std.mem.replaceOwned(u8, test_allocator, return_leaf, "    pha\n    txa\n    adc #0\n    tax\n    pla\n", "    tay\n    txa\n    adc #0\n    tax\n    tya\n");
    defer test_allocator.free(expected);
    const all = try std.mem.concat(test_allocator, u8, &.{ return_caller, return_outer, expected });
    defer test_allocator.free(all);
    try std.testing.expectEqualStrings(all, result);
}

test "word Y bridge private returns retain root and observer boundaries" {
    const parsed = try parser.parseSource(test_allocator, return_source);
    defer parsed.deinit(test_allocator);
    for ([_][2][]const u8{
        .{ "    ldy #9\n", "" },
        .{ "    ldy #9\n", "    tya\n    ldy #9\n" },
        .{ "again:\n", "again:\n    tya\n" },
        .{ "    jsr leaf\n", "    jmp leaf\n" },
        .{ "    jsr leaf\n", "    jsr leaf_inside\n" },
        .{ "    ldy #9\n", "    ldy #9\n    lda $01ff\n" },
        .{ "    ldy #9\n", "    ldy #9\n    lda #<leaf\n" },
    }) |edit| {
        var input = try std.mem.replaceOwned(u8, test_allocator, return_caller ++ return_outer ++ return_leaf, edit[0], edit[1]);
        defer test_allocator.free(input);
        // Define the alternate call target in the leaf's actual scope.
        if (std.mem.indexOf(u8, edit[1], "jsr leaf_inside") != null) {
            const labeled = try std.mem.replaceOwned(u8, test_allocator, input, "    lda #3\n", "leaf_inside:\n    lda #3\n");
            test_allocator.free(input);
            input = labeled;
        }
        try std.testing.expect((try rewrite(test_allocator, parsed.program, input)) == null);
    }
    const root = try parser.parseSource(test_allocator, "fn leaf() callconv(.static) u16 { return 3; }\nfn outer() u16 { return leaf(); }\nexport fn main() void { _ = outer(); }");
    defer root.deinit(test_allocator);
    try std.testing.expect((try rewrite(test_allocator, root.program, return_caller ++ return_outer ++ return_leaf)) == null);
}

test "word Y bridge static policies keep local kills and reject other frame policies" {
    const parsed = try parser.parseSource(test_allocator, "export fn main() callconv(.static) void {}");
    defer parsed.deinit(test_allocator);
    const input = test_header ++ test_add ++ "    ldy #0\n" ++ test_tail;
    const result = (try rewrite(test_allocator, parsed.program, input)) orelse return error.ExpectedYBridge;
    defer test_allocator.free(result);
    var program = parsed.program;
    var policies = [_]ast.FunctionFramePolicy{.{ .name = "main", .frame = .stack }};
    program.zeropage_options.abi.functions = &policies;
    try std.testing.expect((try rewrite(test_allocator, program, input)) == null);
    policies[0].frame = .auto;
    try std.testing.expect((try rewrite(test_allocator, program, input)) == null);
    program.zeropage_options.abi.functions = parsed.program.zeropage_options.abi.functions;
    program.zeropage_options.stack = .{ .base = 0xc800, .size = 256 };
    try std.testing.expect((try rewrite(test_allocator, program, input)) == null);
}

test "word Y bridge checks every caller and declines recursive effect cycles" {
    const parsed = try parser.parseSource(test_allocator, return_source ++ "\nfn watch() u16 { return leaf(); }");
    defer parsed.deinit(test_allocator);
    const watch = "; zeropage_section_begin owner=function:watch kind=code\nwatch:\n    jsr leaf\n    tya\n    rts\n; zeropage_section_end owner=function:watch kind=code\n";
    const two_callers = try std.mem.concat(test_allocator, u8, &.{ return_caller, return_outer, return_leaf, watch });
    defer test_allocator.free(two_callers);
    try std.testing.expect((try rewrite(test_allocator, parsed.program, two_callers)) == null);
    const recursive = try std.mem.replaceOwned(u8, test_allocator, return_caller ++ return_outer ++ return_leaf, "    lda #3\n", "    jsr outer\n    lda #3\n");
    defer test_allocator.free(recursive);
    try std.testing.expect((try rewrite(test_allocator, parsed.program, recursive)) == null);
}

test "word Y bridge private returns reject unsectioned aliases and implicit fallthrough" {
    const parsed = try parser.parseSource(test_allocator, return_source);
    defer parsed.deinit(test_allocator);
    for ([_][2][]const u8{
        .{ "; zeropage_section_begin owner=function:leaf", "alias:\n; zeropage_section_begin owner=function:leaf" },
        .{ "    bcc again\n    rts\n", "    bcc again\n" },
    }) |edit| {
        const input = try std.mem.replaceOwned(u8, test_allocator, return_caller ++ return_outer ++ return_leaf, edit[0], edit[1]);
        defer test_allocator.free(input);
        const result = try rewrite(test_allocator, parsed.program, input);
        defer if (result) |text| test_allocator.free(text);
        try std.testing.expect(result == null);
    }
}
