const std = @import("std");
const ast = @import("../../ast.zig");
const image = @import("unreachable_code.zig");
const layout = @import("branch_layout.zig");
const machine = @import("instruction.zig");

pub const Stats = struct { removed: usize = 0, loads_removed: usize = 0, carry_removed: usize = 0, identities_removed: usize = 0, transfers_removed: usize = 0, bytes_saved: usize = 0 };
pub const Result = struct { assembly: []u8, stats: Stats };
const Node = struct { text: []const u8, scope: usize, boundary: bool = false, instruction: ?machine.Instruction = null, label: bool = false, source_reads: u16 = 0 };
const Target = struct { index: usize, scope: usize, unique: bool = true };
const Key = struct { index: usize, mask: u16 };
const Status = enum { visiting, dead };
const Frame = struct { key: Key, entered: bool = false, children: [2]Key = undefined, count: usize = 0, next: usize = 0 };
const Step = union(enum) { dead, live, children: struct { values: [2]Key, count: usize } };

fn trim(text: []const u8) []const u8 {
    return std.mem.trim(u8, text, " \t\r");
}
fn labelName(text: []const u8) ?[]const u8 {
    if (text.len < 2 or text[text.len - 1] != ':') return null;
    const name = text[0 .. text.len - 1];
    if (!(std.ascii.isAlphabetic(name[0]) or name[0] == '_')) return null;
    for (name) |byte| if (!std.ascii.isAlphanumeric(byte) and byte != '_') return null;
    return name;
}
// These numeric byte operations preserve A and every flag except N/Z.
fn identity(instruction: machine.Instruction) bool {
    if (instruction.operand != .immediate) return false;
    const value = machine.integer(instruction.operand.immediate) orelse return false;
    return switch (instruction.op) {
        .ora, .eor => value == 0,
        .@"and" => value == 255,
        else => false,
    };
}
fn outputMask(instruction: machine.Instruction) u16 {
    return if (identity(instruction)) machine.nz else instruction.effects().writes;
}
fn registerTransfer(op: machine.Op) bool {
    return switch (op) {
        .tax, .tay, .tsx, .txa, .tya => true,
        else => false,
    };
}
fn immediateByte(instruction: machine.Instruction) ?u8 {
    if (instruction.operand != .immediate) return null;
    return std.math.cast(u8, machine.integer(instruction.operand.immediate) orelse return null);
}
fn candidate(node: Node, late: bool) ?machine.Instruction {
    if (node.scope == 0 or node.boundary) return null;
    const instruction = node.instruction orelse return null;
    switch (instruction.op) {
        .lda, .ldx, .ldy => {
            // Start with literal byte immediates, leaving address/relocation
            // expressions and unsupported assembler shapes entirely intact.
            if (immediateByte(instruction) == null) return null;
        },
        .sec, .clc => if (instruction.operand != .none) return null,
        .ora, .eor, .@"and" => if (!identity(instruction)) return null,
        else => if (!late or !registerTransfer(instruction.op) or instruction.operand != .none) return null,
    }
    return instruction;
}

const registers_mask = [_]u16{ machine.a, machine.x, machine.y };

fn byteFlags(value: u8) u16 {
    if (value == 0) return machine.z;
    return if (value & 0x80 != 0) machine.n else 0;
}

fn removeRepeatedValues(analysis: Analysis, removed: []bool, proof: *Proof, stats: *Stats) !void {
    const nodes = analysis.nodes.items;
    var registers: [registers_mask.len]?u8 = @splat(null);
    var nz: ?u16 = null;
    for (nodes, removed, 0..) |node, *drop, index| {
        if (drop.*) continue;
        if (!node.boundary and (node.text.len == 0 or node.text[0] == ';')) continue;
        const instruction = node.instruction;
        const effects = if (instruction) |inst| literalIndexedEffects(inst, node.text) orelse inst.effects() else machine.Effects{ .barrier = true };
        if (node.scope == 0 or effects.barrier) {
            registers = @splat(null);
            nz = null;
            continue;
        }
        const inst = instruction.?;
        const transfer = inst.operand == .none and registerTransfer(inst.op);
        const value = if (transfer) switch (inst.op) {
            .tax, .tay => registers[0],
            .txa => registers[1],
            .tya => registers[2],
            else => null,
        } else immediateByte(inst);
        const dest: ?usize = switch (inst.op) {
            .lda, .txa, .tya => 0,
            .ldx, .tax => 1,
            .ldy, .tay => 2,
            else => null,
        };
        if (dest != null and value != null) {
            const reg = dest.?;
            const flags = byteFlags(value.?);
            const changed = if (nz) |known| known ^ flags else machine.nz;
            if (registers[reg] == value) {
                // A backedge can revisit the instruction. Its own N/Z
                // overwrite disappears along with its register write.
                drop.* = true;
                if (changed == 0 or try proof.dead(nodes, analysis.targets, removed, .{ .index = index + 1, .mask = changed }, null)) {
                    stats.removed += 1;
                    if (transfer) {
                        stats.transfers_removed += 1;
                        stats.bytes_saved += 1;
                    } else {
                        stats.loads_removed += 1;
                        stats.bytes_saved += 2;
                    }
                    continue;
                }
                drop.* = false;
            }
            registers[reg] = value;
            nz = flags;
            continue;
        }
        for (&registers, registers_mask) |*known, mask| {
            if (effects.writes & mask != 0) known.* = null;
        }
        if (effects.writes & machine.nz != 0) nz = null;
    }
}
fn conditional(op: machine.Op) bool {
    return switch (op) {
        .bcc, .bcs, .beq, .bne, .bmi, .bpl, .bvc, .bvs => true,
        else => false,
    };
}
fn jumpTarget(nodes: []const Node, targets: std.StringHashMap(Target), index: usize, instruction: machine.Instruction) ?usize {
    if (instruction.operand != .direct or instruction.operand.direct.offset != 0) return null;
    const target = targets.get(instruction.operand.direct.name) orelse return null;
    if (!target.unique or target.scope == 0 or target.scope != nodes[index].scope) return null;
    return target.index;
}
fn literalIndexedEffects(instruction: machine.Instruction, text: []const u8) ?machine.Effects {
    if (instruction.operand != .unknown or (instruction.op != .lda and instruction.op != .sta and instruction.op != .ldx)) return null;
    const operand = layout.literalIndex(text) orelse return null;
    if (operand.address < 256 or (instruction.op == .ldx and operand.register != machine.y)) return null;
    var effects = (machine.Instruction{ .op = instruction.op, .operand = .{ .address = operand.address } }).effects();
    effects.reads |= operand.register;
    return effects;
}

fn advance(nodes: []const Node, targets: std.StringHashMap(Target), removed: []const bool, key: Key, allow_literal_index: bool, dead_at_return: u16) Step {
    if (key.mask == 0) return .dead;
    if (key.index >= nodes.len) return .live;
    const node = nodes[key.index];
    if (node.boundary or node.scope == 0 or node.source_reads & key.mask != 0) return .live;
    if (removed[key.index] or node.text.len == 0 or node.text[0] == ';' or node.label)
        return .{ .children = .{ .values = .{ .{ .index = key.index + 1, .mask = key.mask }, undefined }, .count = 1 } };
    const instruction = node.instruction orelse return .live;
    const indexed_effects = if (allow_literal_index) literalIndexedEffects(instruction, node.text) else null;
    const effects = indexed_effects orelse instruction.effects();
    // Every register/physical-flag read is checked before that instruction's
    // writes. CMP consumes A even though it kills C/N/Z, for example.
    if (effects.reads & key.mask != 0) return .live;
    if (instruction.op == .rts and key.mask & ~dead_at_return == 0) return .dead;
    if (instruction.op == .jmp or conditional(instruction.op)) {
        const target = jumpTarget(nodes, targets, key.index, instruction) orelse return .live;
        return .{ .children = .{
            .values = .{ .{ .index = target, .mask = key.mask }, .{ .index = key.index + 1, .mask = key.mask } },
            .count = if (instruction.op == .jmp) 1 else 2,
        } };
    }
    // Calls/returns, unknown addressing and status-mode barriers expose all
    // surviving outputs. Do not infer interprocedural or interrupt liveness.
    if (effects.barrier) return .live;
    const mask = key.mask & ~effects.writes;
    if (mask == 0) return .dead;
    return .{ .children = .{ .values = .{ .{ .index = key.index + 1, .mask = mask }, undefined }, .count = 1 } };
}

const Proof = struct {
    allocator: std.mem.Allocator,
    memo: std.AutoHashMap(Key, Status),
    stack: std.ArrayList(Frame) = .empty,
    allow_literal_index: bool = false,
    dead_at_return: u16 = 0,
    allow_unread_cycles: bool = false,

    fn init(allocator: std.mem.Allocator) Proof {
        return .{ .allocator = allocator, .memo = .init(allocator) };
    }
    fn deinit(self: *Proof) void {
        self.memo.deinit();
        self.stack.deinit(self.allocator);
    }
    fn dead(self: *Proof, nodes: []const Node, targets: std.StringHashMap(Target), removed: []const bool, start: Key, kill_line: ?usize) !bool {
        self.memo.clearRetainingCapacity();
        self.stack.clearRetainingCapacity();
        try self.stack.append(self.allocator, .{ .key = start });
        while (self.stack.items.len != 0) {
            const frame = &self.stack.items[self.stack.items.len - 1];
            if (!frame.entered) {
                if (self.memo.get(frame.key)) |status| {
                    // An opt-in liveness query can close a backedge without
                    // a read: all other exits/consumers are still traversed.
                    // Legacy value-removal queries retain their old rule.
                    if (status == .visiting and !self.allow_unread_cycles) return false;
                    _ = self.stack.pop();
                    continue;
                }
                const step: Step = if (frame.key.index == kill_line) .dead else advance(nodes, targets, removed, frame.key, self.allow_literal_index, self.dead_at_return);
                switch (step) {
                    .live => return false,
                    .dead => {
                        try self.memo.put(frame.key, .dead);
                        _ = self.stack.pop();
                        continue;
                    },
                    .children => |children| {
                        try self.memo.put(frame.key, .visiting);
                        frame.entered = true;
                        frame.children = children.values;
                        frame.count = children.count;
                    },
                }
            }
            if (frame.next < frame.count) {
                const child = frame.children[frame.next];
                frame.next += 1;
                try self.stack.append(self.allocator, .{ .key = child });
            } else {
                try self.memo.put(frame.key, .dead);
                _ = self.stack.pop();
            }
        }
        return true;
    }
};

fn identifier(text: []const u8) bool {
    if (text.len == 0 or !(std.ascii.isAlphabetic(text[0]) or text[0] == '_')) return false;
    for (text) |c| if (!std.ascii.isAlphanumeric(c) and c != '_') return false;
    return true;
}

/// null closes a proof at an unknown/malformed source event. A known note has
/// no dynamic register consumer; actual control edges remain real instructions.
/// Read-only recognition for control rewrites that preserve every source CPU
/// value but must still reject unknown future physical-observer annotations.
pub fn sourceNoteKnown(text: []const u8) bool {
    return sourceReads(text) != null;
}

fn sourceReads(text: []const u8) ?u16 {
    var fields = std.mem.tokenizeAny(u8, text, " \t");
    if (!std.mem.eql(u8, fields.next() orelse return 0, ";")) return null;
    const tag = fields.next() orelse return 0;
    if (!std.mem.startsWith(u8, tag, "zeropage_")) return 0;
    if (std.mem.eql(u8, tag, "zeropage_stack_compare_width")) {
        // R227's typed comparison description is not a value publication.
        // Validate its complete existing schema; future/extended notes stay
        // barriers. Actual LDA/CMP/branch consumers remain real instructions.
        var seen: u4 = 0;
        var lhs: u8 = 0;
        var rhs: u8 = 0;
        while (fields.next()) |field| {
            const equal = std.mem.indexOfScalar(u8, field, '=') orelse return null;
            const key = field[0..equal];
            const value = field[equal + 1 ..];
            const bit: u4 = if (std.mem.eql(u8, key, "owner")) 1 else if (std.mem.eql(u8, key, "lhs")) 2 else if (std.mem.eql(u8, key, "rhs")) 4 else if (std.mem.eql(u8, key, "high")) 8 else return null;
            if (seen & bit != 0) return null;
            seen |= bit;
            switch (bit) {
                1 => if (!identifier(value)) return null,
                2 => lhs = std.fmt.parseInt(u8, value, 10) catch return null,
                4 => rhs = std.fmt.parseInt(u8, value, 10) catch return null,
                8 => if (!std.mem.eql(u8, value, "implicit_zero")) return null,
                else => unreachable,
            }
        }
        return if (seen == 15 and ((lhs == 1 and rhs == 2) or (lhs == 2 and rhs == 1))) 0 else null;
    }
    if (std.mem.eql(u8, tag, "zeropage_elided_static_allocation")) return if (fields.next() == null) 0 else null;
    if (std.mem.eql(u8, tag, "zeropage_elided_static_local")) {
        // Existing allocation-result description, never a source value
        // publication or optimizer permission. Keep its exact scalar schema;
        // actual instructions/ownership still supply every consumer fact.
        var seen: u4 = 0;
        var owner: []const u8 = "";
        var binding: []const u8 = "";
        var label: []const u8 = "";
        while (fields.next()) |field| {
            const eq = std.mem.indexOfScalar(u8, field, '=') orelse return null;
            const key = field[0..eq];
            const value = field[eq + 1 ..];
            const bit: u4 = if (std.mem.eql(u8, key, "owner")) 1 else if (std.mem.eql(u8, key, "binding")) 2 else if (std.mem.eql(u8, key, "label")) 4 else if (std.mem.eql(u8, key, "width")) 8 else return null;
            if (seen & bit != 0) return null;
            seen |= bit;
            switch (bit) {
                1 => {
                    if (!identifier(value)) return null;
                    owner = value;
                },
                2 => {
                    if (!identifier(value)) return null;
                    binding = value;
                },
                4 => {
                    if (!identifier(value)) return null;
                    label = value;
                },
                8 => if (!std.mem.eql(u8, value, "1") and !std.mem.eql(u8, value, "2")) return null,
                else => unreachable,
            }
        }
        if (seen != 15 or label.len != owner.len + 1 + binding.len or !std.mem.startsWith(u8, label, owner) or label[owner.len] != '_' or !std.mem.eql(u8, label[owner.len + 1 ..], binding)) return null;
        return 0;
    }
    const names: []const []const u8 = if (std.mem.eql(u8, tag, "zeropage_private_local_store"))
        &.{ "owner", "binding", "label", "byte", "register" }
    else if (std.mem.eql(u8, tag, "zeropage_private_parameter_store"))
        &.{ "caller", "owner", "binding", "label", "byte", "register" }
    else if (std.mem.eql(u8, tag, "zeropage_private_arena_store"))
        &.{ "owner", "binding", "offset", "width", "fp", "byte", "register" }
    else {
        // These are producer/placement/selection notes, not source-value
        // assignment events. The complete typed native protocol observes only
        // the three store-marker forms above, plus actual calls/control edges.
        for ([_][]const u8{
            "zeropage_inline_begin",  "zeropage_inline_end",            "zeropage_word_low_zero",
            "zeropage_value_cleanup", "zeropage_loop_begin",            "zeropage_loop_end",
            "zeropage_loop_capture",  "zeropage_scalar_call_selection", "zeropage_pointer_read",
            "zeropage_loop_range",    "zeropage_switch_result",         "zeropage_loop_pointer_read",
            "zeropage_stack_literal", "zeropage_loop_invariant",        "zeropage_pointer_reuse",
            "zeropage_liveness",      "zeropage_stride_selection",      "zeropage_byte_bound",
        }) |note| if (std.mem.eql(u8, tag, note)) return 0;
        return null;
    };
    var seen: u16 = 0;
    var read: u16 = 0;
    var carry_source = false;
    var byte: u32 = 0;
    var width: u32 = 2;
    while (fields.next()) |field| {
        const eq = std.mem.indexOfScalar(u8, field, '=') orelse return null;
        const key = field[0..eq];
        const value = field[eq + 1 ..];
        var found = false;
        for (names, 0..) |name, i| if (std.mem.eql(u8, key, name)) {
            const bit = @as(u16, 1) << @as(u4, @intCast(i));
            if (seen & bit != 0 or value.len == 0) return null;
            seen |= bit;
            found = true;
            if (std.mem.eql(u8, key, "register")) {
                read = if (std.mem.eql(u8, value, "a")) machine.a else if (std.mem.eql(u8, value, "x")) machine.x else if (std.mem.eql(u8, value, "y")) machine.y else if (std.mem.eql(u8, value, "c")) machine.c else return null;
                carry_source = std.mem.eql(u8, value, "c");
            } else if (std.mem.eql(u8, key, "byte") or std.mem.eql(u8, key, "offset") or
                std.mem.eql(u8, key, "width") or std.mem.eql(u8, key, "fp"))
            {
                const number = std.fmt.parseInt(u32, value, 10) catch return null;
                if (number > 65535) return null;
                if (std.mem.eql(u8, key, "byte")) byte = number;
                if (std.mem.eql(u8, key, "width")) width = number;
            } else if (!identifier(value)) return null;
            break;
        };
        if (!found) return null;
    }
    const required = (@as(u16, 1) << @as(u4, @intCast(names.len))) - 1;
    return if (seen == required and width >= 1 and width <= 2 and byte < width and (!carry_source or (std.mem.eql(u8, tag, "zeropage_private_parameter_store") and width == 2 and byte == 1))) read else null;
}

test "loop stack reservation distinguishes declarative width notes from unknown source consumers" {
    try std.testing.expectEqual(@as(?u16, 0), sourceReads("; zeropage_stack_compare_width owner=run lhs=2 rhs=1 high=implicit_zero"));
    try std.testing.expectEqual(@as(?u16, 0), sourceReads("; zeropage_stack_compare_width rhs=2 high=implicit_zero owner=run lhs=1"));
    for ([_][]const u8{
        "; zeropage_stack_compare_width owner=run lhs=2 rhs=1",
        "; zeropage_stack_compare_width owner=run lhs=2 rhs=1 high=sign_extend",
        "; zeropage_stack_compare_width owner=run lhs=2 rhs=1 high=implicit_zero register=a",
        "; zeropage_stack_compare_width owner=run lhs=2 rhs=1 high=implicit_zero lhs=2",
        "; zeropage_stack_compare_width owner=run lhs=1 rhs=1 high=implicit_zero",
        "; zeropage_stack_compare_width owner=run lhs=256 rhs=1 high=implicit_zero",
        "; zeropage_stack_compare_width owner=9 lhs=2 rhs=1 high=implicit_zero",
        "; zeropage_future_stack_reader register=a",
    }) |note| try std.testing.expect(sourceReads(note) == null);
}

// Owns the unchanged R30 parser's arrays/map; node text and map keys borrow
// the assembly buffer. Both rewrite and the read-only query share this parser.
const Analysis = struct {
    allocator: std.mem.Allocator,
    raw_lines: std.ArrayList([]const u8),
    nodes: std.ArrayList(Node),
    targets: std.StringHashMap(Target),

    fn init(allocator: std.mem.Allocator, assembly: []const u8) !Analysis {
        var raw_lines: std.ArrayList([]const u8) = .empty;
        errdefer raw_lines.deinit(allocator);
        var nodes: std.ArrayList(Node) = .empty;
        errdefer nodes.deinit(allocator);
        var targets: std.StringHashMap(Target) = .init(allocator);
        errdefer targets.deinit();
        const sectioned = std.mem.indexOf(u8, assembly, "; zeropage_section_") != null;
        var scope: usize = if (sectioned) 0 else 1;
        var scope_sequence: usize = scope;
        var split = std.mem.splitScalar(u8, assembly, '\n');
        while (split.next()) |raw| {
            const text = trim(raw);
            var node: Node = .{ .text = text, .scope = scope };
            if (std.mem.startsWith(u8, text, "; zeropage_section_")) {
                node.boundary = true;
                scope = 0;
                if (std.mem.startsWith(u8, text, "; zeropage_section_begin ")) {
                    var fields = std.mem.tokenizeScalar(u8, text, ' ');
                    while (fields.next()) |field| if (std.mem.eql(u8, field, "kind=code")) {
                        scope_sequence += 1;
                        scope = scope_sequence;
                        break;
                    };
                }
            } else if (labelName(text)) |name| {
                node.label = true;
                const entry = try targets.getOrPut(name);
                if (entry.found_existing) entry.value_ptr.unique = false else entry.value_ptr.* = .{ .index = nodes.items.len, .scope = scope };
            } else node.instruction = machine.Instruction.parse(text);
            try raw_lines.append(allocator, raw);
            try nodes.append(allocator, node);
        }
        return .{ .allocator = allocator, .raw_lines = raw_lines, .nodes = nodes, .targets = targets };
    }
    fn deinit(self: *Analysis) void {
        self.raw_lines.deinit(self.allocator);
        self.nodes.deinit(self.allocator);
        self.targets.deinit();
    }
};

/// Read-only liveness at the point immediately AFTER raw_line. This says
/// nothing about the anchor instruction's effects or whether it can be removed.
/// Unknown bits, ASM, invalid/unknown anchors and non-code positions decline.
/// The source remains borrowed only during this call; every remaining real
/// instruction participates (the query's removed mask is entirely false).
pub fn outputsDeadAfterLine(allocator: std.mem.Allocator, assembly: []const u8, raw_line: usize, mask: u16) !bool {
    if (std.mem.indexOf(u8, assembly, "; inline asm") != null) return false;
    var query = try OutputQuery.init(allocator, assembly);
    defer query.deinit();
    return query.deadAfterLine(raw_line, mask);
}

/// Share parsed control flow across several liveness queries. Callers can
/// close an entry to an already replaced instruction sequence so subsequent
/// proofs cannot depend on effects of the instructions it replaced.
pub const OutputQuery = struct {
    analysis: Analysis,
    removed: []bool,
    proof: Proof,

    pub fn init(allocator: std.mem.Allocator, assembly: []const u8) !OutputQuery {
        var analysis = try Analysis.init(allocator, assembly);
        errdefer analysis.deinit();
        const removed = try allocator.alloc(bool, analysis.nodes.items.len);
        @memset(removed, false);
        return .{ .analysis = analysis, .removed = removed, .proof = Proof.init(allocator) };
    }

    pub fn initWithLiteralIndex(allocator: std.mem.Allocator, assembly: []const u8) !OutputQuery {
        var query = try init(allocator, assembly);
        query.proof.allow_literal_index = true;
        return query;
    }

    /// Source-value events are consumers even when their physical stores were
    /// virtualized. Existing callers retain the original machine-only query.
    pub fn initWithSourceConsumers(allocator: std.mem.Allocator, assembly: []const u8) !OutputQuery {
        const query = try initWithLiteralIndex(allocator, assembly);
        for (query.analysis.nodes.items) |*node| {
            if (node.text.len == 0 or node.text[0] != ';') continue;
            if (sourceReads(node.text)) |mask| node.source_reads = mask else node.boundary = true;
        }
        return query;
    }

    pub fn deinit(self: *OutputQuery) void {
        self.proof.deinit();
        self.analysis.allocator.free(self.removed);
        self.analysis.deinit();
    }

    pub fn closeEntry(self: *OutputQuery, raw_line: usize) void {
        self.analysis.nodes.items[raw_line].boundary = true;
    }

    pub fn markRemoved(self: *OutputQuery, raw_line: usize) void {
        self.removed[raw_line] = true;
    }

    pub fn restoreLine(self: *OutputQuery, raw_line: usize) void {
        self.removed[raw_line] = false;
    }

    /// The caller checks the function's ABI and excludes any native observer
    /// of the specified caller-clobbered register on return.
    pub fn setDeadAtReturn(self: *OutputQuery, mask: u16) void {
        self.proof.dead_at_return = mask;
    }

    /// Coinductive liveness only: cycles with no read need not reach a kill.
    /// All reachable reads, unknown boundaries and live returns still reject.
    pub fn allowUnreadCycles(self: *OutputQuery) void {
        self.proof.allow_unread_cycles = true;
    }

    pub fn deadAfterLine(self: *OutputQuery, raw_line: usize, mask: u16) !bool {
        return self.deadAfterLineBeforeKill(raw_line, mask, null);
    }

    /// The caller proves that entry at kill_line overwrites every requested
    /// output before any observation. All paths that bypass it are checked.
    pub fn deadAfterLineBeforeKill(self: *OutputQuery, raw_line: usize, mask: u16, kill_line: ?usize) !bool {
        const nodes = self.analysis.nodes.items;
        const known = machine.a | machine.x | machine.y | machine.sp | machine.flags;
        if (mask & ~known != 0 or raw_line >= nodes.len) return false;
        const anchor = nodes[raw_line];
        if (anchor.scope == 0 or anchor.boundary or (!anchor.label and anchor.instruction == null)) return false;
        if (anchor.instruction) |instruction| {
            if (instruction.operand == .unknown and
                (!self.proof.allow_literal_index or literalIndexedEffects(instruction, anchor.text) == null)) return false;
        }
        return self.proof.dead(nodes, self.analysis.targets, self.removed, .{ .index = raw_line + 1, .mask = mask }, kill_line);
    }
};

/// Delete only pure register copies, each against the currently retained
/// program. Reverse order exposes dead producers without speculatively removing
/// a later reader and then restoring it. Every proof clears its memo cache.
pub fn rewriteSourceTransfers(a: std.mem.Allocator, assembly: []const u8) !Result {
    if (std.mem.indexOf(u8, assembly, "; inline asm") != null)
        return .{ .assembly = try a.dupe(u8, assembly), .stats = .{} };
    var query = try OutputQuery.initWithSourceConsumers(a, assembly);
    defer query.deinit();
    const nodes = query.analysis.nodes.items;
    var stats: Stats = .{};
    var index = nodes.len;
    while (index != 0) {
        index -= 1;
        const node = nodes[index];
        if (node.scope == 0 or node.boundary) continue;
        const inst = node.instruction orelse continue;
        if (inst.operand != .none) continue;
        switch (inst.op) {
            .tax, .tay, .txa, .tya => {},
            else => continue,
        }
        if (!try query.deadAfterLine(index, inst.effects().writes)) continue;
        query.markRemoved(index);
        stats.removed += 1;
        stats.transfers_removed += 1;
        stats.bytes_saved += 1;
    }
    var output: std.Io.Writer.Allocating = .init(a);
    errdefer output.deinit();
    for (query.analysis.raw_lines.items, query.removed, 0..) |raw, drop, i| {
        if (drop) continue;
        try output.writer.writeAll(raw);
        if (i + 1 < nodes.len) try output.writer.writeByte('\n');
    }
    return .{ .assembly = try output.toOwnedSlice(), .stats = stats };
}

/// Borrow complete assembly; return an owned copy with proved-dead literal
/// loads, carry setup and numeric logical identities removed. Identity A is
/// unchanged; only its N/Z outputs require a dead-value proof. All CPU state
/// is live at boundaries/exits.
/// Labels and comments retain their exact spelling/order. No memory operation,
/// stack operation, control transfer, operand or source counter is rewritten.
pub fn rewrite(allocator: std.mem.Allocator, assembly: []const u8) !Result {
    return rewriteForPhase(allocator, assembly, false);
}

/// Run on the final standalone image, where earlier rewrites may have made
/// new outputs dead. Include register transfers that leave SP untouched.
/// Fixed absolute indexed loads and stores keep their memory accesses.
pub fn rewriteLate(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.stack != null or
        options.memory.placements.len != 0 or options.abi.default_frame != .static or options.abi.functions.len != 0) return null;
    for (program.functions) |function| {
        if (function.exported and !std.mem.eql(u8, function.name, "main")) return null;
    }
    const result = try rewriteForPhase(a, assembly, true);
    errdefer a.free(result.assembly);
    if (result.stats.removed != 0) {
        var graph = try layout.parseForSize(a, assembly);
        defer graph.deinit(a);
        // With a closed linear layout, deleting bytes cannot increase a
        // relative span. Decline PC-dependent padding and address observers.
        if (try image.permitsLocalShrink(a, graph, program)) return result.assembly;
    }
    a.free(result.assembly);
    return null;
}

/// Final source-aware pure-value cleanup. Read-free cycles need not reach a
/// kill, but every reachable read, source publication, call, return and unknown
/// boundary still participates. Retain the legacy conservative query defaults.
pub fn rewriteUnreadCycles(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or
        std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    const permitted = if (options.stack != null)
        try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)
    else
        try image.permitsPrivateStackRewrite(a, graph, program);
    if (!permitted) return null;
    const result = try rewriteProvedSourceRegion(a, graph);
    if (result.stats.removed != 0) return result.assembly;
    a.free(result.assembly);
    return null;
}

/// The caller independently proves all actual regional entries, address
/// origins and observers. Source publications, unknown notes, real calls and
/// all raw return outputs remain live. Share the existing pure candidates and
/// reverse-order source-aware unread-cycle proof with the whole-image pass.
pub fn rewriteProvedSourceRegion(a: std.mem.Allocator, graph: layout.Analysis) !Result {
    if (!graph.complete) return error.UnprovenRegion;
    const assembly = try std.mem.join(a, "\n", graph.raw.items);
    defer a.free(assembly);
    if (std.mem.indexOf(u8, assembly, "; inline asm") != null) return error.UnprovenRegion;
    var query = try OutputQuery.initWithSourceConsumers(a, assembly);
    defer query.deinit();
    query.allowUnreadCycles();
    var stats: Stats = .{};
    var raw = query.analysis.nodes.items.len;
    while (raw != 0) {
        raw -= 1;
        const inst = candidate(query.analysis.nodes.items[raw], true) orelse continue;
        // Its own backedge write disappears too. All earlier accepted removals
        // remain visible, so no proof depends on a disappearing overwrite.
        query.markRemoved(raw);
        if (!try query.deadAfterLine(raw, outputMask(inst))) {
            query.restoreLine(raw);
            continue;
        }
        stats.removed += 1;
        if (inst.op == .sec or inst.op == .clc) {
            stats.carry_removed += 1;
            stats.bytes_saved += 1;
        } else if (identity(inst)) {
            stats.identities_removed += 1;
            stats.bytes_saved += 2;
        } else if (registerTransfer(inst.op)) {
            stats.transfers_removed += 1;
            stats.bytes_saved += 1;
        } else {
            stats.loads_removed += 1;
            stats.bytes_saved += 2;
        }
    }
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (query.analysis.raw_lines.items, query.removed, 0..) |line, removed, index| {
        if (removed) continue;
        try out.writer.writeAll(line);
        if (index + 1 < query.removed.len) try out.writer.writeByte('\n');
    }
    return .{ .assembly = try out.toOwnedSlice(), .stats = stats };
}

test "proved source region drops dead pure values but preserves source events flags and returns" {
    const a = std.testing.allocator;
    const prefix = "; zeropage_section_begin owner=function:f kind=code\nf:\n";
    const suffix = "; zeropage_section_end owner=function:f kind=code\n";
    for ([_][]const u8{
        "    lda #0\n    sec\n    jmp next\nnext:\n    lda #1\n    rts\n",
        "    lda #0\n; zeropage_private_local_store owner=f binding=value label=f_value byte=0 register=a\n    lda #1\n    rts\n",
        "    lda #0\n; zeropage_future_observer\n    lda #1\n    rts\n",
        "    lda #0\n    rts\n",
    }, 0..) |body, i| {
        const text = try std.mem.concat(a, u8, &.{ prefix, body, suffix });
        defer a.free(text);
        var graph = try layout.parseForSize(a, text);
        defer graph.deinit(a);
        const result = try rewriteProvedSourceRegion(a, graph);
        defer a.free(result.assembly);
        try std.testing.expectEqual(@as(usize, if (i == 0) 1 else 0), result.stats.removed);
        try std.testing.expect(std.mem.indexOf(u8, result.assembly, "    lda #1\n    rts") != null or i == 3);
        if (i == 0) try std.testing.expect(std.mem.indexOf(u8, result.assembly, "    sec\n") != null);
    }
    try std.testing.expectError(error.UnprovenRegion, rewriteProvedSourceRegion(a, .{}));
}

fn rewriteForPhase(allocator: std.mem.Allocator, assembly: []const u8, late: bool) !Result {
    if (std.mem.indexOf(u8, assembly, "; inline asm") != null)
        return .{ .assembly = try allocator.dupe(u8, assembly), .stats = .{} };
    var analysis = try Analysis.init(allocator, assembly);
    defer analysis.deinit();
    const raw_lines = analysis.raw_lines;
    const nodes = analysis.nodes;
    const targets = analysis.targets;
    const removed = try allocator.alloc(bool, nodes.items.len);
    defer allocator.free(removed);
    @memset(removed, false);
    var proof = Proof.init(allocator);
    defer proof.deinit();
    proof.allow_literal_index = late;
    var stats: Stats = .{};
    // Later decisions are already reflected in each proof. Never rely on an
    // instruction previously removed by this pass to kill an earlier output.
    var index = nodes.items.len;
    while (index != 0) {
        index -= 1;
        const instruction = candidate(nodes.items[index], late) orelse continue;
        if (!try proof.dead(nodes.items, targets, removed, .{ .index = index + 1, .mask = outputMask(instruction) }, null)) continue;
        removed[index] = true;
        stats.removed += 1;
        if (instruction.op == .sec or instruction.op == .clc) {
            stats.carry_removed += 1;
            stats.bytes_saved += 1;
        } else if (identity(instruction)) {
            stats.identities_removed += 1;
            stats.bytes_saved += 2;
        } else if (registerTransfer(instruction.op)) {
            stats.transfers_removed += 1;
            stats.bytes_saved += 1;
        } else {
            stats.loads_removed += 1;
            stats.bytes_saved += 2;
        }
    }
    // Build reaching values from retained instructions only. A removed load
    // can supply neither a register value nor a flag overwrite to later proofs.
    if (late) try removeRepeatedValues(analysis, removed, &proof, &stats);
    if (stats.removed == 0) return .{ .assembly = try allocator.dupe(u8, assembly), .stats = stats };
    var out: std.Io.Writer.Allocating = .init(allocator);
    errdefer out.deinit();
    for (raw_lines.items, removed, 0..) |raw, drop, line_index| {
        if (drop) continue;
        try out.writer.writeAll(raw);
        if (line_index + 1 < raw_lines.items.len) try out.writer.writeByte('\n');
    }
    return .{ .assembly = try out.toOwnedSlice(), .stats = stats };
}

fn expectRewrite(input: []const u8, expected: []const u8, count: usize) !void {
    const result = try rewrite(std.testing.allocator, input);
    defer std.testing.allocator.free(result.assembly);
    try std.testing.expectEqualStrings(expected, result.assembly);
    try std.testing.expectEqual(count, result.stats.removed);
}

const late_test_header = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n";
const late_test_end = "    rts\n; zeropage_section_end owner=function:main kind=code\n";
const late_test_packet = "    ldx #$c1\n    lda #$99\n    adc #1\n    ora #0\n    sta $c110,y\n    ldx #7\n";

const cycle_test_body = "loop:\n    ldx #0\n    lda $c100\n    beq done\n    dec $c100\n    jmp loop\ndone:\n    ldx #7\n    lda #0\n";
fn expectCycleRewrite(body: []const u8, expected: ?[]const u8) !void {
    const a = std.testing.allocator;
    const parsed = try @import("../../parser.zig").parseSource(a, "export fn main() void {}");
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ late_test_header, body, late_test_end });
    defer a.free(input);
    const result = try rewriteUnreadCycles(a, parsed.program, input);
    defer if (result) |text| a.free(text);
    if (expected) |text| {
        const want = try std.mem.concat(a, u8, &.{ late_test_header, text, late_test_end });
        defer a.free(want);
        try std.testing.expectEqualStrings(want, result orelse return error.ExpectedUnreadCycleRewrite);
    } else try std.testing.expect(result == null);
}
test "unread-cycle cleanup removes a load whose own backedge write is gone" {
    try expectCycleRewrite(cycle_test_body, "loop:\n    lda $c100\n    beq done\n    dec $c100\n    jmp loop\ndone:\n    ldx #7\n    lda #0\n");
}
test "unread-cycle cleanup keeps actual register flags and exit consumers" {
    for ([_][2][]const u8{
        .{ "    lda $c100\n", "    stx $c001\n    lda $c100\n" },
        .{ "    lda $c100\n", "    bne done\n    lda $c100\n" },
        .{ "    ldx #7\n", "" },
        .{ "    dec $c100\n", "    dex\n    dec $c100\n" },
    }) |edit| {
        const text = try std.mem.replaceOwned(u8, std.testing.allocator, cycle_test_body, edit[0], edit[1]);
        defer std.testing.allocator.free(text);
        try expectCycleRewrite(text, null);
    }
}
test "unread-cycle cleanup observes source events and unknown notes before kills" {
    for ([_][]const u8{
        "    ; zeropage_private_local_store owner=main binding=value label=main_value byte=0 register=x\n",
        "    ; zeropage_unrecognized value=x\n",
        "    php\n    pla\n",
        "    lda $c100,x\n",
    }) |consumer| {
        const replacement = try std.mem.concat(std.testing.allocator, u8, &.{ consumer, "    lda $c100\n" });
        defer std.testing.allocator.free(replacement);
        const text = try std.mem.replaceOwned(u8, std.testing.allocator, cycle_test_body, "    lda $c100\n", replacement);
        defer std.testing.allocator.free(text);
        try expectCycleRewrite(text, null);
    }
}
test "unread-cycle cleanup proves the entire retained removal set" {
    try expectCycleRewrite("loop:\n    ldx #0\n    ldx #1\n    lda $c100\n    beq done\n    dec $c100\n    jmp loop\ndone:\n    ldx #7\n    lda #0\n", "loop:\n    lda $c100\n    beq done\n    dec $c100\n    jmp loop\ndone:\n    ldx #7\n    lda #0\n");
    try expectCycleRewrite("loop:\n    ldx #0\n    ldx #1\n    lda $c100\n    beq done\n    dec $c100\n    jmp loop\ndone:\n    stx $c001\n    lda #0\n", "loop:\n    ldx #1\n    lda $c100\n    beq done\n    dec $c100\n    jmp loop\ndone:\n    stx $c001\n    lda #0\n");
}
test "unread-cycle cleanup retains CLV zero-trip behavior and all source labels" {
    try expectCycleRewrite("    bvs done\nloop:\n    ldx #0\n    lda $c100\n    beq done\n    dec $c100\n    clv\n    jmp loop\ndone:\n    ldx #7\n    lda #0\n", "    bvs done\nloop:\n    lda $c100\n    beq done\n    dec $c100\n    clv\n    jmp loop\ndone:\n    ldx #7\n    lda #0\n");
}

test "late CFG removes dead values across a literal indexed store" {
    const a = std.testing.allocator;
    const parsed = try @import("../../parser.zig").parseSource(a, "export fn main() void {}");
    defer parsed.deinit(a);
    const result = (try rewriteLate(a, parsed.program, late_test_header ++ late_test_packet ++ late_test_end)) orelse
        return error.ExpectedLateRewrite;
    defer a.free(result);
    try std.testing.expectEqualStrings(late_test_header ++
        "    lda #$99\n    adc #1\n    sta $c110,y\n    ldx #7\n" ++ late_test_end, result);
}

test "late CFG removes repeated immediate loads with equivalent or dead N/Z" {
    const a = std.testing.allocator;
    const parsed = try @import("../../parser.zig").parseSource(a, "export fn main() void {}");
    defer parsed.deinit(a);
    const start = late_test_header ++ "    ldx #2\n    lda $c110,x\n    stx $c000\n";
    const middle = "    bcc right\n    lda #1\n    sta $c004\n    jmp done\nright:\n    lda #2\n    sta $c004\ndone:\n    stx $c001\n    ldy #4\n    sty $c002\n    lda #6\n";
    const input = start ++ "    ldx #$02\n" ++ middle ++ "    ldy #4\n    beq done\n" ++ late_test_end;
    const output = (try rewriteLate(a, parsed.program, input)) orelse return error.ExpectedLateRewrite;
    defer a.free(output);
    try std.testing.expectEqualStrings(start ++ middle ++ "    beq done\n" ++ late_test_end, output);
    const measured = try rewriteForPhase(a, input, true);
    defer a.free(measured.assembly);
    try std.testing.expectEqual(@as(usize, 2), measured.stats.loads_removed);
    try std.testing.expectEqual(@as(usize, 4), measured.stats.bytes_saved);
    try expectRewrite(input, input, 0);
}

test "late CFG forwards byte constants through retained transfers" {
    const a = std.testing.allocator;
    const parsed = try @import("../../parser.zig").parseSource(a, "export fn main() void {}");
    defer parsed.deinit(a);
    const head = late_test_header ++ "    ldx #0\n    txa\n    sta $c000\n";
    const tail = "    sta $c001\n    stx $c002\n" ++ late_test_end;
    const output = (try rewriteLate(a, parsed.program, head ++ "    lda #0\n    tax\n" ++ tail)) orelse
        return error.ExpectedLateRewrite;
    defer a.free(output);
    try std.testing.expectEqualStrings(head ++ tail, output);

    const flags = head ++ "    ldy #3\n    txa\n    beq done\ndone:\n" ++ tail;
    const unchanged = try rewriteLate(a, parsed.program, flags);
    defer if (unchanged) |bytes| a.free(bytes);
    try std.testing.expect(unchanged == null);
}

test "late CFG keeps repeated loads across entries, clobbers and live N/Z" {
    const a = std.testing.allocator;
    const parsed = try @import("../../parser.zig").parseSource(a, "export fn main() void {}");
    defer parsed.deinit(a);
    for ([_][]const u8{
        "    ldx #2\n    stx $c000\n    lda #0\n    ldx #2\n    beq done\ndone:\n    stx $c001\n",
        "    ldx #2\n    stx $c000\n    lda $c001\n    ldx #2\n    php\n    plp\n    stx $c001\n",
        "    bcc joined\n    ldx #2\n    stx $c000\njoined:\n    ldx #2\n    stx $c001\n",
        "    ldx #2\n    stx $c000\n    inx\n    stx $c001\n    ldx #2\n    stx $c002\n",
        "    ldx #2\n    stx $c000\n    jsr done\n    ldx #2\n    stx $c001\ndone:\n",
    }) |body| {
        const input = try std.mem.concat(a, u8, &.{ late_test_header, body, late_test_end });
        defer a.free(input);
        try std.testing.expect((try rewriteLate(a, parsed.program, input)) == null);
    }
}

test "late CFG keeps indexed register reads and physical decimal flag consumers" {
    const a = std.testing.allocator;
    const parsed = try @import("../../parser.zig").parseSource(a, "export fn main() void {}");
    defer parsed.deinit(a);
    for ([_][]const u8{
        "    ldx #2\n    lda $c110,x\n    ldx #7\n",
        "    ldy #2\n    sta $c110,y\n    ldy #7\n",
        "    adc #1\n    ora #0\n    sta $c110,y\n    beq done\n    ldx #7\ndone:\n",
        "    adc #1\n    ora #0\n    sta $c110,y\n    php\n    plp\n    ldx #7\n",
    }) |body| {
        const text = try std.mem.concat(a, u8, &.{ late_test_header, body, late_test_end });
        defer a.free(text);
        try std.testing.expect((try rewriteLate(a, parsed.program, text)) == null);
    }
}

test "late CFG models literal LDX absolute Y as reading Y and killing X" {
    const a = std.testing.allocator;
    const parsed = try @import("../../parser.zig").parseSource(a, "export fn main() void {}");
    defer parsed.deinit(a);
    const body = "    ldy #1\n    ldx #9\n    ldx $c2ff,y\n    ldy #4\n";
    const result = (try rewriteLate(a, parsed.program, late_test_header ++ body ++ late_test_end)) orelse
        return error.ExpectedLateRewrite;
    defer a.free(result);
    try std.testing.expectEqualStrings(late_test_header ++ "    ldy #1\n    ldx $c2ff,y\n    ldy #4\n" ++ late_test_end, result);
}

test "late CFG removes register transfers whose outputs are killed" {
    const a = std.testing.allocator;
    const parsed = try @import("../../parser.zig").parseSource(a, "export fn main() void {}");
    defer parsed.deinit(a);
    const body = "    txa\n    tya\n    lda $c000\n    tax\n    tsx\n    ldx #3\n    tay\n    ldy #5\n";
    const input = late_test_header ++ body ++ late_test_end;
    const result = (try rewriteLate(a, parsed.program, input)) orelse return error.ExpectedLateRewrite;
    defer a.free(result);
    try std.testing.expectEqualStrings(late_test_header ++ "    lda $c000\n    ldx #3\n    ldy #5\n" ++ late_test_end, result);

    const measured = try rewriteForPhase(a, input, true);
    defer a.free(measured.assembly);
    try std.testing.expectEqual(@as(usize, 5), measured.stats.removed);
    try std.testing.expectEqual(@as(usize, 5), measured.stats.transfers_removed);
    try std.testing.expectEqual(@as(usize, 5), measured.stats.bytes_saved);
}

test "late CFG keeps register transfers observed by flags, memory and either branch arm" {
    const a = std.testing.allocator;
    const parsed = try @import("../../parser.zig").parseSource(a, "export fn main() void {}");
    defer parsed.deinit(a);
    for ([_][]const u8{
        "    tya\n    bmi done\n    lda $c000\ndone:\n    lda $c000\n",
        "    tay\n    lda $c110,y\n    ldy #0\n",
        "    txa\n    ldy #0\n    bcc done\n    sta $c001\ndone:\n    lda $c000\n",
        "    txs\n    txs\n",
    }) |body| {
        const input = try std.mem.concat(a, u8, &.{ late_test_header, body, late_test_end });
        defer a.free(input);
        try std.testing.expect((try rewriteLate(a, parsed.program, input)) == null);
    }
}

test "late CFG keeps code address observers and nonlinear layouts" {
    const a = std.testing.allocator;
    const parsed = try @import("../../parser.zig").parseSource(a, "export fn main() void {}");
    defer parsed.deinit(a);
    for ([_][]const u8{
        late_test_header ++ "    lda #<main\n    sta $c000\n" ++ late_test_packet ++ late_test_end,
        late_test_header ++ "    lda $2001\n    sta $c000\n" ++ late_test_packet ++ late_test_end,
        late_test_header ++ late_test_packet ++ late_test_end ++ ".if (* & $ff) > $db\n.fill 1,0\n.endif\n",
    }) |text| try std.testing.expect((try rewriteLate(a, parsed.program, text)) == null);
}
test "CFG dead literals remove only values killed before a read and preserve final live CPU state" {
    try expectRewrite("lda #0\nlda #1\nrts\n", "lda #1\nrts\n", 1);
    try expectRewrite("ldx #0\nldx #1\nrts\n", "ldx #1\nrts\n", 1);
    try expectRewrite("ldy #0\nldy #1\nrts\n", "ldy #1\nrts\n", 1);
    try expectRewrite("lda #0\nldx #1\nrts\n", "lda #0\nldx #1\nrts\n", 0);
    try expectRewrite("lda #0\nlda #1\nlda #2\nrts", "lda #2\nrts", 2);
}
test "CFG dead literals require both diamond paths and preserve source labels" {
    try expectRewrite("lda #0\nldy #7\nbeq left\nlda #1\njmp join\nleft:\nlda #2\njoin:\nrts\n", "ldy #7\nbeq left\nlda #1\njmp join\nleft:\nlda #2\njoin:\nrts\n", 1);
    const one_live = "lda #0\nldy #7\nbeq left\nlda #1\njmp join\nleft:\nsta observed\njoin:\nrts\n";
    try expectRewrite(one_live, one_live, 0);
}
test "CFG proof joins shared suffixes but keeps cyclic and unresolved paths" {
    try expectRewrite("lda #0\nldy #7\nbeq left\nnop\njmp join\nleft:\nnop\njoin:\nlda #1\nrts\n", "ldy #7\nbeq left\nnop\njmp join\nleft:\nnop\njoin:\nlda #1\nrts\n", 1);
    for ([_][]const u8{ "loop:\nnop\njmp loop", "jmp missing", "jmp target\ntarget:\ntarget:\nlda #1", "jmp target+1\ntarget:\nlda #1", "jmp (pointer)", "madeup text\nlda #1" }) |suffix| {
        const input = try std.fmt.allocPrint(std.testing.allocator, "lda #0\n{s}\nrts\n", .{suffix});
        defer std.testing.allocator.free(input);
        try expectRewrite(input, input, 0);
    }
}
test "CFG reads precede kills and branches observe their physical flags" {
    for ([_][]const u8{ "cmp #0", "bit data", "sta result", "adc #1", "tax", "php", "beq target\ntarget:" }) |consumer| {
        const input = try std.fmt.allocPrint(std.testing.allocator, "lda #0\n{s}\nlda #1\nrts\n", .{consumer});
        defer std.testing.allocator.free(input);
        try expectRewrite(input, input, 0);
    }
    try expectRewrite("sec\nlda source\ncmp #0\nrts\n", "lda source\ncmp #0\nrts\n", 1);
    for ([_][]const u8{ "adc #1", "ror a", "php", "bcs target\ntarget:" }) |consumer| {
        const input = try std.fmt.allocPrint(std.testing.allocator, "sec\n{s}\nclc\nrts\n", .{consumer});
        defer std.testing.allocator.free(input);
        try expectRewrite(input, input, 0);
    }
}
test "CFG tracks index registers independently after NZ is killed" {
    try expectRewrite("ldx #0\nlda #1\nsta output\nldx #2\nrts\n", "lda #1\nsta output\nldx #2\nrts\n", 1);
    try expectRewrite("ldy #0\nlda #1\nsta output\nldy #2\nrts\n", "lda #1\nsta output\nldy #2\nrts\n", 1);
    for ([_][2][]const u8{
        .{ "ldx #0", "lda data,x\nldx #1" },
        .{ "ldy #0", "lda (pointer),y\nldy #1" },
        .{ "ldx #0", "stx output\nldx #1" },
        .{ "ldy #0", "tya\nldy #1" },
    }) |parts| {
        const input = try std.fmt.allocPrint(std.testing.allocator, "{s}\n{s}\nrts\n", .{ parts[0], parts[1] });
        defer std.testing.allocator.free(input);
        try expectRewrite(input, input, 0);
    }
}
test "CFG boolean leftovers can cross direct jumps without changing surviving flags" {
    try expectRewrite("lda #0\nsec\njmp false\nfalse:\nlda #0\nsec\nrts\n", "jmp false\nfalse:\nlda #0\nsec\nrts\n", 2);
    // Z is killed by LDX before BEQ; C survives until both path-local CLCs.
    try expectRewrite("sec\nldx #7\nbeq left\nclc\njmp done\nleft:\nclc\ndone:\nrts\n", "ldx #7\nbeq left\nclc\njmp done\nleft:\nclc\ndone:\nrts\n", 1);
}
test "CFG calls returns mode changes memory effects and assembly stay conservative" {
    for ([_][]const u8{ "jsr leaf", "rts", "rti", "brk", "cld", "sed", "cli", "sei", "unknown instruction" }) |barrier| {
        const input = try std.fmt.allocPrint(std.testing.allocator, "lda #0\n{s}\nlda #1\nrts\n", .{barrier});
        defer std.testing.allocator.free(input);
        try expectRewrite(input, input, 0);
    }
    const asm_input = "lda #0\nlda #1\nrts\n; inline asm from ZeroPage line 1\nnop\n; end inline asm\n";
    try expectRewrite(asm_input, asm_input, 0);
    try expectRewrite("lda $d012\nsta value\nlda #1\nrts\n", "lda $d012\nsta value\nlda #1\nrts\n", 0);
    try expectRewrite("lda $d012\nlda #1\nrts\n", "lda $d012\nlda #1\nrts\n", 0);
    try expectRewrite("ldx $dc04\nldx #1\nrts\n", "ldx $dc04\nldx #1\nrts\n", 0);
    try expectRewrite("lda #0\nlda $d012\nrts\n", "lda $d012\nrts\n", 1);
    try expectRewrite("sec\nsta value\nclc\nrts\n", "sta value\nclc\nrts\n", 1);
}
test "CFG section boundaries and external direct jumps expose all CPU state" {
    const input = "; zeropage_section_begin owner=function:f kind=code\nf:\nlda #0\njmp g\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:g kind=code\ng:\nlda #1\nrts\n; zeropage_section_end owner=function:g kind=code\n";
    try expectRewrite(input, input, 0);
    const end = "; zeropage_section_begin owner=function:f kind=code\nlda #0\n; zeropage_section_end owner=function:f kind=code\nlda #1\nrts\n";
    try expectRewrite(end, end, 0);
}
test "CFG stats describe only removed literal instruction bytes and output is idempotent" {
    const input = "lda #0\nsec\njmp false\nfalse:\nlda #0\nsec\nrts\n";
    const first = try rewrite(std.testing.allocator, input);
    defer std.testing.allocator.free(first.assembly);
    try std.testing.expectEqualDeep(Stats{ .removed = 2, .loads_removed = 1, .carry_removed = 1, .bytes_saved = 3 }, first.stats);
    const second = try rewrite(std.testing.allocator, first.assembly);
    defer std.testing.allocator.free(second.assembly);
    try std.testing.expectEqualStrings(first.assembly, second.assembly);
    try std.testing.expectEqualDeep(Stats{}, second.stats);
}
fn allocationFailure(allocator: std.mem.Allocator) !void {
    const result = rewrite(allocator, "lda #0\nldy #7\nbeq left\nnop\njmp done\nleft:\nnop\ndone:\nlda #1\nrts\n") catch |err| switch (err) {
        error.WriteFailed => return error.OutOfMemory,
        else => return err,
    };
    defer allocator.free(result.assembly);
}
test "CFG proof releases partial graph DFS memo and output on allocation failures" {
    try std.testing.checkAllAllocationFailures(std.testing.allocator, allocationFailure, .{});
}

fn expectSourceTransfers(body: []const u8, wanted: []const u8, count: usize) !void {
    const a = std.testing.allocator;
    const prefix = "* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
    const suffix = "    rts\n; zeropage_section_end owner=function:f kind=code\n";
    const input = try std.mem.concat(a, u8, &.{ prefix, body, suffix });
    defer a.free(input);
    const expected = try std.mem.concat(a, u8, &.{ prefix, wanted, suffix });
    defer a.free(expected);
    const result = try rewriteSourceTransfers(a, input);
    defer a.free(result.assembly);
    try std.testing.expectEqualStrings(expected, result.assembly);
    try std.testing.expectEqual(count, result.stats.transfers_removed);
    try std.testing.expectEqual(count, result.stats.bytes_saved);
}

test "source-aware CFG deletes all four dead copies and retains memory operations" {
    for ([_]struct { copy: []const u8, kill: []const u8 }{
        .{ .copy = "tax", .kill = "ldx #4" }, .{ .copy = "tay", .kill = "ldy #4" },
        .{ .copy = "txa", .kill = "lda #4" }, .{ .copy = "tya", .kill = "lda #4" },
    }) |pair| {
        const a = std.testing.allocator;
        const body = try std.fmt.allocPrint(a, "    {s}\n    {s}\n    sta $c110\n", .{ pair.copy, pair.kill });
        defer a.free(body);
        const expected = try std.fmt.allocPrint(a, "    {s}\n    sta $c110\n", .{pair.kill});
        defer a.free(expected);
        try expectSourceTransfers(body, expected, 1);
    }
    try expectSourceTransfers("    lda #7\n    sta $c110\n    ldx #0\n", "    lda #7\n    sta $c110\n    ldx #0\n", 0);
}

test "source-aware CFG observes all virtual scalar parameter and arena register forms" {
    for ([_][]const u8{
        "; zeropage_private_local_store owner=f binding=v label=f_v byte=0 register=a",
        "; zeropage_private_parameter_store caller=g owner=f binding=v label=f_v byte=0 register=a",
        "; zeropage_private_arena_store owner=f binding=v offset=2 width=2 fp=51200 byte=1 register=a",
    }) |marker| {
        const a = std.testing.allocator;
        const input = try std.fmt.allocPrint(a, "    txa\n    {s}\n    tya\n", .{marker});
        defer a.free(input);
        try expectSourceTransfers(input, input, 0);
    }
    const mark_x = "    ; zeropage_private_local_store owner=f binding=v label=f_v byte=0 register=x\n";
    try expectSourceTransfers("    tax\n" ++ mark_x ++ "    ldx #0\n", "    tax\n" ++ mark_x ++ "    ldx #0\n", 0);
    const mark_y = "    ; zeropage_private_local_store owner=f binding=v label=f_v byte=0 register=y\n";
    try expectSourceTransfers("    tay\n" ++ mark_y ++ "    ldy #0\n", "    tay\n" ++ mark_y ++ "    ldy #0\n", 0);
    // A virtual X event does not consume the unrelated A/NZ result of TXA.
    try expectSourceTransfers("    txa\n" ++ mark_x ++ "    tya\n", mark_x ++ "    tya\n", 1);
}

test "source-aware CFG closes proofs at malformed and unknown event markers" {
    for ([_][]const u8{
        "; zeropage_private_future_store register=a",
        "; zeropage_private_local_store register=a",
        "; zeropage_private_local_store owner=f binding=v label=f_v byte=0 register=q",
        "; zeropage_private_local_store owner=f binding=v label=f_v byte=0 register=a register=x",
        "; zeropage_private_local_store owner=f binding=v label=f_v byte=2 register=a",
        "; zeropage_private_local_store owner=f binding=v label=f_v byte=0 register=a extra=1",
        "; zeropage_private_arena_store owner=f binding=v offset=2 width=1 fp=51200 byte=1 register=a",
        "; zeropage_future_annotation",
        "; zeropage_recurrence_values_unavailable owner=f state=f_state counter=f_i reason=private_closed_recurrence",
        "; zeropage_recurrence_values_available owner=f state=f_state counter=f_i width=2 source=actual_ram",
    }) |marker| {
        const a = std.testing.allocator;
        const input = try std.fmt.allocPrint(a, "    txa\n    {s}\n    tya\n", .{marker});
        defer a.free(input);
        try expectSourceTransfers(input, input, 0);
    }
}

test "source-aware CFG notes have no fabricated register consumption" {
    const notes = "; zeropage_inline_begin function=f\n; zeropage_word_low_zero immediate=33024 op=add\n";
    try expectSourceTransfers("    txa\n" ++ notes ++ "    tya\n", notes ++ "    tya\n", 1);
}

test "source-aware CFG never restores a reader after deleting its producer" {
    const counterexample = "    tax\n    txa\n    sta $c110\n    ldx #0\n";
    try expectSourceTransfers(counterexample, counterexample, 0);
    try expectSourceTransfers("    tax\n    txa\n    lda #0\n    ldx #0\n", "    lda #0\n    ldx #0\n", 2);
}

test "source-aware CFG checks reads before kills and retains raw return flags" {
    for ([_][]const u8{
        "    txa\n",                      "    tax\n    inx\n",               "    txa\n    cmp #0\n    lda #0\n",
        "    txa\n    php\n    lda #0\n", "    tax\n    jsr f\n    ldx #0\n", "    tsx\n    ldx #0\n",
        "    txs\n    ldx #0\n",
    }) |body| try expectSourceTransfers(body, body, 0);
}

test "source-aware CFG traverses joins and keeps one-path source consumers" {
    const both_kill = "    txa\n    bcc other\n    lda #1\n    jmp done\nother:\n    lda #2\ndone:\n";
    try expectSourceTransfers(both_kill, both_kill[8..], 1);
    const observed = "    txa\n    bcc other\n    lda #1\n    jmp done\nother:\n    ; zeropage_private_local_store owner=f binding=v label=f_v byte=0 register=a\n    lda #2\ndone:\n";
    try expectSourceTransfers(observed, observed, 0);
    const loop = "    txa\nloop:\n    lda #0\n    cmp #1\n    bne loop\n";
    try expectSourceTransfers(loop, loop[8..], 1);
}

test "source-aware CFG query is opt in and retains the legacy query meaning" {
    const a = std.testing.allocator;
    const input = "    txa\n; zeropage_private_local_store owner=f binding=v label=f_v byte=0 register=a\n    tya\n    rts\n";
    var legacy = try OutputQuery.initWithLiteralIndex(a, input);
    defer legacy.deinit();
    var source = try OutputQuery.initWithSourceConsumers(a, input);
    defer source.deinit();
    try std.testing.expect(try legacy.deadAfterLine(0, machine.a | machine.nz));
    try std.testing.expect(!try source.deadAfterLine(0, machine.a | machine.nz));
}

test "source-aware CFG closes at RAM parameter publications without RAM liveness proof" {
    const a = std.testing.allocator;
    const text = "* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n    lda #7\n    ; zeropage_private_parameter_store caller=f owner=g binding=x label=g_x byte=0 memory=f_word\n    lda #3\n    rts\n; zeropage_section_end owner=function:f kind=code\n";
    var query = try OutputQuery.initWithSourceConsumers(a, text);
    defer query.deinit();
    try std.testing.expect(!try query.deadAfterLine(3, machine.a | machine.nz));
}

test "source-aware CFG consumes actual carry only for a complete word parameter high byte" {
    const a = std.testing.allocator;
    const head = "* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n    clc\n";
    const tail = "    sec\n    rts\n; zeropage_section_end owner=function:f kind=code\n";
    const full = head ++ "; zeropage_private_parameter_store caller=f owner=g binding=x label=g_x byte=1 register=c\n" ++ tail;
    var query = try OutputQuery.initWithSourceConsumers(a, full);
    defer query.deinit();
    try std.testing.expectEqual(machine.c, query.analysis.nodes.items[4].source_reads);
    try std.testing.expect(!query.analysis.nodes.items[4].boundary);
    try std.testing.expect(!try query.deadAfterLine(3, machine.c));
    for ([_][]const u8{ "; zeropage_private_parameter_store caller=f owner=g binding=x label=g_x byte=0 register=c\n", "; zeropage_private_local_store owner=f binding=x label=f_x byte=1 register=c\n" }) |marker| {
        const text = try std.mem.concat(a, u8, &.{ head, marker, tail });
        defer a.free(text);
        var invalid = try OutputQuery.initWithSourceConsumers(a, text);
        defer invalid.deinit();
        try std.testing.expect(invalid.analysis.nodes.items[4].boundary);
    }
}

test "source-aware CFG accepts exact scalar elision allocation schema without granting value facts" {
    try std.testing.expectEqual(@as(?u16, 0), sourceReads("; zeropage_elided_static_allocation"));
    try std.testing.expect(!sourceNoteKnown("; zeropage_elided_static_allocation register=a"));
    try std.testing.expectEqual(@as(?u16, 0), sourceReads("; zeropage_elided_static_local owner=main binding=aa label=main_aa width=2"));
    try std.testing.expectEqual(@as(?u16, 0), sourceReads("; zeropage_elided_static_local width=1 label=mod_f_x binding=x owner=mod_f"));
    for ([_][]const u8{
        "; zeropage_elided_static_local owner=main binding=aa label=main_aa",
        "; zeropage_elided_static_local owner=main binding=aa label=other_aa width=2",
        "; zeropage_elided_static_local owner=main binding=aa label=main_aa width=3",
        "; zeropage_elided_static_local owner=main binding=aa label=main_aa width=2 register=A",
        "; zeropage_elided_static_local owner=main binding=aa label=main_aa width=2 width=2",
        "; zeropage_elided_static_local owner=main binding=aa label=main_aa width=02",
        "; zeropage_elided_static_local owner=main binding=aa label=main_aa+1 width=2",
        "; zeropage_elided_static_parameter owner=main binding=aa label=main_aa width=2",
    }) |note| try std.testing.expect(!sourceNoteKnown(note));
}
