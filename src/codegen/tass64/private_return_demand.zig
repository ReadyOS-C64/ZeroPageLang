const std = @import("std");
const ast = @import("../../ast.zig");
const cfg = @import("cfg_dead_values.zig");
const layout = @import("branch_layout.zig");
const machine = @import("instruction.zig");
const storage = @import("storage_model.zig");
const reachability = @import("reachability.zig");

const absent = std.math.maxInt(usize);
pub const tracked = machine.a | machine.x | machine.y | machine.sp | machine.flags;
// Deliberately retain AX, SP and mode bits at every source return, including
// byte/void returns. This is demand analysis, not a new calling convention.
pub const eligible = machine.y | machine.c | machine.v | machine.nz;
const Call = struct { line: usize, entry: usize, scope: usize };

/// Context-insensitive, conservative native liveness. A known JSR reaches its
/// actual emitted body; each private RTS reaches every actual caller's next
/// instruction. Unioning contexts admits extra paths, never loses a real one.
/// Unknown effects, entries and source events expose all surviving state.
/// Callers must independently prove the
/// image/observer domain and the identity of any proposed replacement.
pub const Demand = struct {
    allocator: std.mem.Allocator,
    query: cfg.OutputQuery,
    entries: []usize,
    protected: []bool,
    frame_root: []bool,
    live: []u16,
    returns: []u16,
    calls: std.ArrayList(Call) = .empty,
    dirty: bool = true,

    pub fn init(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !Demand {
        return initMode(a, program, assembly, false);
    }

    /// Frame selection retains a function, but Y is caller-clobbered.
    /// Admit only that register at otherwise private, called frame roots.
    pub fn initPrivateY(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !Demand {
        return initMode(a, program, assembly, true);
    }

    fn initMode(a: std.mem.Allocator, program: ast.Program, assembly: []const u8, private_y: bool) !Demand {
        var query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
        errdefer query.deinit();
        const count = query.analysis.nodes.items.len + 1;
        const entries = try a.alloc(usize, count);
        errdefer a.free(entries);
        @memset(entries, absent);
        const protected = try a.alloc(bool, count);
        errdefer a.free(protected);
        @memset(protected, true);
        const frame_root = try a.alloc(bool, count);
        errdefer a.free(frame_root);
        @memset(frame_root, false);
        const live = try a.alloc(u16, count);
        errdefer a.free(live);
        const returns = try a.alloc(u16, count);
        errdefer a.free(returns);
        @memset(returns, 0);
        var result: Demand = .{ .allocator = a, .query = query, .entries = entries, .protected = protected, .frame_root = frame_root, .live = live, .returns = returns };
        errdefer result.calls.deinit(a);
        var graph = try layout.parseForSize(a, assembly);
        defer graph.deinit(a);
        if (!graph.complete) return result;
        for (program.functions) |function| {
            const target = query.analysis.targets.get(function.name) orelse continue;
            if (!target.unique or target.scope == 0 or target.index == 0) continue;
            const owner = storage.sectionOwner(query.analysis.nodes.items[target.index - 1].text, "code") orelse continue;
            if (!std.mem.eql(u8, owner, function.name)) continue;
            // Duplicate owners/entries or unexpected aliases do not create a
            // private calling domain. Layout indices differ from raw indices.
            var found: ?usize = null;
            for (graph.nodes.items, 0..) |node, i| if (node.index == target.index) {
                found = i;
                break;
            };
            const index = found orelse continue;
            const head = graph.nodes.items[index];
            if (head.zone != .code or head.runtime or entries[target.scope] != absent) continue;
            entries[target.scope] = target.index;
            const previous = if (index != 0) graph.nodes.items[index - 1] else null;
            const terminated = if (previous) |node| blk: {
                if (node.zone == .data) break :blk true;
                const inst = machine.Instruction.parse(node.text) orelse break :blk false;
                break :blk inst.op == .rts or inst.op == .jmp;
            } else false;
            const reason = reachability.rootReason(program, function);
            frame_root[target.scope] = private_y and reason != null and std.mem.eql(u8, reason.?, "explicit_abi_policy");
            protected[target.scope] = !terminated or (reason != null and !frame_root[target.scope]);
        }
        // Any non-call entry, unresolved control, or code-address observer
        // protects the affected return. Known internal branches stay local.
        const nodes = query.analysis.nodes.items;
        for (nodes, 0..) |node, raw| {
            if (node.boundary or node.label or node.text.len == 0 or node.text[0] == ';') continue;
            const inst = node.instruction;
            if (inst != null and (inst.?.op == .jsr or inst.?.op == .jmp or layout.conditional(inst.?.op))) {
                const control = inst.?;
                if (control.operand != .direct or control.operand.direct.offset != 0) {
                    @memset(protected, true);
                    continue;
                }
                const target = query.analysis.targets.get(control.operand.direct.name) orelse {
                    @memset(protected, true);
                    continue;
                };
                if (!target.unique or target.scope == 0) {
                    @memset(protected, true);
                    continue;
                }
                if (control.op == .jsr and entries[target.scope] == target.index and entries[node.scope] != absent) {
                    try result.calls.append(a, .{ .line = raw, .entry = target.index, .scope = target.scope });
                } else if (control.op == .jsr or target.scope != node.scope) protected[target.scope] = true;
                continue;
            }
            var labels = query.analysis.targets.iterator();
            while (labels.next()) |label| {
                if (label.value_ptr.scope != 0 and layout.tokenPresent(node.text, label.key_ptr.*)) protected[label.value_ptr.scope] = true;
            }
        }
        for (entries, 0..) |entry, scope| {
            if (entry == absent) continue;
            var incoming = false;
            for (result.calls.items) |call| if (call.scope == scope) {
                incoming = true;
                break;
            };
            if (!incoming) protected[scope] = true;
        }
        return result;
    }

    pub fn deinit(self: *Demand) void {
        self.calls.deinit(self.allocator);
        self.allocator.free(self.entries);
        self.allocator.free(self.protected);
        self.allocator.free(self.frame_root);
        self.allocator.free(self.live);
        self.allocator.free(self.returns);
        self.query.deinit();
    }
    pub fn markRemoved(self: *Demand, raw: usize) void {
        self.query.markRemoved(raw);
        self.dirty = true;
    }
    pub fn restoreLine(self: *Demand, raw: usize) void {
        self.query.restoreLine(raw);
        self.dirty = true;
    }
    pub fn closeEntry(self: *Demand, raw: usize) void {
        self.query.closeEntry(raw);
        self.dirty = true;
    }

    fn next(self: *Demand, raw: usize) u16 {
        const nodes = self.query.analysis.nodes.items;
        if (raw + 1 >= nodes.len or nodes[raw + 1].scope != nodes[raw].scope) return tracked;
        return self.live[raw + 1];
    }
    fn returned(self: *Demand, scope: usize) u16 {
        if (self.protected[scope]) return tracked;
        var mask: u16 = tracked & ~(if (self.frame_root[scope]) machine.y else eligible);
        for (self.calls.items) |call| if (call.scope == scope) {
            mask |= self.next(call.line);
        };
        return mask;
    }
    fn transfer(self: *Demand, raw: usize) u16 {
        const node = self.query.analysis.nodes.items[raw];
        if (node.boundary or node.scope == 0) return tracked;
        const source = node.source_reads;
        if (self.query.removed[raw] or node.label or node.text.len == 0 or node.text[0] == ';') return source | self.next(raw);
        const inst = node.instruction orelse return tracked;
        if (inst.op == .rts) return source | self.returned(node.scope);
        if (inst.op == .jsr) {
            for (self.calls.items) |call| if (call.line == raw) {
                return source | machine.sp | self.live[call.entry];
            };
            return tracked;
        }
        if (inst.op == .jmp or layout.conditional(inst.op)) {
            if (inst.operand != .direct or inst.operand.direct.offset != 0) return tracked;
            const target = self.query.analysis.targets.get(inst.operand.direct.name) orelse return tracked;
            if (!target.unique or target.scope != node.scope) return tracked;
            return source | inst.effects().reads | self.live[target.index] | (if (inst.op == .jmp) @as(u16, 0) else self.next(raw));
        }
        const effect = inst.effects();
        if (effect.barrier) return tracked;
        return source | effect.reads | (self.next(raw) & ~effect.writes);
    }
    pub fn refresh(self: *Demand) void {
        if (!self.dirty) return;
        @memset(self.live, 0);
        var changed = true;
        while (changed) {
            changed = false;
            var raw = self.query.analysis.nodes.items.len;
            while (raw != 0) {
                raw -= 1;
                const mask = self.transfer(raw);
                std.debug.assert(mask | self.live[raw] == mask);
                if (mask != self.live[raw]) {
                    self.live[raw] = mask;
                    changed = true;
                }
            }
        }
        for (self.returns, 0..) |*mask, scope| mask.* = eligible & ~self.returned(scope);
        self.dirty = false;
    }
    pub fn deadAtReturn(self: *Demand, raw: usize) u16 {
        if (raw >= self.query.analysis.nodes.items.len) return 0;
        self.refresh();
        return self.returns[self.query.analysis.nodes.items[raw].scope];
    }
    /// For a non-control instruction, include both callee entries and
    /// return continuations in the proof of its dead outputs.
    pub fn deadAcrossCalls(self: *Demand, raw: usize, mask: u16) bool {
        if (raw >= self.live.len or mask & ~eligible != 0) return false;
        const node = self.query.analysis.nodes.items[raw];
        if (node.scope == 0 or node.boundary or self.protected[node.scope]) return false;
        const inst = node.instruction orelse return false;
        if (inst.effects().barrier or layout.conditional(inst.op)) return false;
        self.refresh();
        return self.next(raw) & mask == 0;
    }
    /// The local CFG proof never crosses a call or scope. Apply only this
    /// anchor's computed return mask, then reset the legacy query's default.
    pub fn deadAfterLine(self: *Demand, raw: usize, mask: u16) !bool {
        self.query.setDeadAtReturn(self.deadAtReturn(raw));
        defer self.query.setDeadAtReturn(0);
        return self.query.deadAfterLine(raw, mask);
    }
};

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const pre = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n";
fn section(comptime name: []const u8, comptime body: []const u8) []const u8 {
    return "; zeropage_section_begin owner=function:" ++ name ++ " kind=code\n" ++ name ++ ":\n" ++ body ++ "    rts\n; zeropage_section_end owner=function:" ++ name ++ " kind=code\n";
}
fn fixture(source: []const u8, assembly: []const u8) !Demand {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    return Demand.init(ta, parsed.program, assembly);
}
fn line(d: Demand, name: []const u8) usize {
    return d.query.analysis.targets.get(name).?.index;
}

test "return demand unions branches and every actual caller" {
    const text = pre ++ "    jsr f\n    bcc yes\n    ldy #0\n    jmp done\nyes:\n    tya\ndone:\n    jsr f\n    clc\n    clv\n    ldy #0\n    lda #0\n    rts\n; zeropage_section_end owner=function:main kind=code\n" ++ (comptime section("f", "    lda #1\n"));
    var d = try fixture("fn f()u8{return 1;} export fn main()void{_=f();_=f();}", text);
    defer d.deinit();
    const dead = d.deadAtReturn(line(d, "f"));
    try std.testing.expectEqual(@as(u16, machine.v | machine.nz), dead);
    try std.testing.expectEqual(@as(u16, 0), d.deadAtReturn(line(d, "main")));
}

test "return demand follows actual incoming register reads through nested calls" {
    const text = pre ++ "    jsr f\n    jsr g\n    ldy #0\n    clc\n    clv\n    lda #0\n    rts\n; zeropage_section_end owner=function:main kind=code\n" ++ (comptime section("f", "    lda #1\n")) ++ (comptime section("g", "    tya\n"));
    var d = try fixture("fn f()u8{return 1;} fn g()u8{return 2;} export fn main()void{_=f();_=g();}", text);
    defer d.deinit();
    try std.testing.expect(d.deadAtReturn(line(d, "f")) & machine.y == 0);
    try std.testing.expectEqual(@as(u16, eligible), d.deadAtReturn(line(d, "g")));
}

test "return demand finds a real callee overwrite without assuming ABI clobbers" {
    const text = pre ++ "    jsr f\n    jsr g\n    sty $c000\n    clc\n    clv\n    lda #0\n    rts\n; zeropage_section_end owner=function:main kind=code\n" ++ (comptime section("f", "    lda #1\n")) ++ (comptime section("g", "    ldy #7\n    lda #1\n"));
    var d = try fixture("fn f()u8{return 1;} fn g()u8{return 2;} export fn main()void{_=f();_=g();}", text);
    defer d.deinit();
    try std.testing.expect(d.deadAtReturn(line(d, "f")) & machine.y != 0);
    try std.testing.expect(d.deadAtReturn(line(d, "g")) & machine.y == 0);
}

test "return demand invalidates caller overwrite after removal and closed entry" {
    const text = pre ++ "    jsr f\nkill:\n    ldy #0\n    clc\n    clv\n    lda #0\n    rts\n; zeropage_section_end owner=function:main kind=code\n" ++ (comptime section("f", "    lda #1\n"));
    var d = try fixture("fn f()u8{return 1;} export fn main()void{_=f();}", text);
    defer d.deinit();
    const f = line(d, "f");
    const kill = line(d, "kill") + 1;
    try std.testing.expect(d.deadAtReturn(f) & machine.y != 0);
    d.markRemoved(kill);
    try std.testing.expect(d.deadAtReturn(f) & machine.y == 0);
    d.restoreLine(kill);
    try std.testing.expect(d.deadAtReturn(f) & machine.y != 0);
    d.closeEntry(kill);
    try std.testing.expectEqual(@as(u16, 0), d.deadAtReturn(f));
}

test "return demand protects configured exported and noncall entries" {
    const body = pre ++ "    jsr f\n    ldy #0\n    clc\n    clv\n    lda #0\n    rts\n; zeropage_section_end owner=function:main kind=code\n";
    for ([_][]const u8{
        "fn f()callconv(.static)u8{return 1;} export fn main()void{_=f();}",
        "export fn f()u8{return 1;} export fn main()void{_=f();}",
    }) |source| {
        var d = try fixture(source, body ++ (comptime section("f", "    lda #1\n")));
        defer d.deinit();
        try std.testing.expectEqual(@as(u16, 0), d.deadAtReturn(line(d, "f")));
    }
    var alias = try fixture("fn f()u8{return 1;} export fn main()void{_=f();}", body ++ (comptime section("f", "middle:\n    lda #1\n")) ++ "; zeropage_section_begin owner=function:g kind=code\ng:\n    jsr middle\n    rts\n; zeropage_section_end owner=function:g kind=code\n");
    defer alias.deinit();
    try std.testing.expectEqual(@as(u16, 0), alias.deadAtReturn(line(alias, "f")));
}

test "return demand honors source publication and unknown producer notes" {
    for ([_][]const u8{
        "; zeropage_private_local_store owner=main binding=value label=main_value byte=0 register=y\n",
        "; zeropage_unrecognized value=y\n",
    }) |note| {
        const text = try std.mem.concat(ta, u8, &.{ pre, "    jsr f\n", note, "    ldy #0\n    clc\n    clv\n    lda #0\n    rts\n; zeropage_section_end owner=function:main kind=code\n", (comptime section("f", "    lda #1\n")) });
        defer ta.free(text);
        var d = try fixture("fn f()u8{return 1;} export fn main()void{_=f();}", text);
        defer d.deinit();
        try std.testing.expect(d.deadAtReturn(line(d, "f")) & machine.y == 0);
    }
}

test "return demand recursive fixed point retains distant reads and register results" {
    const text = pre ++ "    jsr f\n    sty $c000\n    clc\n    clv\n    lda #0\n    rts\n; zeropage_section_end owner=function:main kind=code\n" ++ (comptime section("f", "    beq exit\n    jsr f\nexit:\n    lda #1\n"));
    var d = try fixture("fn f()u8{return 1;} export fn main()void{_=f();}", text);
    defer d.deinit();
    const f = line(d, "f");
    try std.testing.expect(d.deadAtReturn(f) & machine.y == 0);
    try std.testing.expect(d.deadAtReturn(f) & (machine.a | machine.x | machine.sp | machine.i | machine.d) == 0);
    try std.testing.expect(!try d.deadAfterLine(f + 1, machine.a));
}

test "return demand propagates removal of a nested callee overwrite" {
    const text = pre ++ "    jsr f\n    jsr g\n    sty $c000\n    clc\n    clv\n    lda #0\n    rts\n; zeropage_section_end owner=function:main kind=code\n" ++ (comptime section("f", "    lda #1\n")) ++ (comptime section("g", "    ldy #7\n    lda #1\n"));
    var d = try fixture("fn f()u8{return 1;} fn g()u8{return 2;} export fn main()void{_=f();_=g();}", text);
    defer d.deinit();
    const f = line(d, "f");
    const kill = line(d, "g") + 1;
    try std.testing.expect(d.deadAtReturn(f) & machine.y != 0);
    d.markRemoved(kill);
    try std.testing.expect(d.deadAtReturn(f) & machine.y == 0);
    d.restoreLine(kill);
    try std.testing.expect(d.deadAtReturn(f) & machine.y != 0);
    d.closeEntry(kill);
    try std.testing.expectEqual(@as(u16, 0), d.deadAtReturn(f));
}

test "return demand preserves Y read before a loop overwrite" {
    const head = pre ++ "    jsr f\nloop:\n";
    const tail = "    jmp loop\n; zeropage_section_end owner=function:main kind=code\n" ++ (comptime section("f", "    lda #1\n"));
    var read_first = try fixture("fn f()u8{return 1;} export fn main()void{_=f();}", head ++ "    sty $c000\n    ldy #7\n" ++ tail);
    defer read_first.deinit();
    var kill_first = try fixture("fn f()u8{return 1;} export fn main()void{_=f();}", head ++ "    ldy #7\n    sty $c000\n" ++ tail);
    defer kill_first.deinit();
    try std.testing.expect(read_first.deadAtReturn(line(read_first, "f")) & machine.y == 0);
    try std.testing.expect(kill_first.deadAtReturn(line(kill_first, "f")) & machine.y != 0);
}

test "return demand pins unknown call address observer and fallthrough entries" {
    const kill = "    ldy #0\n    clc\n    clv\n    lda #0\n";
    const main_end = "    rts\n; zeropage_section_end owner=function:main kind=code\n";
    const helper = (comptime section("f", "    lda #1\n"));
    for ([_][]const u8{
        pre ++ "    jsr f\n    jsr $ffd2\n" ++ kill ++ main_end ++ helper,
        pre ++ "    jsr f\n" ++ kill ++ main_end ++ helper ++ "observed:\n    .word f\n",
        pre ++ "    jsr f\n" ++ kill ++ "    nop\n; zeropage_section_end owner=function:main kind=code\n" ++ helper,
        pre ++ "    jsr f\n" ++ kill ++ main_end ++ helper ++ "opaque:\n    jsr foreign\n    rts\nforeign:\n    rts\n",
    }) |text| {
        var d = try fixture("fn f()u8{return 1;} export fn main()void{_=f();}", text);
        defer d.deinit();
        try std.testing.expectEqual(@as(u16, 0), d.deadAtReturn(line(d, "f")));
    }
}

test "return demand physical status consumers precede their own writes" {
    const end = "    clc\n    clv\n    ldy #0\n    lda #0\n    rts\n; zeropage_section_end owner=function:main kind=code\n" ++ (comptime section("f", "    lda #1\n"));
    for ([_][]const u8{ "    php\n    pla\n", "    adc #0\n", "    rol\n" }) |consumer| {
        const text = try std.mem.concat(ta, u8, &.{ pre, "    jsr f\n", consumer, end });
        defer ta.free(text);
        var d = try fixture("fn f()u8{return 1;} export fn main()void{_=f();}", text);
        defer d.deinit();
        try std.testing.expect(d.deadAtReturn(line(d, "f")) & machine.c == 0);
    }
}
