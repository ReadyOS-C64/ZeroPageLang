const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const cfg = @import("cfg_dead_values.zig");
const image = @import("unreachable_code.zig");
const private = @import("private_stack_memory.zig");
const frames = @import("frame_layout.zig");

fn trim(line: []const u8) []const u8 {
    return std.mem.trim(u8, line, " \t\r");
}
fn op(line: []const u8, wanted: machine.Op) bool {
    const inst = machine.Instruction.parse(trim(line)) orelse return false;
    return inst.op == wanted and inst.operand == .none;
}
fn resultNZ(inst: machine.Instruction) bool {
    return switch (inst.op) {
        // NMOS decimal ADC/SBC can leave NZ describing an intermediate A;
        // PLA recomputed NZ from the adjusted result. Keep its flag refresh.
        .lda, .txa, .tya, .pla, .@"and", .ora, .eor => true,
        .asl, .lsr, .rol, .ror => inst.effects().writes & machine.a != 0,
        else => false,
    };
}
fn neutral(inst: machine.Instruction) bool {
    if (inst.operand != .immediate) return false;
    const value = machine.integer(inst.operand.immediate) orelse return false;
    return switch (inst.op) {
        .ora, .eor => value == 0,
        .@"and" => value == 255,
        else => false,
    };
}
fn preservesA(inst: machine.Instruction) bool {
    return switch (inst.op) {
        .ldx, .ldy => inst.operand == .immediate and machine.integer(inst.operand.immediate) != null,
        .tax, .tay, .inx, .dex, .iny, .dey, .nop, .clc, .sec, .clv => inst.operand == .none,
        else => false,
    };
}
const Packet = struct { push: usize, pop: usize, discard_body: bool };

// Every accepted packet has one entry, one actual push and its matching pop,
// no call/branch/label/source event, and no memory or SP access in its body.
// Only the free hardware cell written by this temporary loses its old content;
// active return/status bytes, balance, source values and live flags survive.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "    pha\n") == null) return null;
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or
        std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    for (program.functions) |function| if (function.exported and !std.mem.eql(u8, function.name, "main")) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    var packets: std.ArrayList(Packet) = .empty;
    defer packets.deinit(a);
    const raw = graph.raw.items;
    var owner: ?[]const u8 = null;
    var index: usize = 0;
    while (index < raw.len) : (index += 1) {
        const line = trim(raw[index]);
        if (storage.sectionOwner(line, "code")) |name| owner = name;
        if (std.mem.startsWith(u8, line, "; zeropage_section_end ")) owner = null;
        if (owner == null or !op(line, .pha)) continue;
        // A round trip through X or Y restores that register exactly. The
        // original PLA restored A; removing the whole packet retains it.
        if (index + 3 < raw.len and (op(raw[index + 1], .txa) or op(raw[index + 1], .tya))) {
            const copy: machine.Op = if (op(raw[index + 1], .txa)) .tax else .tay;
            var end = index + 2;
            if (machine.Instruction.parse(trim(raw[end]))) |inst| {
                if (neutral(inst)) end += 1;
            }
            if (end + 1 < raw.len and op(raw[end], copy) and op(raw[end + 1], .pla)) {
                try packets.append(a, .{ .push = index, .pop = end + 1, .discard_body = true });
                index = end + 1;
                continue;
            }
        }
        var end = index + 1;
        while (end < raw.len and end <= index + 8) : (end += 1) {
            if (op(raw[end], .pla)) {
                try packets.append(a, .{ .push = index, .pop = end, .discard_body = false });
                index = end;
                break;
            }
            const inst = machine.Instruction.parse(trim(raw[end])) orelse break;
            if (!preservesA(inst)) break;
        }
    }
    if (packets.items.len == 0) return null;
    var stack = options.abi.default_frame != .static;
    for (program.functions) |function| if (frames.effectivePolicy(program, function.name) != .static) {
        stack = true;
    };
    if (stack) {
        if ((try private.prove(a, program, raw)) == null or
            !try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    } else if (!try image.permitsPrivateStackRewrite(a, graph, program)) return null;

    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    defer query.deinit();
    var fixes = try a.alloc(bool, raw.len);
    defer a.free(fixes);
    @memset(fixes, false);
    for (packets.items) |packet| {
        query.markRemoved(packet.push);
        query.markRemoved(packet.pop);
        if (packet.discard_body) for (packet.push + 1..packet.pop) |i| query.markRemoved(i);
    }
    // Close every removed kill before deciding any NZ use. An earlier pop
    // cannot borrow the flag result of a later pop that also disappears.
    var remaining = packets.items.len;
    while (remaining > 0) {
        remaining -= 1;
        const packet = packets.items[remaining];
        var previous = packet.push;
        while (previous > 0 and query.removed[previous - 1]) previous -= 1;
        const before = if (previous > 0) machine.Instruction.parse(trim(raw[previous - 1])) else null;
        var same_nz = if (before) |inst| resultNZ(inst) else false;
        if (!packet.discard_body) for (raw[packet.push + 1 .. packet.pop]) |line| {
            const inst = machine.Instruction.parse(trim(line)).?;
            if (inst.effects().writes & machine.nz != 0) same_nz = inst.op == .tax or inst.op == .tay;
        };
        // If the original PLA's NZ is live and not already known to reflect
        // A, keep its exact flag result with ORA #0 (5 cycles faster than the
        // push/pop, with no size growth). Never weaken a source flag consumer.
        if (!same_nz and !try query.deadAfterLine(packet.pop, machine.nz)) {
            fixes[packet.pop] = true;
            // The replacement ORA #0 kills NZ just as the original PLA did.
            // Retain that kill for earlier queries; output still emits ORA.
            query.restoreLine(packet.pop);
        }
    }
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (raw, 0..) |line, i| {
        if (fixes[i]) try out.writer.writeAll("    ora #0") else if (!query.removed[i]) try out.writer.writeAll(line) else continue;
        if (i + 1 < raw.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const source = "fn f(v:u16)u16{return v;}export fn main()void{_=f(7);}";
const head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const tail = "    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_v:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
fn expectBody(body: []const u8, expected: ?[]const u8) !void {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const input = try std.mem.concat(ta, u8, &.{ head, body, tail });
    defer ta.free(input);
    const result = try rewrite(ta, parsed.program, input);
    defer if (result) |v| ta.free(v);
    if (expected) |middle| {
        const wanted = try std.mem.concat(ta, u8, &.{ head, middle, tail });
        defer ta.free(wanted);
        try std.testing.expectEqualStrings(wanted, result orelse return error.ExpectedTemporaryElision);
    } else try std.testing.expect(result == null);
}
test "dead hardware temporaries preserve live NZ with an exact identity when necessary" {
    try expectBody("    pha\n    pla\n", "    ora #0\n");
    try expectBody("    lda f_v\n    pha\n    pla\n", "    lda f_v\n");
    try expectBody("    lda f_v\n    cmp #0\n    pha\n    pla\n", "    lda f_v\n    cmp #0\n    ora #0\n");
    try expectBody("    pha\n    ldx #0\n    pla\n    lda f_v\n", "    ldx #0\n    lda f_v\n");
    try expectBody("    pha\n    ldx #0\n    pla\n", "    ldx #0\n    ora #0\n");
    try expectBody("    pha\n    tax\n    pla\n", "    tax\n");
}
test "dead hardware temporaries eliminate neutral high byte round trips" {
    for ([_][]const u8{ "txa\n    tax", "txa\n    ora #0\n    tax", "txa\n    and #255\n    tax", "tya\n    eor #0\n    tay" }) |body| {
        const text = try std.fmt.allocPrint(ta, "    lda f_v\n    pha\n    {s}\n    pla\n", .{body});
        defer ta.free(text);
        try expectBody(text, "    lda f_v\n");
    }
    try expectBody("    pha\n    txa\n    ora #0\n    tax\n    pla\n", "    ora #0\n");
    try expectBody("    lda f_v\n    pha\n    txa\n    ora #1\n    tax\n    pla\n", null);
}
test "dead hardware temporaries close all removed flag kills before querying earlier packets" {
    try expectBody("    cmp #0\n    pha\n    pla\n    pha\n    pla\n", "    cmp #0\n    ora #0\n");
    try expectBody("    cmp #0\n    pha\n    ldx #0\n    pla\n    pha\n    pla\n", "    cmp #0\n    ldx #0\n    ora #0\n");
    try expectBody("    lda f_v\n    pha\n    pla\n    pha\n    pla\n", "    lda f_v\n");
}
test "dead hardware temporaries retain adjusted-result NZ after decimal-capable arithmetic" {
    try expectBody("    adc #1\n    pha\n    pla\n", "    adc #1\n    ora #0\n");
    try expectBody("    sbc #1\n    pha\n    pla\n", "    sbc #1\n    ora #0\n");
}
test "dead hardware temporaries do not cross source events entries flags calls or memory" {
    for ([_][]const u8{ "entry:", "; zeropage_private_parameter_store caller=main owner=f binding=v label=f_v byte=0 register=a", "jsr f", "php", "plp", "tsx", "txs", "lda #0", "sta f_v", "ldx $100", "ldx f_v", "ldx (f_v),y", "bne f", "; unknown" }) |middle| {
        const text = try std.fmt.allocPrint(ta, "    pha\n    {s}\n    pla\n", .{middle});
        defer ta.free(text);
        try expectBody(text, null);
    }
    // The pop's old kill cannot prove its own NZ dead around a loop.
    try expectBody("loop:\n    pha\n    pla\n    bne loop\n", "loop:\n    ora #0\n    bne loop\n");
}
test "dead hardware temporaries reject public module placement and observed hardware" {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const input = head ++ "    lda f_v\n    pha\n    pla\n" ++ tail;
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
    var placements = [_]ast.MemoryPlacement{.{ .name = "cold", .region_name = "window", .functions = &.{"f"} }};
    program.zeropage_options.memory.placements = &placements;
    try std.testing.expect((try rewrite(ta, program, input)) == null);
    for ([_][]const u8{ "0x100", "0x2000" }) |address| {
        const observed_source = try std.fmt.allocPrint(ta, "fn f(v:u16)u16{{return v;}}export fn main()void{{const p:*volatile u8=@ptrFromInt({s});_=p.*;_=f(7);}}", .{address});
        defer ta.free(observed_source);
        const observed = try parser.parseSource(ta, observed_source);
        defer observed.deinit(ta);
        try std.testing.expect((try rewrite(ta, observed.program, input)) == null);
    }
    try std.testing.expect((try rewrite(ta, parsed.program, head ++ "; inline asm\n    pha\n    pla\n" ++ tail)) == null);
}
