const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const frames = @import("frame_layout.zig");
const roots = @import("reachability.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const closed = @import("readonly_parameter_alias.zig");
const purity = @import("scalar_purity.zig");
const image = @import("unreachable_code.zig");
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, trim(a), b);
}
fn immediate(line: []const u8, op: machine.Op, value: ?u32) bool {
    const i = machine.Instruction.parse(trim(line)) orelse return false;
    if (i.op != op or i.operand != .immediate) return false;
    const n = machine.integer(i.operand.immediate) orelse return false;
    return n <= 255 and (value == null or n == value.?);
}
const Publication = struct { caller: []const u8, owner: []const u8, binding: []const u8, label: []const u8 };
fn publication(line: []const u8) ?Publication {
    var words = std.mem.tokenizeAny(u8, trim(line), " \t");
    if (!std.mem.eql(u8, words.next() orelse return null, ";") or !std.mem.eql(u8, words.next() orelse return null, "zeropage_private_parameter_store")) return null;
    var p: Publication = undefined;
    inline for (.{ "caller=", "owner=", "binding=", "label=" }, .{ "caller", "owner", "binding", "label" }) |prefix, field| {
        const v = words.next() orelse return null;
        if (!std.mem.startsWith(u8, v, prefix) or v.len == prefix.len) return null;
        @field(p, field) = v[prefix.len..];
    }
    if (!std.mem.eql(u8, words.next() orelse return null, "byte=0") or !std.mem.eql(u8, words.next() orelse return null, "register=y") or words.next() != null) return null;
    return p;
}
fn ownedLow(a: std.mem.Allocator, program: ast.Program, graph: layout.Analysis, model: storage.Model, owner: []const u8, name: []const u8) !bool {
    const f = program.findFunction(owner) orelse return false;
    var plan = try frames.planFunction(a, program, f, .static);
    defer plan.deinit(a);
    for (plan.slots) |slot| {
        if ((slot.kind != .local and slot.kind != .param) or (slot.ty != .u8 and slot.ty != .u16)) continue;
        const width: u2 = if (slot.ty == .u8) 1 else 2;
        if (slot.size != width) continue;
        const label = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, slot.name });
        defer a.free(label);
        if (!std.mem.eql(u8, label, name)) continue;
        const location = model.resolveObject(.{ .name = name }, width) orelse return false;
        const frame = model.frames.items[location.frame];
        return std.mem.eql(u8, frame.owner, owner) and frame.lower >= 0x200 and frame.upper <= 0xa000 and closed.allocation(graph, model, name, location, width) != null;
    }
    return false;
}
const Edit = union(enum) { keep, drop, high_constant: u32, add_carry, publish: Publication };
/// Fuse the exact zero-high widening and high constant addition. The original
/// complete u16 high byte is actual carry (0/1), not a narrowed source type.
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
    var i: usize = 9;
    while (i + 8 < lines.len) : (i += 1) {
        const p = publication(lines[i]) orelse continue;
        const f = program.findFunction(p.owner) orelse continue;
        if (roots.rootReason(program, f) != null or f.params.len == 0 or f.params[f.params.len - 1].ty != .u16 or !std.mem.eql(u8, f.params[f.params.len - 1].name, p.binding) or !try pure.isPure(p.owner) or !try pure.isPure(p.caller)) continue;
        const label = try std.fmt.allocPrint(a, "{s}_{s}", .{ p.owner, p.binding });
        defer a.free(label);
        if (!std.mem.eql(u8, label, p.label)) continue;
        const hi = try std.fmt.allocPrint(a, "; zeropage_private_parameter_store caller={s} owner={s} binding={s} label={s} byte=1 register=a", .{ p.caller, p.owner, p.binding, p.label });
        defer a.free(hi);
        if (!same(lines[i + 1], hi)) continue;
        const load = machine.Instruction.parse(trim(lines[i - 8])) orelse continue;
        if (load.op != .lda or load.operand != .direct or load.operand.direct.offset != 0 or !try ownedLow(a, program, graph, model, p.caller, load.operand.direct.name)) continue;
        if (!same(lines[i - 7], "clc") or !same(lines[i - 5], "tay") or !immediate(lines[i - 3], .adc, 0)) continue;
        const low_add = machine.Instruction.parse(trim(lines[i - 6])) orelse continue;
        if (low_add.op != .adc) continue;
        if (low_add.operand == .immediate) {
            if ((machine.integer(low_add.operand.immediate) orelse continue) > 255) continue;
        } else if (low_add.operand != .direct or low_add.operand.direct.offset != 0 or !try ownedLow(a, program, graph, model, p.caller, low_add.operand.direct.name)) continue;
        const x_zero = same(lines[i - 4], "txa");
        if (x_zero) {
            if (!immediate(lines[i - 9], .ldx, 0)) continue;
        } else if (!immediate(lines[i - 4], .lda, 0)) continue;
        if (!same(lines[i - 2], "; zeropage_value_cleanup inline_word_transfer") or !same(lines[i - 1], "; zeropage_value_cleanup inline_word_transfer")) continue;
        const begin = try std.fmt.allocPrint(a, "; zeropage_inline_begin function={s}", .{p.owner});
        defer a.free(begin);
        if (!same(lines[i + 2], begin) or !same(lines[i + 4], "clc")) continue;
        var op_at = i + 5;
        while (op_at < lines.len and same(lines[op_at], "; zeropage_value_cleanup inline_word_transfer")) : (op_at += 1) {}
        if (op_at < i + 6 or op_at > i + 7 or op_at + 2 >= lines.len or !immediate(lines[op_at], .adc, null) or !same(lines[op_at + 1], "tax") or !same(lines[op_at + 2], "tya")) continue;
        const k = machine.integer(machine.Instruction.parse(trim(lines[op_at])).?.operand.immediate).?;
        const note = try std.fmt.allocPrint(a, "; zeropage_word_low_zero immediate={d} op=add", .{k * 256});
        defer a.free(note);
        if (!same(lines[i + 3], note)) continue;
        const span = (try closed.closedSpan(a, program, lines, p.owner)) orelse continue;
        if (span.begin != i + 2 or span.end <= op_at + 2 or !std.mem.eql(u8, span.caller, p.caller)) continue;
        const allocation = try std.fmt.allocPrint(a, "; zeropage_elided_static_parameter owner={s} binding={s} label={s} width=2", .{ p.owner, p.binding, p.label });
        defer a.free(allocation);
        var declarations: usize = 0;
        var escaped = false;
        for (lines, 0..) |raw, at| {
            const text = trim(raw);
            if (same(text, allocation)) declarations += 1;
            if (text.len != 0 and text[0] != ';' and layout.tokenPresent(text, p.label)) escaped = true;
            if (std.mem.startsWith(u8, text, "; zeropage_private_parameter_store ") and layout.tokenPresent(text, p.label) and at != i and at != i + 1) escaped = true;
        }
        if (declarations != 1 or escaped) continue;
        if (x_zero) edits[i - 9] = .drop;
        edits[i - 4] = .{ .high_constant = k };
        edits[i - 3] = .drop;
        edits[i + 1] = .{ .publish = p };
        edits[i + 4] = .drop;
        edits[op_at] = .add_carry;
        changed = true;
        i = op_at + 2;
    }
    if (!changed or !try image.permitsPrivateStackRewrite(a, graph, program)) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    for (lines, edits, 0..) |raw, edit, at| {
        switch (edit) {
            .keep => try out.writer.writeAll(raw),
            .drop => try out.writer.writeAll("    ; zeropage_value_cleanup widening_carry"),
            .high_constant => |k| try out.writer.print("    lda #{d}", .{k}),
            .add_carry => try out.writer.writeAll("    adc #0"),
            .publish => |v| try out.writer.print("    ; zeropage_private_parameter_store caller={s} owner={s} binding={s} label={s} byte=1 register=c", .{ v.caller, v.owner, v.binding, v.label }),
        }
        if (at + 1 < lines.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const source = "fn step(x:u16)u16{return x+0x8100;}fn run(i:u8)u16{return step(@as(u16,i)+3);}export fn main()void{_=run(1);}";
const head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr run\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:run kind=code\nrun:\n";
const packet = "    ldx #0\n    lda run_i\n    clc\n    adc #3\n    tay\n    txa\n    adc #0\n    ; zeropage_value_cleanup inline_word_transfer\n    ; zeropage_value_cleanup inline_word_transfer\n    ; zeropage_private_parameter_store caller=run owner=step binding=x label=step_x byte=0 register=y\n    ; zeropage_private_parameter_store caller=run owner=step binding=x label=step_x byte=1 register=a\n; zeropage_inline_begin function=step\n; zeropage_word_low_zero immediate=33024 op=add\n    clc\n    ; zeropage_value_cleanup inline_word_transfer\n    adc #129\n    tax\n    tya\n";
const tail = "; zeropage_inline_end function=step\n    rts\n; zeropage_section_end owner=function:run kind=code\n; zeropage_section_begin owner=function:run kind=static_frame\nrun_i:\n    .byte 0\n; zeropage_section_end owner=function:run kind=static_frame\n; zeropage_section_begin owner=function:step kind=static_frame\n    ; zeropage_elided_static_parameter owner=step binding=x label=step_x width=2\n    ; zeropage_elided_static_allocation\n; zeropage_section_end owner=function:step kind=static_frame\n";
fn check(src: []const u8, text: []const u8, want: bool) !void {
    const p = try parser.parseSource(ta, src);
    defer p.deinit(ta);
    const out = try rewrite(ta, p.program, text);
    defer if (out) |s| ta.free(s);
    try std.testing.expectEqual(want, out != null);
    if (out) |s| {
        try std.testing.expect(std.mem.indexOf(u8, s, "label=step_x byte=0 register=y") != null);
        try std.testing.expect(std.mem.indexOf(u8, s, "label=step_x byte=1 register=c") != null);
        try std.testing.expect(std.mem.indexOf(u8, s, "    lda #129\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, s, "    adc #0\n    tax\n    tya\n") != null);
    }
}
test "widening carry preserves complete word arguments for zero X and zero A recipes" {
    try check(source, head ++ packet ++ tail, true);
    const no_x = try std.mem.replaceOwned(u8, ta, head ++ packet ++ tail, "    ldx #0\n", "");
    defer ta.free(no_x);
    const via_a = try std.mem.replaceOwned(u8, ta, no_x, "    txa\n", "    lda #0\n");
    defer ta.free(via_a);
    try check(source, via_a, true);
}
test "widening carry accepts an actual ordinary byte operand without moving its read" {
    const src = "fn step(x:u16)u16{return x+0x8100;}fn run(i:u8,rhs:u8)u16{return step(@as(u16,i)+rhs);}export fn main()void{_=run(1,3);}";
    const a = try std.mem.replaceOwned(u8, ta, head ++ packet ++ tail, "    adc #3\n", "    adc run_rhs\n");
    defer ta.free(a);
    const b = try std.mem.replaceOwned(u8, ta, a, "run_i:\n    .byte 0\n", "run_i:\n    .byte 0\nrun_rhs:\n    .byte 0\n");
    defer ta.free(b);
    try check(src, b, true);
}
test "widening carry rejects nonzero high values observers types and fixed interfaces" {
    for ([_][2][]const u8{
        .{ "    ldx #0\n", "    ldx #1\n" },
        .{ "    adc #0\n", "    adc #1\n" },
        .{ "    txa\n", "    tya\n" },
        .{ "    lda run_i\n", "    lda $dc04\n" },
        .{ "    adc #3\n", "    adc $dc04\n" },
        .{ "    tay\n    txa\n", "    tay\n    php\n    txa\n" },
        .{ "    tay\n    txa\n", "    tay\ninside:\n    txa\n" },
        .{ "    tay\n    txa\n", "    tay\n; zeropage_private_local_store owner=run binding=i label=run_i byte=0 register=x\n    txa\n" },
        .{ "width=2", "width=1" },
        .{ "immediate=33024", "immediate=32768" },
    }) |r| {
        const text = try std.mem.replaceOwned(u8, ta, head ++ packet ++ tail, r[0], r[1]);
        defer ta.free(text);
        try check(source, text, false);
    }
    for ([_][2][]const u8{
        .{ "fn step", "export fn step" },
        .{ "fn step(x:u16)u16", "fn step(x:u16)callconv(.static)u16" },
        .{ "fn step(x:u16)u16", "fn step(x:u16)callconv(.stack)u16" },
        .{ "fn step(x:u16)", "fn step(x:u8)" },
        .{ "return x+0x8100;", "const p:*u16=&x;return p.*;" },
    }) |r| {
        const src = try std.mem.replaceOwned(u8, ta, source, r[0], r[1]);
        defer ta.free(src);
        try check(src, head ++ packet ++ tail, false);
    }
}
