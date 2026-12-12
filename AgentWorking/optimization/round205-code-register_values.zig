const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const storage = @import("storage_model.zig");
const layout = @import("branch_layout.zig");
const image = @import("unreachable_code.zig");
const cfg = @import("cfg_dead_values.zig");
const private_stack = @import("private_stack_memory.zig");

const Value = usize;
const Cell = union(enum) { owned: storage.Location, arena: u16 };
const Fact = struct { location: Cell, value: Value };
const Edit = union(enum) { keep, tentative, drop, transfer: machine.Op, literal: struct { op: machine.Op, value: u8 } };
const masks = [_]u16{ machine.a, machine.x, machine.y };

fn loadRegister(op: machine.Op) ?usize {
    return switch (op) {
        .lda => 0,
        .ldx => 1,
        .ldy => 2,
        else => null,
    };
}
fn storeRegister(op: machine.Op) ?usize {
    return switch (op) {
        .sta => 0,
        .stx => 1,
        .sty => 2,
        else => null,
    };
}
fn transfer(from: usize, to: usize) ?machine.Op {
    return switch (from) {
        0 => switch (to) {
            1 => .tax,
            2 => .tay,
            else => null,
        },
        1 => if (to == 0) .txa else null,
        2 => if (to == 0) .tya else null,
        else => null,
    };
}

// Full frames must remain visible RAM under the ordinary C64 mapping. A store
// beneath ROM does not establish the value of a following visible-ROM load.
fn visible(model: storage.Model, inst: machine.Instruction) ?storage.Location {
    if (inst.operand != .direct) return null;
    const location = model.resolve(inst.operand.direct, 1) orelse return null;
    const frame = model.frames.items[location.frame];
    return if (frame.upper <= 0xa000 or (frame.lower >= 0xc000 and frame.upper <= 0xd000)) location else null;
}

const Memory = struct {
    model: storage.Model,
    arena: ?private_stack.Domain = null,

    fn resolve(self: Memory, inst: machine.Instruction) ?Cell {
        if (self.arena) |arena| {
            if (inst.operand == .address) {
                const address = inst.operand.address;
                return if (address >= arena.start and address < arena.end) .{ .arena = address } else null;
            }
        }
        const location = visible(self.model, inst) orelse return null;
        if (self.arena) |arena| {
            const frame = self.model.frames.items[location.frame];
            // Distinct cell kinds imply disjointness only after proving the
            // entire symbolic frame lies outside the certified arena.
            if (frame.lower < arena.end and frame.upper > arena.start) return null;
        }
        return .{ .owned = location };
    }

    fn disjoint(self: Memory, first: Cell, second: Cell) bool {
        return switch (first) {
            .owned => |left| switch (second) {
                .owned => |right| self.model.disjoint(left, 1, right, 1),
                .arena => true,
            },
            .arena => |left| switch (second) {
                .owned => true,
                .arena => |right| left != right,
            },
        };
    }
};

const State = struct {
    allocator: std.mem.Allocator,
    registers: [3]?Value = @splat(null),
    memory: std.ArrayList(Fact) = .empty,
    nz_value: ?Value = null,
    next: Value = 256, // 0..255 are exact literal bytes; other IDs are opaque.

    fn clear(self: *State) void {
        self.registers = @splat(null);
        self.nz_value = null;
        self.memory.clearRetainingCapacity();
    }
    fn fresh(self: *State) Value {
        defer self.next += 1;
        return self.next;
    }
    fn register(self: *State, index: usize) Value {
        if (self.registers[index] == null) self.registers[index] = self.fresh();
        return self.registers[index].?;
    }
    fn read(self: *State, location: Cell) !Value {
        for (self.memory.items) |fact| if (std.meta.eql(fact.location, location)) return fact.value;
        const value = self.fresh();
        try self.memory.append(self.allocator, .{ .location = location, .value = value });
        return value;
    }
    fn invalidate(self: *State, memory: Memory, written: Cell) void {
        var index: usize = 0;
        while (index < self.memory.items.len) {
            if (!memory.disjoint(self.memory.items[index].location, written)) {
                _ = self.memory.swapRemove(index);
            } else index += 1;
        }
    }
    fn loadValue(self: *State, memory: Memory, inst: machine.Instruction) !?Value {
        return switch (inst.operand) {
            .immediate => |text| byte: {
                const value = machine.integer(text) orelse break :byte null;
                break :byte if (value <= 255) value else null;
            },
            .direct, .address => if (memory.resolve(inst)) |location| try self.read(location) else null,
            else => null,
        };
    }
    fn observe(self: *State, memory: Memory, inst: machine.Instruction) !void {
        const effect = inst.effects();
        if (effect.barrier or effect.memory == .stack) {
            self.clear();
            return;
        }
        if (effect.writes & machine.nz != 0) self.nz_value = null;
        if (inst.operand == .none) switch (inst.op) {
            .tax => {
                const value = self.register(0);
                self.registers[1] = value;
                self.nz_value = value;
                return;
            },
            .tay => {
                const value = self.register(0);
                self.registers[2] = value;
                self.nz_value = value;
                return;
            },
            .txa => {
                const value = self.register(1);
                self.registers[0] = value;
                self.nz_value = value;
                return;
            },
            .tya => {
                const value = self.register(2);
                self.registers[0] = value;
                self.nz_value = value;
                return;
            },
            else => {},
        };
        switch (effect.memory) {
            .write, .read_write => {
                const location = memory.resolve(inst) orelse {
                    self.clear();
                    return;
                };
                self.invalidate(memory, location);
                if (storeRegister(inst.op)) |index| try self.memory.append(self.allocator, .{ .location = location, .value = self.register(index) });
            },
            .read => if (memory.resolve(inst) == null) {
                self.clear();
                return;
            },
            .none => {},
            .stack => unreachable,
        }
        for (&self.registers, masks) |*known, mask| if (effect.writes & mask != 0) {
            known.* = null;
        };
    }
};

/// Narrow read-only interface for other target-aware passes. It uses exactly
/// the owned-byte value numbering employed by reload cleanup. The model is
/// borrowed; callers own basic-block/source-boundary invalidation.
pub const AvailableBytes = struct {
    state: State,
    memory: Memory,
    pub fn init(allocator: std.mem.Allocator, model: storage.Model) AvailableBytes {
        return .{ .state = .{ .allocator = allocator }, .memory = .{ .model = model } };
    }
    pub fn deinit(self: *AvailableBytes) void {
        self.state.memory.deinit(self.state.allocator);
    }
    pub fn clear(self: *AvailableBytes) void {
        self.state.clear();
    }
    pub fn matches(self: *AvailableBytes, register_index: usize, operand: machine.Instruction) !bool {
        const value = self.state.registers[register_index] orelse return false;
        return value == (try self.state.loadValue(self.memory, operand) orelse return false);
    }
    pub fn advance(self: *AvailableBytes, inst: machine.Instruction) !void {
        if (loadRegister(inst.op)) |dest| if (try self.state.loadValue(self.memory, inst)) |value| {
            self.state.registers[dest] = value;
            self.state.nz_value = value;
            return;
        };
        try self.state.observe(self.memory, inst);
    }
};

/// Value numbers describe bytes, not the cells they once occupied. A write
/// invalidates overlapping memory facts without changing an old register value.
/// All stores remain. Every replacement produces identical register/NZ outputs;
/// redundant loads additionally require a final, removal-aware NZ demand proof.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteInternal(allocator, program, assembly, .loads);
}

/// Revisit stable owned-byte reloads after parameter aliases and inlining.
/// Keep source publications, every store and all non-owned/volatile reads.
/// Only the same destination's already-known byte can replace its real load;
/// final simultaneous source-aware NZ demand must permit omitting the refresh.
pub fn rewriteReloads(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteInternal(allocator, program, assembly, .source_reloads);
}

/// Late, transfer-only cleanup. Keep every load, source marker and real store.
/// Byte equality is necessary; NZ must already describe that byte or be dead
/// after the complete simultaneous removal set.
pub fn rewriteTransfers(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteInternal(allocator, program, assembly, .transfers);
}

/// Remove source-unobserved dead copies first, then compute byte/NZ facts
/// afresh from the reduced text. No earlier value ID crosses that boundary.
pub fn rewriteDeadTransfers(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0) return null;
    for (program.functions) |function| if (function.exported and !std.mem.eql(u8, function.name, "main")) return null;
    var needs_arena = options.abi.default_frame != .static;
    for (options.abi.functions) |policy| if (policy.frame != .static) {
        needs_arena = true;
        break;
    };
    const dead = try cfg.rewriteSourceTransfers(allocator, assembly);
    if (dead.stats.removed == 0) {
        allocator.free(dead.assembly);
        return rewriteInternal(allocator, program, assembly, .source_transfers);
    }
    errdefer allocator.free(dead.assembly);
    var graph = try layout.parseForSize(allocator, assembly);
    defer graph.deinit(allocator);
    if (!graph.complete) {
        allocator.free(dead.assembly);
        return null;
    }
    const permitted = if (needs_arena)
        (try private_stack.prove(allocator, program, graph.raw.items)) != null and try image.permitsPrivateStackRewriteWithOverflowTrap(allocator, graph, program)
    else
        try image.permitsPrivateStackRewrite(allocator, graph, program);
    if (!permitted) {
        allocator.free(dead.assembly);
        return null;
    }
    if (try rewriteInternal(allocator, program, dead.assembly, .source_transfers)) |rewritten| {
        allocator.free(dead.assembly);
        return rewritten;
    }
    return dead.assembly;
}

const Mode = enum { loads, transfers, source_transfers, source_reloads };
fn copiedRegisters(inst: machine.Instruction) ?struct { from: usize, to: usize } {
    if (inst.operand != .none) return null;
    return switch (inst.op) {
        .tax => .{ .from = 0, .to = 1 },
        .tay => .{ .from = 0, .to = 2 },
        .txa => .{ .from = 1, .to = 0 },
        .tya => .{ .from = 2, .to = 0 },
        else => null,
    };
}

fn rewriteInternal(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8, mode: Mode) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0) return null;
    var needs_private_arena = options.abi.default_frame != .static;
    for (options.abi.functions) |policy| if (policy.frame != .static) {
        needs_private_arena = true;
        break;
    };
    if (mode == .source_reloads) for (program.functions) |function| {
        if (@import("frame_layout.zig").effectivePolicy(program, function.name) != .static) needs_private_arena = true;
    };
    for (program.functions) |function| if (function.exported and !std.mem.eql(u8, function.name, "main")) return null;
    var graph = try layout.parseForSize(allocator, assembly);
    defer graph.deinit(allocator);
    if (!graph.complete) return null;
    const arena: ?private_stack.Domain = if (needs_private_arena)
        (try private_stack.prove(allocator, program, graph.raw.items)) orelse return null
    else
        null;
    var model = storage.Model.init(allocator);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    const memory: Memory = .{ .model = model, .arena = arena };
    const edits = try allocator.alloc(Edit, graph.raw.items.len);
    defer allocator.free(edits);
    @memset(edits, .keep);
    var state: State = .{ .allocator = allocator };
    defer state.memory.deinit(allocator);
    var source_query: ?cfg.OutputQuery = if (mode == .source_reloads) try cfg.OutputQuery.initWithSourceConsumers(allocator, assembly) else null;
    defer if (source_query) |*query| query.deinit();
    var cursor: usize = 0;
    var candidates: usize = 0;
    for (graph.nodes.items) |node| {
        if (source_query) |*query| {
            for (query.analysis.nodes.items[cursor..node.index]) |raw_node| if (raw_node.boundary) {
                state.clear();
            };
            cursor = node.index + 1;
        }
        if (node.zone != .code or layout.label(node.text) != null) {
            state.clear();
            continue;
        }
        const inst = machine.Instruction.parse(node.text) orelse {
            state.clear();
            continue;
        };
        if (mode == .transfers or mode == .source_transfers) if (copiedRegisters(inst)) |copy| {
            const value = state.register(copy.from);
            if (state.registers[copy.to] == value) {
                edits[node.index] = if (state.nz_value == value) .drop else .tentative;
                candidates += 1;
            }
        };
        if (loadRegister(inst.op)) |dest| {
            if (try state.loadValue(memory, inst)) |value| {
                if (mode == .loads) {
                    if (state.registers[dest] == value) {
                        edits[node.index] = .tentative;
                    } else {
                        for (state.registers, 0..) |known, from| {
                            if (known == value) if (transfer(from, dest)) |op| {
                                edits[node.index] = .{ .transfer = op };
                                break;
                            };
                        }
                        if (edits[node.index] == .keep and inst.operand != .immediate and value < 256)
                            edits[node.index] = .{ .literal = .{ .op = inst.op, .value = @intCast(value) } };
                    }
                    if (edits[node.index] != .keep) candidates += 1;
                }
                if (mode == .source_reloads and inst.operand == .direct and state.registers[dest] == value) {
                    if (visible(model, inst)) |location| {
                        // Source replay currently certifies image-owned RAM
                        // read points. Do not enroll promoted ZP cells here.
                        if (model.frames.items[location.frame].lower >= 0x200) {
                            edits[node.index] = .tentative;
                            candidates += 1;
                        }
                    }
                }
                state.registers[dest] = value;
                state.nz_value = value;
                continue;
            }
        }
        try state.observe(memory, inst);
    }
    if (candidates == 0) return null;
    if (arena != null) {
        if (!try image.permitsPrivateStackRewriteWithOverflowTrap(allocator, graph, program)) return null;
    } else if (mode != .loads) {
        if (!try image.permitsPrivateStackRewrite(allocator, graph, program)) return null;
    } else if (!try image.permitsLocalShrink(allocator, graph, program)) return null;
    var query = if (mode == .source_transfers or mode == .source_reloads) try cfg.OutputQuery.initWithSourceConsumers(allocator, assembly) else try cfg.OutputQuery.initWithLiteralIndex(allocator, assembly);
    defer query.deinit();
    // Same-byte/NZ and dead-NZ deletions share the maximal removal set. A
    // disappearing transfer must not certify another candidate's dead flags.
    // Restoring rejected candidates only adds NZ kills.
    for (edits, 0..) |edit, index| if (edit == .tentative or edit == .drop) query.markRemoved(index);
    var changed: usize = 0;
    for (edits, 0..) |*edit, index| {
        if (edit.* == .tentative) edit.* = if (try query.deadAfterLine(index, machine.nz)) .drop else .keep;
        if (edit.* != .keep) changed += 1;
    }
    if (changed == 0) return null;
    var output: std.Io.Writer.Allocating = .init(allocator);
    errdefer output.deinit();
    for (graph.raw.items, edits, 0..) |line, edit, index| {
        switch (edit) {
            .keep => {
                try output.writer.writeAll(line);
                if (index + 1 < edits.len) try output.writer.writeByte('\n');
            },
            .drop => {},
            .transfer => |op| try output.writer.print("    {s}\n", .{@tagName(op)}),
            .literal => |literal| try output.writer.print("    {s} #{d}\n", .{ @tagName(literal.op), literal.value }),
            .tentative => unreachable,
        }
    }
    return try output.toOwnedSlice();
}

const parser = @import("../../parser.zig");
const a = std.testing.allocator;
const source = "fn f() callconv(.static) void {} export fn main() void { f(); }";
const header = "* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const end = "    rts\n; zeropage_section_end owner=function:f kind=code\n" ++
    "; zeropage_section_begin owner=function:f kind=static_frame\nf_a:\n    .byte 0\nf_b:\n    .byte 0\nf_pair:\nf_lo:\n    .byte 0\nf_hi:\n    .byte 0\nf_c:\n    .byte 0\n; zeropage_section_end owner=function:f kind=static_frame\n";

fn check(body: []const u8, expected: ?[]const u8) !void {
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ header, body, end });
    defer a.free(input);
    const result = try rewrite(a, parsed.program, input);
    defer if (result) |text| a.free(text);
    if (expected) |want| {
        const output = try std.mem.concat(a, u8, &.{ header, want, end });
        defer a.free(output);
        try std.testing.expectEqualStrings(output, result orelse return error.ExpectedForwarding);
    } else try std.testing.expect(result == null);
}

test "register values forward all legal transfers through copied cells" {
    try check("    ldy f_a\n    sty f_b\n    lda f_b\n    sta f_hi\n    ldx f_hi\n", "    ldy f_a\n    sty f_b\n    tya\n    sta f_hi\n    tax\n");
    try check("    ldx f_hi\n    lda f_a\n    sta f_lo\n    lda f_pair+1\n", "    ldx f_hi\n    lda f_a\n    sta f_lo\n    txa\n");
    try check("    lda f_a\n    sta f_b\n    ldy f_b\n", "    lda f_a\n    sta f_b\n    tay\n");
}

test "register values remove loads only with final removed packet flag proof" {
    try check("    ldy f_a\n    sty f_b\n    ldy f_b\n    lda #5\n", "    ldy f_a\n    sty f_b\n    lda #5\n");
    try check("    ldx f_a\n    lda f_b\n    ldx f_a\n", null);
    // Neither original NZ kill may certify the other disappearing load.
    try check("    ldx f_a\n    lda f_b\n    ldx f_a\n    lda f_b\n", null);
    try check("    lda #5\n    ldx #9\n    lda #5\n    ldy #8\n", "    lda #5\n    ldx #9\n    ldy #8\n");
}

test "register values keep old register values distinct from overwritten aliases" {
    try check("    ldx f_pair+1\n    lda f_a\n    sta f_hi\n    lda #9\n    lda f_pair+1\n", null);
    try check("    ldx f_hi\n    inc f_pair+1\n    lda f_hi\n", null);
    try check("    ldx f_hi\n    inc f_lo\n    lda f_pair+1\n", "    ldx f_hi\n    inc f_lo\n    txa\n");
    try check("    lda f_a\n    sta f_b\n    lda #9\n    tax\n    lda f_b\n", null);
}

test "register values forward constants without inventing X Y transfers" {
    try check("    lda #37\n    sta f_a\n    lda #8\n    ldy f_a\n", "    lda #37\n    sta f_a\n    lda #8\n    ldy #37\n");
    try check("    ldx #37\n    ldy #37\n", null);
    try check("    lda #37\n    ldx #37\n", "    lda #37\n    tax\n");
    try check("    ldy f_a\n    sty f_b\n    ldx f_b\n", null);
}

test "register values invalidate at control unknown memory and mode boundaries" {
    for ([_][]const u8{
        "    lda $dc04\n",  "    sta $c100\n",    "    lda (pointer),y\n",   "    sta f_a,x\n",
        "    lda f_a,x\n",  "    sed\n",          "    cld\n",               "    sei\n",
        "    tsx\n",        "    pha\n    pla\n", "    bne again\nagain:\n", "again:\n",
        "    jsr helper\n",
    }) |barrier| {
        const body = try std.mem.concat(a, u8, &.{ "    ldx f_hi\n", barrier, "    lda f_hi\n" });
        defer a.free(body);
        try check(body, null);
    }
}

test "register values preserve frame bytes roots and whole image observer guards" {
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const input = header ++ "    ldx f_hi\n    lda f_hi\n" ++ end;
    const result = (try rewrite(a, parsed.program, input)) orelse return error.ExpectedForwarding;
    defer a.free(result);
    try std.testing.expect(std.mem.indexOf(u8, result, "\nf:\n") != null);
    try std.testing.expect(std.mem.endsWith(u8, result, end));
    var program = parsed.program;
    // An unused arena alone does not change otherwise static machine code.
    program.zeropage_options.stack = .{ .base = 0xc800, .size = 256 };
    const reserved = (try rewrite(a, program, input)) orelse return error.ExpectedForwarding;
    defer a.free(reserved);
    try std.testing.expectEqualStrings(result, reserved);
    program.zeropage_options.abi.default_frame = .stack;
    try std.testing.expect((try rewrite(a, program, input)) == null);
    for ([_][]const u8{ "$a000", "$e000" }) |origin| {
        const changed = try std.mem.replaceOwned(u8, a, input, "$2000", origin);
        defer a.free(changed);
        try std.testing.expect((try rewrite(a, parsed.program, changed)) == null);
    }
    const observer = input ++ "observed:\n    .word f\n";
    try std.testing.expect((try rewrite(a, parsed.program, observer)) == null);
}

fn checkTransfers(body: []const u8, expected: ?[]const u8) !void {
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ header, body, end });
    defer a.free(input);
    const result = try rewriteTransfers(a, parsed.program, input);
    defer if (result) |text| a.free(text);
    if (expected) |want| {
        const output = try std.mem.concat(a, u8, &.{ header, want, end });
        defer a.free(output);
        try std.testing.expectEqualStrings(output, result orelse return error.ExpectedIdempotentTransfer);
    } else try std.testing.expect(result == null);
}

test "late register transfers preserve identical live NZ for all four copies" {
    try checkTransfers("    tax\n    clc\n    txa\n", "    tax\n    clc\n");
    try checkTransfers("    txa\n    sec\n    tax\n", "    txa\n    sec\n");
    try checkTransfers("    tay\n    sec\n    tya\n", "    tay\n    sec\n");
    try checkTransfers("    tya\n    clc\n    tay\n", "    tya\n    clc\n");
}

test "late register transfers require byte identity rather than incoming coincidence" {
    try checkTransfers("    tax\n", null);
    try checkTransfers("    txa\n", null);
    try checkTransfers("    tay\n", null);
    try checkTransfers("    tya\n", null);
    try checkTransfers("    lda f_a\n    ldx f_b\n    tax\n", null);
    try checkTransfers("    tax\n    lda #9\n    txa\n", null);
}

test "late register transfer equality does not imply equal flags after compare" {
    try checkTransfers("    tax\n    cmp #1\n    txa\n", null);
    try checkTransfers("    tax\n    cmp #1\n    txa\n    beq done\ndone:\n", null);
    try checkTransfers("    tay\n    inc f_b\n    tya\n", null);
    try checkTransfers("    tay\n    bit f_b\n    tya\n", null);
}

test "late register transfers may omit distinct NZ only after simultaneous dead proof" {
    try checkTransfers("    tax\n    cmp #1\n    txa\n    ldy #7\n", "    tax\n    cmp #1\n    ldy #7\n");
    const first = "    tya\n    tax\n    cmp #1\n";
    // TAY/TYA would kill NZ in the original stream, but both also disappear.
    // TXA must remain to establish the live BNE/return flags.
    try checkTransfers(first ++ "    txa\n    tay\n    tya\n    bne done\ndone:\n", first ++ "    txa\n    bne done\ndone:\n");
    try checkTransfers(first ++ "    txa\n    tay\n    tya\n", first ++ "    txa\n");
}

test "late register transfers retain source marker stores and identical live branches" {
    const mark = "    ; zeropage_private_local_store owner=f binding=a label=f_a byte=0 register=a\n";
    try checkTransfers("    tya\n" ++ mark ++ "    sta f_a\n    sec\n    tay\n    beq done\ndone:\n", "    tya\n" ++ mark ++ "    sta f_a\n    sec\n    beq done\ndone:\n");
}

test "late register transfers retain every original load and known literal flag source" {
    try checkTransfers("    ldy #5\n    lda #5\n    tay\n", "    ldy #5\n    lda #5\n");
    try checkTransfers("    lda f_a\n    ldx f_a\n    txa\n", "    lda f_a\n    ldx f_a\n");
    try checkTransfers("    lda f_a\n    ldx f_a\n", null);
}

test "late register transfers reset byte and NZ facts at barriers and labels" {
    for ([_][]const u8{
        "    lda $dc04\n",    "    sta $c100\n",    "    lda (pointer),y\n", "    sta f_a,x\n",
        "    pha\n    pla\n", "    php\n    plp\n", "    jsr helper\n",      "    bne join\njoin:\n",
        "join:\n",            "    sed\n",
    }) |barrier| {
        const body = try std.mem.concat(a, u8, &.{ "    tax\n", barrier, "    txa\n" });
        defer a.free(body);
        try checkTransfers(body, null);
    }
}

test "late register transfers reject public roots and image or hardware observers" {
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const input = header ++ "    tya\n    clc\n    tay\n" ++ end;
    var functions = try a.dupe(ast.Function, parsed.program.functions);
    defer a.free(functions);
    var program = parsed.program;
    program.functions = functions;
    functions[0].exported = true;
    try std.testing.expect((try rewriteTransfers(a, program, input)) == null);
    const observed = input ++ "observed:\n    .word f\n";
    try std.testing.expect((try rewriteTransfers(a, parsed.program, observed)) == null);
}

test "late register transfer shrink preserves actual hardware and arena observer guards" {
    const hardware = try parser.parseSource(a, "fn f() callconv(.static)u8{const p:*volatile u8=@ptrFromInt(0x100);return p.*;}export fn main()void{_=f();}");
    defer hardware.deinit(a);
    const input = header ++ "    tya\n    clc\n    tay\n" ++ end;
    const hardware_result = try rewriteTransfers(a, hardware.program, input);
    defer if (hardware_result) |text| a.free(text);
    try std.testing.expect(hardware_result == null);
    const arena = try parser.parseSource(a, "memory{region frames:c64 at 0xc800 size 256;stack in frames;image prg{address_limit=0xc000;}}fn f()callconv(.stack)u8{const p:*volatile u8=@ptrFromInt(0xc800);return p.*;}export fn main()void{_=f();}");
    defer arena.deinit(a);
    const arena_result = try rewriteTransfers(a, arena.program, input);
    defer if (arena_result) |text| a.free(text);
    try std.testing.expect(arena_result == null);
}

fn checkDeadTransfers(body: []const u8, expected: ?[]const u8) !void {
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ header, body, end });
    defer a.free(input);
    const result = try rewriteDeadTransfers(a, parsed.program, input);
    defer if (result) |text| a.free(text);
    if (expected) |want| {
        const output = try std.mem.concat(a, u8, &.{ header, want, end });
        defer a.free(output);
        try std.testing.expectEqualStrings(output, result orelse return error.ExpectedDeadTransfer);
    } else try std.testing.expect(result == null);
}

test "dead register copies rebuild byte and NZ facts from retained operations" {
    const marks = "; zeropage_inline_begin function=f\n; zeropage_word_low_zero immediate=33024 op=add\n";
    const mark = "    ; zeropage_private_local_store owner=f binding=v label=f_a byte=0 register=a\n";
    try checkDeadTransfers("    tya\n" ++ mark ++ "    txa\n" ++ marks ++ "    tya\n    clc\n", "    tya\n" ++ mark ++ marks ++ "    clc\n");
    try checkDeadTransfers("    tya\n    txa\n" ++ mark ++ "    tya\n    clc\n", "    txa\n" ++ mark ++ "    tya\n    clc\n");
}

test "dead register copies never reuse facts supplied by removed definitions" {
    // The dead pass keeps TAX because TXA remains live; idempotent cleanup
    // can then remove TXA. It must not remove TAX using that later removal.
    try checkDeadTransfers("    tax\n    txa\n    sta f_a\n    ldx #0\n", "    tax\n    sta f_a\n    ldx #0\n");
    try checkDeadTransfers("    tax\n    txa\n    lda #0\n    ldx #0\n", "    lda #0\n    ldx #0\n");
}

test "dead register copies retain public and actual image hardware arena observers" {
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const input = header ++ "    txa\n    tya\n" ++ end;
    var funcs = try a.dupe(ast.Function, parsed.program.functions);
    defer a.free(funcs);
    var program = parsed.program;
    program.functions = funcs;
    funcs[0].exported = true;
    try std.testing.expect((try rewriteDeadTransfers(a, program, input)) == null);
    try std.testing.expect((try rewriteDeadTransfers(a, parsed.program, input ++ "observed:\n    .word f\n")) == null);
    const hardware = try parser.parseSource(a, "fn f()callconv(.static)u8{const p:*volatile u8=@ptrFromInt(0x100);return p.*;}export fn main()void{_=f();}");
    defer hardware.deinit(a);
    const result = try rewriteDeadTransfers(a, hardware.program, input);
    defer if (result) |text| a.free(text);
    try std.testing.expect(result == null);
    const arena = try parser.parseSource(a, "memory{region frames:c64 at 0xc800 size 256;stack in frames;image prg{address_limit=0xc000;}}fn f()callconv(.stack)u8{const p:*volatile u8=@ptrFromInt(0xc800);return p.*;}export fn main()void{_=f();}");
    defer arena.deinit(a);
    const arena_result = try rewriteDeadTransfers(a, arena.program, input);
    defer if (arena_result) |text| a.free(text);
    try std.testing.expect(arena_result == null);
}

test "dead register copies retain unknown source flag observers in the final NZ stage" {
    try checkDeadTransfers("    tax\n    cmp #1\n    txa\n; zeropage_future_flags_event\n    lda #4\n", null);
}

fn checkReloads(body: []const u8, expected: ?[]const u8) !void {
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ header, body, end });
    defer a.free(input);
    const result = try rewriteReloads(a, parsed.program, input);
    defer if (result) |text| a.free(text);
    if (expected) |want| {
        const output = try std.mem.concat(a, u8, &.{ header, want, end });
        defer a.free(output);
        try std.testing.expectEqualStrings(output, result orelse return error.ExpectedReloadRemoval);
    } else try std.testing.expect(result == null);
}
test "late owned reloads cross full source publications but keep their producers" {
    const mark = "    ; zeropage_private_local_store owner=f binding=a label=f_a byte=0 register=a\n";
    try checkReloads("    lda f_a\n" ++ mark ++ "    lda f_a\n    clc\n    adc #3\n", "    lda f_a\n" ++ mark ++ "    clc\n    adc #3\n");
    try checkReloads("    ldx f_a\n    stx f_b\n    ldx f_b\n    lda #7\n", "    ldx f_a\n    stx f_b\n    lda #7\n");
}
test "late owned reloads preserve full simultaneous NZ and source boundaries" {
    try checkReloads("    ldx f_a\n    lda f_b\n    ldx f_a\n    lda f_b\n", null);
    try checkReloads("    lda f_a\n    cmp #3\n    lda f_a\n    bne done\ndone:\n", null);
    try checkReloads("    lda f_a\n; zeropage_future_consumer register=a\n    lda f_a\n    adc #3\n", null);
    try checkReloads("    lda f_a\njoin:\n    lda f_a\n    adc #3\n", null);
}
test "late owned reloads reject overwritten aliases calls stack and volatile reads" {
    for ([_][]const u8{ "    inc f_a\n", "    lda #9\n    sta f_a\n", "    jsr helper\n", "    pha\n    pla\n", "    lda $dc04\n", "    sta f_a,x\n" }) |barrier| {
        const body = try std.mem.concat(a, u8, &.{ "    ldx f_a\n", barrier, "    ldx f_a\n    lda #7\n" });
        defer a.free(body);
        try checkReloads(body, null);
    }
    try checkReloads("    lda $dc04\n    lda $dc04\n    adc #3\n", null);
    try checkReloads("    lda f_a,x\n    lda f_a,x\n    adc #3\n", null);
    try checkReloads("    lda #0\n    lda #0\n    adc #3\n", null);
}
test "late owned reloads do not introduce transfers or literal replacements" {
    try checkReloads("    ldx f_a\n    lda f_a\n", null);
    try checkReloads("    lda #7\n    sta f_a\n    ldy f_a\n", null);
}
test "late owned reloads retain public and image or hardware observer gates" {
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const input = header ++ "    lda f_a\n    lda f_a\n    adc #3\n" ++ end;
    const functions = try a.dupe(ast.Function, parsed.program.functions);
    defer a.free(functions);
    var program = parsed.program;
    program.functions = functions;
    functions[0].exported = true;
    try std.testing.expect((try rewriteReloads(a, program, input)) == null);
    try std.testing.expect((try rewriteReloads(a, parsed.program, input ++ "observed:\n    .word f\n")) == null);
    const hardware = try parser.parseSource(a, "fn f() callconv(.static)u8{const p:*volatile u8=@ptrFromInt(0x100);return p.*;}export fn main()void{_=f();}");
    defer hardware.deinit(a);
    try std.testing.expect((try rewriteReloads(a, hardware.program, input)) == null);
}
