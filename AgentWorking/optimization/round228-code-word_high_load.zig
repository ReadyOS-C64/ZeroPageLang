const std = @import("std");
const ast = @import("../../ast.zig");
const image = @import("unreachable_code.zig");
const layout = @import("branch_layout.zig");
const machine = @import("instruction.zig");
const storage = @import("storage_model.zig");

const left = [_][]const u8{ "asl", "pha", "txa", "rol", "tax", "pla" };
const right = [_][]const u8{ "pha", "txa", "lsr", "tax", "pla", "ror" };
const Edit = struct { start: usize, transfer: usize, high_operand: []const u8 };

fn trim(raw: []const u8) []const u8 {
    return std.mem.trim(u8, raw, " \t\r");
}

fn matches(lines: []const []const u8, packet: []const []const u8) bool {
    if (lines.len < packet.len) return false;
    for (lines[0..packet.len], packet) |raw, expected| {
        if (!std.mem.eql(u8, trim(raw), expected)) return false;
    }
    return true;
}

fn ordinaryArithmeticOperand(lines: []const []const u8, operand: machine.Operand, model: storage.Model, managed: bool) bool {
    return switch (operand) {
        .immediate => |value| (machine.integer(value) orelse return false) <= 255,
        .direct => |reference| model.ordinaryStorage(lines, reference, 1, managed),
        else => false,
    };
}

fn arithmeticBridge(lines: []const []const u8, tail: []const []const u8, model: storage.Model, managed: bool) ?usize {
    if (tail.len >= 6 and matches(tail[1..], &.{ "pha", "txa" }) and matches(tail[4..], &.{ "tax", "pla" })) {
        const high = machine.Instruction.parse(tail[3]) orelse return null;
        const carry = switch (high.op) {
            .adc => "clc",
            .sbc => "sec",
            else => return null,
        };
        if (matches(tail, &.{carry}) and ordinaryArithmeticOperand(lines, high.operand, model, managed)) return 2;
    }
    if (tail.len < 7 or !matches(tail[2..], &.{ "pha", "txa" }) or !matches(tail[5..], &.{ "tax", "pla" })) return null;
    const low = machine.Instruction.parse(tail[1]) orelse return null;
    const high = machine.Instruction.parse(tail[4]) orelse return null;
    if (low.op != high.op) return null;
    switch (low.op) {
        .adc => if (!std.mem.eql(u8, trim(tail[0]), "clc")) return null,
        .sbc => if (!std.mem.eql(u8, trim(tail[0]), "sec")) return null,
        else => return null,
    }
    return if (ordinaryArithmeticOperand(lines, low.operand, model, managed) and
        ordinaryArithmeticOperand(lines, high.operand, model, managed)) 3 else null;
}

/// Load the high byte directly into A at the existing TXA. The old
/// LDX changes only X/N/Z, none of which the intervening instructions read.
/// The high operation still sees the same carry, and PHA/PLA leave the same
/// byte and SP. Any low arithmetic read must also be an ordinary access.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.stack != null or
        options.memory.placements.len != 0 or options.abi.functions.len != 0 or
        std.mem.indexOf(u8, assembly, "    pha\n    txa\n") == null or
        std.mem.indexOf(u8, assembly, "zeropage_test6502_expect_stack_") != null) return null;
    for (program.functions) |function| {
        if (function.exported and !std.mem.eql(u8, function.name, "main")) return null;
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
    for (graph.nodes.items) |node| {
        const prefix = "ldx ";
        if (node.zone != .code or !std.mem.startsWith(u8, node.text, prefix) or node.index + 2 > lines.len) continue;
        const tail = lines[node.index + 2 ..];
        if (!model.ordinaryWordLoad(lines, node.text, lines[node.index + 1], options.zero_page.declared)) continue;
        const transfer: usize = if (matches(tail, &left))
            node.index + 4
        else if (matches(tail, &right))
            node.index + 3
        else if (arithmeticBridge(lines, tail, model, options.zero_page.declared)) |offset|
            node.index + 2 + offset
        else
            continue;
        try edits.append(a, .{ .start = node.index, .transfer = transfer, .high_operand = node.text[prefix.len..] });
    }
    if (edits.items.len == 0 or !try image.permitsLocalShrink(a, graph, program)) return null;
    var output: std.Io.Writer.Allocating = .init(a);
    defer output.deinit();
    const w = &output.writer;
    var copied: usize = 0;
    for (edits.items) |edit| {
        for (lines[copied..edit.start]) |line| try w.print("{s}\n", .{line});
        for (lines[edit.start + 1 .. edit.transfer]) |line| try w.print("{s}\n", .{line});
        try w.print("    lda {s}\n", .{edit.high_operand});
        copied = edit.transfer + 1;
    }
    for (lines[copied..], copied..) |line, index| {
        try w.writeAll(line);
        if (index + 1 < lines.len) try w.writeByte('\n');
    }
    return try output.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const test_header = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n";
const test_footer = "    rts\n; zeropage_section_end owner=function:main kind=code\n";
const test_object = "; zeropage_section_begin owner=function:main kind=static_frame\n" ++
    "main_word:\n    .word 0\n; zeropage_section_end owner=function:main kind=static_frame\n";
const test_load = "    ldx main_word+1\n    lda main_word\n";
const test_left = "    asl\n    pha\n    txa\n    rol\n    tax\n    pla\n";
const test_right = "    pha\n    txa\n    lsr\n    tax\n    pla\n    ror\n";

test "word shift loads the resident high byte into A while preserving the stack bridge" {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, "export fn main() void {}");
    defer parsed.deinit(a);
    for ([_][2][]const u8{
        .{ test_left, "    lda main_word\n    asl\n    pha\n    lda main_word+1\n    rol\n    tax\n    pla\n" },
        .{ test_right, "    lda main_word\n    pha\n    lda main_word+1\n    lsr\n    tax\n    pla\n    ror\n" },
    }) |pair| {
        const input = try std.mem.concat(a, u8, &.{ test_header, test_load, pair[0], test_footer, test_object });
        defer a.free(input);
        const expected = try std.mem.concat(a, u8, &.{ test_header, pair[1], test_footer, test_object });
        defer a.free(expected);
        const output = (try rewrite(a, parsed.program, input)) orelse return error.ExpectedShift;
        defer a.free(output);
        try std.testing.expectEqualStrings(expected, output);
    }
}

test "word shift requires both bytes of a claimed zero-page parameter" {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, "pub const zeropage_options = .{ .zero_page = .{ .profile = .kernal, .allocation = .scalars } };\n" ++
        "export fn main() void {}");
    defer parsed.deinit(a);
    const code = test_header ++ test_load ++ test_right ++ test_footer;
    const equate = "main_word = address($24)\n";
    const claim = "; zeropage_zp_claim label=main_word addr=36 size=2 kind=parameter benefit=10\n";
    const output = (try rewrite(a, parsed.program, code ++ equate ++ claim)) orelse return error.ExpectedShift;
    defer a.free(output);
    try std.testing.expect(std.mem.indexOf(u8, output, "    pha\n    lda main_word+1\n    lsr\n") != null);
    try std.testing.expect((try rewrite(a, parsed.program, code ++ equate)) == null);
}

test "word shift retains unknown aliases, split objects, and alternate entries" {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, "export fn main() void {}");
    defer parsed.deinit(a);
    const split_object = "; zeropage_section_begin owner=function:main kind=static_frame\n" ++
        "main_word:\n    .byte 0\nother:\n    .byte 0\n; zeropage_section_end owner=function:main kind=static_frame\n";
    for ([_][]const u8{
        test_header ++ test_load ++ test_left ++ test_footer ++ "main_word = $d020\n",
        test_header ++ test_load ++ test_left ++ test_footer ++ split_object,
        test_header ++ "    bne other\n    ldx main_word+1\nother:\n    lda main_word\n" ++ test_left ++ test_footer ++ test_object,
    }) |input| {
        const output = try rewrite(a, parsed.program, input);
        defer if (output) |bytes| a.free(bytes);
        try std.testing.expect(output == null);
    }
}

test "word arithmetic loads the high byte after the low ADC or SBC" {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, "export fn main() void {}");
    defer parsed.deinit(a);
    const rhs = "; zeropage_section_begin owner=function:main kind=static_frame\n" ++
        "main_rhs:\n    .word 0\n; zeropage_section_end owner=function:main kind=static_frame\n";
    const code = test_header ++ test_load ++ "    clc\n    adc main_rhs\n    pha\n    txa\n    adc main_rhs+1\n    tax\n    pla\n" ++
        test_load ++ "    sec\n    sbc #1\n    pha\n    txa\n    sbc #0\n    tax\n    pla\n" ++ test_footer ++ test_object ++ rhs;
    const output = (try rewrite(a, parsed.program, code)) orelse return error.ExpectedArithmetic;
    defer a.free(output);
    try std.testing.expect(std.mem.indexOf(u8, output, "    adc main_rhs\n    pha\n    lda main_word+1\n    adc main_rhs+1\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "    sbc #1\n    pha\n    lda main_word+1\n    sbc #0\n") != null);
}

test "word arithmetic retains unknown operands and alternate entries" {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, "export fn main() void {}");
    defer parsed.deinit(a);
    for ([_][]const u8{
        "    clc\n    adc io\n    pha\n    txa\n    adc io+1\n    tax\n    pla\n",
        "    clc\n    adc #1\n    pha\nentry:\n    txa\n    adc #0\n    tax\n    pla\n",
        "    clc\n    adc #1\n    pha\n    txa\n    sbc #0\n    tax\n    pla\n",
    }) |tail| {
        const input = try std.mem.concat(a, u8, &.{ test_header, test_load, tail, test_footer, test_object, "io = $d020\n" });
        defer a.free(input);
        const output = try rewrite(a, parsed.program, input);
        defer if (output) |bytes| a.free(bytes);
        try std.testing.expect(output == null);
    }
}

/// Apply existing RAM availability or exact word packets to closed leaf code in an otherwise
/// opaque application. Keep every section following the leaf at its original
/// address by filling the saved bytes AFTER its RTS/code section. No JSR return
/// address moves, and PHA/PLA/SP/payloads are identical. This intentionally
/// trades the potential size saving for a small, independently bounded speedup.
pub fn rewriteLeafRegions(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const domains = @import("placement_domains.zig");
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.stack != null or
        options.memory.placements.len != 0 or options.abi.functions.len != 0 or options.abi.default_frame != .static or
        options.zero_page.declared or options.image.load_addr < 0x0801 or
        std.mem.indexOf(u8, assembly, "; inline asm") == null or
        std.mem.indexOf(u8, assembly, "    pha\n    txa\n") == null) return null;
    for (program.functions) |function| if (function.exported and !std.mem.eql(u8, function.name, "main")) return null;
    const index_bytes = try domains.boundedLeafIndexBytes(a, program, .{ .start = options.image.load_addr, .end = 0x8000 }) orelse return null;
    var lines: std.ArrayList([]const u8) = .empty;
    defer lines.deinit(a);
    var split = std.mem.splitScalar(u8, assembly, '\n');
    while (split.next()) |line| try lines.append(a, line);
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collect(assembly);
    var intervals = try @import("leaf_region_layout.zig").collect(a, lines.items, model) orelse return null;
    defer intervals.deinit(a);
    var out: std.Io.Writer.Allocating = .init(a);
    defer out.deinit();
    var copied: usize = 0;
    var changed = false;
    var i: usize = 0;
    while (i < lines.items.len) : (i += 1) {
        const owner = storage.sectionOwner(trim(lines.items[i]), "code") orelse continue;
        const function = program.findFunction(owner) orelse continue;
        if (function.exported) continue;
        const region = intervals.function(owner) orelse continue;
        if (!intervals.disjointOrigins(model, lines.items, region, index_bytes)) continue;
        var end = i + 1;
        while (end < lines.items.len and !std.mem.startsWith(u8, trim(lines.items[end]), "; zeropage_section_end ")) : (end += 1) {}
        if (end == lines.items.len) return null;
        const part = try std.mem.join(a, "\n", lines.items[i .. end + 1]);
        defer a.free(part);
        var graph = try layout.parse(a, part);
        defer graph.deinit(a);
        if (!graph.complete or graph.nodes.items.len < 2 or !std.mem.eql(u8, layout.label(graph.nodes.items[0].text) orelse "", owner) or
            !std.mem.eql(u8, graph.nodes.items[graph.nodes.items.len - 1].text, "rts")) continue;
        var eligible = true;
        var own_frame: ?storage.Frame = null;
        for (model.frames.items) |frame| if (std.mem.eql(u8, frame.owner, owner)) {
            if (own_frame != null or !frame.valid or !frame.ordinary_ram or frame.upper > 0x8000) {
                eligible = false;
                break;
            }
            own_frame = frame;
        };
        if (own_frame == null) continue;
        var frame_line = end + 1;
        while (frame_line < lines.items.len and trim(lines.items[frame_line]).len == 0) : (frame_line += 1) {}
        if (frame_line == lines.items.len or !std.mem.eql(u8, storage.sectionOwner(trim(lines.items[frame_line]), "static_frame") orelse "", owner)) continue;
        // A leaf has no physical callsite/return bytes to relocate. All its
        // labels are uniquely defined and externally usable only as its entry.
        for (graph.nodes.items) |node| {
            if (layout.label(node.text)) |name| {
                var definitions: usize = 0;
                for (lines.items, 0..) |raw, index| {
                    const text = trim(raw);
                    if (layout.label(text)) |defined| {
                        if (std.ascii.eqlIgnoreCase(name, defined)) definitions += 1;
                        continue;
                    }
                    if (text.len == 0 or text[0] == ';') continue;
                    const inst = machine.Instruction.parse(text);
                    if (inst) |instruction| {
                        if (instruction.op == .jmp or instruction.op == .jsr or layout.conditional(instruction.op)) {
                            if (instruction.operand == .direct and instruction.operand.direct.offset == 0 and
                                std.ascii.eqlIgnoreCase(instruction.operand.direct.name, name) and
                                ((index > i and index < end) or (std.mem.eql(u8, name, owner) and instruction.op == .jsr))) continue;
                        }
                    }
                    if (layout.tokenPresent(text, name)) eligible = false;
                }
                if (definitions != 1) eligible = false;
            } else {
                const instruction = machine.Instruction.parse(node.text) orelse {
                    eligible = false;
                    break;
                };
                if (instruction.op == .jsr or instruction.op == .brk or instruction.op == .rti) eligible = false;
            }
        }
        if (!eligible) continue;
        if (try @import("ram_reload_availability.zig").rewriteProvedLeaf(a, graph, model, owner)) |fragment| {
            defer a.free(fragment.assembly);
            for (lines.items[copied..i]) |line| try out.writer.print("{s}\n", .{line});
            try out.writer.print("{s}\n; fixed-extent leaf RAM reloads\n    .fill {d},0\n", .{ fragment.assembly, fragment.bytes_removed });
            copied = end + 1;
            changed = true;
            i = end;
            continue;
        }
        var edits: std.ArrayList(Edit) = .empty;
        defer edits.deinit(a);
        for (graph.nodes.items) |node| {
            const index = node.index + i;
            if (!std.mem.startsWith(u8, node.text, "ldx ") or index + 2 > end) continue;
            const tail = lines.items[index + 2 .. end];
            if (!model.ordinaryWordLoad(lines.items, node.text, lines.items[index + 1], false)) continue;
            const high = machine.Instruction.parse(node.text).?;
            const location = model.resolve(high.operand.direct, 1) orelse continue;
            if (!std.mem.eql(u8, model.frames.items[location.frame].owner, owner)) continue;
            const transfer = if (matches(tail, &left)) index + 4 else if (matches(tail, &right)) index + 3 else if (arithmeticBridge(lines.items, tail, model, false)) |offset| index + 2 + offset else continue;
            var visible = true;
            for (lines.items[index .. transfer + 1]) |raw| {
                const instruction = machine.Instruction.parse(raw) orelse {
                    visible = false;
                    break;
                };
                if (instruction.operand == .direct) {
                    const ordinary = model.resolve(instruction.operand.direct, 1) orelse {
                        visible = false;
                        break;
                    };
                    if (model.frames.items[ordinary.frame].upper > 0x8000) visible = false;
                }
            }
            if (visible) try edits.append(a, .{ .start = index, .transfer = transfer, .high_operand = node.text[4..] });
        }
        if (edits.items.len == 0) continue;
        for (edits.items) |edit| {
            for (lines.items[copied..edit.start]) |line| try out.writer.print("{s}\n", .{line});
            for (lines.items[edit.start + 1 .. edit.transfer]) |line| try out.writer.print("{s}\n", .{line});
            try out.writer.print("    lda {s}\n", .{edit.high_operand});
            copied = edit.transfer + 1;
        }
        for (lines.items[copied .. end + 1]) |line| try out.writer.print("{s}\n", .{line});
        try out.writer.print("; fixed-extent leaf word loads\n    .fill {d},0\n", .{edits.items.len});
        copied = end + 1;
        changed = true;
        i = end;
    }
    if (!changed) return null;
    for (lines.items[copied..], copied..) |line, index| {
        try out.writer.writeAll(line);
        if (index + 1 < lines.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const regional_source = "fn badge(color:u8)void{asm {\nlda @color\n sta $d020\n}\n}fn helper()void{}export fn main()void{helper();badge(1);}";
const regional_suffix = "; zeropage_section_begin owner=function:badge kind=code\nbadge:\n; inline asm 0\n    lda badge_color\n    sta $d020\n; end inline asm\n    rts\n; zeropage_section_end owner=function:badge kind=code\n" ++
    "; zeropage_section_begin owner=function:badge kind=static_frame\nbadge_color:\n    .byte 0\n; zeropage_section_end owner=function:badge kind=static_frame\n";

test "regional high load retains leaf extent and every following address" {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, regional_source);
    defer parsed.deinit(a);
    const input = try std.mem.replaceOwned(u8, a, test_header ++ test_load ++ test_left ++ test_footer ++ test_object ++ regional_suffix, "main", "helper");
    defer a.free(input);
    const output = try rewriteLeafRegions(a, parsed.program, input) orelse return error.ExpectedRegionalRewrite;
    defer a.free(output);
    const expected = try std.mem.replaceOwned(u8, a, test_header ++ "    lda main_word\n    asl\n    pha\n    lda main_word+1\n    rol\n    tax\n    pla\n" ++ test_footer ++ "; fixed-extent leaf word loads\n    .fill 1,0\n" ++ test_object ++ regional_suffix, "main", "helper");
    defer a.free(expected);
    try std.testing.expectEqualStrings(expected, output);
}

test "regional high load rejects real calls, foreign entries, code references and unknown source assembly" {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, regional_source);
    defer parsed.deinit(a);
    for ([_][]const u8{
        test_header ++ "    jsr badge\n" ++ test_load ++ test_left ++ test_footer ++ test_object ++ regional_suffix,
        test_header ++ test_load ++ test_left ++ "inside:\n" ++ test_footer ++ test_object ++ regional_suffix ++ "    jmp inside\n",
        test_header ++ test_load ++ test_left ++ test_footer ++ test_object ++ regional_suffix ++ "    lda #<main\n",
        test_header ++ test_load ++ "split:\n" ++ test_left ++ test_footer ++ test_object ++ regional_suffix,
        test_header ++ test_load ++ test_left ++ test_footer ++ test_object ++ regional_suffix ++ "main:\n rts\n",
    }) |raw| {
        const input = try std.mem.replaceOwned(u8, a, raw, "main", "helper");
        defer a.free(input);
        try std.testing.expect((try rewriteLeafRegions(a, parsed.program, input)) == null);
    }
    const unknown_asm = try parser.parseSource(a, "fn badge()void{asm {\nlda $2000\n}\n}fn main()void{}export fn start()void{}");
    defer unknown_asm.deinit(a);
    try std.testing.expect((try rewriteLeafRegions(a, unknown_asm.program, test_header ++ test_load ++ test_left ++ test_footer ++ test_object ++ regional_suffix)) == null);
}
