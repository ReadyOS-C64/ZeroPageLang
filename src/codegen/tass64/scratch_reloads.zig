const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const image = @import("unreachable_code.zig");
const cfg = @import("cfg_dead_values.zig");

fn loadForStore(op: machine.Op) ?machine.Op {
    return switch (op) {
        .sta => .lda,
        .stx => .ldx,
        .sty => .ldy,
        else => null,
    };
}

fn ownedByte(model: storage.Model, inst: machine.Instruction) ?storage.Location {
    if (inst.operand != .direct) return null;
    const location = model.resolve(inst.operand.direct, 1) orelse return null;
    const frame = model.frames.items[location.frame];
    if (!std.mem.eql(u8, frame.owner, "compiler:scratch")) return null;
    // A store under ROM does not establish what the following load reads.
    if (!(frame.upper <= 0xa000 or (frame.lower >= 0xc000 and frame.upper <= 0xd000))) return null;
    return location;
}

/// Remove only an adjacent same-register reload from compiler-owned ordinary
/// RAM. The store and allocation remain. No caller input assumption is needed,
/// so exported functions are eligible. The load's N/Z must die on every path.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collect(assembly);
    const removed = try a.alloc(bool, graph.raw.items.len);
    defer a.free(removed);
    @memset(removed, false);
    var candidates: usize = 0;
    for (graph.nodes.items, 0..) |node, index| {
        if (index + 1 >= graph.nodes.items.len or node.zone != .code or node.runtime) continue;
        const next = graph.nodes.items[index + 1];
        if (next.zone != .code or next.runtime or next.scope != node.scope) continue;
        const store = machine.Instruction.parse(node.text) orelse continue;
        const expected = loadForStore(store.op) orelse continue;
        const load = machine.Instruction.parse(next.text) orelse continue;
        if (load.op != expected) continue;
        const written = ownedByte(model, store) orelse continue;
        const read = ownedByte(model, load) orelse continue;
        if (!std.meta.eql(written, read)) continue;
        var observed = false;
        for (graph.raw.items[node.index + 1 .. next.index]) |raw| {
            if (std.mem.startsWith(u8, std.mem.trim(u8, raw, " \t\r"), "; zeropage_")) observed = true;
        }
        if (observed) continue;
        removed[next.index] = true;
        candidates += 1;
    }
    if (candidates == 0 or !try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    var query = try cfg.OutputQuery.initWithLiteralIndex(a, assembly);
    defer query.deinit();
    // Never use another disappearing load's N/Z definition as a proof.
    for (removed, 0..) |drop, index| if (drop) query.markRemoved(index);
    var changed = false;
    for (removed, 0..) |*drop, index| {
        if (drop.*) drop.* = try query.deadAfterLine(index, machine.nz);
        changed = changed or drop.*;
    }
    if (!changed) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (graph.raw.items, removed, 0..) |raw, drop, index| {
        if (drop) continue;
        try out.writer.writeAll(raw);
        if (index + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const source = "export fn f() void {} export fn main() void { f(); }";
const header = "* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const footer = "    rts\n; zeropage_section_end owner=function:f kind=code\n";
const scratch = "; zeropage_section_begin owner=compiler kind=scratch\ntmp:\n    .word 0\n; zeropage_section_end owner=compiler kind=scratch\n";

fn check(text: []const u8, body: []const u8, objects: []const u8, expected: ?[]const u8) !void {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ header, body, footer, objects });
    defer a.free(input);
    const result = try rewrite(a, parsed.program, input);
    defer if (result) |v| a.free(v);
    if (expected) |want| {
        const output = try std.mem.concat(a, u8, &.{ header, want, footer, objects });
        defer a.free(output);
        try std.testing.expectEqualStrings(output, result orelse return error.ExpectedReloadRemoval);
    } else try std.testing.expect(result == null);
}

test "scratch reload keeps store and arbitrary exported input registers" {
    try check(source, "    stx tmp+1\n    ldx tmp+1\n    lda #3\n", scratch, "    stx tmp+1\n    lda #3\n");
    try check(source, "    sta tmp\n    lda tmp\n    ldy #5\n", scratch, "    sta tmp\n    ldy #5\n");
    try check(source, "    sty tmp\n    ldy tmp\n    tax\n", scratch, "    sty tmp\n    tax\n");
}

test "scratch reload preserves demanded NZ and flags observed at returns" {
    for ([_][]const u8{ "", "    clc\n", "    beq done\ndone:\n    lda #0\n", "    bpl done\ndone:\n    lda #0\n", "    php\n    pla\n    lda #0\n", "    jsr helper\n    lda #0\n" }) |suffix| {
        const body = try std.mem.concat(std.testing.allocator, u8, &.{ "    stx tmp\n    ldx tmp\n", suffix });
        defer std.testing.allocator.free(body);
        try check(source, body, scratch, null);
    }
}

test "scratch reload proves both CFG continuations and preserves carry branches" {
    try check(source, "    stx tmp\n    ldx tmp\n    bcs other\n    lda #0\n    jmp done\nother:\n    lda #1\ndone:\n", scratch, "    stx tmp\n    bcs other\n    lda #0\n    jmp done\nother:\n    lda #1\ndone:\n");
    try check(source, "    stx tmp\n    ldx tmp\n    bcs other\n    lda #0\n    jmp done\nother:\n    clc\ndone:\n", scratch, null);
}

test "scratch reload cannot use a disappearing NZ kill for another load" {
    try check(source, "    stx tmp\n    ldx tmp\n    sty tmp+1\n    ldy tmp+1\n", scratch, null);
    try check(source, "    stx tmp\n    ldx tmp\n    sty tmp+1\n    ldy tmp+1\n    lda #0\n", scratch, "    stx tmp\n    sty tmp+1\n    lda #0\n");
}

test "scratch reload rejects changed register byte unknown stores and interior events" {
    for ([_][]const u8{
        "    stx tmp\n    lda tmp\n    ldy #0\n",
        "    stx tmp\n    ldx tmp+1\n    lda #0\n",
        "    stx tmp\n    inx\n    ldx tmp\n    lda #0\n",
        "    stx tmp\njoined:\n    ldx tmp\n    lda #0\n",
        "    stx tmp\n; zeropage_private_local_store owner=f binding=x label=f_x byte=0 register=x\n    ldx tmp\n    lda #0\n",
        "    stx tmp,x\n    ldx tmp\n    lda #0\n",
        "    stx tmp\n    ldx tmp,y\n    lda #0\n",
    }) |body| try check(source, body, scratch, null);
}

test "scratch reload requires bounded owned compiler scratch not spelling or equates" {
    const body = "    stx tmp+1\n    ldx tmp+1\n    lda #0\n";
    for ([_][]const u8{
        "tmp = $d020\n",
        "; zeropage_section_begin owner=function:f kind=static_frame\ntmp:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n",
        "; zeropage_section_begin owner=compiler kind=rodata\ntmp:\n    .word 0\n; zeropage_section_end owner=compiler kind=rodata\n",
        "; zeropage_section_begin owner=compiler kind=scratch\ntmp:\n    .byte 0\n; zeropage_section_end owner=compiler kind=scratch\n",
        "; zeropage_section_begin owner=compiler kind=scratch\ntmp:\n    .word 0\n; zeropage_section_end owner=compiler kind=scratch\ntmp = $d020\n",
    }) |objects| try check(source, body, objects, null);
}

test "scratch reload rejects ROM MMIO unknown placement and physical observers" {
    const a = std.testing.allocator;
    const body = "    stx tmp\n    ldx tmp\n    lda #0\n";
    for ([_][]const u8{ "* = $a000\n", "* = $d000\n", "* = $e000\n", ".align 256\n" }) |prefix| {
        const objects = try std.mem.concat(a, u8, &.{ prefix, scratch });
        defer a.free(objects);
        try check(source, body, objects, null);
    }
    for ([_][]const u8{ "0x2000", "0x0100" }) |address| {
        const text = try std.fmt.allocPrint(a, "export fn f() void {{}} export fn main() void {{const p:*volatile u8=@ptrFromInt({s});_=p.*;f();}}", .{address});
        defer a.free(text);
        try check(text, body, scratch, null);
    }
}

test "scratch reload accepts harmless comments and preserves every original label" {
    try check(source, "    stx tmp\n; ordinary annotation\n    ldx tmp\n    lda #0\ndone:\n", scratch, "    stx tmp\n; ordinary annotation\n    lda #0\ndone:\n");
}
