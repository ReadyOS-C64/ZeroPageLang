const std = @import("std");
const ast = @import("../../ast.zig");
const cfg = @import("cfg_dead_values.zig");
const layout = @import("branch_layout.zig");
const machine = @import("instruction.zig");
const private = @import("private_stack_memory.zig");
const image = @import("unreachable_code.zig");
const storage = @import("storage_model.zig");

const Kind = enum { return_save, high_store, word_cells };
const Plan = struct { first: usize, end: usize, kind: Kind, scratch_x: bool = false, refresh_nz: bool = false };
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, trim(a), b);
}
fn arenaStore(inst: machine.Instruction, domain: private.Domain) bool {
    if (inst.op != .sta) return false;
    return switch (inst.operand) {
        .address => |address| address >= domain.start and address < domain.end,
        else => false,
    };
}
fn pointerStore(inst: machine.Instruction) bool {
    return inst.op == .sta and inst.operand == .direct and inst.operand.direct.offset >= 0 and inst.operand.direct.offset < 2 and
        (same(inst.operand.direct.name, "zeropage_stack_sp") or same(inst.operand.direct.name, "zeropage_stack_fp"));
}
fn returnSave(lines: []const []const u8, first: usize, domain: private.Domain) ?Plan {
    if (!same(lines[first], "pha")) return null;
    var at = first + 1;
    var stores: usize = 0;
    while (at + 1 < lines.len and stores < 8) {
        const load = machine.Instruction.parse(trim(lines[at])) orelse return null;
        const store = machine.Instruction.parse(trim(lines[at + 1])) orelse return null;
        if (load.op != .lda or load.operand != .immediate or (machine.integer(load.operand.immediate) orelse return null) > 255 or
            (!arenaStore(store, domain) and !pointerStore(store))) return null;
        stores += 1;
        at += 2;
        if (at < lines.len and same(lines[at], "pla")) return .{ .first = first, .end = at + 1, .kind = .return_save };
    }
    return null;
}
fn highStore(lines: []const []const u8, first: usize, domain: private.Domain) ?Plan {
    if (first + 2 >= lines.len or !same(lines[first], "txa") or !same(lines[first + 1], "iny")) return null;
    const store = machine.Instruction.parse(trim(lines[first + 2])) orelse return null;
    if (!arenaStore(store, domain)) return null;
    return .{ .first = first, .end = first + 3, .kind = .high_store };
}

fn ownedReturnCells(a: std.mem.Allocator, assembly: []const u8) !bool {
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collect(assembly);
    const low = model.resolveObject(.{ .name = "zeropage_stack_ret_lo" }, 1) orelse return false;
    const high = model.resolveObject(.{ .name = "zeropage_stack_ret_hi" }, 1) orelse return false;
    if (!model.disjoint(low, 1, high, 1)) return false;
    for ([_]storage.Location{ low, high }) |loc| {
        const frame = model.frames.items[loc.frame];
        if (!frame.valid or !frame.ordinary_ram or !same(frame.owner, "compiler:scratch") or frame.lower < 0x200 or frame.upper > 0xa000) return false;
    }
    return true;
}

// Keep the complete AX publication. Between it and its exact reload, every
// native instruction is an immediate A load or a store to the independently
// certified private arena/ZP pointers, physically apart from both return cells.
// Thus X and the saved low A remain available without a memory-value guess.
fn wordCells(lines: []const []const u8, first: usize, domain: private.Domain) ?Plan {
    if (first + 5 >= lines.len or !same(lines[first], "sta zeropage_stack_ret_lo") or !same(lines[first + 1], "stx zeropage_stack_ret_hi")) return null;
    var at = first + 2;
    var stores: usize = 0;
    while (at + 1 < lines.len and stores < 8) {
        const load = machine.Instruction.parse(trim(lines[at])) orelse return null;
        const store = machine.Instruction.parse(trim(lines[at + 1])) orelse return null;
        if (load.op != .lda or load.operand != .immediate or (machine.integer(load.operand.immediate) orelse return null) > 255 or
            (!arenaStore(store, domain) and !pointerStore(store))) return null;
        stores += 1;
        at += 2;
        if (at + 1 < lines.len and same(lines[at], "lda zeropage_stack_ret_lo") and same(lines[at + 1], "ldx zeropage_stack_ret_hi"))
            return .{ .first = first, .end = at + 2, .kind = .word_cells };
    }
    return null;
}

/// Select dead X/Y for fixed private frame stores while retaining the returned
/// A/AX, or store an actual X high byte directly. All memory writes remain ordered
/// and identical. Source consumers participate in liveness, and real ABI/SP,
/// capacity/overflow/link state and every frame allocation stay intact.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (program.zeropage_module != null or program.zeropage_options.modules != null or
        program.zeropage_options.memory.placements.len != 0 or program.zeropage_options.stack == null or
        std.mem.indexOf(u8, assembly, "zeropage_test6502_expect_stack_") != null) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    const domain = (try private.prove(a, program, graph.raw.items)) orelse return null;
    if (!try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
    defer query.deinit();
    const word_cells_owned = if (std.mem.indexOf(u8, assembly, "sta zeropage_stack_ret_lo") != null)
        try ownedReturnCells(a, assembly)
    else
        false;
    var plans: std.ArrayList(Plan) = .empty;
    defer plans.deinit(a);
    var cursor = graph.nodes.items.len;
    var limit = graph.raw.items.len;
    while (cursor != 0) {
        cursor -= 1;
        const node = graph.nodes.items[cursor];
        if (node.zone != .code or node.runtime or node.index >= limit) continue;
        var plan = returnSave(graph.raw.items, node.index, domain) orelse highStore(graph.raw.items, node.index, domain) orelse
            (if (word_cells_owned) wordCells(graph.raw.items, node.index, domain) else null) orelse continue;
        if (plan.end > limit) continue;
        switch (plan.kind) {
            .return_save => {
                if (try query.deadAfterLine(plan.end - 1, machine.y)) {
                    plan.scratch_x = false;
                } else if (try query.deadAfterLine(plan.end - 1, machine.x)) {
                    plan.scratch_x = true;
                } else continue;
                plan.refresh_nz = !try query.deadAfterLine(plan.end - 1, machine.nz);
            },
            .high_store => if (!try query.deadAfterLine(plan.end - 1, machine.a)) continue,
            .word_cells => {
                if (!try query.deadAfterLine(plan.end - 1, machine.y)) continue;
                plan.refresh_nz = !try query.deadAfterLine(plan.end - 1, machine.nz);
            },
        }
        try plans.append(a, plan);
        // Replacement loads no longer kill A, and its stores no longer consume
        // A. A conservative closed entry prevents earlier edits from relying
        // on either obsolete effect, including through a loop backedge.
        for (plan.first..plan.end) |raw| query.markRemoved(raw);
        query.closeEntry(plan.first);
        limit = plan.first;
    }
    if (plans.items.len == 0) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    var copied: usize = 0;
    var index = plans.items.len;
    while (index != 0) {
        index -= 1;
        const plan = plans.items[index];
        for (graph.raw.items[copied..plan.first]) |line| try out.writer.print("{s}\n", .{line});
        switch (plan.kind) {
            .return_save => {
                const reg = if (plan.scratch_x) "x" else "y";
                var at = plan.first + 1;
                while (at < plan.end - 1) : (at += 2) {
                    try out.writer.print("    ld{s}{s}\n    st{s}{s}\n", .{ reg, trim(graph.raw.items[at])[3..], reg, trim(graph.raw.items[at + 1])[3..] });
                }
                if (plan.refresh_nz) try out.writer.writeAll("    ora #0\n");
            },
            .high_store => try out.writer.print("{s}\n    stx {s}\n", .{ graph.raw.items[plan.first + 1], trim(graph.raw.items[plan.first + 2])[4..] }),
            .word_cells => {
                try out.writer.print("{s}\n{s}\n", .{ graph.raw.items[plan.first], graph.raw.items[plan.first + 1] });
                var at = plan.first + 2;
                while (at < plan.end - 2) : (at += 2) {
                    try out.writer.print("    ldy{s}\n    sty{s}\n", .{ trim(graph.raw.items[at])[3..], trim(graph.raw.items[at + 1])[3..] });
                }
                // INX/DEX restores exactly the old LDX-high N/Z, for every
                // byte including FF/00, preserving AX/C/V/D/I and all memory.
                if (plan.refresh_nz) try out.writer.writeAll("    inx\n    dex\n");
            },
        }
        copied = plan.end;
    }
    for (graph.raw.items[copied..], copied..) |line, raw| {
        try out.writer.writeAll(line);
        if (raw + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    const result = try out.toOwnedSlice();
    errdefer a.free(result);
    var final = try layout.parseForSize(a, result);
    defer final.deinit(a);
    if (!final.complete or !try image.permitsPrivateStackRewriteWithOverflowTrap(a, final, program)) {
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
const save = "    pha\n    lda #$0b\n    sta zeropage_stack_sp\n    lda #$00\n    sta zeropage_stack_fp\n    pla\n";
const selected = "    ldy #$0b\n    sty zeropage_stack_sp\n    ldy #$00\n    sty zeropage_stack_fp\n";
fn expect(text: []const u8, body: []const u8, expected: ?[]const u8) !void {
    const parsed = try parser.parseSource(ta, text);
    defer parsed.deinit(ta);
    const input = try std.mem.concat(ta, u8, &.{ prefix, body, suffix });
    defer ta.free(input);
    const result = try rewrite(ta, parsed.program, input);
    defer if (result) |s| ta.free(s);
    if (expected) |s| {
        const want = try std.mem.concat(ta, u8, &.{ prefix, s, suffix });
        defer ta.free(want);
        try std.testing.expectEqualStrings(want, result orelse return error.ExpectedStackRegisterPacket);
    } else try std.testing.expect(result == null);
}
test "stack register packets retain return A through immediate pointer stores using dead Y" {
    try expect(source, save ++ "    tay\n", selected ++ "    tay\n");
    try expect(source, save ++ "    adc #0\n    tay\n", selected ++ "    adc #0\n    tay\n");
}
test "stack register packets keep exact low-byte NZ refresh when consumed" {
    const tail = "    beq done\n    nop\ndone:\n    ldy #1\n";
    try expect(source, save ++ tail, selected ++ "    ora #0\n" ++ tail);
}
test "stack register packets can use dead X while Y remains observable" {
    const tail = "    beq done\n    sty $c805\ndone:\n    ldx #0\n";
    try expect(source, save ++ tail, "    ldx #$0b\n    stx zeropage_stack_sp\n    ldx #$00\n    stx zeropage_stack_fp\n    ora #0\n" ++ tail);
}
test "stack register packets select the actual X high byte into the same arena cell" {
    const tail = "    lda #9\n";
    try expect(source, "    txa\n    iny\n    sta $c805\n" ++ tail, "    iny\n    stx $c805\n" ++ tail);
    try expect(source, "    txa\n    iny\n    sta $c805\n    sta $c806\n", null);
}
test "stack register packets retain live registers flags source consumers and alternate entries" {
    for ([_][]const u8{
        save,
        "    pha\nentry:\n    lda #0\n    sta zeropage_stack_sp\n    pla\n    tay\n",
        "    pha\n    lda #0\n    sta zeropage_stack_sp\n    pla\n    sty $c805\n",
        save ++ "    ; zeropage_private_arena_store owner=main binding=x offset=0 width=1 fp=51200 byte=0 register=y\n    tay\n",
        save ++ "    ; zeropage_future_annotation\n    tay\n",
        "    txa\nentry:\n    iny\n    sta $c805\n    lda #0\n",
        "    txa\n    iny\n    sta $c805\n    ; zeropage_private_arena_store owner=main binding=x offset=0 width=1 fp=51200 byte=0 register=a\n    lda #0\n",
    }) |body| try expect(source, body, null);
}
test "stack register packets reject nonliteral extra effects and unowned destinations" {
    for ([_][]const u8{
        "    pha\n    lda $c800\n    sta zeropage_stack_sp\n    pla\n    tay\n",
        "    pha\n    lda #0\n    sta $d020\n    pla\n    tay\n",
        "    pha\n    lda #0\n    sta $01ff\n    pla\n    tay\n",
        "    pha\n    lda #0\n    sta unknown\n    pla\n    tay\n",
        "    pha\n    lda #0\n    sta zeropage_stack_sp+2\n    pla\n    tay\n",
        "    pha\n    lda #0\n    sta zeropage_stack_sp\n    jsr f\n    pla\n    tay\n",
        "    txa\n    iny\n    sta $c900\n    lda #0\n",
        "    txa\n    iny\n    sta $d020\n    lda #0\n",
    }) |body| try expect(source, body, null);
}
test "stack register packets protect public image hardware and arena observers" {
    const public = try std.mem.replaceOwned(u8, ta, source, "fn f(", "export fn f(");
    defer ta.free(public);
    try expect(public, save ++ "    tay\n", null);
    for ([_][]const u8{ "0x2005", "0x0105", "0xc805" }) |address| {
        const replacement = try std.fmt.allocPrint(ta, "const p:*volatile u8=@ptrFromInt({s});_=p.*;_=f(7);", .{address});
        defer ta.free(replacement);
        const observing = try std.mem.replaceOwned(u8, ta, source, "_=f(7);", replacement);
        defer ta.free(observing);
        try expect(observing, save ++ "    tay\n", null);
    }
}

const return_storage = "; zeropage_section_begin owner=compiler kind=scratch lifetime=static address=near\nzeropage_stack_ret_lo:\n    .byte 0\nzeropage_stack_ret_hi:\n    .byte 0\n; zeropage_section_end owner=compiler kind=scratch\n";
const word_packet = "    sta zeropage_stack_ret_lo\n    stx zeropage_stack_ret_hi\n    lda #7\n    sta zeropage_stack_sp\n    lda zeropage_stack_ret_lo\n    ldx zeropage_stack_ret_hi\n";
const word_selected = "    sta zeropage_stack_ret_lo\n    stx zeropage_stack_ret_hi\n    ldy #7\n    sty zeropage_stack_sp\n";
fn expectWord(body: []const u8, storage_text: []const u8, expected: ?[]const u8) !void {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const input = try std.mem.concat(ta, u8, &.{ prefix, body, suffix, storage_text });
    defer ta.free(input);
    const result = try rewrite(ta, parsed.program, input);
    defer if (result) |s| ta.free(s);
    if (expected) |s| {
        const want = try std.mem.concat(ta, u8, &.{ prefix, s, suffix, storage_text });
        defer ta.free(want);
        try std.testing.expectEqualStrings(want, result orelse return error.ExpectedWordRegisterPacket);
    } else try std.testing.expect(result == null);
}
test "stack register packets keep full word publications and use dead Y through cleanup" {
    try expectWord(word_packet ++ "    tay\n", return_storage, word_selected ++ "    tay\n");
    const tail = "    beq done\n    nop\ndone:\n    ldy #1\n";
    try expectWord(word_packet ++ tail, return_storage, word_selected ++ "    inx\n    dex\n" ++ tail);
    const two = "    sta zeropage_stack_ret_lo\n    stx zeropage_stack_ret_hi\n    lda #255\n    sta $c8ff\n    lda #200\n    sta zeropage_stack_fp+1\n    lda zeropage_stack_ret_lo\n    ldx zeropage_stack_ret_hi\n    tay\n";
    try expectWord(two, return_storage, "    sta zeropage_stack_ret_lo\n    stx zeropage_stack_ret_hi\n    ldy #255\n    sty $c8ff\n    ldy #200\n    sty zeropage_stack_fp+1\n    tay\n");
}
test "stack register packets reject live word scratch and uncertain storage or packet topology" {
    for ([_][]const u8{
        word_packet ++ "    sty $c805\n",
        word_packet ++ "    ; zeropage_private_arena_store owner=main binding=x offset=0 width=1 fp=51200 byte=0 register=y\n    tay\n",
        word_packet ++ "    ; zeropage_future_annotation\n    tay\n",
        "    sta zeropage_stack_ret_lo\nentry:\n    stx zeropage_stack_ret_hi\n    lda #7\n    sta zeropage_stack_sp\n    lda zeropage_stack_ret_lo\n    ldx zeropage_stack_ret_hi\n    tay\n",
    }) |body| try expectWord(body, return_storage, null);
    for ([_][2][]const u8{
        .{ "lda #7", "lda $c800" },
        .{ "lda #7", "lda #256" },
        .{ "sta zeropage_stack_sp", "sta zeropage_stack_ret_hi" },
        .{ "sta zeropage_stack_sp", "sta $c900" },
        .{ "sta zeropage_stack_sp", "sta $d020" },
        .{ "sta zeropage_stack_sp", "sta zeropage_stack_sp+2" },
        .{ "lda #7", "packet_entry:\n    lda #7" },
    }) |edit| {
        const body = try std.mem.replaceOwned(u8, ta, word_packet ++ "    tay\n", edit[0], edit[1]);
        defer ta.free(body);
        try expectWord(body, return_storage, null);
    }
    try expectWord(word_packet ++ "    tay\n", "", null);
    const alias = try std.mem.replaceOwned(u8, ta, return_storage, "zeropage_stack_ret_lo:\n    .byte 0\n", "zeropage_stack_ret_lo:\n");
    defer ta.free(alias);
    try expectWord(word_packet ++ "    tay\n", alias, null);
    const unowned = try std.mem.replaceOwned(u8, ta, return_storage, "owner=compiler kind=scratch", "owner=function:main kind=static_frame");
    defer ta.free(unowned);
    try expectWord(word_packet ++ "    tay\n", unowned, null);
}
test "stack register packets bind actual complete word benchmark without source narrowing" {
    var arena = std.heap.ArenaAllocator.init(ta);
    defer arena.deinit();
    const a = arena.allocator();
    const text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/calls/xor_stack.zp64", a, .limited(65536));
    const parsed = try parser.parseSource(a, text);
    const original = try std.json.Stringify.valueAlloc(a, parsed.program, .{});
    const before = try @import("pipeline.zig").emitBeforeStackRegisterPacketsForTest(a, parsed.program);
    const after = try rewrite(a, parsed.program, before) orelse return error.ExpectedActualWordPacket;
    try std.testing.expectEqualStrings(original, try std.json.Stringify.valueAlloc(a, parsed.program, .{}));
    try std.testing.expectEqual(std.mem.count(u8, before, "    sta zeropage_stack_ret_lo\n"), std.mem.count(u8, after, "    sta zeropage_stack_ret_lo\n"));
    try std.testing.expectEqual(std.mem.count(u8, before, "    stx zeropage_stack_ret_hi\n"), std.mem.count(u8, after, "    stx zeropage_stack_ret_hi\n"));
    try std.testing.expect(std.mem.count(u8, after, "    lda zeropage_stack_ret_lo\n") < std.mem.count(u8, before, "    lda zeropage_stack_ret_lo\n"));
}
