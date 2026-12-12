const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const private = @import("private_stack_memory.zig");
const image = @import("unreachable_code.zig");
const cfg = @import("cfg_dead_values.zig");

const Word = union(enum) { owned: storage.Location, arena: u32, literal: u16 };
const Edit = union(enum) { keep, drop, adc: []const u8, asl, rol };
const Doubling = struct { first: usize, hardware: bool };
const Memory = struct {
    model: *const storage.Model,
    arena: ?private.Domain,

    fn ownedByte(self: Memory, location: storage.Location) bool {
        const frame = self.model.frames.items[location.frame];
        if (!frame.valid or !frame.ordinary_ram or location.offset >= frame.bytes) return false;
        const visible = (frame.lower >= 2 and frame.upper <= 0x100) or
            (frame.lower >= 0x200 and frame.upper <= 0xa000) or (frame.lower >= 0xc000 and frame.upper <= 0xd000);
        if (!visible) return false;
        if (self.arena) |arena| if (frame.lower < arena.end and frame.upper > arena.start) return false;
        return true;
    }

    fn readByte(self: Memory, operand: machine.Operand) bool {
        return switch (operand) {
            .immediate => (machine.integer(operand.immediate) orelse return false) <= 255,
            .address => |address| if (self.arena) |arena| address >= arena.start and address < arena.end else false,
            .direct => |reference| self.ownedByte(self.model.resolve(reference, 1) orelse return false),
            else => false,
        };
    }

    fn readPair(self: Memory, low: machine.Operand, high: machine.Operand) bool {
        if (self.word(low, high, true) != null) return true;
        // A forwarded constant half need not have a neighboring memory cell.
        // Keep indexed operands rejected: the old LDX can change the X used
        // by the old LDA, whereas the commuted low ADC retains incoming X.
        if ((low == .immediate) == (high == .immediate)) return false;
        return self.readByte(low) and self.readByte(high);
    }

    fn word(self: Memory, low: machine.Operand, high: machine.Operand, literals: bool) ?Word {
        if (low == .immediate and high == .immediate and literals) {
            const lo = machine.integer(low.immediate) orelse return null;
            const hi = machine.integer(high.immediate) orelse return null;
            if (lo > 255 or hi > 255) return null;
            return .{ .literal = @intCast(lo | (hi << 8)) };
        }
        if (low == .address and high == .address) {
            const arena = self.arena orelse return null;
            if (low.address < arena.start or @as(u64, low.address) + 1 != high.address or high.address >= arena.end) return null;
            return .{ .arena = low.address };
        }
        if (low != .direct or high != .direct) return null;
        const lo = self.model.resolve(low.direct, 1) orelse return null;
        const hi = self.model.resolve(high.direct, 1) orelse return null;
        if (lo.frame != hi.frame or @as(u64, lo.offset) + 1 != hi.offset) return null;
        if (!self.ownedByte(lo) or !self.ownedByte(hi)) return null;
        return .{ .owned = lo };
    }
};

fn instruction(node: layout.Line, op: machine.Op) ?machine.Instruction {
    const inst = machine.Instruction.parse(node.text) orelse return null;
    return if (inst.op == op) inst else null;
}
fn implied(node: layout.Line, op: machine.Op) bool {
    const inst = instruction(node, op) orelse return false;
    return inst.operand == .none;
}
fn packet(nodes: []const layout.Line, first: usize, count: usize) ?[]const layout.Line {
    if (first + count > nodes.len) return null;
    const part = nodes[first..][0..count];
    for (part) |node| if (node.zone != .code or node.runtime or node.scope != part[0].scope or layout.label(node.text) != null) return null;
    return part;
}
fn storedWord(memory: Memory, part: []const layout.Line) ?Word {
    const low = instruction(part[0], .sta) orelse return null;
    const high = instruction(part[1], .stx) orelse return null;
    return memory.word(low.operand, high.operand, false);
}
fn addTail(memory: Memory, part: []const layout.Line, saved: Word) bool {
    const low_save = (implied(part[2], .tay) and implied(part[6], .tya)) or
        (implied(part[2], .pha) and implied(part[6], .pla));
    if (!implied(part[0], .clc) or !low_save or !implied(part[3], .txa) or !implied(part[5], .tax)) return false;
    const low = instruction(part[1], .adc) orelse return false;
    const high = instruction(part[4], .adc) orelse return false;
    const operand = memory.word(low.operand, high.operand, false) orelse return false;
    return std.meta.eql(saved, operand);
}

fn hardwarePacketSafe(a: std.mem.Allocator, program: ast.Program, graph: layout.Analysis, part: []const layout.Line, arena: ?private.Domain) !bool {
    // No hidden source publications, labels, directives or alternate entries
    // may observe the intermediate C/V change in the newly admitted form.
    for (part, 0..) |node, i| if (node.index != part[0].index + i) return false;
    return if (arena != null) image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program) else image.permitsPrivateStackRewrite(a, graph, program);
}

pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "    stx ") == null or std.mem.indexOf(u8, assembly, "    adc ") == null) return null;
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0) return null;
    for (program.functions) |function| if (function.exported and !std.mem.eql(u8, function.name, "main")) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    var needs_private = options.abi.default_frame != .static;
    for (options.abi.functions) |policy| if (policy.frame != .static) {
        needs_private = true;
        break;
    };
    const arena: ?private.Domain = if (needs_private) (try private.prove(a, program, graph.raw.items)) orelse return null else null;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    const memory: Memory = .{ .model = &model, .arena = arena };
    const edits = try a.alloc(Edit, graph.raw.items.len);
    defer a.free(edits);
    @memset(edits, .keep);
    var doubles: std.ArrayList(Doubling) = .empty;
    defer doubles.deinit(a);
    var changed = false;
    var first: usize = 0;
    while (first < graph.nodes.items.len) : (first += 1) {
        const head = packet(graph.nodes.items, first, 2) orelse continue;
        const saved = storedWord(memory, head) orelse continue;
        if (packet(graph.nodes.items, first, 11)) |part| {
            const high = instruction(part[2], .ldx);
            const low = instruction(part[3], .lda);
            if (high != null and low != null and memory.readPair(low.?.operand, high.?.operand) and
                std.mem.startsWith(u8, part[2].text, "ldx ") and std.mem.startsWith(u8, part[3].text, "lda ") and addTail(memory, part[4..], saved))
            {
                if (implied(part[6], .pha) and !try hardwarePacketSafe(a, program, graph, part, arena)) continue;
                edits[part[2].index] = .drop;
                edits[part[3].index] = .drop;
                edits[part[5].index] = .{ .adc = part[3].text[4..] };
                edits[part[8].index] = .{ .adc = part[2].text[4..] };
                changed = true;
                first += 10;
                continue;
            }
        }
        if (packet(graph.nodes.items, first, 9)) |part| if (addTail(memory, part[2..], saved)) {
            const hardware = implied(part[4], .pha);
            if (hardware and !try hardwarePacketSafe(a, program, graph, part, arena)) continue;
            try doubles.append(a, .{ .first = first, .hardware = hardware });
            first += 8;
        };
    }
    if (!changed and doubles.items.len == 0) return null;
    if (arena != null) {
        if (!try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    } else if (!try image.permitsLocalShrink(a, graph, program)) return null;
    if (doubles.items.len != 0) {
        var query = try cfg.OutputQuery.initWithLiteralIndex(a, assembly);
        defer query.deinit();
        var source_query = try cfg.OutputQuery.initWithSourceConsumers(a, assembly);
        defer source_query.deinit();
        // Both ADCs lose their V definitions. Prove against the maximally
        // removed set, including through a loop; a disappearing ADC cannot
        // certify another disappearing packet's overflow output.
        for (doubles.items) |plan| {
            query.markRemoved(graph.nodes.items[plan.first + 3].index);
            query.markRemoved(graph.nodes.items[plan.first + 6].index);
            source_query.markRemoved(graph.nodes.items[plan.first + 3].index);
            source_query.markRemoved(graph.nodes.items[plan.first + 6].index);
        }
        var cursor = doubles.items.len;
        while (cursor != 0) {
            cursor -= 1;
            const part = graph.nodes.items[doubles.items[cursor].first..][0..9];
            const dead = if (doubles.items[cursor].hardware) try source_query.deadAfterLine(part[8].index, machine.v) else try query.deadAfterLine(part[8].index, machine.v);
            if (!dead) {
                // Restore later demanded definitions first. Restoring adds V
                // kills and cannot invalidate an already accepted dead proof.
                query.restoreLine(part[3].index);
                query.restoreLine(part[6].index);
                source_query.restoreLine(part[3].index);
                source_query.restoreLine(part[6].index);
                continue;
            }
            edits[part[2].index] = .drop;
            edits[part[3].index] = .asl;
            edits[part[6].index] = .rol;
            changed = true;
        }
    }
    if (!changed) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    for (graph.raw.items, edits, 0..) |line, edit, raw| {
        switch (edit) {
            .keep => try out.writer.writeAll(line),
            .drop => continue,
            .adc => |operand| try out.writer.print("    adc {s}", .{operand}),
            .asl => try out.writer.writeAll("    asl"),
            .rol => try out.writer.writeAll("    rol"),
        }
        if (raw + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    return try out.toOwnedSlice();
}
