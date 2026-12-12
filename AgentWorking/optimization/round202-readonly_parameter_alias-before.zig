const std = @import("std");
const ast = @import("../../ast.zig");
const frames = @import("frame_layout.zig");
const layout = @import("branch_layout.zig");
const machine = @import("instruction.zig");
const storage = @import("storage_model.zig");
const image = @import("unreachable_code.zig");
const roots = @import("reachability.zig");
const calls = @import("call_argument_proof.zig");

fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}

// This first gate admits arithmetic leaves with ordered scalar const bindings.
// No call, pointer, mutable binding or control statement can hide a side effect.
fn pure(expr: ast.Expr, function: ast.Function, preceding: usize) bool {
    return switch (expr) {
        .value => |value| switch (value) {
            .int => true,
            .ident => |name| blk: {
                for (function.params) |param| if (same(param.name, name)) break :blk true;
                for (function.body[0..preceding]) |stmt| if (stmt == .var_decl and same(stmt.var_decl.name, name)) break :blk true;
                break :blk false;
            },
            else => false,
        },
        .add, .sub, .mul, .bit_and, .bit_or, .bit_xor, .shl, .shr => |binary| pure(binary.lhs.*, function, preceding) and pure(binary.rhs.*, function, preceding),
        .bit_not => |inner| pure(inner.*, function, preceding),
        else => false,
    };
}
fn eligible(program: ast.Program, function: ast.Function) bool {
    if (roots.rootReason(program, function) != null or function.return_type != .u16 or function.body.len == 0) return false;
    for (function.params) |param| if (param.ty != .u16 and param.ty != .u8) return false;
    for (function.body, 0..) |stmt, index| switch (stmt) {
        .var_decl => |decl| {
            if (decl.mutable or (decl.ty != null and decl.ty.? != .u16 and decl.ty.? != .u8) or !pure(decl.init, function, index)) return false;
        },
        .return_expr => |expr| if (index + 1 != function.body.len or !pure(expr, function, index)) return false,
        else => return false,
    };
    return function.body[function.body.len - 1] == .return_expr;
}

const Span = struct { caller: []const u8, begin: usize, end: usize };
fn inlineSpan(lines: []const []const u8, name: []const u8) ?Span {
    var owner: ?[]const u8 = null;
    var result: ?Span = null;
    var active = false;
    for (lines, 0..) |raw, index| {
        const line = trim(raw);
        if (storage.sectionOwner(line, "code")) |caller| owner = caller;
        if (std.mem.startsWith(u8, line, "; zeropage_section_end ")) {
            if (active) return null;
            owner = null;
        }
        const begin = "; zeropage_inline_begin function=";
        const end = "; zeropage_inline_end function=";
        if (std.mem.startsWith(u8, line, begin) and same(line[begin.len..], name)) {
            if (result != null or owner == null or same(owner.?, name)) return null;
            result = .{ .caller = owner.?, .begin = index, .end = 0 };
            active = true;
        }
        if (std.mem.startsWith(u8, line, end) and same(line[end.len..], name)) {
            if (!active) return null;
            result.?.end = index;
            active = false;
        }
        // The inline site must be the only remaining use of this function.
        if (line.len != 0 and line[0] != ';' and layout.tokenPresent(line, name)) return null;
    }
    return if (!active) result else null;
}
fn ownedWord(model: storage.Model, owner: []const u8, label: []const u8) ?storage.Location {
    const location = model.resolveObject(.{ .name = label }, 2) orelse return null;
    const frame = model.frames.items[location.frame];
    return if (same(frame.owner, owner) and frame.lower >= 0x200 and frame.upper <= 0xa000) location else null;
}
fn allocation(graph: layout.Analysis, model: storage.Model, label: []const u8, location: storage.Location) ?usize {
    const node = graph.target(label) orelse return null;
    const index = graph.nodes.items[node].index;
    if (index + 1 >= graph.raw.items.len or !same(trim(graph.raw.items[index + 1]), ".word 0")) return null;
    var end = model.frames.items[location.frame].bytes;
    var labels = model.labels.iterator();
    while (labels.next()) |other| {
        const alias = other.value_ptr.*;
        if (alias.frame != location.frame or same(other.key_ptr.*, label)) continue;
        if (alias.offset >= location.offset and alias.offset < location.offset + 2) return null;
        if (alias.offset > location.offset) end = @min(end, alias.offset);
    }
    return if (end == location.offset + 2) index else null;
}
fn outsideFrame(model: storage.Model, target: storage.Location, first: u32, end: u32) bool {
    const frame = model.frames.items[target.frame];
    return end <= frame.lower or first >= frame.upper;
}
fn fixedZeroPage(lines: []const []const u8, ref: machine.Symbol) ?u32 {
    if (!std.mem.startsWith(u8, ref.name, "zeropage_")) return null;
    var value: ?u32 = null;
    for (lines) |raw| {
        const line = trim(raw);
        const split = std.mem.indexOf(u8, line, " = ") orelse continue;
        if (!same(line[0..split], ref.name)) continue;
        if (value != null) return null;
        value = machine.integer(line[split + 3 ..]) orelse return null;
    }
    const address = @as(i64, value orelse return null) + ref.offset;
    return if (address >= 2 and address < 256) @intCast(address) else null;
}
fn numericIndexed(line: []const u8) ?u32 {
    const split = std.mem.indexOfAny(u8, line, " \t") orelse return null;
    var operand = trim(line[split..]);
    if (std.mem.startsWith(u8, operand, "@w ")) operand = trim(operand[3..]);
    const comma = std.mem.indexOfScalar(u8, operand, ',') orelse return null;
    const reg = trim(operand[comma + 1 ..]);
    if (!same(reg, "x") and !same(reg, "y")) return null;
    return machine.integer(trim(operand[0..comma]));
}

const Candidate = struct {
    caller: []const u8,
    owner: []const u8,
    binding: []const u8,
    formal: []const u8,
    actual: []const u8,
    stores: usize,
    definition: usize,
    span: Span,
    equality_mask: u2,
};

const SnapshotSource = struct { name: []const u8, equality_mask: u2 };

// Earlier forwarding can keep a freshly published word in A/X instead of
// reloading it. Both complete adjacent recipes establish exactly the bytes
// consumed by the following formal STA/STX, without changing registers/flags.
fn snapshotSource(lines: []const []const u8, stores: usize) ?SnapshotSource {
    if (stores < 2) return null;
    // Word masks retain low A on the hardware stack while computing high X.
    // Bind the complete original packet; do not delete or reconstruct a push,
    // pop, flag producer or the (possibly distinct) logical high byte.
    if (stores >= 7 and same(trim(lines[stores - 1]), "pla") and
        same(trim(lines[stores - 2]), "tax") and same(trim(lines[stores - 4]), "txa") and
        same(trim(lines[stores - 5]), "pha"))
    {
        const mask = machine.Instruction.parse(trim(lines[stores - 3])) orelse return null;
        const low = machine.Instruction.parse(trim(lines[stores - 6])) orelse return null;
        if (mask.op == .@"and" and mask.operand == .immediate and
            (machine.integer(mask.operand.immediate) orelse return null) <= 255 and
            low.op == .lda and low.operand == .direct and low.operand.direct.offset == 0 and
            calls.exact(trim(lines[stores - 7]), .ldx, low.operand.direct.name, 1))
            return .{ .name = low.operand.direct.name, .equality_mask = 1 };
    }
    const previous = machine.Instruction.parse(trim(lines[stores - 1])) orelse return null;
    if (previous.operand != .direct) return null;
    const reference = previous.operand.direct;
    if (previous.op == .lda and reference.offset == 0) {
        if (calls.exact(trim(lines[stores - 2]), .ldx, reference.name, 1))
            return .{ .name = reference.name, .equality_mask = 3 };
        // Only the low caller byte is equal here. The complete formal A/X
        // snapshot still exists logically; X can differ from the caller high
        // byte. A global read-footprint proof must rule out every high read.
        const high = machine.Instruction.parse(trim(lines[stores - 2])) orelse return null;
        if (high.op == .ldx and high.operand == .immediate and
            (machine.integer(high.operand.immediate) orelse return null) <= 255)
            return .{ .name = reference.name, .equality_mask = 1 };
    }
    if (previous.op == .stx and reference.offset == 1 and
        calls.exact(trim(lines[stores - 2]), .sta, reference.name, 0)) return .{ .name = reference.name, .equality_mask = 3 };
    return null;
}

fn verify(graph: layout.Analysis, model: storage.Model, span: Span, formal: []const u8, target: storage.Location, definition: usize, stores: usize, actual: SnapshotSource, source: storage.Location) bool {
    const lines = graph.raw.items;
    const snapshot = snapshotSource(lines, stores) orelse return false;
    if (stores < 2 or stores + 1 >= span.begin or !model.disjoint(source, 2, target, 2) or
        !same(snapshot.name, actual.name) or snapshot.equality_mask != actual.equality_mask or
        !calls.exact(trim(lines[stores]), .sta, formal, 0) or !calls.exact(trim(lines[stores + 1]), .stx, formal, 1)) return false;
    var reads: usize = 0;
    // Every formal reference, including numeric/symbolic aliases and address
    // expressions, is accounted for globally before deleting its allocation.
    for (lines, 0..) |raw, index| {
        const line = trim(raw);
        if (line.len == 0 or line[0] == ';' or index == definition) continue;
        const inst = machine.Instruction.parse(line);
        const token = layout.tokenPresent(line, formal);
        if (inst == null) {
            if (token) return false;
            continue;
        }
        const op = inst.?;
        const effects = op.effects();
        if (effects.memory == .none or effects.memory == .stack or op.op == .jsr or op.op == .jmp or layout.conditional(op.op)) {
            if (token) return false;
            continue;
        }
        switch (op.operand) {
            .direct => |ref| {
                if (model.resolve(ref, 1)) |location| {
                    if (!model.disjoint(location, 1, target, 2)) {
                        if (!same(ref.name, formal) or ref.offset < 0 or ref.offset > 1) return false;
                        if (index != stores and index != stores + 1) {
                            if (index <= span.begin or index >= span.end or effects.memory != .read) return false;
                            if (ref.offset == 1 and actual.equality_mask & 2 == 0) return false;
                            reads += 1;
                        }
                    } else if (token) return false;
                } else if (storage.claimedAddress(lines, ref.name, "scratch")) |claim| {
                    const address = @as(i64, claim.address) + ref.offset;
                    if (address < 2 or address >= 256 or !outsideFrame(model, target, @intCast(address), @intCast(address + 1))) return false;
                } else if (fixedZeroPage(lines, ref)) |address| {
                    if (!outsideFrame(model, target, address, address + 1)) return false;
                } else return false;
            },
            .address => |address| if (!outsideFrame(model, target, address, @as(u32, address) + 1)) return false,
            .indexed => |indexed| {
                // Full 8-bit index range, including a possible wrong-page read.
                // Numeric bases cannot wrap; symbolic arrays need all 256 bytes.
                if (machine.integer(indexed.base.name)) |base| {
                    const first = @as(i64, base) + indexed.base.offset;
                    if (first < 0 or first + 256 > 65536 or !outsideFrame(model, target, @intCast(first & 0xff00), @intCast(first + 256))) return false;
                } else if (model.resolve(indexed.base, 256)) |location| {
                    if (!model.disjoint(location, 256, target, 2)) return false;
                } else return false;
            },
            .unknown => {
                const base = numericIndexed(line) orelse return false;
                if (base +| 256 > 65536 or !outsideFrame(model, target, base & 0xff00, base + 256)) return false;
            },
            // General indirect aliases need a separate bound proof.
            else => return false,
        }
    }
    if (reads == 0) return false;
    // Keep the validated source loads/publication and all raw producers. The
    // certified read bytes equal the corresponding caller bytes. The full
    // formal A/X value remains a source snapshot even in the low-only mode.
    // Stability begins here, after both publication bytes exist; no control
    // entry, call or later write may invalidate it through the last body read.
    var stack_depth: usize = 0;
    for (lines[stores..span.end], stores..) |raw, index| {
        const line = trim(raw);
        if (line.len == 0 or line[0] == ';') continue;
        const inst = machine.Instruction.parse(line) orelse return false;
        // All original hardware operations remain. Their addresses are below
        // $0200, disjoint from both complete ordinary-RAM words. Bound a
        // relative LIFO window: never consume an earlier caller temporary or
        // leave a new temporary live beyond the final inlined read.
        if (same(line, "pha")) {
            if (stack_depth == 255) return false;
            stack_depth += 1;
            continue;
        }
        if (same(line, "pla")) {
            if (stack_depth == 0) return false;
            stack_depth -= 1;
            continue;
        }
        const effect = inst.effects();
        if (effect.barrier or effect.memory == .stack or (effect.reads | effect.writes) & machine.sp != 0) return false;
        if (inst.operand == .none) continue;
        if (inst.operand == .immediate) {
            if ((machine.integer(inst.operand.immediate) orelse return false) > 255) return false;
            continue;
        }
        if (inst.operand != .direct) return false;
        const ref = inst.operand.direct;
        if (model.resolve(ref, 1)) |location| {
            if (effect.memory == .write or effect.memory == .read_write) {
                if (!model.disjoint(source, 2, location, 1)) return false;
                if (!model.disjoint(target, 2, location, 1) and index != stores and index != stores + 1) return false;
            }
        } else if (!storage.claimedScratch(lines, ref)) return false;
    }
    return stack_depth == 0;
}

/// Coalesce readonly ordinary-RAM word parameters of uniquely inlined private
/// arithmetic leaves. Static roots retain their complete ABI. Stack and managed
/// parameter reallocation are deliberately outside this proof.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.stack != null or options.memory.placements.len != 0 or
        options.abi.default_frame != .static or std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    for (options.abi.functions) |policy| if (policy.frame != .static) return null;
    for (program.functions) |function| if (function.exported and !same(function.name, "main")) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const temp = arena.allocator();
    var candidates: std.ArrayList(Candidate) = .empty;
    for (program.functions) |function| {
        if (!eligible(program, function)) continue;
        const span = inlineSpan(graph.raw.items, function.name) orelse continue;
        const caller = program.findFunction(span.caller) orelse continue;
        var plan = frames.planFunction(a, program, caller, .static) catch |err| switch (err) {
            error.OutOfMemory => return err,
            else => continue,
        };
        defer plan.deinit(a);
        for (function.params) |param| {
            if (param.ty != .u16) continue;
            const formal = try std.fmt.allocPrint(temp, "{s}_{s}", .{ function.name, param.name });
            const target = ownedWord(model, function.name, formal) orelse continue;
            const definition = allocation(graph, model, formal, target) orelse continue;
            for (graph.raw.items[0..span.begin], 0..) |line, stores| {
                if (!calls.exact(trim(line), .sta, formal, 0) or stores < 2) continue;
                const actual = snapshotSource(graph.raw.items, stores) orelse continue;
                const source = ownedWord(model, span.caller, actual.name) orelse continue;
                var typed = false;
                for (plan.slots) |slot| {
                    if ((slot.kind == .local or slot.kind == .param) and slot.ty == .u16 and slot.size == 2) {
                        const label = try std.fmt.allocPrint(temp, "{s}_{s}", .{ span.caller, slot.name });
                        if (same(label, actual.name)) typed = true;
                    }
                }
                if (!typed or allocation(graph, model, actual.name, source) == null or !verify(graph, model, span, formal, target, definition, stores, actual, source)) continue;
                try candidates.append(temp, .{ .caller = span.caller, .owner = function.name, .binding = param.name, .formal = formal, .actual = actual.name, .stores = stores, .definition = definition, .span = span, .equality_mask = actual.equality_mask });
            }
        }
    }
    if (candidates.items.len == 0 or !try image.permitsPrivateStackRewrite(a, graph, program)) return null;
    // Independent candidates cannot borrow an allocation deleted by this batch.
    for (candidates.items, 0..) |candidate, i| for (candidates.items[0..i]) |other| {
        if (same(candidate.formal, other.formal) or same(candidate.actual, other.formal) or same(other.actual, candidate.formal)) return null;
    };
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    for (graph.raw.items, 0..) |raw, index| {
        var replacement: ?[]const u8 = null;
        for (candidates.items) |candidate| {
            if (index == candidate.definition) {
                const kind = if (candidate.equality_mask == 3) "alias" else "byte_alias";
                const mask = if (candidate.equality_mask == 3) "" else " read_mask=1";
                replacement = try std.fmt.allocPrint(temp, "    ; zeropage_readonly_parameter_{s} caller={s} owner={s} binding={s} label={s} actual={s} width=2{s}\n    ; zeropage_elided_static_parameter owner={s} binding={s} label={s} width=2", .{ kind, candidate.caller, candidate.owner, candidate.binding, candidate.formal, candidate.actual, mask, candidate.owner, candidate.binding, candidate.formal });
            } else if (index == candidate.definition + 1) {
                replacement = "    ; zeropage_elided_static_allocation";
            } else if (index == candidate.stores or index == candidate.stores + 1) {
                replacement = try std.fmt.allocPrint(temp, "    ; zeropage_private_parameter_store caller={s} owner={s} binding={s} label={s} byte={d} register={s}", .{ candidate.caller, candidate.owner, candidate.binding, candidate.formal, index - candidate.stores, if (index == candidate.stores) "a" else "x" });
            } else if (index > candidate.span.begin and index < candidate.span.end) {
                const inst = machine.Instruction.parse(trim(raw)) orelse continue;
                if (inst.operand == .direct and same(inst.operand.direct.name, candidate.formal)) {
                    replacement = try std.fmt.allocPrint(temp, "    {s} {s}{s}", .{ @tagName(inst.op), candidate.actual, if (inst.operand.direct.offset == 0) "" else "+1" });
                }
            }
        }
        try out.writer.writeAll(replacement orelse raw);
        if (index + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const test_allocator = std.testing.allocator;
const test_source = "fn leaf(state:u16,input:u16)u16{const adjusted:u16=input+0x8100;return state+adjusted;}fn run(seed:u16)u16{var state:u16=seed;state=leaf(state,3);return state;}fn benchmark()callconv(.static)void{_=run(5);}export fn main()void{benchmark();}";
const head = "* = $2000\n; zeropage_section_begin owner=function:run kind=code\nrun:\n    ldx run_state+1\n    lda run_state\n    sta leaf_state\n    stx leaf_state+1\n";
const body = "; zeropage_inline_begin function=leaf\n    clc\n    adc leaf_state\n    tay\n    txa\n    adc leaf_state+1\n    tax\n    tya\n; zeropage_inline_end function=leaf\n";
const test_tail = "    sta run_state\n    stx run_state+1\n    rts\n; zeropage_section_end owner=function:run kind=code\n; zeropage_section_begin owner=function:run kind=static_frame\nrun_state:\n    .word 0\n; zeropage_section_end owner=function:run kind=static_frame\n; zeropage_section_begin owner=function:leaf kind=static_frame\nleaf_state:\n    .word 0\n; zeropage_section_end owner=function:leaf kind=static_frame\n";
fn check(source_text: []const u8, text: []const u8, expect_change: bool) !void {
    const parsed = try parser.parseSource(test_allocator, source_text);
    defer parsed.deinit(test_allocator);
    const rewritten = try rewrite(test_allocator, parsed.program, text);
    defer if (rewritten) |value| test_allocator.free(value);
    try std.testing.expectEqual(expect_change, rewritten != null);
    if (rewritten) |value| {
        try std.testing.expect(std.mem.indexOf(u8, value, "    ldx run_state+1\n    lda run_state\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, value, "    sta leaf_state\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, value, "    adc leaf_state") == null);
        try std.testing.expect(std.mem.indexOf(u8, value, "    adc run_state\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, value, "    adc run_state+1\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, value, "leaf_state:\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, value, "zeropage_readonly_parameter_alias") != null);
        try std.testing.expect(std.mem.indexOf(u8, value, "    sta run_state\n    stx run_state+1\n    rts") != null);
        try std.testing.expect((try rewrite(test_allocator, parsed.program, value)) == null);
    }
}
test "readonly inline word uses stable typed caller storage beside static ABI root" {
    try check(test_source, head ++ "    lda #3\n    ldx #0\n" ++ body ++ test_tail, true);
}
test "readonly alias rejects writes and control between snapshot and final read" {
    for ([_][]const u8{
        "    inc run_state\n",   "    inc run_state+1\n",  "    sta run_state\n", "    sta run_state-1+1\n",
        "    sta leaf_state\n",  "    stx leaf_state+1\n", "    sta $2000\n",     "    sta (ptr),y\n",
        "    sta run_state,x\n", "    jsr helper\n",       "    pla\n    pha\n",  "    php\n    plp\n",
        "    sed\n",             "interior:\n",            "    bne run\n",
    }) |intervening| {
        const text = try std.mem.concat(test_allocator, u8, &.{ head, intervening, body, test_tail });
        defer test_allocator.free(text);
        try check(test_source, text, false);
        const within = try std.mem.concat(test_allocator, u8, &.{ head, "; zeropage_inline_begin function=leaf\n", intervening, "    adc leaf_state\n    adc leaf_state+1\n; zeropage_inline_end function=leaf\n", test_tail });
        defer test_allocator.free(within);
        try check(test_source, within, false);
    }
}
test "readonly alias rejects formal address escapes aliases and other sites" {
    for ([_][]const u8{
        "    lda leaf_state\n", "    lda leaf_state+1\n", "    lda #<leaf_state\n",                                                       "escape = leaf_state\n", "    .word leaf_state\n",
        "    lda (ptr),y\n",    "    sta table,x\n",      "; zeropage_inline_begin function=leaf\n; zeropage_inline_end function=leaf\n",
    }) |extra| {
        const text = try std.mem.concat(test_allocator, u8, &.{ head, body, test_tail, extra });
        defer test_allocator.free(text);
        try check(test_source, text, false);
    }
}
test "readonly alias retains configured and exported helper interfaces" {
    const parsed = try parser.parseSource(test_allocator, test_source);
    defer parsed.deinit(test_allocator);
    var functions = try test_allocator.dupe(ast.Function, parsed.program.functions);
    defer test_allocator.free(functions);
    var program = parsed.program;
    program.functions = functions;
    functions[0].exported = true;
    try std.testing.expect((try rewrite(test_allocator, program, head ++ body ++ test_tail)) == null);
    functions[0].exported = false;
    var policies = [_]ast.FunctionFramePolicy{.{ .name = "leaf", .frame = .static }};
    program.zeropage_options.abi.functions = &policies;
    try std.testing.expect((try rewrite(test_allocator, program, head ++ body ++ test_tail)) == null);
}
test "readonly alias rejects mutable source and hardware or image observers" {
    for ([_][]const u8{
        "fn leaf(state:u16,input:u16)u16{var adjusted:u16=input;adjusted+=state;return adjusted;}fn run(seed:u16)u16{var state:u16=seed;return leaf(state,3);}export fn main()void{_=run(5);}",
        "fn leaf(state:u16,input:u16)u16{return state+input;}fn run(seed:u16)u16{var state:u16=seed;return leaf(state,3);}export fn main()void{const p:*volatile u8=@ptrFromInt(0x100);_=p.*;_=run(5);}",
        "fn leaf(state:u16,input:u16)u16{return state+input;}fn run(seed:u16)u16{var state:u16=seed;return leaf(state,3);}export fn main()void{const p:*volatile u8=@ptrFromInt(0x2000);_=p.*;_=run(5);}",
    }) |input| try check(input, head ++ body ++ test_tail, false);
}
test "readonly alias rejects source and destination allocation aliases" {
    for ([_][]const u8{ "run_state:\n", "leaf_state:\n" }) |label| {
        const text = try std.mem.replaceOwned(u8, test_allocator, head ++ body ++ test_tail, label, if (same(label, "run_state:\n")) "run_state:\nrun_alias:\n" else "leaf_state:\nleaf_alias:\n");
        defer test_allocator.free(text);
        try check(test_source, text, false);
    }
}
test "readonly alias accounts for full numeric indexed ranges and fixed zero page" {
    for ([_][]const u8{
        "    lda $c102,y\n",          "    sta $c100\n", "    lda $c102,x\n", "    lda @w $c102,y\n",
        "    sta zeropage_ptr_tmp\n",
    }) |extra| {
        const text = try std.mem.concat(test_allocator, u8, &.{ head, body, test_tail, "zeropage_ptr_tmp = $fb\n", extra });
        defer test_allocator.free(text);
        try check(test_source, text, true);
    }
    for ([_][]const u8{ "    lda $2000,x\n", "    sta $1f80,y\n", "    lda $ff80,x\n", "    lda @b $c102,y\n", "    lda (zeropage_ptr_tmp),y\n" }) |extra| {
        const text = try std.mem.concat(test_allocator, u8, &.{ head, body, test_tail, extra });
        defer test_allocator.free(text);
        try check(test_source, text, false);
    }
}
test "readonly alias retains stack and module placement domains" {
    const parsed = try parser.parseSource(test_allocator, test_source);
    defer parsed.deinit(test_allocator);
    var program = parsed.program;
    program.zeropage_options.abi.default_frame = .stack;
    try std.testing.expect((try rewrite(test_allocator, program, head ++ body ++ test_tail)) == null);
    program = parsed.program;
    program.zeropage_options.stack = .{ .base = 0xc800, .size = 256 };
    try std.testing.expect((try rewrite(test_allocator, program, head ++ body ++ test_tail)) == null);
}
test "readonly alias preserves balanced hardware temporaries in later arguments and body" {
    for ([_][]const u8{
        "    pha\n    pla\n",
        "    pha\n    lda #3\n    pha\n    lda #0\n    pla\n    pla\n",
    }) |temporary| {
        const input = try std.mem.concat(test_allocator, u8, &.{ head, temporary, body, test_tail });
        defer test_allocator.free(input);
        try check(test_source, input, true);
        const inner = try std.mem.replaceOwned(u8, test_allocator, head ++ body ++ test_tail, "    adc leaf_state\n", "    adc leaf_state\n    pha\n    lda #3\n    pha\n    pla\n    pla\n");
        defer test_allocator.free(inner);
        try check(test_source, inner, true);
        const parsed = try parser.parseSource(test_allocator, test_source);
        defer parsed.deinit(test_allocator);
        const result = (try rewrite(test_allocator, parsed.program, input)).?;
        defer test_allocator.free(result);
        try std.testing.expect(std.mem.indexOf(u8, result, temporary) != null);
    }
}
test "readonly alias rejects stack underflow leaks SP and flag-stack observers" {
    for ([_][]const u8{
        "    pla\n",          "    pha\n",             "    pla\n    pha\n",            "    pha\n    pla\n    pla\n",
        "    tsx\n",          "    txs\n",             "    pha\n    tsx\n    pla\n",   "    php\n    plp\n",
        "    pha\n    plp\n", "    pha #1\n    pla\n", "    pha\ninterior:\n    pla\n", "    pha\n    jsr helper\n    pla\n",
    }) |temporary| {
        const input = try std.mem.concat(test_allocator, u8, &.{ head, temporary, body, test_tail });
        defer test_allocator.free(input);
        try check(test_source, input, false);
    }
}
test "readonly alias bounds hardware temporary window without wrapping a full page" {
    var text: std.Io.Writer.Allocating = .init(test_allocator);
    defer text.deinit();
    try text.writer.writeAll(head);
    for (0..256) |_| try text.writer.writeAll("    pha\n");
    for (0..256) |_| try text.writer.writeAll("    pla\n");
    try text.writer.writeAll(body ++ test_tail);
    try check(test_source, text.written(), false);
}
test "readonly alias keeps a complete forwarded caller publication" {
    const prefix = "* = $2000\n; zeropage_section_begin owner=function:run kind=code\nrun:\n    lda #17\n    ldx #129\n    sta run_state\n    stx run_state+1\n    sta leaf_state\n    stx leaf_state+1\n";
    for ([_][]const u8{ "", "    pha\n    lda #3\n    pla\n" }) |argument| {
        const text = try std.mem.concat(test_allocator, u8, &.{ prefix, argument, body, test_tail });
        defer test_allocator.free(text);
        const parsed = try parser.parseSource(test_allocator, test_source);
        defer parsed.deinit(test_allocator);
        const result = (try rewrite(test_allocator, parsed.program, text)) orelse return error.ExpectedPublicationAlias;
        defer test_allocator.free(result);
        try std.testing.expect(std.mem.indexOf(u8, result, "    lda #17\n    ldx #129\n    sta run_state\n    stx run_state+1\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, result, "    sta leaf_state\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, result, "    adc run_state\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, result, "    adc run_state+1\n") != null);
        try std.testing.expect((try rewrite(test_allocator, parsed.program, result)) == null);
    }
}
test "readonly forwarded snapshots reject partial mismatched or interleaved publication" {
    const prefix = "* = $2000\n; zeropage_section_begin owner=function:run kind=code\nrun:\n";
    for ([_][]const u8{
        "    sta run_state\n    sty run_state+1\n",
        "    sta run_state\n    stx run_state\n",
        "    sta run_state+1\n    stx run_state\n",
        "    sta run_state\n    stx run_state+2\n",
        "    sta run_state\n    stx leaf_state+1\n",
        "    sta run_state\n    tax\n    stx run_state+1\n",
        "    sta run_state\n    jsr helper\n    stx run_state+1\n",
        "    sta run_state\nentry:\n    stx run_state+1\n",
        "    sta run_state\n    stx run_state+1\n    inx\n",
        "    sta run_state\n    stx run_state+1\nentry:\n",
        "    sta leaf_state\n    stx leaf_state+1\n",
    }) |publication| {
        const text = try std.mem.concat(test_allocator, u8, &.{ prefix, publication, "    sta leaf_state\n    stx leaf_state+1\n", body, test_tail });
        defer test_allocator.free(text);
        try check(test_source, text, false);
    }
}
test "readonly forwarded snapshots retain mutation and stack barriers after publication" {
    const prefix = "* = $2000\n; zeropage_section_begin owner=function:run kind=code\nrun:\n    sta run_state\n    stx run_state+1\n    sta leaf_state\n    stx leaf_state+1\n";
    for ([_][]const u8{ "    inc run_state\n", "    inc run_state+1\n", "    sta run_state\n", "    stx run_state+1\n", "    jsr helper\n", "entry:\n", "    php\n    plp\n", "    pla\n" }) |clobber| {
        const text = try std.mem.concat(test_allocator, u8, &.{ prefix, clobber, body, test_tail });
        defer test_allocator.free(text);
        try check(test_source, text, false);
    }
}

const low_head = "* = $2000\n; zeropage_section_begin owner=function:run kind=code\nrun:\n    ldx #129\n    lda run_state\n    sta leaf_state\n    stx leaf_state+1\n";
const low_body = "; zeropage_inline_begin function=leaf\n    lda leaf_state\n    clc\n    adc #5\n    tay\n    txa\n    adc #3\n    tax\n    tya\n; zeropage_inline_end function=leaf\n";
fn checkLow(text: []const u8, expected: bool) !void {
    const parsed = try parser.parseSource(test_allocator, test_source);
    defer parsed.deinit(test_allocator);
    const result = try rewrite(test_allocator, parsed.program, text);
    defer if (result) |value| test_allocator.free(value);
    try std.testing.expectEqual(expected, result != null);
    if (result) |value| {
        try std.testing.expect(std.mem.indexOf(u8, value, "; zeropage_readonly_parameter_byte_alias caller=run owner=leaf binding=state label=leaf_state actual=run_state width=2 read_mask=1") != null);
        try std.testing.expect(std.mem.indexOf(u8, value, "    ; zeropage_private_parameter_store caller=run owner=leaf binding=state label=leaf_state byte=1 register=x") != null);
        try std.testing.expect(std.mem.indexOf(u8, value, "    lda run_state\n    clc\n    adc #5\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, value, "    sta leaf_state\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, value, "leaf_state:\n") == null);
        // Every raw producer and source/hardware operation remains. Only
        // certified reads, the formal stores and exact data may change.
        try std.testing.expect(std.mem.indexOf(u8, value, "    txa\n    adc #3\n    tax\n    tya\n") != null);
        try std.testing.expect((try rewrite(test_allocator, parsed.program, value)) == null);
    }
}
test "readonly low byte aliases preserve a complete distinct high snapshot" {
    for ([_][]const u8{ "#0", "#129", "#$ff" }) |high| {
        const prefix = try std.mem.replaceOwned(u8, test_allocator, low_head, "#129", high);
        defer test_allocator.free(prefix);
        const text = try std.mem.concat(test_allocator, u8, &.{ prefix, "    pha\n    lda #17\n    pla\n", low_body, test_tail });
        defer test_allocator.free(text);
        try checkLow(text, true);
    }
}
test "readonly low byte requires the entire formal read footprint to be low" {
    for ([_][]const u8{ "    lda leaf_state+1\n", "    adc leaf_state+1\n", "    ldx leaf_state+1\n", "    inc leaf_state\n", "    sta leaf_state+1\n", "entry:\n" }) |read| {
        const text = try std.mem.concat(test_allocator, u8, &.{ low_head, "; zeropage_inline_begin function=leaf\n", read, "    lda leaf_state\n; zeropage_inline_end function=leaf\n", test_tail });
        defer test_allocator.free(text);
        try checkLow(text, false);
    }
    try checkLow(low_head ++ body ++ test_tail, false);
}
test "readonly low byte rejects incomplete producers snapshots and later source mutations" {
    for ([_][]const u8{ "    ldx #256\n    lda run_state\n", "    ldx #<run_state\n    lda run_state\n", "    ldy #0\n    lda run_state\n", "    ldx #0\n    lda run_state+1\n", "    ldx #0\n    lda run_state\n    inx\n", "    ldx #0\nentry:\n    lda run_state\n" }) |producer| {
        const text = try std.mem.concat(test_allocator, u8, &.{ "* = $2000\n; zeropage_section_begin owner=function:run kind=code\nrun:\n", producer, "    sta leaf_state\n    stx leaf_state+1\n", low_body, test_tail });
        defer test_allocator.free(text);
        try checkLow(text, false);
    }
    for ([_][]const u8{ "    inc run_state\n", "    inc run_state+1\n", "    php\n    plp\n", "    jsr helper\n" }) |mutation| {
        const text = try std.mem.concat(test_allocator, u8, &.{ low_head, mutation, low_body, test_tail });
        defer test_allocator.free(text);
        try checkLow(text, false);
    }
    for ([_][]const u8{ "    stx leaf_state+1\n", "    sta leaf_state\n" }) |store| {
        const text = try std.mem.replaceOwned(u8, test_allocator, low_head ++ low_body ++ test_tail, store, "");
        defer test_allocator.free(text);
        try checkLow(text, false);
    }
}
test "readonly low byte retains source privacy types and exact allocation boundaries" {
    const parsed = try parser.parseSource(test_allocator, test_source);
    defer parsed.deinit(test_allocator);
    var functions = try test_allocator.dupe(ast.Function, parsed.program.functions);
    defer test_allocator.free(functions);
    var program = parsed.program;
    program.functions = functions;
    functions[0].exported = true;
    try std.testing.expect((try rewrite(test_allocator, program, low_head ++ low_body ++ test_tail)) == null);
    functions[0].exported = false;
    var policies = [_]ast.FunctionFramePolicy{.{ .name = "leaf", .frame = .static }};
    program.zeropage_options.abi.functions = &policies;
    try std.testing.expect((try rewrite(test_allocator, program, low_head ++ low_body ++ test_tail)) == null);
    for ([_][]const u8{ "run_state:\n", "leaf_state:\n" }) |label| {
        const text = try std.mem.replaceOwned(u8, test_allocator, low_head ++ low_body ++ test_tail, label, if (same(label, "run_state:\n")) "run_state:\nrun_alias:\n" else "leaf_state:\nleaf_alias:\n");
        defer test_allocator.free(text);
        try checkLow(text, false);
    }
}

test "readonly low byte proves a retained word mask hardware packet" {
    const begin = "* = $2000\n; zeropage_section_begin owner=function:run kind=code\nrun:\n";
    const packet = "    ldx run_state+1\n    lda run_state\n    pha\n    txa\n    and #0\n    tax\n    pla\n";
    const stores = "    sta leaf_state\n    stx leaf_state+1\n";
    for ([_][]const u8{ "#0", "#129", "#$ff" }) |mask| {
        const producer = try std.mem.replaceOwned(u8, test_allocator, packet, "#0", mask);
        defer test_allocator.free(producer);
        const text = try std.mem.concat(test_allocator, u8, &.{ begin, producer, stores, low_body, test_tail });
        defer test_allocator.free(text);
        try checkLow(text, true);
        const parsed = try parser.parseSource(test_allocator, test_source);
        defer parsed.deinit(test_allocator);
        const output = (try rewrite(test_allocator, parsed.program, text)).?;
        defer test_allocator.free(output);
        try std.testing.expect(std.mem.indexOf(u8, output, producer) != null);
    }
    for ([_][2][]const u8{ .{ "pha\n", "php\n" }, .{ "pla\n", "plp\n" }, .{ "tax\n", "tay\n" }, .{ "txa\n", "tya\n" }, .{ "#0", "#256" }, .{ "#0", "#<run_state" }, .{ "    txa\n", "interior:\n    txa\n" } }) |edit| {
        const producer = try std.mem.replaceOwned(u8, test_allocator, packet, edit[0], edit[1]);
        defer test_allocator.free(producer);
        const text = try std.mem.concat(test_allocator, u8, &.{ begin, producer, stores, low_body, test_tail });
        defer test_allocator.free(text);
        try checkLow(text, false);
    }
    try checkLow(begin ++ packet ++ stores ++ body ++ test_tail, false);
}
