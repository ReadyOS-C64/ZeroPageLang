// Keep a private record pointer in the compiler's indirect addressing pair
// throughout a static leaf. No change to the actual argument or index.
const std = @import("std");
const ast = @import("../../ast.zig");
const storage = @import("storage_model.zig");
const layout = @import("branch_layout.zig");
const machine = @import("instruction.zig");
const packets = @import("record_call_packets.zig");
const domains = @import("placement_domains.zig");
const Text = []const u8;
const Inst = machine.Instruction;
const Allocator = std.mem.Allocator;
const ptr = "zeropage_ptr_tmp";

fn same(a: Text, b: Text) bool {
    return std.mem.eql(u8, a, b);
}
fn direct(text: Text, op: machine.Op, name: Text, offset: i32) bool {
    const inst = Inst.parse(text) orelse return false;
    return inst.op == op and inst.operand == .direct and inst.operand.direct.offset == offset and same(inst.operand.direct.name, name);
}

fn eligible(p: ast.Program, f: ast.Function) bool {
    if (f.exported or f.params.len == 0) return false;
    const ty = f.params[0].ty;
    return ty == .pointer and !ty.pointer.is_many and !ty.pointer.is_volatile and ty.pointer.child == .custom and p.findStruct(ty.pointer.child.custom) != null;
}

// The high-byte load supplied A and N/Z. Both must be overwritten
// before a branch, label or use, including the first instruction after LDY.
fn killed(ns: []const layout.Line, at: usize, scope: usize) bool {
    var j = at + 4;
    if ((Inst.parse(ns[j].text) orelse return false).op == .ldy) j += 1;
    if (j >= ns.len or ns[j].scope != scope) return false;
    const next = Inst.parse(ns[j].text) orelse return false;
    return next.op == .pla or next.op == .lda;
}

const Context = struct {
    p: ast.Program,
    g: layout.Analysis,
    model: storage.Model,
    pair: storage.Claim,
    edges: []const domains.RecordArgument,
    labels: std.StringHashMap(usize),

    fn ordinary(self: Context, ref: machine.Symbol, owner: Text, slot: storage.Location) bool {
        if (self.model.resolveObject(ref, 1)) |loc| {
            const frame = self.model.frames.items[loc.frame];
            return frame.lower >= 0x0800 and frame.upper < 0x8000 and
                (same(frame.owner, owner) or same(frame.owner, "compiler:scratch")) and self.model.disjoint(slot, 2, loc, 1);
        }
        if (ref.offset < 0) return false;
        const claim = storage.claimedAddress(self.g.raw.items, ref.name, "scratch") orelse return false;
        return ref.offset < claim.width and (claim.address + claim.width <= self.pair.address or self.pair.address + 2 <= claim.address);
    }

    // A straight-line fact survives table reads and writes to disjoint
    // locals or allocated scratch. Control edges, calls and indirect writes
    // end the fact. Never move the first copy of such a region.
    fn local(self: Context, owner: Text, slot: storage.Location, name: Text, entry: usize, skip: []bool) bool {
        const ns = self.g.nodes.items;
        var changed = false;
        var valid = false;
        var i = entry + 1;
        while (i < ns.len and ns[i].scope == ns[entry].scope) : (i += 1) {
            const n = ns[i];
            const inst = Inst.parse(n.text) orelse {
                valid = false;
                continue;
            };
            if (direct(n.text, .lda, name, 0) and i + 4 < ns.len and ns[i + 4].scope == n.scope and ns[i + 3].index == n.index + 3 and
                direct(ns[i + 1].text, .sta, ptr, 0) and direct(ns[i + 2].text, .lda, name, 1) and direct(ns[i + 3].text, .sta, ptr, 1))
            {
                if (valid and killed(ns, i, ns[entry].scope)) {
                    @memset(skip[n.index .. n.index + 4], true);
                    changed = true;
                }
                valid = true;
                i += 3;
                continue;
            }
            if (!valid) continue;
            const effect = inst.effects();
            if (effect.barrier) {
                valid = false;
                continue;
            }
            if (effect.memory == .none or effect.memory == .stack) continue;
            valid = switch (inst.operand) {
                .direct => |ref| self.ordinary(ref, owner, slot),
                .indirect => |op| inst.op == .lda and same(op, "(" ++ ptr ++ "),y"),
                .indexed => |op| effect.memory == .read and self.model.indexedReadIsRam(op.base),
                else => false,
            };
        }
        return changed;
    }

    // Visit just the paths on which the original setup has not run.
    // A return may clobber private scratch, but no access may see a new base.
    fn initialized(self: Context, a: Allocator, entry: usize, end: usize, name: Text) !bool {
        const seen = try a.alloc(bool, end - entry);
        @memset(seen, false);
        var work: std.ArrayList(usize) = .empty;
        try work.append(a, entry + 1);
        while (work.pop()) |i| {
            if (i >= end or i <= entry) return false;
            if (seen[i - entry]) continue;
            seen[i - entry] = true;
            const s = self.g.nodes.items[i].text;
            if (direct(s, .lda, name, 0)) continue;
            if (Inst.parse(s)) |inst| {
                if (inst.operand == .indirect) return false;
                if (inst.op == .rts) continue;
                if (inst.op == .jmp or layout.conditional(inst.op)) {
                    try work.append(a, self.labels.get(inst.operand.direct.name) orelse return false);
                    if (inst.op == .jmp) continue;
                }
            }
            try work.append(a, i + 1);
        }
        return true;
    }

    fn plan(self: Context, a: Allocator, id: usize, skip: []bool, changed: *bool) !?Plan {
        const f = self.p.functions[id];
        const ns = self.g.nodes.items;
        const entry = self.labels.get(f.name) orelse return null;
        const scope = ns[entry].scope;
        if (scope == 0 or ns[entry].zone != .code or entry + 1 >= ns.len or (entry > 0 and ns[entry - 1].scope == scope)) return null;
        const name = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, f.params[0].name });
        const slot = self.model.resolveObject(.{ .name = name }, 2) orelse return null;
        const frame = self.model.frames.items[slot.frame];
        if (!same(f.name, frame.owner) or frame.lower < 0x0800 or frame.upper >= 0x8000) return null;
        if (self.local(f.name, slot, name, entry, skip)) changed.* = true;
        if (f.params.len > 2) return null;
        var copies: std.ArrayList(usize) = .empty;
        var consumers: usize = 0;
        var i = entry + 1;
        while (i < ns.len and ns[i].scope == scope) : (i += 1) {
            const s = ns[i].text;
            if (layout.label(s) != null) continue;
            const inst = Inst.parse(s) orelse return null;
            if (direct(s, .lda, name, 0)) {
                if (i + 4 >= ns.len or ns[i + 4].scope != scope or ns[i + 3].index != ns[i].index + 3 or
                    !direct(ns[i + 1].text, .sta, ptr, 0) or !direct(ns[i + 2].text, .lda, name, 1) or !direct(ns[i + 3].text, .sta, ptr, 1)) return null;
                if (!killed(ns, i, scope)) return null;
                try copies.append(a, ns[i].index);
                i += 3;
                continue;
            }
            if (inst.op == .rts) continue;
            if (inst.op == .jmp or layout.conditional(inst.op)) {
                if (inst.operand != .direct or inst.operand.direct.offset != 0) return null;
                const target = self.labels.get(inst.operand.direct.name) orelse return null;
                if (target <= entry or ns[target].scope != scope) return null;
                continue;
            }
            const effect = inst.effects();
            if (effect.barrier) return null;
            if (inst.operand == .indirect) {
                if ((inst.op != .lda and inst.op != .sta) or !same(inst.operand.indirect, "(" ++ ptr ++ "),y") or copies.items.len == 0) return null;
                consumers += 1;
            } else if (effect.memory != .none and effect.memory != .stack) {
                if (inst.operand != .direct or !self.ordinary(inst.operand.direct, f.name, slot)) return null;
            }
        }
        if (copies.items.len < 2 or consumers < copies.items.len or !same(ns[i - 1].text, "rts")) return null;
        if (copies.items[0] != ns[entry + 1].index) {
            const first = Inst.parse(ns[entry + 1].text) orelse return null;
            if (first.op != .lda or first.operand != .immediate) return null;
            if (!try self.initialized(a, entry, i, name)) return null;
        }
        const param = packets.Parameter{ .function = id, .index = 0 };
        const origins = try packets.trace(a, self.p, self.g, self.model, self.edges, param) orelse return null;
        if (origins.len == 0) return null;
        // Include every possible Y, even if a subscript wraps in decimal
        // mode. The indirect access adds Y in binary on the NMOS CPU.
        for (origins) |origin| {
            if (!same(self.p.functions[origin.caller].name, "main")) return null;
            if (!try packets.originWriteDisjointFromParameter(a, self.p, self.g, self.model, origin, param)) return null;
            if (!try packets.originWriteDisjoint(a, self.p, self.g, self.model, origin, .{ .label = f.name })) return null;
            const root = try std.fmt.allocPrint(a, "main_{s}", .{origin.local});
            if ((self.labels.get(root) orelse return null) >= entry) return null;
        }
        return .{ .at = ns[entry].index + 1, .copies = copies.items };
    }
};

const Plan = struct { at: usize, copies: []const usize };

pub fn rewrite(allocator: Allocator, p: ast.Program, text: Text) !?[]u8 {
    const opt = p.zeropage_options;
    if (p.zeropage_module != null or p.module_bindings.len != 0 or opt.modules != null or opt.stack != null or
        opt.abi.default_frame != .static or opt.abi.functions.len != 0 or opt.zero_page.interrupts != .system or
        opt.memory.placements.len != 0 or opt.memory.regions.len != 0 or opt.heaps.len != 0 or opt.reu.heaps.len != 0 or
        opt.image.load_addr != 0x801 or opt.image.entry_addr != 0x80d or !opt.image.basic_stub or
        std.mem.indexOf(u8, text, "; inline asm") != null or std.mem.indexOf(u8, text, "zeropage_reu_") != null or
        std.mem.indexOf(u8, text, "    sta zeropage_ptr_tmp+1\n") == null) return null;
    var possible = false;
    for (p.functions) |f| {
        if (f.exported and !same(f.name, "main")) return null;
        if (eligible(p, f)) possible = true;
    }
    if (!possible or try domains.observesRecordLayout(allocator, p) or try domains.observesRecordRange(allocator, p, .{ .start = 0xfb, .end = 0xfd })) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const g = try layout.parseForSize(a, text);
    if (!g.complete) return null;
    var model = storage.Model.init(a);
    try model.collectWithPromotedParameters(text, g.raw.items);
    const pair = packets.pointerScratch(g.raw.items) orelse return null;
    if (pair.address != 0xfb or !try @import("regional_control.zig").globalControls(a, g.raw.items, model)) return null;
    var labels = std.StringHashMap(usize).init(a);
    for (g.nodes.items, 0..) |n, i| if (layout.label(n.text)) |name| {
        try labels.put(name, i);
    };
    // Only local edges may enter the middle of a function.
    for (g.nodes.items) |n| {
        const inst = Inst.parse(n.text) orelse continue;
        // Reject materialized code addresses and escaped carrier slots.
        if (inst.operand == .immediate) {
            const value = inst.operand.immediate;
            if (value.len > 0 and (value[0] == '<' or value[0] == '>')) {
                const ref = machine.parseOperand(value[1..]);
                if (ref != .direct or ref.direct.offset != 0) return null;
                const symbol = ref.direct.name;
                if (std.mem.startsWith(u8, symbol, "zeropage_str_")) continue;
                if (!std.mem.startsWith(u8, symbol, "main_")) return null;
                const main = p.findFunction("main") orelse return null;
                for (main.body) |stmt| {
                    if (stmt == .struct_var and same(stmt.struct_var.name, symbol[5..])) break;
                } else return null;
            }
        }
        if (inst.op != .jsr and inst.op != .jmp and !layout.conditional(inst.op)) continue;
        if (inst.operand != .direct) continue;
        const target = labels.get(inst.operand.direct.name) orelse return null;
        const dest = g.nodes.items[target];
        if (dest.zone == .code and dest.scope != n.scope and !dest.runtime and p.findFunction(inst.operand.direct.name) == null) return null;
    }
    const ctx = Context{ .p = p, .g = g, .model = model, .pair = pair, .edges = try domains.recordArguments(a, p), .labels = labels };
    const skip = try a.alloc(bool, g.raw.items.len);
    @memset(skip, false);
    var changed = false;
    var insert = std.AutoHashMap(usize, usize).init(a);
    for (p.functions, 0..) |f, id| {
        if (!eligible(p, f)) continue;
        const plan = try ctx.plan(a, id, skip, &changed) orelse continue;
        try insert.put(plan.at, plan.copies[0]);
        for (plan.copies) |at| @memset(skip[at .. at + 4], true);
    }
    if (!changed and insert.count() == 0) return null;
    var out: std.Io.Writer.Allocating = .init(allocator);
    errdefer out.deinit();
    for (g.raw.items, 0..) |line, i| {
        if (insert.get(i)) |at| for (g.raw.items[at .. at + 4]) |op| try out.writer.print("{s}\n", .{op});
        if (skip[i]) continue;
        const marker = "; zeropage_pointer_read ";
        if (i + 1 < skip.len and skip[i + 1] and std.mem.startsWith(u8, std.mem.trimStart(u8, line, " \t"), marker)) {
            const at = std.mem.indexOf(u8, line, marker).?;
            try out.writer.print("{s}; zeropage_pointer_reuse {s}", .{ line[0..at], line[at + marker.len ..] });
        } else try out.writer.writeAll(line);
        if (i + 1 < g.raw.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}

const Fixture = struct {
    const source =
        \\const Board = struct { cells: [3]u8 };
        \\fn clear(p: *Board) void { p.cells[0] = 0; p.cells[1] = 0; }
        \\export fn main() void {
        \\    var state = Board{ .cells = [_]u8{1, 2, 3} };
        \\    const game: *Board = &state;
        \\    clear(game);
        \\}
    ;
    const start =
        \\* = $0801
        \\zeropage_ptr_tmp = $fb
        \\; zeropage_section_begin owner=function:main kind=code
        \\main:
        \\    ldx #>main_state+0
        \\    lda #<main_state+0
        \\    sta main_game
        \\    stx main_game+1
        \\    ldx main_game+1
        \\    lda main_game
        \\    sta clear_p
        \\    stx clear_p+1
        \\    txa
        \\    jsr clear
        \\    rts
        \\; zeropage_section_end owner=function:main kind=code
        \\; zeropage_section_begin owner=function:main kind=static_frame
        \\main_state:
        \\    .byte 1,2,3
        \\main_game:
        \\    .word 0
        \\pad:
        \\
    ;
    const pad = "    .word 0\n" ** 130;
    const setup =
        \\    lda #0
        \\    pha
        \\    lda clear_p
        \\    sta zeropage_ptr_tmp
        \\    lda clear_p+1
        \\    sta zeropage_ptr_tmp+1
        \\
    ;
    const body =
        \\; zeropage_section_end owner=function:main kind=static_frame
        \\; zeropage_section_begin owner=function:clear kind=code
        \\clear:
        \\
    ++ setup ++ "    ldy #0\n    pla\n    sta (zeropage_ptr_tmp),y\n" ++ setup ++
        \\    ldy #1
        \\    pla
        \\    sta (zeropage_ptr_tmp),y
        \\    rts
        \\; zeropage_section_end owner=function:clear kind=code
        \\; zeropage_section_begin owner=function:clear kind=static_frame
        \\clear_p:
        \\    .word 0
        \\; zeropage_section_end owner=function:clear kind=static_frame
        \\
    ;
    const text = start ++ pad ++ body;
    fn reject(a: Allocator, p: ast.Program, original: Text, from: Text, to: Text) !void {
        const edited = try std.mem.replaceOwned(u8, a, original, from, to);
        try std.testing.expect(!same(original, edited));
        if (try rewrite(a, p, edited) != null) {
            std.debug.print("unexpected record pointer rewrite after replacing {s} with {s}\n", .{ from, to });
            return error.UnsafeRewrite;
        }
    }
};

test "record pointer leaf preloads the actual argument and guards every incoming path" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const p = (try @import("../../parser.zig").parseSource(a, Fixture.source)).program;
    const out = try rewrite(a, p, Fixture.text) orelse return error.NoLeafReuse;
    try std.testing.expectEqual(1, std.mem.count(u8, out, "    sta zeropage_ptr_tmp+1\n"));
    try std.testing.expect(std.mem.indexOf(u8, out, "clear:\n    lda clear_p\n") != null);
    try std.testing.expectEqual(2, std.mem.count(u8, out, "    sta (zeropage_ptr_tmp),y\n"));
    try std.testing.expect(try rewrite(a, p, out) == null);
    for ([_][2]Text{
        .{ Fixture.pad, "    .word 0\n" },
        .{ "#>main_state+0", "#>main_game+0" },
        .{ "    txa", "    sta main_game\n    txa" },
        .{ "    txa", "    inc clear_p\n    txa" },
        .{ "    stx clear_p+1", "    stx clear_p" },
        .{ "main:\n", "main:\n    bne clear\n" },
        .{ "    lda main_game\n", "    lda main_state\n" },
        .{ "    ldy #1", "    tax\n    ldy #1" },
        .{ "    ldy #1", "    sta zeropage_ptr_tmp\n    ldy #1" },
        .{ "    ldy #1", "    jsr main\n    ldy #1" },
        .{ "    ldy #1", "    sta $d020\n    ldy #1" },
        .{ "clear:\n", "clear:\n    lda #1\n    bne bypass\nbypass:\n    lda (zeropage_ptr_tmp),y\n" },
        .{ "$fb", "$fd" },
        .{ "main:\n", "; inline asm\nmain:\n" },
    }) |edit| try Fixture.reject(a, p, Fixture.text, edit[0], edit[1]);
    const branch = try std.mem.replaceOwned(u8, a, Fixture.text, "    ldy #0", "bypass:\n    ldy #0");
    try Fixture.reject(a, p, branch, "clear:\n", "clear:\n    lda #1\n    bne bypass\n");
    try Fixture.reject(a, p, branch, "    jsr clear", "    jsr bypass\n    jsr clear");
    for ([_][2]Text{
        .{ "fn clear", "export fn clear" },
        .{ "const game", "var game" },
        .{ "clear(game);", "const raw: [*]volatile u8 = @ptrFromInt(251); raw[0] = 1; clear(game);" },
    }) |edit| {
        const src = try std.mem.replaceOwned(u8, a, Fixture.source, edit[0], edit[1]);
        const q = (try @import("../../parser.zig").parseSource(a, src)).program;
        try std.testing.expect(try rewrite(a, q, Fixture.text) == null);
    }
}

test "record pointer local reuse stops at control, unknown writes, live registers and aliases" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const p = (try @import("../../parser.zig").parseSource(a, Fixture.source)).program;
    const raw = try std.mem.replaceOwned(u8, a, Fixture.start ++ "    .word 0\n" ++ Fixture.body, "    sta (zeropage_ptr_tmp),y", "    lda (zeropage_ptr_tmp),y");
    const out = try rewrite(a, p, raw) orelse return error.NoLocalReuse;
    try std.testing.expectEqual(1, std.mem.count(u8, out, "    sta zeropage_ptr_tmp+1\n"));
    try std.testing.expect(std.mem.indexOf(u8, out, "clear:\n    lda #0\n") != null);
    try std.testing.expect(try rewrite(a, p, out) == null);
    for ([_]Text{ "    inc clear_p", "    sta zeropage_ptr_tmp+1", "    jsr main", "target:", "    sta (zeropage_ptr_tmp),y", "    sta $fb" }) |barrier| {
        const marker = "    lda (zeropage_ptr_tmp),y\n";
        try Fixture.reject(a, p, raw, marker, try std.fmt.allocPrint(a, "{s}{s}\n", .{ marker, barrier }));
    }
    try Fixture.reject(a, p, raw, "    ldy #1\n    pla", "    ldy #1\n    tax");
}
