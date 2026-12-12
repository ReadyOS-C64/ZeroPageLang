// Conditional evidence for the host report only. Assumes normal local control,
// private direct storage, intact call frames, and no asynchronous, indirect or
// external clobber of the carrier. Never grants permission to rewrite code.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const loops = @import("loop_invariants.zig");
const slots = @import("source_access_ranges.zig");
const domains = @import("placement_domains.zig");
const roots = @import("reachability.zig");
const Inst = machine.Instruction;
const Text = []const u8;
const Allocator = std.mem.Allocator;
const Labels = std.StringHashMap(u16);
const Index = std.StringHashMap(usize);

fn same(a: Text, b: Text) bool {
    return std.mem.eql(u8, a, b);
}
fn trim(s: Text) Text {
    return std.mem.trim(u8, s, " \t\r");
}
fn ref(s: Text, op: machine.Op, name: Text, offset: i32) bool {
    const i = Inst.parse(s) orelse return false;
    return i.op == op and i.operand == .direct and same(i.operand.direct.name, name) and i.operand.direct.offset == offset;
}
fn imm(s: Text, op: machine.Op) ?u8 {
    const i = Inst.parse(s) orelse return null;
    if (i.op != op or i.operand != .immediate) return null;
    return std.math.cast(u8, machine.integer(i.operand.immediate) orelse return null);
}

const Span = struct { first: u16, last: u16 };
const Offset = struct { first: u16 = 0, last: u16 = 0, added: bool = false };
const Carrier = struct { name: Text, start: usize, y: u8, offset: Offset };
const Row = struct {
    owner: Text,
    line: usize,
    instruction: Text,
    status: enum { inline_assembly, other_pointer, unknown_setup, unknown_origin, unknown_path, overflow, conditional },
    carrier: ?Text = null,
    origin: ?Text = null,
    base: ?u16 = null,
    setup_line: ?usize = null,
    offset: ?Offset = null,
    y: ?u8 = null,
    binary: ?Span = null,
    decimal: ?Span = null,
};
const Base = struct { name: Text, address: u16, source: Text, formal: bool = false, owned: bool = false };

// The NMOS decimal correction applies even to invalid BCD digits. Keep
// the low carry coupled to the corresponding high-byte sum.
fn bcd(a: u8, b: u8, carry: u1) struct { value: u8, carry: u1 } {
    var low = (a & 15) + (b & 15) + carry;
    var high = (a >> 4) + (b >> 4);
    if (low > 9) low += 6;
    if (low > 15) high += 1;
    if (high > 9) high += 6;
    return .{ .value = (high << 4) | (low & 15), .carry = @intFromBool(high > 15) };
}
fn bounds(base: u16, offset: Offset, y: u8, decimal: bool) ?Span {
    if (offset.first > offset.last or @as(u32, base) + offset.last + y > 65535) return null;
    if (!decimal or !offset.added) return .{ .first = base + offset.first + y, .last = base + offset.last + y };
    var result = Span{ .first = 65535, .last = 0 };
    for (offset.first..@as(usize, offset.last) + 1) |v| {
        const l = bcd(@truncate(base), @truncate(v), 0);
        const h = bcd(@truncate(base >> 8), @truncate(v >> 8), l.carry);
        const addr = (@as(u32, h.value) << 8) + l.value + y;
        if (h.carry != 0 or addr > 65535) return null;
        result.first = @min(result.first, @as(u16, @intCast(addr)));
        result.last = @max(result.last, @as(u16, @intCast(addr)));
    }
    return result;
}

const ptr = "zeropage_ptr_tmp";
const val = "zeropage_ptr_value";
// A retained A can forward the just-stored low byte. Include the
// defining stores in this match so an unrelated A cannot qualify.
fn simpleBase(w: []const Text) ?Text {
    if (w.len == 5) {
        const store = Inst.parse(w[0]) orelse return null;
        if (store.operand != .direct) return null;
        const name = store.operand.direct.name;
        if (ref(w[0], .sta, name, 0) and ref(w[1], .stx, name, 1) and ref(w[2], .ldx, name, 1) and
            ref(w[3], .sta, ptr, 0) and ref(w[4], .stx, ptr, 1)) return name;
        return null;
    }
    if (w.len != 4) return null;
    const low = Inst.parse(w[0]) orelse return null;
    if (low.operand != .direct) return null;
    const n = low.operand.direct.name;
    if (ref(w[0], .ldx, n, 1) and ref(w[1], .lda, n, 0) and ref(w[2], .sta, ptr, 0) and ref(w[3], .stx, ptr, 1)) return n;
    if (ref(w[0], .lda, n, 0) and ref(w[1], .sta, ptr, 0) and ref(w[2], .lda, n, 1) and ref(w[3], .sta, ptr, 1)) return n;
    return null;
}
fn indexRange(w: []const Text) ?Offset {
    if ((w.len != 4 and w.len != 10) or imm(w[0], .ldx) != 0 or !ref(w[w.len - 2], .sta, val, 0) or !ref(w[w.len - 1], .stx, val, 1)) return null;
    const i = Inst.parse(w[1]) orelse return null;
    if (i.op != .lda or (i.operand != .direct and i.operand != .immediate)) return null;
    const n = imm(w[1], .lda);
    if (i.operand == .immediate and n == null) return null;
    if (w.len == 10 and !(same(w[2], "asl") and ref(w[3], .sta, val, 0) and same(w[4], "txa") and same(w[5], "rol") and same(w[6], "tax") and ref(w[7], .lda, val, 0))) return null;
    const scale: u16 = if (w.len == 10) 2 else 1;
    return .{ .first = @as(u16, n orelse 0) * scale, .last = @as(u16, n orelse 255) * scale, .added = true };
}

// Walk back through a single basic block only. A previous indirect read
// may use the same pointer, including the high byte of a word after INY.
fn carrier(lines: []const Text, at: usize, labels: ?Labels) ?Carrier {
    var end = at;
    var y: ?u8 = null;
    var delta: usize = 0;
    while (end > 0) {
        const s = lines[end - 1];
        if (same(s, "sta " ++ ptr ++ "+1") or same(s, "stx " ++ ptr ++ "+1")) break;
        end -= 1;
        if (s.len == 0 or std.mem.startsWith(u8, s, "; zeropage_pointer_")) continue;
        const i = Inst.parse(s) orelse return null;
        if (i.op == .ldy) {
            if (y == null) y = std.math.cast(u8, @as(usize, imm(s, .ldy) orelse return null) + delta) orelse return null;
        } else if (i.op == .iny) {
            if (y == null) delta += 1;
        } else {
            const e = i.effects();
            if (e.barrier or e.writes & machine.y != 0 or e.memory == .read_write) return null;
            if (e.memory == .write and !same(s, "sta (" ++ ptr ++ "),y")) {
                if (i.operand != .direct or i.operand.direct.offset != 0) return null;
                const addr = (labels orelse return null).get(i.operand.direct.name) orelse return null;
                if (addr < 0x200 or addr >= 0xa000) return null;
            }
        }
    }
    const index = y orelse return null;
    if (end < 4) return null;
    if (simpleBase(lines[end - 4 .. end])) |name| return .{ .name = name, .start = end - 4, .y = index, .offset = .{} };
    if (end >= 5) if (simpleBase(lines[end - 5 .. end])) |name| return .{ .name = name, .start = end - 3, .y = index, .offset = .{} };
    const update = [_]Text{ "clc", "lda " ++ ptr, "adc " ++ val, "sta " ++ ptr, "lda " ++ ptr ++ "+1", "adc " ++ val ++ "+1", "sta " ++ ptr ++ "+1" };
    if (end < update.len + 8) return null;
    end -= update.len;
    for (update, 0..) |s, k| if (!same(lines[end + k], s)) return null;
    for ([_]usize{ 4, 10 }) |len| {
        if (end < 4 + len) continue;
        if (end >= 5 + len) {
            const b = end - 5 - len;
            if (simpleBase(lines[b .. b + 5])) |name| if (indexRange(lines[b + 5 .. end])) |offset| return .{ .name = name, .start = b + 2, .y = index, .offset = offset };
        }
        const start = end - 4 - len;
        for ([_]bool{ false, true }) |reverse| {
            const b = if (reverse) end - 4 else start;
            const v = if (reverse) start else start + 4;
            const name = simpleBase(lines[b .. b + 4]) orelse continue;
            const offset = indexRange(lines[v .. v + len]) orelse continue;
            return .{ .name = name, .start = start, .y = index, .offset = offset };
        }
    }
    return null;
}

test "indirect origin distinguishes direct Y, binary carry, decimal correction and wrap" {
    const eq = std.testing.expectEqual;
    try eq(Span{ .first = 0xc100, .last = 0xc2fe }, bounds(0xc0ff, .{ .first = 0, .last = 510, .added = true }, 1, false).?);
    try eq(Span{ .first = 0xc0ff, .last = 0xc0ff }, bounds(0xc0ff, .{}, 0, true).?);
    try eq(Span{ .first = 0x2100, .last = 0x2100 }, bounds(0x2099, .{ .first = 1, .last = 1, .added = true }, 0, true).?);
    try std.testing.expect(bounds(0xffff, .{}, 1, false) == null);
    try std.testing.expect(bounds(0x9999, .{ .first = 1, .last = 1, .added = true }, 0, true) == null);
}

test "indirect origin requires the complete indexed word carry and matching base halves" {
    var w = [_]Text{ "ldx foo+1", "lda foo", "sta zeropage_ptr_tmp", "stx zeropage_ptr_tmp+1", "ldx #0", "lda ix", "asl", "sta zeropage_ptr_value", "txa", "rol", "tax", "lda zeropage_ptr_value", "sta zeropage_ptr_value", "stx zeropage_ptr_value+1", "clc", "lda zeropage_ptr_tmp", "adc zeropage_ptr_value", "sta zeropage_ptr_tmp", "lda zeropage_ptr_tmp+1", "adc zeropage_ptr_value+1", "sta zeropage_ptr_tmp+1", "ldy #0", "lda (zeropage_ptr_tmp),y", "pha", "iny" };
    const c = carrier(&w, w.len, null).?;
    try std.testing.expectEqual(@as(u16, 510), c.offset.last);
    try std.testing.expectEqual(@as(u8, 1), c.y);
    w[24] = "nop";
    try std.testing.expectEqual(@as(u8, 0), carrier(&w, w.len, null).?.y);
    for ([_]usize{ 0, 1, 4, 6, 9, 14, 16, 19, 21 }) |k| {
        const old = w[k];
        w[k] = if (k == 0) "ldx other+1" else "nop";
        try std.testing.expect(carrier(&w, w.len, null) == null);
        w[k] = old;
    }
}

const Flow = struct {
    const Edge = struct { next: ?usize = null, branch: ?usize = null };
    edges: []Edge,
    lines: []const Text,

    fn build(a: Allocator, lines: []const Text) !?Flow {
        if (lines.len == 0) return null;
        const edges = try a.alloc(Edge, lines.len);
        var names = Index.init(a);
        for (lines, 0..) |s, k| if (layout.label(s)) |name| {
            const entry = try names.getOrPut(name);
            if (entry.found_existing) return null;
            entry.value_ptr.* = k;
        };
        for (lines, edges, 0..) |s, *e, k| {
            e.* = .{ .next = if (k + 1 < lines.len) k + 1 else null };
            if (s.len == 0 or s[0] == ';' or layout.label(s) != null) continue;
            const i = Inst.parse(s) orelse return null;
            if (i.op == .rts or i.op == .rti or i.op == .brk) {
                e.next = null;
                continue;
            }
            if (i.op != .jmp and !layout.conditional(i.op)) continue;
            if (i.operand != .direct or i.operand.direct.offset != 0) return null;
            e.branch = names.get(i.operand.direct.name) orelse return null;
            if (i.op == .jmp) e.next = null;
        }
        return .{ .edges = edges, .lines = lines };
    }

    fn initialized(self: Flow, k: usize, b: Base) bool {
        if (b.formal or k < 3 or !ref(self.lines[k], .stx, b.name, 1) or !ref(self.lines[k - 1], .sta, b.name, 0)) return false;
        if (!b.owned) return imm(self.lines[k - 2], .lda) == @as(u8, @truncate(b.address)) and imm(self.lines[k - 3], .ldx) == @as(u8, @truncate(b.address >> 8));
        for ([_]Text{ "ldx #>", "lda #<" }, 0..) |prefix, j| {
            const line = self.lines[k - 3 + j];
            if (!std.mem.startsWith(u8, line, prefix) or !std.mem.endsWith(u8, line, "+0") or line.len < prefix.len + 2 or !same(line[prefix.len .. line.len - 2], b.source)) return false;
        }
        return true;
    }

    // Must-analysis: a definition on one arm cannot repair a missing
    // definition on another arm. A store on a back edge can revoke a fact.
    fn reaching(self: Flow, a: Allocator, base: Base, labels: ?Labels) ![]?bool {
        const states = try a.alloc(?bool, self.lines.len);
        @memset(states, null);
        states[0] = base.formal;
        const slot = if (labels) |l| l.get(base.name) else null;
        var changed = true;
        while (changed) {
            changed = false;
            for (self.lines, self.edges, 0..) |s, e, k| {
                var live = states[k] orelse continue;
                if (std.mem.startsWith(u8, s, "; inline asm") and slot == null) live = false;
                if (Inst.parse(s)) |i| {
                    const m = i.effects().memory;
                    if (m == .write or m == .read_write) {
                        switch (i.operand) {
                            .direct => |r| if (same(r.name, base.name)) {
                                live = self.initialized(k, base);
                            } else if (slot) |addr| {
                                if (labels.?.get(r.name)) |dest| {
                                    const effective = @as(i64, dest) + r.offset;
                                    if (effective < 0 or effective > 65535 or effective == addr or effective == @as(u32, addr) + 1) live = false;
                                } else if (!same(r.name, ptr) or r.offset < 0 or r.offset > 1) live = false;
                            },
                            .indexed => |r| indexed: {
                                const addr = slot orelse {
                                    live = false;
                                    break :indexed;
                                };
                                const dest = labels.?.get(r.base.name) orelse {
                                    live = false;
                                    break :indexed;
                                };
                                const start = @as(i64, dest) + r.base.offset;
                                if (start < 0x200 or start + 255 > 65535 or (start <= @as(i64, addr) + 1 and start + 255 >= addr)) live = false;
                            },
                            .unknown, .address => store: {
                                const addr = slot orelse {
                                    live = false;
                                    break :store;
                                };
                                const start = if (i.operand == .address) i.operand.address else if (layout.literalIndex(s)) |lit| lit.address else {
                                    live = false;
                                    break :store;
                                };
                                const last = @as(u32, start) + @as(u32, if (i.operand == .address) 0 else 255);
                                if (start < 2 or last > 65535 or (start <= @as(u32, addr) + 1 and last >= addr)) live = false;
                            },
                            .indirect => |op| if (!same(op, "(" ++ ptr ++ "),y")) {
                                live = false;
                            },
                            else => {},
                        }
                    }
                }
                for ([2]?usize{ e.next, e.branch }) |dest| {
                    const j = dest orelse continue;
                    const merged = (states[j] orelse true) and live;
                    if (states[j] != merged) {
                        states[j] = merged;
                        changed = true;
                    }
                }
            }
        }
        return states;
    }
};

test "indirect origin joins reject partial definitions and loop-carried clobbers" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const b = Base{ .name = "p", .source = "p", .address = 0xc001 };
    var lines = [_]Text{ "nop", "ldx #192", "lda #1", "sta p", "stx p+1", "head:", "lda p", "nop", "bne head", "rts" };
    for ([_]usize{ 0, 1, 2, 3 }) |case| {
        lines[0] = if (case == 1) "bcc head" else "nop";
        lines[7] = switch (case) {
            2 => "inc p+1",
            3 => "sta p",
            else => "nop",
        };
        const flow = (try Flow.build(a, &lines)).?;
        const state = try flow.reaching(a, b, null);
        try std.testing.expectEqual(case == 0, state[6].?);
    }
    lines[8] = "bne elsewhere";
    try std.testing.expect(try Flow.build(a, &lines) == null);
}

fn qualified(a: Allocator, owner: Text, name: Text) !Text {
    return std.fmt.allocPrint(a, "{s}_{s}", .{ owner, name });
}

// Bind a mutable declaration only to its initializer. Every site
// still needs the two reaching store checks, including every back edge.
fn initialPointer(p: ast.Program, v: ast.VarDecl) ?slots.LiteralPointer {
    if (!v.mutable) return slots.fromDeclaration(p, v);
    const ty = v.ty orelse return null;
    if (ty != .pointer or ty.pointer.child != .scalar or v.init != .ptr_from_int) return null;
    const e = v.init.ptr_from_int.*;
    if (e != .value or e.value != .int) return null;
    return .{ .declaration = v.name, .base = e.value.int, .ty = ty.pointer };
}

fn declarations(a: Allocator, p: ast.Program, owner: Text, body: []const ast.Stmt, bases: *std.ArrayList(Base)) Allocator.Error!void {
    for (body) |s| switch (s) {
        .var_decl => |v| if (initialPointer(p, v)) |origin| {
            const name = try qualified(a, owner, v.name);
            try bases.append(a, .{ .name = name, .address = origin.base, .source = name });
        },
        .while_stmt => |w| try declarations(a, p, owner, w.body, bases),
        .for_stmt => |w| try declarations(a, p, owner, w.body, bases),
        .if_stmt => |w| {
            try declarations(a, p, owner, w.then_body, bases);
            try declarations(a, p, owner, w.else_body, bases);
        },
        .switch_stmt => |w| for (w.prongs) |r| try declarations(a, p, owner, r.body, bases),
        else => {},
    };
}

// Match the staged static call emitted for a record parameter. The source
// edge must account for each native call and all calls must agree on the
// same object. Keep labels and instructions on one straight-line path.
fn staged(a: Allocator, lines: []const Text, at: usize, index: usize, formal: Text, source: Text, local: bool) !bool {
    const arg = try std.fmt.allocPrint(a, "zeropage_call_arg_{d}", .{index});
    const hi = try std.fmt.allocPrint(a, "ldx #>{s}+0", .{source});
    const lo = try std.fmt.allocPrint(a, "lda #<{s}+0", .{source});
    var k = at;
    var stored = false;
    while (k > 0) {
        k -= 1;
        const s = lines[k];
        if (s.len == 0 or std.mem.startsWith(u8, s, "; zeropage_pointer_")) continue;
        const i = Inst.parse(s) orelse return false;
        if (i.effects().barrier) return false;
        if (!stored and k >= 3 and ref(s, .sta, formal, 1) and ref(lines[k - 1], .lda, arg, 1) and ref(lines[k - 2], .sta, formal, 0) and ref(lines[k - 3], .lda, arg, 0)) {
            k -= 3;
            stored = true;
            continue;
        }
        if (stored and k >= 3 and ref(s, .stx, arg, 1) and ref(lines[k - 1], .sta, arg, 0)) {
            return if (local) same(lines[k - 3], hi) and same(lines[k - 2], lo) else ref(lines[k - 3], .ldx, source, 1) and ref(lines[k - 2], .lda, source, 0);
        }
        if (i.effects().memory == .write or i.effects().memory == .read_write) {
            if (i.operand != .direct or same(i.operand.direct.name, formal) or (stored and same(i.operand.direct.name, arg))) return false;
        }
    }
    return false;
}

const Context = struct {
    a: Allocator,
    p: ast.Program,
    lines: []const Text,
    functions: []const loops.Function,
    edges: []const domains.RecordArgument,
    labels: Labels,

    fn record(self: Context, id: usize, index: usize, depth: usize) Allocator.Error!?Base {
        const f = self.p.functions[id];
        if (depth > 8 or roots.rootReason(self.p, f) != null) return null;
        const param = f.params[index];
        if (param.ty != .pointer or param.ty.pointer.child != .custom or param.ty.pointer.is_many or param.ty.pointer.is_volatile) return null;
        const name = try qualified(self.a, f.name, param.name);
        const used = try self.a.alloc(bool, self.edges.len);
        @memset(used, false);
        var origin: ?Base = null;
        for (self.lines, 0..) |line, at| {
            if (!layout.tokenPresent(line, f.name) or layout.label(line) != null or line.len == 0 or line[0] == ';') continue;
            if (!ref(line, .jsr, f.name, 0)) return null;
            for (self.edges, 0..) |edge, n| {
                if (used[n] or edge.callee != id or edge.parameter != index) continue;
                const caller = self.p.functions[edge.caller];
                for (self.functions) |g| {
                    if (g.first <= at and at < g.end and same(g.name, caller.name)) break;
                } else continue;
                const actual: Base = switch (edge.source) {
                    .unknown => return null,
                    .local => |v| blk: {
                        const source = try qualified(self.a, caller.name, v);
                        break :blk .{ .name = source, .source = source, .address = self.labels.get(source) orelse return null };
                    },
                    .forwarded => |v| blk: {
                        if (v.path.len != 0) return null;
                        break :blk try self.record(edge.caller, v.parameter, depth + 1) orelse return null;
                    },
                };
                if (!try staged(self.a, self.lines, at, index, name, actual.name, edge.source == .local)) continue;
                if (origin) |old| if (!same(old.source, actual.source)) return null;
                origin = .{ .name = name, .source = actual.source, .address = actual.address, .formal = true };
                used[n] = true;
                break;
            } else return null;
        }
        for (self.edges, used) |edge, seen| if (edge.callee == id and edge.parameter == index and !seen) return null;
        return origin;
    }
};

fn addresses(a: Allocator, text: Text) !Labels {
    var labels = Labels.init(a);
    var it = std.mem.tokenizeAny(u8, text, "\r\n");
    while (it.next()) |line| {
        var parts = std.mem.tokenizeAny(u8, line, " \t");
        if (!same(parts.next() orelse continue, "al")) continue;
        const addr = try std.fmt.parseInt(u16, parts.next() orelse return error.MissingAddress, 16);
        const name = parts.next() orelse return error.MissingName;
        if (name[0] != '.') continue;
        if (labels.contains(name[1..])) return error.DuplicateLabel;
        try labels.put(name[1..], addr);
    }
    return labels;
}

/// All storage belongs to the host probe's arena. Each row corresponds to
/// one real indirect site, including opaque inline-assembly and runtime sites.
pub fn inspect(a: Allocator, p: ast.Program, text: Text, symbols: Text) ![]const Row {
    var raw: std.ArrayList(Text) = .empty;
    var it = std.mem.splitScalar(u8, text, '\n');
    while (it.next()) |s| try raw.append(a, trim(s));
    const lines = raw.items;
    const fs = try loops.collectFunctions(a, lines);
    var bindings: usize = 0;
    for (lines) |s| if (same(s, ptr ++ " = $fb")) {
        bindings += 1;
    };
    const ctx = Context{ .a = a, .p = p, .lines = lines, .functions = fs.items, .edges = try domains.recordArguments(a, p), .labels = try addresses(a, symbols) };
    var rows: std.ArrayList(Row) = .empty;
    var assembly = false;
    for (lines, 0..) |s, k| {
        if (std.mem.startsWith(u8, s, "; inline asm")) assembly = true;
        if (same(s, "; end inline asm")) assembly = false;
        const i = Inst.parse(s) orelse continue;
        if (i.operand != .indirect) continue;
        var row = Row{ .owner = "unbound", .line = k + 1, .instruction = s, .status = if (assembly) .inline_assembly else .other_pointer };
        for (fs.items) |f| if (k >= f.first and k < f.end) {
            row.owner = f.name;
            if (!assembly and same(i.operand.indirect, "(" ++ ptr ++ "),y")) row.status = .unknown_setup;
            break;
        };
        try rows.append(a, row);
    }
    for (fs.items) |f| {
        var has_sites = false;
        for (rows.items) |row| if (same(row.owner, f.name) and row.status == .unknown_setup) {
            has_sites = true;
            break;
        };
        if (!has_sites) continue;
        const body = lines[f.first..f.end];
        const flow = try Flow.build(a, body);
        var bases: std.ArrayList(Base) = .empty;
        for (p.functions, 0..) |fn_, id| if (same(f.name, fn_.name)) {
            try declarations(a, p, f.name, fn_.body, &bases);
            for (fn_.body, 0..) |stmt, j| {
                if (stmt != .var_decl) continue;
                const owned = slots.fromOwnedDeclaration(p, fn_, fn_.body[0..j], stmt.var_decl) orelse continue;
                const name = try qualified(a, f.name, stmt.var_decl.name);
                const source = try qualified(a, f.name, owned.object);
                try bases.append(a, .{ .name = name, .source = source, .address = ctx.labels.get(source) orelse continue, .owned = true });
            }
            for (fn_.params, 0..) |_, index| if (try ctx.record(id, index, 0)) |b| try bases.append(a, b);
        };
        var cache = std.StringHashMap([]?bool).init(a);
        for (rows.items) |*row| {
            if (!same(row.owner, f.name) or row.status != .unknown_setup) continue;
            const c = carrier(body, row.line - 1 - f.first, ctx.labels) orelse continue;
            row.setup_line = f.first + c.start + 1;
            row.carrier = c.name;
            row.y = c.y;
            row.offset = c.offset;
            row.status = .unknown_origin;
            var base: ?Base = null;
            for (bases.items) |b| if (same(c.name, b.name)) {
                if (base != null) {
                    base = null;
                    break;
                }
                base = b;
            };
            const b = base orelse continue;
            row.origin = b.source;
            row.base = b.address;
            row.status = .unknown_path;
            const g = flow orelse continue;
            if (bindings != 1) continue;
            const address = ctx.labels.get(b.name) orelse continue;
            if (address < 0x200 or address >= 0x9fff) continue;
            const entry = try cache.getOrPut(b.name);
            if (!entry.found_existing) entry.value_ptr.* = try g.reaching(a, b, ctx.labels);
            const states = entry.value_ptr.*;
            if (states[c.start] != true) continue;
            row.binary = bounds(b.address, c.offset, c.y, false);
            row.decimal = bounds(b.address, c.offset, c.y, true);
            row.status = if (row.binary == null) .overflow else .conditional;
        }
    }
    return rows.items;
}

test "indirect origin staged second argument requires both copies and a single basic block" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var w = [_]Text{ "ldx #>run_view+0", "lda #<run_view+0", "sta zeropage_call_arg_1", "stx zeropage_call_arg_1+1", "lda key", "sta zeropage_call_arg_2", "lda zeropage_call_arg_1", "sta draw_p", "lda zeropage_call_arg_1+1", "sta draw_p+1", "jsr draw" };
    try std.testing.expect(try staged(a, &w, 10, 1, "draw_p", "run_view", true));
    for ([_]usize{ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9 }) |k| {
        const old = w[k];
        w[k] = if (k == 4) "other_entry:" else "sta zeropage_call_arg_1+1";
        try std.testing.expect(!try staged(a, &w, 10, 1, "draw_p", "run_view", true));
        w[k] = old;
    }
}

test "indirect origin tracks direct aliases, numeric stores and indexed interference" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var symbols = Labels.init(a);
    try symbols.put("p", 0x3000);
    try symbols.put("alias", 0x3001);
    try symbols.put("array", 0x2f01);
    const b = Base{ .name = "p", .source = "p", .address = 0x3010, .formal = true };
    var lines = [_]Text{ "; inline asm from ZeroPage line 1", "nop", "; end inline asm", "lda p" };
    for ([_]Text{ "sta alias", "inc $3000", "sta array,y", "sta $2f02,x", "sta $ffff,x", "sta missing", "sta $c160,x", "sta $c040", "sta $2f00,x" }, 0..) |s, k| {
        lines[1] = s;
        const flow = (try Flow.build(a, &lines)).?;
        const state = try flow.reaching(a, b, symbols);
        try std.testing.expectEqual(k >= 6, state[3].?);
    }
}

test "indirect origin report keeps unmatched assembly and checks forwarded A" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const p = (try @import("../../parser.zig").parseSource(a, "export fn main() void { var p: *volatile u8 = @ptrFromInt(0xc020); p.* = 1; }")).program;
    const text =
        \\zeropage_ptr_tmp = $fb
        \\; zeropage_section_begin owner=function:main kind=code lifetime=static address=near
        \\main:
        \\ldx #192
        \\lda #32
        \\sta main_p
        \\stx main_p+1
        \\ldx main_p+1
        \\sta zeropage_ptr_tmp
        \\stx zeropage_ptr_tmp+1
        \\ldy #0
        \\lda #1
        \\sta (zeropage_ptr_tmp),y
        \\; inline asm from ZeroPage line 1
        \\lda ($fd),y
        \\; end inline asm
        \\rts
        \\; zeropage_section_end owner=function:main kind=code
    ;
    const labels = "al 2180 .main_p\n";
    const rows = try inspect(a, p, text, labels);
    try std.testing.expectEqual(@as(usize, 2), rows.len);
    try std.testing.expect(rows[0].status == .conditional and rows[0].binary.?.first == 0xc020);
    try std.testing.expect(rows[1].status == .inline_assembly);
    for ([_]Text{ "lda #33", "nop", "lda main_p+1" }) |bad| {
        const changed = try std.mem.replaceOwned(u8, a, text, "lda #32", bad);
        try std.testing.expect((try inspect(a, p, changed, labels))[0].status == .unknown_path);
    }
}
