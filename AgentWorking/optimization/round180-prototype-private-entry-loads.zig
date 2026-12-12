const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const reachability = @import("reachability.zig");
const image = @import("unreachable_code.zig");
const cfg = @import("cfg_dead_values.zig");

fn register(op: machine.Op) ?u16 {
    return switch (op) {
        .lda, .sta => machine.a,
        .ldx, .stx => machine.x,
        .ldy, .sty => machine.y,
        else => null,
    };
}
fn owned(model: storage.Model, inst: machine.Instruction) ?storage.Location {
    if (inst.operand != .direct) return null;
    const loc = model.resolve(inst.operand.direct, 1) orelse return null;
    const frame = model.frames.items[loc.frame];
    return if (frame.lower >= 0x200 and frame.upper <= 0xa000) loc else null;
}
fn sameByte(model: storage.Model, one: machine.Instruction, two: machine.Instruction) bool {
    const left = owned(model, one) orelse return false;
    const right = owned(model, two) orelse return false;
    return std.meta.eql(left, right);
}
fn noFallthrough(nodes: []const layout.Line) bool {
    var n = nodes.len;
    while (n != 0) {
        n -= 1;
        if (nodes[n].zone == .data) continue;
        if (layout.label(nodes[n].text) != null) return false;
        const inst = machine.Instruction.parse(nodes[n].text) orelse return false;
        return inst.op == .rts or inst.op == .jmp;
    }
    return false;
}

// Establish this exact byte immediately before the actual JSR. No fact crosses
// a control/label, stack event, unknown instruction or ambiguous memory effect.
// Other-register loads and disjoint owned stores may intervene. The JSR itself
// changes only PC/SP and physical stack, disjoint from these ordinary cells.
fn matchesIncoming(graph: layout.Analysis, model: storage.Model, call: usize, load: machine.Instruction) bool {
    const reg = register(load.op) orelse return false;
    var n = call;
    while (n != 0) {
        n -= 1;
        const node = graph.nodes.items[n];
        if (node.zone != .code or node.runtime or node.scope != graph.nodes.items[call].scope) return false;
        const inst = machine.Instruction.parse(node.text) orelse return false;
        const effect = inst.effects();
        if (effect.barrier or effect.memory == .stack or effect.reads & machine.sp != 0 or effect.writes & machine.sp != 0) return false;
        if (load.operand == .immediate and register(inst.op) == reg and (inst.op == .lda or inst.op == .ldx or inst.op == .ldy)) {
            if (inst.operand != .immediate) return false;
            return machine.integer(inst.operand.immediate) == machine.integer(load.operand.immediate);
        }
        if (load.operand == .direct and (effect.memory == .write or effect.memory == .read_write)) {
            const written = owned(model, inst) orelse return false;
            const target = owned(model, load) orelse return false;
            if (!model.disjoint(written, 1, target, 1))
                return (inst.op == .sta or inst.op == .stx or inst.op == .sty) and register(inst.op) == reg and sameByte(model, inst, load);
        }
        if (effect.writes & reg != 0) return false;
        if (effect.memory != .none and owned(model, inst) == null) return false;
    }
    return false;
}

/// Prototype: all-static closed programs only. No public ABI or cross-call
/// register promise is added; all actual incoming sites prove each removal.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or options.abi.default_frame != .static) return null;
    for (options.abi.functions) |policy| if (policy.frame != .static) return null;
    for (program.functions) |f| if (f.exported and !std.mem.eql(u8, f.name, "main")) return null;
    if (std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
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
    for (program.functions) |f| {
        if (reachability.rootReason(program, f) != null) continue;
        const entry = graph.target(f.name) orelse continue;
        const head = graph.nodes.items[entry];
        if (head.zone != .code or head.runtime or head.index == 0 or entry + 1 >= graph.nodes.items.len or !noFallthrough(graph.nodes.items[0..entry])) continue;
        const owner = storage.sectionOwner(std.mem.trim(u8, graph.raw.items[head.index - 1], " \t\r"), "code") orelse continue;
        if (!std.mem.eql(u8, owner, f.name)) continue;
        const node = graph.nodes.items[entry + 1];
        if (node.scope != head.scope or node.zone != .code or node.runtime) continue;
        const load = machine.Instruction.parse(node.text) orelse continue;
        if (load.op != .lda and load.op != .ldx and load.op != .ldy) continue;
        switch (load.operand) {
            .immediate => |text| if ((machine.integer(text) orelse continue) > 255) continue,
            .direct => if (owned(model, load) == null) continue,
            else => continue,
        }
        var calls: usize = 0;
        var valid = true;
        for (graph.nodes.items, 0..) |incoming, index| {
            if (!layout.tokenPresent(incoming.text, f.name) or index == entry) continue;
            const inst = machine.Instruction.parse(incoming.text) orelse {
                valid = false;
                break;
            };
            if (incoming.zone != .code or incoming.runtime or incoming.scope == head.scope or inst.op != .jsr or inst.operand != .direct or inst.operand.direct.offset != 0 or !std.mem.eql(u8, inst.operand.direct.name, f.name) or !matchesIncoming(graph, model, index, load)) {
                valid = false;
                break;
            }
            calls += 1;
        }
        if (valid and calls != 0) {
            removed[node.index] = true;
            candidates += 1;
        }
    }
    if (candidates == 0 or !try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    var query = try cfg.OutputQuery.initWithLiteralIndex(a, assembly);
    defer query.deinit();
    for (removed, 0..) |drop, index| if (drop) query.markRemoved(index);
    var changed = false;
    for (removed, 0..) |*drop, index| {
        if (drop.*) drop.* = try query.deadAfterLine(index, machine.nz);
        changed = changed or drop.*;
    }
    if (!changed) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (graph.raw.items, removed, 0..) |line, drop, index| {
        if (!drop) try out.writer.writeAll(line);
        if (!drop and index + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const source = "fn f(p:u8) u8{return p+1;} export fn main() void{_=f(7);}";
const prefix = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n";
const between = "    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const suffix = "    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_p:\n    .byte 0\nf_other:\n    .byte 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
fn check(text: []const u8, callers: []const u8, body: []const u8, want: ?[]const u8) !void {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ prefix, callers, between, body, suffix });
    defer a.free(input);
    const result = try rewrite(a, parsed.program, input);
    defer if (result) |r| a.free(r);
    if (want) |expected| {
        const full = try std.mem.concat(a, u8, &.{ prefix, callers, between, expected, suffix });
        defer a.free(full);
        try std.testing.expectEqualStrings(full, result orelse return error.ExpectedEntryLoadRemoval);
    } else try std.testing.expect(result == null);
}
test "private entry load proves actual caller store and keeps all parameter memory" {
    try check(source, "    lda $c100\n    sta f_p\n    jsr f\n", "    lda f_p\n    cmp #64\n", "    cmp #64\n");
    try check(source, "    lda $c100\n    sta f_p\n    ldx f_other\n    stx f_other\n    jsr f\n", "    lda f_p\n    cmp #64\n", "    cmp #64\n");
}
test "private entry immediate load follows actual register through argument setup" {
    try check(source, "    ldx #0\n    lda f_p\n    sta f_other\n    txa\n    jsr f\n", "    ldx #$00\n    lda f_p\n", "    lda f_p\n");
}
test "private entry load requires every call edge to agree" {
    try check(source, "    sta f_p\n    jsr f\n    sta f_p\n    jsr f\n", "    lda f_p\n    cmp #3\n", "    cmp #3\n");
    try check(source, "    sta f_p\n    jsr f\n    lda #9\n    jsr f\n", "    lda f_p\n    cmp #3\n", null);
}
test "private entry load retains demanded flags and arbitrary external entries" {
    for ([_][]const u8{ "    lda f_p\n", "    lda f_p\n    php\n    pla\n", "    lda f_p\n    beq again\nagain:\n    lda #3\n" }) |body| try check(source, "    sta f_p\n    jsr f\n", body, null);
    try check("export fn f(p:u8)u8{return p;} export fn main()void{_=f(7);}", "    sta f_p\n    jsr f\n", "    lda f_p\n    cmp #3\n", null);
    try check("fn f(p:u8)callconv(.static)u8{return p;} export fn main()void{_=f(7);}", "    sta f_p\n    jsr f\n", "    lda f_p\n    cmp #3\n", null);
}
test "private entry load rejects alternate entry recursion and fallthrough" {
    try check(source, "    sta f_p\n    jmp f\n", "    lda f_p\n    cmp #3\n", null);
    try check(source, "    sta f_p\n    jsr f\n", "    lda f_p\n    cmp #3\n    sta f_p\n    jsr f\n", null);
    try check(source, "    sta f_p\n    jsr f\n", "alias:\n    lda f_p\n    cmp #3\n", null);
}
test "private entry load keeps changed registers aliases unknown effects and CFG joins" {
    for ([_][]const u8{ "    lda #9\n", "    stx f_p\n", "    inc f_p\n", "    sta (ptr),y\n", "    pha\n    pla\n", "    jsr helper\n", "again:\n", "; inline asm\n; end inline asm\n" }) |effect| {
        const caller = try std.mem.concat(std.testing.allocator, u8, &.{ "    sta f_p\n", effect, "    jsr f\n" });
        defer std.testing.allocator.free(caller);
        try check(source, caller, "    lda f_p\n    cmp #3\n", null);
    }
}

test "private entry load rejects real address aliases and fallthrough" {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const original = prefix ++ "    sta f_p\n    jsr f\n" ++ between ++ "    lda f_p\n    cmp #3\n" ++ suffix;
    const fallthrough = try std.mem.replaceOwned(u8, a, original, "    rts\n; zeropage_section_end owner=function:main", "    nop\n; zeropage_section_end owner=function:main");
    defer a.free(fallthrough);
    try std.testing.expect((try rewrite(a, parsed.program, fallthrough)) == null);
    for ([_][]const u8{ "table:\n    .word f\n", "alias = f\n" }) |escape| {
        const input = try std.mem.concat(a, u8, &.{ original, escape });
        defer a.free(input);
        try std.testing.expect((try rewrite(a, parsed.program, input)) == null);
    }
}

test "private entry load excludes mixed stack programs and source physical observers" {
    try check("fn f(p:u8)callconv(.stack)u8{return p;} export fn main()void{_=f(7);}", "    sta f_p\n    jsr f\n", "    lda f_p\n    cmp #3\n", null);
    const a = std.testing.allocator;
    for ([_][]const u8{ "0x2000", "0x0100" }) |address| {
        const text = try std.fmt.allocPrint(a, "fn f(p:u8)u8{{return p+1;}} export fn main()void{{const p:*volatile u8=@ptrFromInt({s});_=p.*;_=f(7);}}", .{address});
        defer a.free(text);
        try check(text, "    sta f_p\n    jsr f\n", "    lda f_p\n    cmp #3\n", null);
    }
}

test "private entry load keeps nonowned and visible ROM reads" {
    try check(source, "    sta $d020\n    jsr f\n", "    lda $d020\n    cmp #3\n", null);
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const input = try std.mem.replaceOwned(u8, a, prefix ++ "    sta f_p\n    jsr f\n" ++ between ++ "    lda f_p\n    cmp #3\n" ++ suffix, "$2000", "$a000");
    defer a.free(input);
    try std.testing.expect((try rewrite(a, parsed.program, input)) == null);
}
