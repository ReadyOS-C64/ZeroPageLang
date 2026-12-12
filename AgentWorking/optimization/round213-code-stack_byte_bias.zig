const std = @import("std");
const ast = @import("../../ast.zig");
const cfg = @import("cfg_dead_values.zig");
const layout = @import("branch_layout.zig");
const machine = @import("instruction.zig");
const private = @import("private_stack_memory.zig");
const storage = @import("storage_model.zig");
const image = @import("unreachable_code.zig");
const Plan = struct { first: usize, low: u8, high: u8, keep_y: bool, clear_c: bool, clear_v: bool, refresh_nz: bool, label: usize };
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, std.mem.trim(u8, a, " \t\r"), b);
}
fn immediate(text: []const u8, op: machine.Op) ?u8 {
    const inst = machine.Instruction.parse(text) orelse return null;
    if (inst.op != op or inst.operand != .immediate) return null;
    return std.math.cast(u8, machine.integer(inst.operand.immediate) orelse return null);
}
fn ordinary(inst: machine.Instruction, domain: private.Domain, model: storage.Model) bool {
    if (inst.op != .lda) return false;
    return switch (inst.operand) {
        .immediate => (machine.integer(inst.operand.immediate) orelse return false) <= 255,
        .address => |address| address >= domain.start and address < domain.end,
        .direct => |ref| blk: {
            const location = model.resolve(ref, 1) orelse break :blk false;
            const frame = model.frames.items[location.frame];
            break :blk frame.valid and frame.ordinary_ram and frame.lower >= 0x200 and frame.upper <= 0xa000;
        },
        else => false,
    };
}

/// Form the actual high byte from a constant and the low ADC carry, rather
/// than spilling low A to execute a high ADC round trip. High constants0..8
/// preserve this identity even for NMOS decimal ADC and invalid low BCD bytes.
/// Complete original AX values, live flags/Y and all memory/call/frame events
/// remain real. A small resident growth budget permits faster stack packets.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.stack == null or options.memory.placements.len != 0 or
        std.mem.indexOf(u8, assembly, "zeropage_test6502_expect_stack_") != null) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    const domain = (try private.prove(a, program, graph.raw.items)) orelse return null;
    if (!try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    defer query.deinit();
    var plans: std.ArrayList(Plan) = .empty;
    defer plans.deinit(a);
    const lines = graph.raw.items;
    var cursor = graph.nodes.items.len;
    var limit = lines.len;
    var serial: usize = 0;
    while (cursor != 0) {
        cursor -= 1;
        const node = graph.nodes.items[cursor];
        const first = node.index;
        if (node.zone != .code or node.runtime or first + 9 > limit or immediate(node.text, .ldx) != 0) continue;
        const part = lines[first..][0..9];
        const load = machine.Instruction.parse(part[1]) orelse continue;
        if (!ordinary(load, domain, model) or !same(part[2], "clc") or !same(part[5], "txa") or !same(part[7], "tax")) continue;
        const low = immediate(part[3], .adc) orelse continue;
        const high = immediate(part[6], .adc) orelse continue;
        if (high > 8) continue;
        const stack = same(part[4], "pha") and same(part[8], "pla");
        if (!stack and !(same(part[4], "tay") and same(part[8], "tya"))) continue;
        const keep_y = !stack and !try query.deadAfterLine(first + 8, machine.y);
        const clear_c = !try query.deadAfterLine(first + 8, machine.c);
        const clear_v = !try query.deadAfterLine(first + 8, machine.v);
        const refresh_nz = !try query.deadAfterLine(first + 8, machine.nz);
        const extra = @intFromBool(keep_y) + @as(usize, @intFromBool(clear_c)) + @intFromBool(clear_v) + @intFromBool(refresh_nz);
        // Worst-case new branch cost is four cycles (BCC not taken + INX).
        // Reject a TAY packet unless both low-carry outcomes are no slower.
        if (10 + 2 * extra > (if (stack) @as(usize, 19) else 16)) continue;
        while (true) : (serial += 1) {
            const label = try std.fmt.allocPrint(a, "zeropage_stack_bias_carry_{d}", .{serial});
            defer a.free(label);
            if (graph.target(label) == null) break;
        }
        try plans.append(a, .{ .first = first, .low = low, .high = high, .keep_y = keep_y, .clear_c = clear_c, .clear_v = clear_v, .refresh_nz = refresh_nz, .label = serial });
        serial += 1;
        for (first..first + 9) |raw| query.markRemoved(raw);
        query.closeEntry(first);
        limit = first;
    }
    if (plans.items.len == 0) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    var copied: usize = 0;
    var index = plans.items.len;
    while (index != 0) {
        index -= 1;
        const p = plans.items[index];
        for (lines[copied..p.first]) |line| try out.writer.print("{s}\n", .{line});
        try out.writer.print("{s}\n    clc\n    adc #{d}\n", .{ lines[p.first + 1], p.low });
        if (p.keep_y) try out.writer.writeAll("    tay\n");
        try out.writer.print("    ldx #{d}\n    bcc zeropage_stack_bias_carry_{d}\n    inx\nzeropage_stack_bias_carry_{d}:\n", .{ p.high, p.label, p.label });
        if (p.clear_c) try out.writer.writeAll("    clc\n");
        if (p.clear_v) try out.writer.writeAll("    clv\n");
        if (p.refresh_nz) try out.writer.writeAll("    ora #0\n");
        copied = p.first + 9;
    }
    for (lines[copied..], copied..) |line, raw| {
        try out.writer.writeAll(line);
        if (raw + 1 < lines.len) try out.writer.writeByte('\n');
    }
    const result = try out.toOwnedSlice();
    errdefer a.free(result);
    var final = try layout.parseForSize(a, result);
    defer final.deinit(a);
    const before = (try image.residentLayoutUpperBound(a, assembly)) orelse {
        a.free(result);
        return null;
    };
    const after = (try image.residentLayoutUpperBound(a, result)) orelse {
        a.free(result);
        return null;
    };
    if (!final.complete or after > before + 32 or after > options.image.address_limit or !try image.permitsPrivateStackRewriteWithOverflowTrap(a, final, program)) {
        a.free(result);
        return null;
    }
    return result;
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const source = "memory {region frames:c64 at 0xc800 size 256;stack in frames;image prg {address_limit=0xc000;}} fn f(p:u8)callconv(.stack)u8{return p;} export fn main()void{_=f(7);}";
const prefix = "* = $2000\nzeropage_stack_sp = $f7\nzeropage_stack_fp = $f9\n; zeropage_section_begin owner=function:main kind=code\nmain:\n";
const suffix = "    rts\n; zeropage_section_end owner=function:main kind=code\n";
const packet = "    ldx #0\n    lda $c802\n    clc\n    adc #3\n    pha\n    txa\n    adc #0\n    tax\n    pla\n";
fn check(body: []const u8, expected: ?[]const u8) !void {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const input = try std.mem.concat(ta, u8, &.{ prefix, body, suffix });
    defer ta.free(input);
    const result = try rewrite(ta, parsed.program, input);
    defer if (result) |s| ta.free(s);
    if (expected) |text| {
        const want = try std.mem.concat(ta, u8, &.{ prefix, text, suffix });
        defer ta.free(want);
        try std.testing.expectEqualStrings(want, result orelse return error.ExpectedByteBias);
    } else try std.testing.expect(result == null);
}
test "stack byte bias retains complete AX Y and live raw flags" {
    try check(packet, "    lda $c802\n    clc\n    adc #3\n    ldx #0\n    bcc zeropage_stack_bias_carry_0\n    inx\nzeropage_stack_bias_carry_0:\n    clc\n    clv\n    ora #0\n");
}
test "stack byte bias omits only dead register flag restores" {
    try check(packet ++ "    clc\n    clv\n    ora #1\n", "    lda $c802\n    clc\n    adc #3\n    ldx #0\n    bcc zeropage_stack_bias_carry_0\n    inx\nzeropage_stack_bias_carry_0:\n    clc\n    clv\n    ora #1\n");
}
test "stack byte bias protects decimal high9 and indexed unowned or alternate input" {
    for ([_][2][]const u8{
        .{ "adc #0", "adc #9" },         .{ "ldx #0", "ldx #1" },               .{ "lda $c802", "lda $d012" },
        .{ "lda $c802", "lda $c802,x" }, .{ "    txa\n", "entry:\n    txa\n" },
    }) |edit| {
        const changed = try std.mem.replaceOwned(u8, ta, packet, edit[0], edit[1]);
        defer ta.free(changed);
        try check(changed, null);
    }
}
test "stack byte bias keeps live Y and declines a slower all-live TAY selection" {
    const first = try std.mem.replaceOwned(u8, ta, packet, "pha", "tay");
    defer ta.free(first);
    const second = try std.mem.replaceOwned(u8, ta, first, "pla", "tya");
    defer ta.free(second);
    try check(second, null);
    const kills = "    clc\n    clv\n    ora #0\n    ldy #5\n";
    const input = try std.mem.concat(ta, u8, &.{ second, kills });
    defer ta.free(input);
    try check(input, "    lda $c802\n    clc\n    adc #3\n    ldx #0\n    bcc zeropage_stack_bias_carry_0\n    inx\nzeropage_stack_bias_carry_0:\n" ++ kills);
}

test "stack byte bias accepts equivalent literal zero spellings" {
    const hex = try std.mem.replaceOwned(u8, ta, packet, "ldx #0", "ldx #$00");
    defer ta.free(hex);
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const input = try std.mem.concat(ta, u8, &.{ prefix, hex, suffix });
    defer ta.free(input);
    const result = (try rewrite(ta, parsed.program, input)) orelse return error.ExpectedHexZero;
    defer ta.free(result);
    try std.testing.expect(std.mem.indexOf(u8, result, "zeropage_stack_bias_carry_0:") != null);
}
