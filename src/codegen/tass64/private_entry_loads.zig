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

const Predecessors = @import("cfg_predecessors.zig").Graph;

// A strict decreasing predecessor order proves this walk is acyclic.
// Never mistake a previously visited loop node for an entry proof. All
// predecessors are checked, including calls/jumps into interior labels.
fn holdsFromEntry(self: *Predecessors, a: std.mem.Allocator, graph: layout.Analysis, model: storage.Model, entry: usize, candidate: usize, load: machine.Instruction) !bool {
    @memset(self.seen, false);
    self.pending.clearRetainingCapacity();
    try self.pending.append(a, candidate);
    self.seen[candidate] = true;
    while (self.pending.pop()) |node| {
        var edge = self.heads[node];
        if (edge == Predecessors.absent) return false;
        while (edge != Predecessors.absent) {
            const p = self.edges.items[edge].from;
            edge = self.edges.items[edge].next;
            if (p == entry) continue; // Every actual incoming JSR is proved separately.
            if (p >= node or p < entry or graph.nodes.items[p].zone != .code or graph.nodes.items[p].runtime or
                graph.nodes.items[p].scope != graph.nodes.items[entry].scope) return false;
            if (!preserves(graph.nodes.items[p].text, model, load)) return false;
            if (!self.seen[p]) {
                self.seen[p] = true;
                try self.pending.append(a, p);
            }
        }
    }
    return true;
}

fn preserves(text: []const u8, model: storage.Model, load: machine.Instruction) bool {
    if (layout.label(text) != null) return true;
    const inst = machine.Instruction.parse(text) orelse return false;
    if (layout.conditional(inst.op) or inst.op == .jmp) return inst.operand == .direct and inst.operand.direct.offset == 0;
    const effect = inst.effects();
    const reg = register(load.op) orelse return false;
    // Reloading the very same value preserves the predicate; it is not a
    // new definition on which the proof depends. The walk still reaches every
    // caller and checks all intervening writes, even if this load disappears.
    if (inst.op == load.op) {
        if (load.operand == .direct and sameByte(model, inst, load)) return true;
        if (load.operand == .immediate and inst.operand == .immediate and
            machine.integer(load.operand.immediate) == machine.integer(inst.operand.immediate)) return true;
    }
    if (effect.barrier or effect.memory == .stack or (effect.reads | effect.writes) & machine.sp != 0 or effect.writes & reg != 0) return false;
    if (effect.memory != .none) {
        const touched = owned(model, inst) orelse return false;
        if (load.operand == .direct and (effect.memory == .write or effect.memory == .read_write)) {
            const target = owned(model, load) orelse return false;
            if (!model.disjoint(touched, 1, target, 1)) return false;
        }
    }
    return true;
}

/// All-static closed programs only. No public ABI or cross-call
/// register promise is added; all actual incoming sites prove each removal.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteInternal(a, program, assembly, .entry);
}

/// Extend caller facts only through complete, acyclic private CFG paths.
/// Keep the existing entry-only pass separate so a conservative simultaneous
/// flag-demand check cannot undo its already-proved removals.
pub fn rewriteWithPaths(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteInternal(a, program, assembly, .paths);
}

/// Substitute only real NMOS transfers carrying the exact loaded byte. Unlike
/// load deletion, these retain the load's full N/Z definition, even when live.
pub fn rewriteTransfers(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteInternal(a, program, assembly, .transfers);
}

const Mode = enum { entry, paths, transfers };
fn transfer(from: machine.Op, to: machine.Op) ?machine.Op {
    return switch (from) {
        .lda => switch (to) {
            .ldx => .tax,
            .ldy => .tay,
            else => null,
        },
        .ldx => if (to == .lda) .txa else null,
        .ldy => if (to == .lda) .tya else null,
        else => null,
    };
}

fn rewriteInternal(a: std.mem.Allocator, program: ast.Program, assembly: []const u8, mode: Mode) !?[]u8 {
    const body_paths = mode != .entry;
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
    var predecessors: ?Predecessors = if (body_paths) try Predecessors.init(a, graph) else null;
    defer if (predecessors) |*p| p.deinit(a);
    const removed = try a.alloc(bool, graph.raw.items.len);
    defer a.free(removed);
    @memset(removed, false);
    const transfers = try a.alloc(?machine.Op, if (mode == .transfers) removed.len else 0);
    defer a.free(transfers);
    @memset(transfers, null);
    var candidates: usize = 0;
    var calls: std.ArrayList(usize) = .empty;
    defer calls.deinit(a);
    for (program.functions) |f| {
        if (reachability.rootReason(program, f) != null) continue;
        const entry = graph.target(f.name) orelse continue;
        const head = graph.nodes.items[entry];
        if (head.zone != .code or head.runtime or head.index == 0 or entry + 1 >= graph.nodes.items.len or !noFallthrough(graph.nodes.items[0..entry])) continue;
        const owner = storage.sectionOwner(std.mem.trim(u8, graph.raw.items[head.index - 1], " \t\r"), "code") orelse continue;
        if (!std.mem.eql(u8, owner, f.name)) continue;
        calls.clearRetainingCapacity();
        var valid = true;
        for (graph.nodes.items, 0..) |incoming, index| {
            if (!layout.tokenPresent(incoming.text, f.name) or index == entry) continue;
            const inst = machine.Instruction.parse(incoming.text) orelse {
                valid = false;
                break;
            };
            if (incoming.zone != .code or incoming.runtime or incoming.scope == head.scope or inst.op != .jsr or inst.operand != .direct or inst.operand.direct.offset != 0 or !std.mem.eql(u8, inst.operand.direct.name, f.name)) {
                valid = false;
                break;
            }
            try calls.append(a, index);
        }
        if (!valid or calls.items.len == 0) continue;
        var index = entry + 1;
        while (index < graph.nodes.items.len and graph.nodes.items[index].scope == head.scope) : (index += 1) {
            if (!body_paths and index != entry + 1) break;
            const node = graph.nodes.items[index];
            if (node.zone != .code or node.runtime) continue;
            const load = machine.Instruction.parse(node.text) orelse continue;
            if (load.op != .lda and load.op != .ldx and load.op != .ldy) continue;
            switch (load.operand) {
                .immediate => |text| if ((machine.integer(text) orelse continue) > 255) continue,
                .direct => if (owned(model, load) == null) continue,
                else => continue,
            }
            if (mode == .transfers) {
                for ([_]machine.Op{ .lda, .ldx, .ldy }) |from| {
                    const op = transfer(from, load.op) orelse continue;
                    var predicate = load;
                    predicate.op = from;
                    valid = true;
                    for (calls.items) |call| if (!matchesIncoming(graph, model, call, predicate)) {
                        valid = false;
                        break;
                    };
                    if (!valid or !try holdsFromEntry(&predecessors.?, a, graph, model, entry, index, predicate)) continue;
                    transfers[node.index] = op;
                    candidates += 1;
                    break;
                }
                continue;
            }
            valid = true;
            for (calls.items) |call| if (!matchesIncoming(graph, model, call, load)) {
                valid = false;
                break;
            };
            if (!valid or (body_paths and !try holdsFromEntry(&predecessors.?, a, graph, model, entry, index, load))) continue;
            removed[node.index] = true;
            candidates += 1;
        }
    }
    if (candidates == 0 or !try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    if (mode == .transfers) {
        var out: std.Io.Writer.Allocating = .init(a);
        errdefer out.deinit();
        for (graph.raw.items, transfers, 0..) |line, replacement, index| {
            if (replacement) |op| {
                try out.writer.print("    {s}", .{@tagName(op)});
            } else try out.writer.writeAll(line);
            if (index + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
        }
        return try out.toOwnedSlice();
    }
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

fn checkPaths(text: []const u8, callers: []const u8, body: []const u8, want: ?[]const u8) !void {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ prefix, callers, between, body, suffix });
    defer a.free(input);
    const result = try rewriteWithPaths(a, parsed.program, input);
    defer if (result) |r| a.free(r);
    if (want) |expected| {
        const full = try std.mem.concat(a, u8, &.{ prefix, callers, between, expected, suffix });
        defer a.free(full);
        try std.testing.expectEqualStrings(full, result orelse return error.ExpectedPrivatePathLoadRemoval);
    } else try std.testing.expect(result == null);
}
const path_caller = "    ldx $c100\n    stx f_p\n    jsr f\n";
test "private path loads use caller X through every actual branch arm" {
    const body = "    cmp #64\n    bcs middle\n    ldx f_p\n    lda #1\n    rts\nmiddle:\n    cmp #160\n    bcs high\n    ldx f_p\n    lda #2\n    rts\nhigh:\n    ldx f_p\n    lda #3\n";
    const want = "    cmp #64\n    bcs middle\n    lda #1\n    rts\nmiddle:\n    cmp #160\n    bcs high\n    lda #2\n    rts\nhigh:\n    lda #3\n";
    try checkPaths(source, path_caller, body, want);
}
test "private path loads require every join predecessor to preserve the byte" {
    const before = "    cmp #0\n    beq other\n    nop\n    jmp join\nother:\n";
    const after = "join:\n    ldx f_p\n    lda #1\n";
    try checkPaths(source, path_caller, before ++ "    clc\n" ++ after, before ++ "    clc\njoin:\n    lda #1\n");
    try checkPaths(source, path_caller, before ++ "    inx\n" ++ after, null);
    try checkPaths(source, path_caller, before ++ "    inc f_p\n" ++ after, null);
}
test "private path loads distinguish disjoint storage from aliased writes" {
    const start = "    lda #3\n    sta f_other\n    cmp #0\n    beq join\n    nop\njoin:\n";
    try checkPaths(source, path_caller, start ++ "    ldx f_p\n    lda #1\n", start ++ "    lda #1\n");
    try checkPaths(source, path_caller, "    stx f_p\n    cmp #0\n    ldx f_p\n    lda #1\n", null);
}
test "private path loads reject alternate internal calls and jumps" {
    const body = "    cmp #0\njoin:\n    ldx f_p\n    lda #1\n";
    try checkPaths(source, path_caller ++ "    jsr join\n", body, null);
    try checkPaths(source, path_caller ++ "    jmp join\n", body, null);
    try checkPaths(source, path_caller, "    jsr join\n" ++ body, null);
}
test "private path loads do not accept visited backedges as entry proofs" {
    try checkPaths(source, path_caller, "top:\n    cmp #0\n    bne top\n    ldx f_p\n    lda #1\n", null);
    try checkPaths(source, path_caller, "    jmp later\nback:\n    ldx f_p\n    lda #1\n    rts\nlater:\n    jmp back\n", null);
}
test "private path loads preserve demanded NZ on either continuation" {
    try checkPaths(source, path_caller, "    cmp #0\n    ldx f_p\n    beq done\n    lda #1\ndone:\n", null);
    try checkPaths(source, path_caller, "    cmp #0\n    ldx f_p\n    php\n    pla\n", null);
}
test "private path loads mark all tentative NZ definitions before demand queries" {
    const caller = "    stx f_p\n    sty f_other\n    jsr f\n";
    const body = "    ldx f_p\n    ldy f_other\n";
    try checkPaths(source, caller, body, null);
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const input = prefix ++ caller ++ between ++ body ++ suffix;
    const old = (try rewrite(a, parsed.program, input)) orelse return error.ExpectedOriginalEntryRemoval;
    defer a.free(old);
    // The production composition retains the old pass before the path pass.
    try std.testing.expect((try rewriteWithPaths(a, parsed.program, old)) == null);
    try std.testing.expect(std.mem.indexOf(u8, old, "    ldx f_p\n") == null);
}
test "private path loads cross a retained same-value reload without depending on it" {
    const before = "    ldx f_p\n    beq join\n    nop\njoin:\n";
    try checkPaths(source, path_caller, before ++ "    ldx f_p\n    lda #1\n", before ++ "    lda #1\n");
    // A local reload can establish the value, but this pass requires the
    // original incoming equivalence too, including through that definition.
    try checkPaths(source, "    stx f_p\n    ldx #9\n    jsr f\n", before ++ "    ldx f_p\n    lda #1\n", null);
}
test "private path loads can elide repeated preserved definitions with one final NZ kill" {
    try checkPaths(source, path_caller, "    ldx f_p\n    cmp #0\n    bcs join\n    ldx f_p\njoin:\n    ldx f_p\n    lda #1\n", "    cmp #0\n    bcs join\njoin:\n    lda #1\n");
    try checkPaths(source, "    ldx #0\n    jsr f\n", "    ldx #$00\n    cmp #0\n    ldx #0\n    lda #1\n", "    cmp #0\n    lda #1\n");
}
test "private path loads retain all caller ABI roots and source observers" {
    const body = "    cmp #0\n    ldx f_p\n    lda #1\n";
    try checkPaths("export fn f(p:u8)u8{return p;} export fn main()void{_=f(7);}", path_caller, body, null);
    try checkPaths("fn f(p:u8)callconv(.static)u8{return p;} export fn main()void{_=f(7);}", path_caller, body, null);
    try checkPaths("fn f(p:u8)callconv(.stack)u8{return p;} export fn main()void{_=f(7);}", path_caller, body, null);
    try checkPaths("fn f(p:u8)u8{return p;} export fn main()void{const p:*volatile u8=@ptrFromInt(0x2000);_=p.*;_=f(7);}", path_caller, body, null);
}
test "private path loads stop at unknown effects calls and stack events" {
    for ([_][]const u8{ "    lda (ptr),y\n", "    sta $c100\n", "    pha\n    pla\n", "    tsx\n", "    jsr helper\n" }) |effect| {
        const body = try std.mem.concat(std.testing.allocator, u8, &.{ effect, "    ldx f_p\n    lda #1\n" });
        defer std.testing.allocator.free(body);
        try checkPaths(source, path_caller, body, null);
    }
}

test "private CFG keeps call fallthrough even when its target is external" {
    const a = std.testing.allocator;
    var graph = try layout.parseForSize(a, prefix ++ "    jsr $ffd2\n    nop\n    rts\n; zeropage_section_end owner=function:main kind=code\n");
    defer graph.deinit(a);
    var predecessors = try Predecessors.init(a, graph);
    defer predecessors.deinit(a);
    const entry = graph.target("main") orelse return error.ExpectedEntry;
    const call = entry + 1;
    var edge = predecessors.heads[call + 1];
    while (edge != Predecessors.absent) {
        if (predecessors.edges.items[edge].from == call) return;
        edge = predecessors.edges.items[edge].next;
    }
    return error.MissingExternalCallFallthrough;
}

fn checkTransfers(text: []const u8, callers: []const u8, body: []const u8, want: ?[]const u8) !void {
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ prefix, callers, between, body, suffix });
    defer a.free(input);
    const result = try rewriteTransfers(a, parsed.program, input);
    defer if (result) |r| a.free(r);
    if (want) |expected| {
        const full = try std.mem.concat(a, u8, &.{ prefix, callers, between, expected, suffix });
        defer a.free(full);
        try std.testing.expectEqualStrings(full, result orelse return error.ExpectedPrivateTransfer);
    } else try std.testing.expect(result == null);
}
test "private transfers use all four legal NMOS register pairs with live NZ" {
    try checkTransfers(source, path_caller, "    lda f_p\n", "    txa\n");
    try checkTransfers(source, "    sty f_p\n    jsr f\n", "    lda f_p\n", "    tya\n");
    try checkTransfers(source, "    sta f_p\n    jsr f\n", "    ldx f_p\n", "    tax\n");
    try checkTransfers(source, "    sta f_p\n    jsr f\n", "    ldy f_p\n", "    tay\n");
    try checkTransfers(source, path_caller, "    lda f_p\n    php\n    pla\n", "    txa\n    php\n    pla\n");
}
test "private transfers preserve live compare branches and carry arithmetic" {
    const body = "    cmp #64\n    bcs other\n    clc\n    lda f_p\n    adc #3\n    rts\nother:\n    lda f_p\n    beq done\n    sec\ndone:\n";
    const want = "    cmp #64\n    bcs other\n    clc\n    txa\n    adc #3\n    rts\nother:\n    txa\n    beq done\n    sec\ndone:\n";
    try checkTransfers(source, path_caller, body, want);
}
test "private transfers do not invent X Y moves or a same-register move" {
    try checkTransfers(source, path_caller, "    ldy f_p\n", null);
    try checkTransfers(source, "    sty f_p\n    jsr f\n", "    ldx f_p\n", null);
    try checkTransfers(source, "    sta f_p\n    jsr f\n", "    lda f_p\n", null);
}
test "private transfers require all callers to provide the source register" {
    try checkTransfers(source, path_caller ++ "    ldx #9\n    jsr f\n", "    lda f_p\n", null);
    try checkTransfers(source, "    stx f_p\n    ldx #9\n    jsr f\n", "    lda f_p\n", null);
}
test "private transfers require every join to preserve source and memory" {
    const start = "    cmp #1\n    beq other\n    nop\n    jmp join\nother:\n";
    const end = "join:\n    lda f_p\n";
    try checkTransfers(source, path_caller, start ++ "    clc\n" ++ end, start ++ "    clc\njoin:\n    txa\n");
    try checkTransfers(source, path_caller, start ++ "    inx\n" ++ end, null);
    try checkTransfers(source, path_caller, start ++ "    inc f_p\n" ++ end, null);
    try checkTransfers(source, path_caller, start ++ "    jsr $ffd2\n" ++ end, null);
}
test "private transfers reject interior external entries and backedges" {
    const body = "    cmp #0\njoin:\n    lda f_p\n";
    try checkTransfers(source, path_caller ++ "    jsr join\n", body, null);
    try checkTransfers(source, path_caller ++ "    jmp join\n", body, null);
    try checkTransfers(source, path_caller, "join:\n    cmp #0\n    bne join\n    lda f_p\n", null);
}
test "private transfers reject unknown memory stack and source-register effects" {
    for ([_][]const u8{ "    inx\n", "    tax\n", "    inc f_p\n", "    sta (ptr),y\n", "    pha\n    pla\n", "    jsr $ffd2\n" }) |effect| {
        const body = try std.mem.concat(std.testing.allocator, u8, &.{ effect, "    lda f_p\n" });
        defer std.testing.allocator.free(body);
        try checkTransfers(source, path_caller, body, null);
    }
    try checkTransfers(source, "    stx $d020\n    jsr f\n", "    lda $d020\n", null);
}
test "private transfers retain public explicit ABI stack and observer roots" {
    for ([_][]const u8{
        "export fn f(p:u8)u8{return p;} export fn main()void{_=f(7);}",
        "fn f(p:u8)callconv(.static)u8{return p;} export fn main()void{_=f(7);}",
        "fn f(p:u8)callconv(.stack)u8{return p;} export fn main()void{_=f(7);}",
        "fn f(p:u8)u8{return p;} export fn main()void{const p:*volatile u8=@ptrFromInt(0x2000);_=p.*;_=f(7);}",
        "fn f(p:u8)u8{return p;} export fn main()void{const p:*volatile u8=@ptrFromInt(0x0100);_=p.*;_=f(7);}",
    }) |text| try checkTransfers(text, path_caller, "    lda f_p\n", null);
}
test "private transfers can use literal byte facts without changing NZ" {
    try checkTransfers(source, "    ldx #$80\n    jsr f\n", "    lda #128\n", "    txa\n");
    try checkTransfers(source, "    ldy #0\n    jsr f\n", "    lda #0\n", "    tya\n");
    try checkTransfers(source, "    ldx #0\n    jsr f\n", "    lda #256\n", null);
}
