const std = @import("std");
const ast = @import("../../ast.zig");
const cfg = @import("cfg_dead_values.zig");
const layout = @import("branch_layout.zig");
const machine = @import("instruction.zig");
const storage = @import("storage_model.zig");
const frames = @import("frame_layout.zig");
const roots = @import("reachability.zig");
const closed = @import("readonly_parameter_alias.zig");
const purity = @import("scalar_purity.zig");
const loops = @import("loop_invariants.zig");
const pointers = @import("stack_pointer_proof.zig");
const image = @import("unreachable_code.zig");
const locals = @import("private_local_stores.zig");

fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, trim(a), b);
}
fn literal(line: []const u8) ?u8 {
    const inst = machine.Instruction.parse(trim(line)) orelse return null;
    if (inst.op != .lda or inst.operand != .immediate) return null;
    return std.math.cast(u8, machine.integer(inst.operand.immediate) orelse return null);
}
fn typedByte(f: ast.Function, slot: frames.FrameSlot) bool {
    if (slot.kind != .local or slot.ty != .u8 or slot.size != 1) return false;
    for (f.body) |stmt| if (stmt == .var_decl and same(stmt.var_decl.name, slot.name)) {
        return stmt.var_decl.ty != null and stmt.var_decl.ty.? == .u8;
    };
    return false;
}
fn ordinary(model: storage.Model, ref: machine.Symbol) bool {
    const loc = model.resolve(ref, 1) orelse return false;
    const frame = model.frames.items[loc.frame];
    return frame.valid and frame.ordinary_ram and frame.lower >= 0x200 and frame.upper <= 0xa000;
}
fn outsideFrame(model: storage.Model, loc: storage.Location, bound: pointers.PointerBounds) bool {
    if (bound != .known) return false;
    const frame = model.frames.items[loc.frame];
    return bound.known.maximum < frame.lower or bound.known.minimum >= frame.upper;
}

/// Keep complete private selected bytes in actual X. Only closed, source-pure
/// inline owners qualify. Whole references/allocation/numerical aliases and
/// actual A/X consumers are independent proofs; all real returns remain live.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.stack != null or options.memory.placements.len != 0 or options.abi.default_frame != .static or std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    for (program.functions) |f| if (frames.effectivePolicy(program, f.name) != .static or (f.exported and !same(f.name, "main"))) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete or !try image.permitsPrivateStackRewrite(a, graph, program)) return null;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    var effects = try purity.Analysis.init(a, program);
    defer effects.deinit();
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    defer query.deinit();
    query.allowUnreadCycles();
    var functions = try loops.collectFunctions(a, graph.raw.items);
    defer functions.deinit(a);
    const certificate = (try pointers.proveStatic(a, graph, &model, functions.items)) orelse return null;
    defer certificate.deinit(a);
    const lines = graph.raw.items;
    const replacement = try a.alloc(?[]u8, lines.len);
    @memset(replacement, null);
    defer {
        for (replacement) |s| if (s) |text| a.free(text);
        a.free(replacement);
    }
    var changed = false;
    for (program.functions) |f| {
        if (roots.rootReason(program, f) != null or !try effects.isPure(f.name)) continue;
        const span = (try closed.closedSpan(a, program, lines, f.name)) orelse continue;
        var frame_plan = frames.planFunction(a, program, f, .static) catch |err| switch (err) {
            error.OutOfMemory => return err,
            else => continue,
        };
        defer frame_plan.deinit(a);
        for (frame_plan.slots) |slot| candidate: {
            if (!typedByte(f, slot)) continue;
            const label = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, slot.name });
            defer a.free(label);
            const loc = model.resolveObject(.{ .name = label }, 1) orelse continue;
            if (!same(model.frames.items[loc.frame].owner, f.name) or !ordinary(model, .{ .name = label })) continue;
            const allocation = closed.allocation(graph, model, label, loc, 1) orelse continue;
            var stores: std.ArrayList(usize) = .empty;
            defer stores.deinit(a);
            var consumer: ?usize = null;
            for (lines, 0..) |raw, index| {
                const text = trim(raw);
                if (index == allocation or index == allocation + 1) continue;
                if (text.len == 0) continue;
                if (text[0] == ';') {
                    if (layout.tokenPresent(text, label)) break :candidate;
                    continue;
                }
                const inst = machine.Instruction.parse(text);
                if (inst != null and inst.?.operand == .direct) {
                    if (model.resolve(inst.?.operand.direct, 1)) |other| {
                        if (std.meta.eql(loc, other)) {
                            if (index <= span.begin or index >= span.end or inst.?.operand.direct.offset != 0 or !same(inst.?.operand.direct.name, label)) break :candidate;
                            if (!same((try locals.logicalOwner(a, lines, index)) orelse break :candidate, f.name)) break :candidate;
                            if (inst.?.op == .sta) {
                                if (index == 0 or literal(lines[index - 1]) == null) break :candidate;
                                try stores.append(a, index);
                            } else if (inst.?.op == .adc and consumer == null) consumer = index else break :candidate;
                            continue;
                        }
                    }
                }
                if (layout.tokenPresent(text, label)) break :candidate;
            }
            const end = consumer orelse continue;
            if (stores.items.len < 2 or end < 2) continue;
            const first = stores.items[0] - 1;
            if (first <= span.begin or end >= span.end or !same(lines[end - 1], "clc")) continue;
            const value = machine.Instruction.parse(trim(lines[end - 2])) orelse continue;
            if (value.op != .lda or value.operand != .direct or !ordinary(model, value.operand.direct)) continue;
            const source = model.resolve(value.operand.direct, 1).?;
            if (!model.disjoint(source, 1, loc, 1)) continue;
            for (stores.items) |store| if (store >= end - 2) break :candidate;
            for (replacement[first .. end + 1]) |r| if (r != null) break :candidate;
            // There is one initial default definition; selectors are forward
            // CFG edges inside this window. No path can enter after it.
            for (graph.nodes.items) |node| {
                if (node.index < first or node.index > end) continue;
                if (node.zone != .code or node.runtime) break :candidate;
                if (layout.label(node.text) != null) continue;
                if (node.index == end or node.index == end - 1 or node.index == end - 2) continue;
                var assignment = false;
                for (stores.items) |store| if (node.index == store or node.index + 1 == store) {
                    assignment = true;
                    break;
                };
                if (assignment) continue;
                const inst = machine.Instruction.parse(node.text) orelse break :candidate;
                if (inst.op == .jmp or layout.conditional(inst.op)) {
                    if (inst.operand != .direct or inst.operand.direct.offset != 0) break :candidate;
                    const target = graph.target(inst.operand.direct.name) orelse break :candidate;
                    const destination = graph.nodes.items[target];
                    if (destination.scope != node.scope or destination.index <= node.index or destination.index >= end - 2) break :candidate;
                } else {
                    const effect = inst.effects();
                    if (effect.barrier or effect.memory == .stack or (effect.reads | effect.writes) & (machine.x | machine.sp) != 0 or effect.writes & (machine.i | machine.d) != 0) break :candidate;
                }
            }
            // No label after the native consumer can smuggle another exit or
            // result path into this logical value. Source notes remain real.
            for (graph.nodes.items) |node| if (node.index > end and node.index < span.end) break :candidate;
            for (query.analysis.nodes.items[first .. end + 1]) |node| if (node.boundary or node.source_reads & machine.x != 0) break :candidate;
            for (graph.nodes.items) |node| {
                const inst = machine.Instruction.parse(node.text) orelse continue;
                if (inst.op != .jsr and inst.op != .jmp and !layout.conditional(inst.op)) continue;
                if (inst.operand != .direct or inst.operand.direct.offset != 0) break :candidate;
                const target = graph.target(inst.operand.direct.name) orelse break :candidate;
                const raw = graph.nodes.items[target].index;
                if (raw >= first and raw <= end and (node.index < first or node.index > end)) break :candidate;
            }
            // Whole-image numerical alias audit, as for typed unused locals.
            for (graph.nodes.items) |node| {
                const inst = machine.Instruction.parse(node.text) orelse continue;
                if (inst.operand == .none or inst.operand == .immediate or inst.op == .jsr or inst.op == .jmp or layout.conditional(inst.op)) continue;
                if (inst.operand == .direct and model.resolve(inst.operand.direct, 1) != null) continue;
                if (!outsideFrame(model, loc, certificate.access_bounds[node.index])) break :candidate;
            }
            for (stores.items) |store| {
                query.markRemoved(store - 1);
                query.markRemoved(store);
            }
            query.markRemoved(end - 2);
            var valid = try query.deadAfterLine(end, machine.x);
            if (valid) for (stores.items) |store| {
                if (!try query.deadAfterLineBeforeKill(store, machine.a, end - 2)) {
                    valid = false;
                    break;
                }
            };
            if (!valid) {
                for (stores.items) |store| {
                    query.restoreLine(store - 1);
                    query.restoreLine(store);
                }
                query.restoreLine(end - 2);
                continue;
            }
            for (stores.items) |store| {
                replacement[store - 1] = try std.fmt.allocPrint(a, "    ldx #{d}", .{literal(lines[store - 1]).?});
                replacement[store] = try std.fmt.allocPrint(a, "    ; zeropage_private_local_store owner={s} binding={s} label={s} byte=0 register=x", .{ f.name, slot.name, label });
            }
            replacement[end - 2] = try a.dupe(u8, "    txa");
            const load_text = trim(lines[end - 2]);
            const split = std.mem.indexOfAny(u8, load_text, " \t").?;
            replacement[end] = try std.fmt.allocPrint(a, "    adc {s}", .{trim(load_text[split..])});
            replacement[allocation] = try std.fmt.allocPrint(a, "    ; zeropage_elided_static_local owner={s} binding={s} label={s} width=1", .{ f.name, slot.name, label });
            query.markRemoved(allocation + 1);
            query.closeEntry(first);
            changed = true;
        }
    }
    if (!changed) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (lines, 0..) |line, raw| {
        if (replacement[raw]) |text| try out.writer.writeAll(text) else if (!query.removed[raw]) try out.writer.writeAll(line) else continue;
        if (raw + 1 < lines.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const test_source = "fn choose(state:u8,input:u8)u8{var delta:u8=29;if(input<64){delta=3;}else if(input<160){delta=17;}return state+delta;} export fn main()void{_=choose(1,2);}";
const test_head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n; zeropage_inline_begin function=choose\n";
const test_select = "    lda #29\n    sta choose_delta\n    lda choose_input\n    cmp #64\n    bcs middle\n    lda #3\n    sta choose_delta\n    jmp selected\nmiddle:\n    lda choose_input\n    cmp #160\n    bcs selected\n    lda #17\n    sta choose_delta\nselected:\n    lda choose_state\n    clc\n    adc choose_delta\n";
const test_end = "; zeropage_inline_end function=choose\n    ldx #0\n    ora #0\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:choose kind=static_frame\nchoose_state:\n    .byte 0\nchoose_input:\n    .byte 0\nchoose_delta:\n    .byte 0\n; zeropage_section_end owner=function:choose kind=static_frame\n";
fn check(source: []const u8, text: []const u8, accepted: bool) !void {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const result = try rewrite(ta, parsed.program, text);
    defer if (result) |s| ta.free(s);
    if (!accepted) return std.testing.expect(result == null);
    const output = result orelse return error.ExpectedSelectedByteRegister;
    try std.testing.expect(std.mem.indexOf(u8, output, "    txa\n    clc\n    adc choose_state\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "sta choose_delta") == null);
    try std.testing.expect(std.mem.indexOf(u8, output, "adc choose_delta") == null);
    try std.testing.expect(std.mem.indexOf(u8, output, "\nchoose_delta:\n") == null);
    try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, output, "zeropage_private_local_store owner=choose binding=delta label=choose_delta byte=0 register=x"));
    try std.testing.expect(std.mem.indexOf(u8, output, "zeropage_elided_static_local owner=choose binding=delta label=choose_delta width=1") != null);
    try std.testing.expect(parsed.program.findFunction("choose").?.params[0].ty == .u8);
    try std.testing.expect(parsed.program.findFunction("choose").?.body[0].var_decl.ty.? == .u8);
    try std.testing.expect(parsed.program.findFunction("choose").?.body[0].var_decl.mutable);
}
test "selected byte register keeps full mutable values and all-path definitions" {
    try check(test_source, test_head ++ test_select ++ test_end, true);
}
test "selected byte register protects incoming A X and full returned X" {
    for ([_][2][]const u8{
        .{ "    sta choose_delta\n    lda choose_input", "    sta choose_delta\n    cmp #29\n    lda choose_input" },
        .{ "    cmp #64", "    stx choose_input\n    cmp #64" },
        .{ "    ldx #0\n", "" },
        .{ "; zeropage_inline_end function=choose", "    stx $c100\n; zeropage_inline_end function=choose" },
    }) |edit| {
        const text = try std.mem.replaceOwned(u8, ta, test_head ++ test_select ++ test_end, edit[0], edit[1]);
        defer ta.free(text);
        try check(test_source, text, false);
    }
}
test "selected byte register rejects entry escapes aliases and RAM source carriers" {
    for ([_][]const u8{
        "observed:\n    .word choose_delta\n",
        "; zeropage_readonly_parameter_alias caller=main owner=other binding=x label=other_x actual=choose_delta width=1\n",
    }) |extra| {
        const text = try std.mem.concat(ta, u8, &.{ test_head, test_select, test_end, extra });
        defer ta.free(text);
        try check(test_source, text, false);
    }
    const alias = try std.mem.replaceOwned(u8, ta, test_head ++ test_select ++ test_end, "choose_delta:\n", "alias = choose_delta\nchoose_delta:\n");
    defer ta.free(alias);
    try check(test_source, alias, false);
    const entry = try std.mem.replaceOwned(u8, ta, test_head ++ test_select ++ test_end, "main:\n", "main:\n    bcc middle\n");
    defer ta.free(entry);
    try check(test_source, entry, false);
}
test "selected byte register retains typed roots and nonconstant assignments" {
    const root = try std.mem.replaceOwned(u8, ta, test_source, "input:u8)u8", "input:u8)callconv(.static)u8");
    defer ta.free(root);
    try check(root, test_head ++ test_select ++ test_end, false);
    const word = try std.mem.replaceOwned(u8, ta, test_source, "delta:u8", "delta:u16");
    defer ta.free(word);
    try check(word, test_head ++ test_select ++ test_end, false);
    const dynamic = try std.mem.replaceOwned(u8, ta, test_head ++ test_select ++ test_end, "    lda #3\n", "    lda choose_state\n");
    defer ta.free(dynamic);
    try check(test_source, dynamic, false);
}
test "selected byte register source consumers and backward selector edges are barriers" {
    for ([_][2][]const u8{
        .{ "    cmp #64", "    ; zeropage_private_local_store owner=choose binding=other label=choose_other byte=0 register=x\n    cmp #64" },
        .{ "    cmp #64", "    ; zeropage_unknown value=x\n    cmp #64" },
        .{ "    bcs selected", "    bcs middle" },
        .{ "    cmp #64", "    php\n    pla\n    cmp #64" },
    }) |edit| {
        const text = try std.mem.replaceOwned(u8, ta, test_head ++ test_select ++ test_end, edit[0], edit[1]);
        defer ta.free(text);
        try check(test_source, text, false);
    }
}

test "selected byte register keeps assignment ownership across nested inline scopes" {
    const source = test_source ++ " fn child()void{}";
    const nested = try std.mem.replaceOwned(u8, ta, test_head ++ test_select ++ test_end, "    lda #3\n    sta choose_delta\n", "; zeropage_inline_begin function=child\n    lda #3\n    sta choose_delta\n; zeropage_inline_end function=child\n");
    defer ta.free(nested);
    try check(source, nested, false);
}
