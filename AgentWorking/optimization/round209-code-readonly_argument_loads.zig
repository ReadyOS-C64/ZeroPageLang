const std = @import("std");
const ast = @import("../../ast.zig");
const frames = @import("frame_layout.zig");
const roots = @import("reachability.zig");
const layout = @import("branch_layout.zig");
const image = @import("unreachable_code.zig");
const closed = @import("readonly_parameter_alias.zig");
const purity = @import("scalar_purity.zig");
const machine = @import("instruction.zig");
const storage = @import("storage_model.zig");
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, trim(a), b);
}
const Publication = struct { caller: []const u8, owner: []const u8, binding: []const u8, label: []const u8 };
fn publication(line: []const u8) ?Publication {
    var words = std.mem.tokenizeAny(u8, trim(line), " \t");
    if (!std.mem.eql(u8, words.next() orelse return null, ";") or !std.mem.eql(u8, words.next() orelse return null, "zeropage_private_parameter_store")) return null;
    var p: Publication = undefined;
    inline for (.{ "caller=", "owner=", "binding=", "label=" }, .{ "caller", "owner", "binding", "label" }) |prefix, field| {
        const word = words.next() orelse return null;
        if (!std.mem.startsWith(u8, word, prefix) or word.len == prefix.len) return null;
        @field(p, field) = word[prefix.len..];
    }
    if (!std.mem.eql(u8, words.next() orelse return null, "byte=0") or !std.mem.eql(u8, words.next() orelse return null, "register=a") or words.next() != null) return null;
    return p;
}
fn owned(a: std.mem.Allocator, program: ast.Program, graph: layout.Analysis, model: storage.Model, owner: []const u8, label: []const u8, word: bool) !bool {
    const f = program.findFunction(owner) orelse return false;
    var plan = try frames.planFunction(a, program, f, .static);
    defer plan.deinit(a);
    for (plan.slots) |slot| {
        if ((slot.kind != .local and slot.kind != .param) or (if (word) slot.ty != .u16 else slot.ty != .u8 and slot.ty != .u16)) continue;
        const width: u2 = if (slot.ty == .u16) 2 else 1;
        if (slot.size != width) continue;
        const name = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, slot.name });
        defer a.free(name);
        if (!std.mem.eql(u8, name, label)) continue;
        const location = model.resolveObject(.{ .name = label }, width) orelse return false;
        const frame = model.frames.items[location.frame];
        return std.mem.eql(u8, frame.owner, owner) and frame.lower >= 0x200 and frame.upper <= 0xa000 and closed.allocation(graph, model, label, location, width) != null;
    }
    return false;
}
const Edit = union(enum) { keep, drop, publish: struct { value: Publication, actual: []const u8, byte: u1 } };
/// Source-only argument snapshots can live in actual ordinary RAM. This API
/// must run last: register-only consumers deliberately close at memory carriers.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or options.abi.default_frame != .static or std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    for (program.functions) |f| if (frames.effectivePolicy(program, f.name) != .static or (f.exported and !std.mem.eql(u8, f.name, "main"))) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    const lines = graph.raw.items;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, lines);
    var pure = try purity.Analysis.init(a, program);
    defer pure.deinit();
    const edits = try a.alloc(Edit, lines.len);
    defer a.free(edits);
    @memset(edits, .keep);
    var changed = false;
    var i: usize = 0;
    while (i + 6 < lines.len) : (i += 1) {
        const hi = machine.Instruction.parse(trim(lines[i])) orelse continue;
        const lo = machine.Instruction.parse(trim(lines[i + 1])) orelse continue;
        if (hi.op != .ldx or hi.operand != .direct or hi.operand.direct.offset != 1 or lo.op != .lda or lo.operand != .direct or lo.operand.direct.offset != 0 or !std.mem.eql(u8, hi.operand.direct.name, lo.operand.direct.name)) continue;
        const p = publication(lines[i + 2]) orelse continue;
        const f = program.findFunction(p.owner) orelse continue;
        if (roots.rootReason(program, f) != null or !try pure.isPure(p.owner) or !try pure.isPure(p.caller)) continue;
        var formal = false;
        for (f.params) |param| if (std.mem.eql(u8, param.name, p.binding) and param.ty == .u16) {
            formal = true;
            break;
        };
        if (!formal) continue;
        const formal_label = try std.fmt.allocPrint(a, "{s}_{s}", .{ p.owner, p.binding });
        defer a.free(formal_label);
        if (!std.mem.eql(u8, formal_label, p.label)) continue;
        const high = try std.fmt.allocPrint(a, "; zeropage_private_parameter_store caller={s} owner={s} binding={s} label={s} byte=1 register=x", .{ p.caller, p.owner, p.binding, p.label });
        defer a.free(high);
        if (!same(lines[i + 3], high)) continue;
        const xkill = machine.Instruction.parse(trim(lines[i + 4])) orelse continue;
        const akill = machine.Instruction.parse(trim(lines[i + 5])) orelse continue;
        if (xkill.op != .ldx or xkill.operand != .immediate or (machine.integer(xkill.operand.immediate) orelse continue) > 255 or akill.op != .lda or akill.operand != .direct or akill.operand.direct.offset != 0) continue;
        const actual = lo.operand.direct.name;
        // Exact typed ordinary objects and allocations, not arbitrary numerical RAM,
        // a partial-word alias or a promoted zero-page equate.
        if (!try owned(a, program, graph, model, p.caller, actual, true) or !try owned(a, program, graph, model, p.caller, akill.operand.direct.name, false)) continue;
        const span = (try closed.closedSpan(a, program, lines, p.owner)) orelse continue;
        if (span.begin <= i + 5 or !std.mem.eql(u8, span.caller, p.caller)) continue;
        const alias = try std.fmt.allocPrint(a, "; zeropage_readonly_parameter_alias caller={s} owner={s} binding={s} label={s} actual={s} width=2", .{ p.caller, p.owner, p.binding, p.label, actual });
        defer a.free(alias);
        const allocation = try std.fmt.allocPrint(a, "; zeropage_elided_static_parameter owner={s} binding={s} label={s} width=2", .{ p.owner, p.binding, p.label });
        defer a.free(allocation);
        var aliases: usize = 0;
        var declarations: usize = 0;
        var escaped = false;
        for (lines, 0..) |raw, at| {
            const text = trim(raw);
            if (same(text, alias)) aliases += 1;
            if (same(text, allocation)) declarations += 1;
            if (std.mem.startsWith(u8, text, "; zeropage_readonly_parameter_") and layout.tokenPresent(text, p.label) and !same(text, alias)) escaped = true;
            if (text.len != 0 and text[0] != ';' and layout.tokenPresent(text, p.label)) escaped = true;
            if (std.mem.startsWith(u8, text, "; zeropage_private_parameter_store ") and layout.tokenPresent(text, p.label) and at != i + 2 and at != i + 3) escaped = true;
        }
        if (aliases != 1 or declarations != 1 or escaped) continue;
        edits[i] = .drop;
        edits[i + 1] = .drop;
        edits[i + 2] = .{ .publish = .{ .value = p, .actual = actual, .byte = 0 } };
        edits[i + 3] = .{ .publish = .{ .value = p, .actual = actual, .byte = 1 } };
        changed = true;
        i += 5;
    }
    if (!changed or !try image.permitsPrivateStackRewrite(a, graph, program)) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    for (lines, edits, 0..) |raw, edit, at| {
        switch (edit) {
            .keep => try out.writer.writeAll(raw),
            .drop => try out.writer.writeAll("    ; zeropage_value_cleanup readonly_argument_load"),
            .publish => |e| try out.writer.print("    ; zeropage_private_parameter_store caller={s} owner={s} binding={s} label={s} byte={d} memory={s}", .{ e.value.caller, e.value.owner, e.value.binding, e.value.label, e.byte, e.actual }),
        }
        if (at + 1 < lines.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const source = "fn f(x:u16,y:u16)u16{return x+y;}fn run()u16{var state:u16=3;var i:u16=4;state=f(state,i);return state;}export fn main()void{_=run();}";
const head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr run\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:run kind=code\nrun:\n";
const packet = "    ldx run_state+1\n    lda run_state\n    ; zeropage_private_parameter_store caller=run owner=f binding=x label=f_x byte=0 register=a\n    ; zeropage_private_parameter_store caller=run owner=f binding=x label=f_x byte=1 register=x\n    ldx #0\n    lda run_i\n";
const tail = "; zeropage_inline_begin function=f\n    clc\n    adc run_state\n    tay\n    txa\n    adc run_state+1\n    tax\n    tya\n; zeropage_inline_end function=f\n    rts\n; zeropage_section_end owner=function:run kind=code\n; zeropage_section_begin owner=function:run kind=static_frame\nrun_state:\n    .word 0\nrun_i:\n    .word 0\n; zeropage_section_end owner=function:run kind=static_frame\n; zeropage_section_begin owner=function:f kind=static_frame\n    ; zeropage_readonly_parameter_alias caller=run owner=f binding=x label=f_x actual=run_state width=2\n    ; zeropage_elided_static_parameter owner=f binding=x label=f_x width=2\n    ; zeropage_elided_static_allocation\n; zeropage_section_end owner=function:f kind=static_frame\n";
fn check(src: []const u8, text: []const u8, want: bool) !void {
    const parsed = try parser.parseSource(ta, src);
    defer parsed.deinit(ta);
    const output = try rewrite(ta, parsed.program, text);
    defer if (output) |s| ta.free(s);
    try std.testing.expectEqual(want, output != null);
    if (output) |s| {
        try std.testing.expect(std.mem.indexOf(u8, s, "byte=0 memory=run_state") != null);
        try std.testing.expect(std.mem.indexOf(u8, s, "byte=1 memory=run_state") != null);
        try std.testing.expect(std.mem.indexOf(u8, s, "    ldx #0\n    lda run_i\n") != null);
    }
}
test "readonly argument loads publish actual complete RAM words and preserve killing loads" {
    try check(source, head ++ packet ++ tail, true);
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const output = (try rewrite(ta, parsed.program, head ++ packet ++ tail)).?;
    defer ta.free(output);
    const again = try rewrite(ta, parsed.program, output);
    defer if (again) |s| ta.free(s);
    try std.testing.expect(again == null);
}
test "readonly argument loads reject ABI source type pointers and partial aliases" {
    for ([_][2][]const u8{
        .{ "fn f(x:u16", "export fn f(x:u16" },
        .{ "fn f(x:u16,y:u16)u16", "fn f(x:u16,y:u16)callconv(.static)u16" },
        .{ "fn f(x:u16,y:u16)u16", "fn f(x:u16,y:u16)callconv(.stack)u16" },
        .{ "fn f(x:u16", "fn f(x:u8" },
        .{ "var state:u16=3", "var state:u8=3" },
        .{ "return x+y;", "const p:*u16=&x;return p.*+y;" },
    }) |r| {
        const src = try std.mem.replaceOwned(u8, ta, source, r[0], r[1]);
        defer ta.free(src);
        try check(src, head ++ packet ++ tail, false);
    }
    for ([_][2][]const u8{
        .{ "zeropage_readonly_parameter_alias", "zeropage_readonly_parameter_byte_alias" },
        .{ "actual=run_state width=2", "actual=run_i width=2" },
        .{ "width=2", "width=1" },
        .{ "byte=1 register=x", "byte=0 register=x" },
        .{ "    ldx #0\n", "    ldy #0\n" },
        .{ "    lda run_i\n", "    adc run_i\n" },
        .{ "    lda run_i\n", "    lda $dc04\n" },
        .{ "run_state:\n", "alias:\nrun_state:\n" },
        .{ "    ; zeropage_elided_static_allocation", "f_x:\n    .word 0" },
    }) |r| {
        const text = try std.mem.replaceOwned(u8, ta, head ++ packet ++ tail, r[0], r[1]);
        defer ta.free(text);
        try check(source, text, false);
    }
}
test "readonly argument loads reject intervening consumers and alternate packet entries" {
    for ([_][]const u8{ "    php\n", "    sta run_state\n", "entry:\n", "; zeropage_private_local_store owner=run binding=i label=run_i byte=0 register=a\n", "; unknown consumer\n" }) |gap| {
        const split = std.mem.indexOfScalar(u8, packet, '\n').? + 1;
        const text = try std.mem.concat(ta, u8, &.{ head, packet[0..split], gap, packet[split..], tail });
        defer ta.free(text);
        try check(source, text, false);
    }
}
