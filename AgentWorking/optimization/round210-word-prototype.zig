const std = @import("std");
const ast = @import("../../ast.zig");
const frames = @import("frame_layout.zig");
const roots = @import("reachability.zig");
const layout = @import("branch_layout.zig");
const image = @import("unreachable_code.zig");
const closed = @import("readonly_parameter_alias.zig");
const purity = @import("scalar_purity.zig");
const machine = @import("instruction.zig");

fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, trim(a), b);
}
const Publication = struct { caller: []const u8, owner: []const u8, binding: []const u8, label: []const u8 };
fn publication(line: []const u8) ?Publication {
    var words = std.mem.tokenizeAny(u8, trim(line), " \t");
    if (!std.mem.eql(u8, words.next() orelse return null, ";") or
        !std.mem.eql(u8, words.next() orelse return null, "zeropage_private_parameter_store")) return null;
    var result: Publication = undefined;
    inline for (.{ "caller=", "owner=", "binding=", "label=" }, .{ "caller", "owner", "binding", "label" }) |prefix, field| {
        const word = words.next() orelse return null;
        if (!std.mem.startsWith(u8, word, prefix) or word.len == prefix.len) return null;
        @field(result, field) = word[prefix.len..];
    }
    if (!std.mem.eql(u8, words.next() orelse return null, "byte=0") or
        !std.mem.eql(u8, words.next() orelse return null, "register=a") or words.next() != null) return null;
    return result;
}
const Edit = union(enum) { keep, drop, publish: struct { value: Publication, byte: u1 } };

/// A private logical inline boundary does not prescribe raw argument registers.
/// Keep the complete word in actual Y/A instead of A/X inside this exact packet.
/// The final TAX/TYA restores all raw CPU state before any other instruction,
/// source consumer or physical ABI boundary. No memory operation is reordered.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or options.abi.default_frame != .static or std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    for (program.functions) |f| if (frames.effectivePolicy(program, f.name) != .static or (f.exported and !std.mem.eql(u8, f.name, "main"))) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    const lines = graph.raw.items;
    var pure = try purity.Analysis.init(a, program);
    defer pure.deinit();
    const edits = try a.alloc(Edit, lines.len);
    defer a.free(edits);
    @memset(edits, .keep);
    var changed = false;
    var i: usize = 0;
    while (i + 11 < lines.len) : (i += 1) {
        if (!same(lines[i], "tax") or !same(lines[i + 1], "tya")) continue;
        const p = publication(lines[i + 2]) orelse continue;
        const f = program.findFunction(p.owner) orelse continue;
        if (roots.rootReason(program, f) != null or f.params.len == 0 or f.params[f.params.len - 1].ty != .u16 or
            !std.mem.eql(u8, f.params[f.params.len - 1].name, p.binding) or !try pure.isPure(p.owner)) continue;
        const label = try std.fmt.allocPrint(a, "{s}_{s}", .{ p.owner, p.binding });
        defer a.free(label);
        if (!std.mem.eql(u8, label, p.label)) continue;
        const high = try std.fmt.allocPrint(a, "; zeropage_private_parameter_store caller={s} owner={s} binding={s} label={s} byte=1 register=x", .{ p.caller, p.owner, p.binding, p.label });
        defer a.free(high);
        if (!same(lines[i + 3], high)) continue;
        const begin = try std.fmt.allocPrint(a, "; zeropage_inline_begin function={s}", .{p.owner});
        defer a.free(begin);
        if (!same(lines[i + 4], begin)) continue;
        // Both canonical packets restore the same complete input low byte in
        // Y. A callee's optional TAY is redundant with the caller's TYA; it
        // must be removed together with TXA when high stays in A.
        const shape: enum { high_only, save_low_then_high } = if (same(lines[i + 7], "txa")) .high_only else if (same(lines[i + 7], "tay") and i + 11 < lines.len and same(lines[i + 8], "txa")) .save_low_then_high else continue;
        const extra: usize = @intFromBool(shape == .save_low_then_high);
        const high_at = i + 7 + extra;
        const operation_at = high_at + 1;
        const last = operation_at + 2;
        const op = machine.Instruction.parse(trim(lines[operation_at])) orelse continue;
        if ((op.op != .adc and op.op != .sbc) or op.operand != .immediate) continue;
        const k = machine.integer(op.operand.immediate) orelse continue;
        if (k > 255 or !same(lines[i + 6], if (op.op == .adc) "clc" else "sec") or !same(lines[high_at], "txa") or !same(lines[operation_at + 1], "tax") or !same(lines[last], "tya")) continue;
        const note = try std.fmt.allocPrint(a, "; zeropage_word_low_zero immediate={d} op={s}", .{ k * 256, if (op.op == .adc) @as([]const u8, "add") else "sub" });
        defer a.free(note);
        if (!same(lines[i + 5], note)) continue;
        const span = (try closed.closedSpan(a, program, lines, p.owner)) orelse continue;
        if (span.begin != i + 4 or span.end <= last or !std.mem.eql(u8, span.caller, p.caller)) continue;
        // Require a complete original elided word parameter, not a local, a
        // byte mask or a partially retained physical allocation.
        const allocation = try std.fmt.allocPrint(a, "; zeropage_elided_static_parameter owner={s} binding={s} label={s} width=2", .{ p.owner, p.binding, p.label });
        defer a.free(allocation);
        var declarations: usize = 0;
        var escaped = false;
        for (lines, 0..) |raw, at| {
            const text = trim(raw);
            if (same(text, allocation)) declarations += 1;
            if (text.len != 0 and text[0] != ';' and layout.tokenPresent(text, p.label)) escaped = true;
            // No other publication of this formal may describe a different
            // source argument; the sole inline site has a single complete pair.
            if (std.mem.startsWith(u8, text, "; zeropage_private_parameter_store ") and layout.tokenPresent(text, p.label) and at != i + 2 and at != i + 3) escaped = true;
        }
        if (declarations != 1 or escaped) continue;
        edits[i] = .drop;
        edits[i + 1] = .drop;
        edits[high_at] = .drop;
        if (shape == .save_low_then_high) edits[i + 7] = .drop;
        edits[i + 2] = .{ .publish = .{ .value = p, .byte = 0 } };
        edits[i + 3] = .{ .publish = .{ .value = p, .byte = 1 } };
        changed = true;
        i = last;
    }
    if (!changed or !try image.permitsPrivateStackRewrite(a, graph, program)) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    for (lines, edits, 0..) |raw, edit, at| {
        switch (edit) {
            .keep => try out.writer.writeAll(raw),
            // Preserve line identity for independent bounded-group proofs.
            .drop => try out.writer.writeAll("    ; zeropage_value_cleanup inline_word_transfer"),
            .publish => |e| try out.writer.print("    ; zeropage_private_parameter_store caller={s} owner={s} binding={s} label={s} byte={d} register={s}", .{ e.value.caller, e.value.owner, e.value.binding, e.value.label, e.byte, if (e.byte == 0) @as([]const u8, "y") else "a" }),
        }
        if (at + 1 < lines.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const source = "fn f(x:u16)u16{return x+0x8100;}fn run()void{_=f(3);}export fn main()void{run();}";
const head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr run\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:run kind=code\nrun:\n";
const packet = "    tax\n    tya\n    ; zeropage_private_parameter_store caller=run owner=f binding=x label=f_x byte=0 register=a\n    ; zeropage_private_parameter_store caller=run owner=f binding=x label=f_x byte=1 register=x\n; zeropage_inline_begin function=f\n; zeropage_word_low_zero immediate=33024 op=add\n    clc\n    txa\n    adc #129\n    tax\n    tya\n";
const tail = "; zeropage_inline_end function=f\n    rts\n; zeropage_section_end owner=function:run kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\n    ; zeropage_elided_static_parameter owner=f binding=x label=f_x width=2\n    ; zeropage_elided_static_allocation\n; zeropage_section_end owner=function:f kind=static_frame\n";
fn check(src: []const u8, text: []const u8, want: bool) !void {
    const p = try parser.parseSource(ta, src);
    defer p.deinit(ta);
    const result = try rewrite(ta, p.program, text);
    defer if (result) |s| ta.free(s);
    try std.testing.expectEqual(want, result != null);
    if (result) |s| {
        try std.testing.expect(std.mem.indexOf(u8, s, "byte=0 register=y") != null);
        try std.testing.expect(std.mem.indexOf(u8, s, "byte=1 register=a") != null);
        try std.testing.expect(std.mem.indexOf(u8, s, "    adc #129\n    tax\n    tya\n") != null);
    }
}
test "inline word transfer keeps complete source words in actual Y A and restores raw exit" {
    try check(source, head ++ packet ++ tail, true);
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const output = (try rewrite(ta, parsed.program, head ++ packet ++ tail)).?;
    defer ta.free(output);
    const again = try rewrite(ta, parsed.program, output);
    defer if (again) |text| ta.free(text);
    try std.testing.expect(again == null);
}
test "inline word transfer rejects source type ABI effects and ownership changes" {
    for ([_][]const u8{
        "fn f(x:u8)u16{return x+0x8100;}fn run()void{_=f(3);}export fn main()void{run();}",
        "export fn f(x:u16)u16{return x+0x8100;}fn run()void{_=f(3);}export fn main()void{run();}",
        "fn f(x:u16)callconv(.static)u16{return x+0x8100;}fn run()void{_=f(3);}export fn main()void{run();}",
        "fn f(x:u16)callconv(.stack)u16{return x+0x8100;}fn run()void{_=f(3);}export fn main()void{run();}",
        "fn f(x:u16)u16{const p:*u16=&x;return p.*;}fn run()void{_=f(3);}export fn main()void{run();}",
    }) |src| try check(src, head ++ packet ++ tail, false);
    for ([_][]const u8{ "    ldx #0\n", "label:\n", "; unknown observer\n", "    php\n", "; zeropage_private_local_store owner=run binding=q label=run_q byte=0 register=a\n" }) |gap| {
        const text = try std.mem.concat(ta, u8, &.{ head, packet[0..8], gap, packet[8..], tail });
        defer ta.free(text);
        try check(source, text, false);
    }
}
test "inline word transfer rejects mismatched source byte identity and retained allocation" {
    const input = head ++ packet ++ tail;
    for ([_][2][]const u8{
        .{ "byte=1 register=x", "byte=0 register=x" },
        .{ "caller=run owner=f", "caller=main owner=f" },
        .{ "immediate=33024", "immediate=32768" },
        .{ "    clc\n", "    sec\n" },
        .{ "width=2", "width=1" },
        .{ "    ; zeropage_elided_static_allocation", "f_x:\n    .word 0" },
        .{ "; zeropage_inline_begin function=f", "    jsr f\nf:" },
    }) |replacement| {
        const text = try std.mem.replaceOwned(u8, ta, input, replacement[0], replacement[1]);
        defer ta.free(text);
        try check(source, text, false);
    }
}

test "inline word transfer also preserves subtract carry preparation" {
    const p = try parser.parseSource(ta, "fn f(x:u16)u16{return x-0x8100;}fn run()void{_=f(3);}export fn main()void{run();}");
    defer p.deinit(ta);
    const first = try std.mem.replaceOwned(u8, ta, head ++ packet ++ tail, "op=add", "op=sub");
    defer ta.free(first);
    const second = try std.mem.replaceOwned(u8, ta, first, "    clc\n", "    sec\n");
    defer ta.free(second);
    const input = try std.mem.replaceOwned(u8, ta, second, "    adc #129\n", "    sbc #129\n");
    defer ta.free(input);
    const output = (try rewrite(ta, p.program, input)).?;
    defer ta.free(output);
    try std.testing.expect(std.mem.indexOf(u8, output, "    sec\n    ; zeropage_value_cleanup inline_word_transfer\n    sbc #129\n    tax\n    tya\n") != null);
}

test "inline word transfer coalesces an extra callee low save without losing Y" {
    const saved = try std.mem.replaceOwned(u8, ta, head ++ packet ++ tail, "    clc\n    txa\n", "    clc\n    tay\n    txa\n");
    defer ta.free(saved);
    try check(source, saved, true);
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const output = (try rewrite(ta, parsed.program, saved)).?;
    defer ta.free(output);
    try std.testing.expectEqual(@as(usize, 4), std.mem.count(u8, output, "; zeropage_value_cleanup inline_word_transfer"));
    const again = try rewrite(ta, parsed.program, output);
    defer if (again) |s| ta.free(s);
    try std.testing.expect(again == null);
    const subtraction = try std.mem.replaceOwned(u8, ta, saved, "    clc\n    tay\n    txa\n    adc #129", "    sec\n    tay\n    txa\n    sbc #129");
    defer ta.free(subtraction);
    const sub_note = try std.mem.replaceOwned(u8, ta, subtraction, "op=add", "op=sub");
    defer ta.free(sub_note);
    const sub_parsed = try parser.parseSource(ta, "fn f(x:u16)u16{return x-0x8100;}fn run()void{_=f(3);}export fn main()void{run();}");
    defer sub_parsed.deinit(ta);
    const sub_output = (try rewrite(ta, sub_parsed.program, sub_note)).?;
    defer ta.free(sub_output);
    try std.testing.expect(std.mem.indexOf(u8, sub_output, "    sbc #129\n    tax\n    tya\n") != null);
}

test "inline word transfer extra low save rejects any intervening instruction or observer" {
    for ([_][]const u8{ "    tay\n    tay\n    txa\n", "    tay\n    php\n    txa\n", "    tay\ninside:\n    txa\n", "    tay\n; zeropage_private_local_store owner=f binding=x label=f_x byte=0 register=a\n    txa\n", "    tay\n    tya\n    txa\n" }) |body| {
        const prefix = try std.mem.concat(ta, u8, &.{ "    clc\n", body });
        defer ta.free(prefix);
        const text = try std.mem.replaceOwned(u8, ta, head ++ packet ++ tail, "    clc\n    txa\n", prefix);
        defer ta.free(text);
        try check(source, text, false);
    }
}
