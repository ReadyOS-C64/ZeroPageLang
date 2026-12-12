const std = @import("std");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const loops = @import("loop_invariants.zig");
const private = @import("private_stack_memory.zig");

pub const PointerBounds = union(enum) {
    unvisited,
    unknown,
    // Keep a pair of distinct concrete addresses exact until a third
    // appears. Existing interval consumers can still use the envelope.
    known: struct { minimum: u16, maximum: u16, endpoints_only: bool = false },

    pub fn excludes(self: PointerBounds, first: u16, last: u16) bool {
        if (self != .known or first > last) return false;
        const b = self.known;
        return b.maximum < first or b.minimum > last or
            (b.endpoints_only and b.minimum < first and b.maximum > last);
    }

    fn include(self: *PointerBounds, address: u16) void {
        switch (self.*) {
            .unvisited => self.* = .{ .known = .{ .minimum = address, .maximum = address, .endpoints_only = true } },
            .known => |*bounds| {
                if (bounds.minimum != bounds.maximum and address != bounds.minimum and address != bounds.maximum)
                    bounds.endpoints_only = false;
                bounds.minimum = @min(bounds.minimum, address);
                bounds.maximum = @max(bounds.maximum, address);
            },
            .unknown => {},
        }
    }
};

pub const LoadedByte = union(enum) {
    unvisited,
    unknown,
    known: u8,

    fn include(self: *LoadedByte, value: ?u8) void {
        if (self.* == .unknown) return;
        const byte = value orelse {
            self.* = .unknown;
            return;
        };
        switch (self.*) {
            .unvisited => self.* = .{ .known = byte },
            .known => |old| if (old != byte) {
                self.* = .unknown;
            },
            .unknown => unreachable,
        }
    }
};

pub const StoredByte = struct {
    previous: LoadedByte = .unvisited,
    value: LoadedByte = .unvisited,
    equality: enum { unvisited, equal, unknown } = .unvisited,

    fn include(self: *StoredByte, previous: ?u8, value: ?u8) void {
        self.previous.include(previous);
        self.value.include(value);
        if (self.equality == .unknown) return;
        if (previous == null or value == null or previous.? != value.?) {
            self.equality = .unknown;
        } else self.equality = .equal;
    }
};

pub const Certificate = struct {
    accesses: []bool,
    overflow_trap: bool,
    stack_pointer_bounds: []PointerBounds,
    frame_pointer_bounds: []PointerBounds,
    access_bounds: []PointerBounds,
    loaded_values: []LoadedByte,
    stored_values: []StoredByte = &.{},

    pub fn deinit(self: Certificate, a: std.mem.Allocator) void {
        a.free(self.accesses);
        a.free(self.stack_pointer_bounds);
        a.free(self.frame_pointer_bounds);
        a.free(self.access_bounds);
        a.free(self.loaded_values);
        a.free(self.stored_values);
    }
};

// One bit per physical byte. Track values written by nominated stores
// until a retained write kills them, across calls and loop joins.
pub const WriteWatch = struct {
    cells: []const usize,
    sites: []const ?u6,
    static_mask: u64,
    // Entry label -> physical argument bytes. The ABI publishes these
    // even if the particular callee never executes a load from a formal.
    parameters: []const ?u16,
    observed: u64 = 0,
    reached: u64 = 0,

    fn bit(self: WriteWatch, cell: usize) u64 {
        for (self.cells, 0..) |index, k| {
            if (cell == index) return @as(u64, 1) << @intCast(k);
        }
        return 0;
    }

    fn read(self: *WriteWatch, pending: u64, cell: usize) void {
        if (pending != 0) self.observed |= pending & self.bit(cell);
    }
};

const State = struct {
    pending: u64 = 0,
    registers: [3]?u8 = @splat(null),
    // C, Z, N, V. Unknown flags take both successors.
    flags: [4]?bool = @splat(null),
    cells: []?u8,

    fn nz(self: *State, value: ?u8) void {
        self.flags[1] = if (value) |v| v == 0 else null;
        self.flags[2] = if (value) |v| v & 0x80 != 0 else null;
    }

    fn meet(self: *State, other: State) bool {
        var changed = other.pending & ~self.pending != 0;
        self.pending |= other.pending;
        for (&self.registers, other.registers) |*value, incoming| if (value.* != null and value.* != incoming) {
            value.* = null;
            changed = true;
        };
        for (&self.flags, other.flags) |*value, incoming| if (value.* != null and value.* != incoming) {
            value.* = null;
            changed = true;
        };
        for (self.cells, other.cells) |*value, incoming| if (value.* != null and value.* != incoming) {
            value.* = null;
            changed = true;
        };
        return changed;
    }
};

const Engine = struct {
    a: std.mem.Allocator,
    graph: layout.Analysis,
    model: *const storage.Model,
    domain: ?private.Domain,
    functions: []const loops.Function,
    starts: []usize,
    bindings: std.StringHashMap(u16),
    accesses: []bool,
    stack_pointer_bounds: []PointerBounds,
    frame_pointer_bounds: []PointerBounds,
    access_bounds: []PointerBounds,
    loaded_values: ?[]LoadedByte,
    stored_values: ?[]StoredByte = null,
    sp_address: ?u16,
    fp_address: ?u16,
    active: std.ArrayList([]const u8) = .empty,
    // Bounds allocation and repeated interprocedural dataflow, independently
    // of source execution time. Exhaustion declines this optional proof.
    budget: usize = 8_000_000,
    unknown_decimal: bool,
    watch: ?*WriteWatch = null,

    fn recordPointer(self: *Engine, raw: usize, state: State) void {
        if (self.sp_address) |address| self.recordBound(&self.stack_pointer_bounds[raw], address, state);
        if (self.fp_address) |address| self.recordBound(&self.frame_pointer_bounds[raw], address, state);
    }

    fn recordBound(_: *Engine, result: *PointerBounds, pointer: u16, state: State) void {
        if (result.* == .unknown) return;
        const low = state.cells[pointer] orelse {
            result.* = .unknown;
            return;
        };
        const high = state.cells[pointer + 1] orelse {
            result.* = .unknown;
            return;
        };
        const address = @as(u16, low) | (@as(u16, high) << 8);
        result.include(address);
    }

    fn copy(self: *Engine, state: State) !State {
        if (state.cells.len > self.budget) return error.Unproven;
        self.budget -= state.cells.len;
        var result = state;
        result.cells = try self.a.dupe(?u8, state.cells);
        return result;
    }

    fn numeric(self: *Engine, address: u32) !?usize {
        if (address < 2 or address > 65535) return error.Unproven;
        if (address < 256) return @intCast(address);
        if (self.domain) |domain| if (address >= domain.start and address < domain.end)
            return @intCast(256 + address - domain.start);
        // A fixed absolute address cannot silently alias an imprecisely
        // placed symbolic cell, or a code byte whose meaning may move.
        if (!(address >= 0x200 and (address < 0xa000 or (address >= 0xc000 and address < 0xd000)))) return error.Unproven;
        for (self.model.frames.items) |frame| {
            if (!frame.valid or !frame.ordinary_ram or (address >= frame.lower and address < frame.upper)) return error.Unproven;
        }
        return null; // Ordinary disjoint external data has unknown contents.
    }

    fn numericAccess(self: *Engine, address: u32, raw: usize) !?usize {
        const result = try self.numeric(address);
        // Capture every proved numeric effective address, including external
        // RAM. This does not grant private-stack membership (accesses[]).
        self.access_bounds[raw].include(@intCast(address));
        return result;
    }

    fn named(self: *Engine, reference: machine.Symbol, raw: usize) !?usize {
        if (self.bindings.get(reference.name)) |base| {
            const address = @as(i64, base) + reference.offset;
            if (address < 0 or address > 65535) return error.Unproven;
            return self.numericAccess(@intCast(address), raw);
        }
        const location = self.model.resolve(reference, 1) orelse return error.Unproven;
        const frame = self.model.frames.items[location.frame];
        if (frame.lower < 0x200 or frame.upper > 0xa000) return error.Unproven;
        return self.starts[location.frame] + location.offset;
    }

    fn cell(self: *Engine, state: State, operand: machine.Operand, raw: usize) !?usize {
        return switch (operand) {
            .address => |address| try self.numericAccess(address, raw),
            .direct => |reference| try self.named(reference, raw),
            .indirect => |text| indirect: {
                if (!std.mem.startsWith(u8, text, "(") or !std.mem.endsWith(u8, text, "),y")) return error.Unproven;
                const name = text[1 .. text.len - 3];
                const base = self.bindings.get(name) orelse return error.Unproven;
                if (base < 2 or base >= 255) return error.Unproven;
                const low = state.cells[base] orelse return error.Unproven;
                const high = state.cells[base + 1] orelse return error.Unproven;
                const y = state.registers[2] orelse return error.Unproven;
                const address = @as(u32, low) + (@as(u32, high) << 8) + y;
                if (std.mem.eql(u8, name, "zeropage_stack_sp") or std.mem.eql(u8, name, "zeropage_stack_fp")) {
                    const domain = self.domain orelse return error.Unproven;
                    if (address < domain.start or address >= domain.end) return error.Unproven;
                    self.accesses[raw] = true;
                    self.access_bounds[raw].include(@intCast(address));
                }
                break :indirect try self.numericAccess(address, raw);
            },
            .unknown => indexed: {
                // The general effects parser deliberately leaves numeric
                // indexed syntax opaque. Interpret only actual absolute RAM
                // operands with a known index here; do not guess ZP wrapping,
                // forced-byte addressing or an effective address after wrap.
                const line = std.mem.trim(u8, self.graph.raw.items[raw], " \t\r");
                const split = std.mem.indexOfAny(u8, line, " \t") orelse return error.Unproven;
                var text = std.mem.trim(u8, line[split..], " \t");
                if (std.mem.startsWith(u8, text, "@w ")) text = std.mem.trimStart(u8, text[3..], " \t");
                const comma = std.mem.indexOfScalar(u8, text, ',') orelse return error.Unproven;
                const base = machine.integer(text[0..comma]) orelse return error.Unproven;
                const index = std.mem.trim(u8, text[comma + 1 ..], " \t");
                const register: usize = if (std.mem.eql(u8, index, "x")) 1 else if (std.mem.eql(u8, index, "y")) 2 else return error.Unproven;
                const value = state.registers[register] orelse return error.Unproven;
                if (base < 256 or base > 65535 or base + value > 65535) return error.Unproven;
                break :indexed try self.numericAccess(base + value, raw);
            },
            else => error.Unproven,
        };
    }

    fn read(self: *Engine, state: State, operand: machine.Operand, raw: usize) !?u8 {
        if (operand == .immediate) {
            const value = machine.integer(operand.immediate) orelse return null;
            return if (value <= 255) @intCast(value) else error.Unproven;
        }
        const index = try self.cell(state, operand, raw) orelse return null;
        if (self.watch) |watch| watch.read(state.pending, index);
        return state.cells[index];
    }

    fn observeEntry(self: *Engine, entry: usize, state: State) !void {
        const watch = self.watch orelse return;
        const size = watch.parameters[entry] orelse return;
        const domain = self.domain orelse return error.Unproven;
        const pointer = self.fp_address orelse return error.Unproven;
        const low = state.cells[pointer] orelse return error.Unproven;
        const high = state.cells[pointer + 1] orelse return error.Unproven;
        const fp = @as(u32, low) + (@as(u32, high) << 8);
        if (fp < domain.start or fp + size > domain.end) return error.Unproven;
        // Include any saved link immediately below the frame.
        const first = @max(domain.start, fp - 2);
        for (first..fp + size) |address| watch.read(state.pending, 256 + address - domain.start);
    }

    fn step(self: *Engine, state: *State, inst: machine.Instruction, raw: usize) !void {
        switch (inst.op) {
            .lda, .ldx, .ldy => {
                const index: usize = if (inst.op == .lda) 0 else if (inst.op == .ldx) 1 else 2;
                const value = try self.read(state.*, inst.operand, raw);
                if (self.loaded_values) |facts| facts[raw].include(value);
                state.registers[index] = value;
                state.nz(value);
            },
            .sta, .stx, .sty => {
                const index: usize = if (inst.op == .sta) 0 else if (inst.op == .stx) 1 else 2;
                if (try self.cell(state.*, inst.operand, raw)) |cell_| {
                    // Use the same resolved physical cell for the proof and
                    // the update, including writes through a different alias.
                    if (self.stored_values) |values| values[raw].include(state.cells[cell_], state.registers[index]);
                    if (self.watch) |watch| {
                        if (watch.sites[raw]) |k| {
                            if (watch.cells[k] != cell_) return error.Unproven;
                            const mask = @as(u64, 1) << k;
                            watch.reached |= mask;
                            state.pending |= mask;
                        } else state.pending &= ~watch.bit(cell_);
                    }
                    state.cells[cell_] = state.registers[index];
                }
            },
            .tax, .tay, .txa, .tya => {
                const from: usize = if (inst.op == .txa) 1 else if (inst.op == .tya) 2 else 0;
                const to: usize = if (inst.op == .tax) 1 else if (inst.op == .tay) 2 else 0;
                state.registers[to] = state.registers[from];
                state.nz(state.registers[to]);
            },
            .inx, .dex, .iny, .dey => {
                const index: usize = if (inst.op == .inx or inst.op == .dex) 1 else 2;
                if (state.registers[index]) |value| state.registers[index] = if (inst.op == .inx or inst.op == .iny) value +% 1 else value -% 1;
                state.nz(state.registers[index]);
            },
            .clc => state.flags[0] = false,
            .sec => state.flags[0] = true,
            .clv => state.flags[3] = false,
            .adc, .sbc => {
                const rhs = try self.read(state.*, inst.operand, raw);
                if (!self.unknown_decimal and state.registers[0] != null and rhs != null and state.flags[0] != null) {
                    const left = state.registers[0].?;
                    const right = if (inst.op == .sbc) ~rhs.? else rhs.?;
                    const sum = @as(u16, left) + right + @intFromBool(state.flags[0].?);
                    const value: u8 = @truncate(sum);
                    state.registers[0] = value;
                    state.flags[0] = sum > 255;
                    state.flags[3] = (~(left ^ right) & (left ^ value) & 0x80) != 0;
                } else {
                    state.registers[0] = null;
                    state.flags[0] = null;
                    state.flags[3] = null;
                }
                state.nz(state.registers[0]);
            },
            .cmp, .cpx, .cpy => {
                const index: usize = if (inst.op == .cmp) 0 else if (inst.op == .cpx) 1 else 2;
                const rhs = try self.read(state.*, inst.operand, raw);
                if (state.registers[index] != null and rhs != null) {
                    state.flags[0] = state.registers[index].? >= rhs.?;
                    state.nz(state.registers[index].? -% rhs.?);
                } else {
                    state.flags[0] = null;
                    state.nz(null);
                }
            },
            .@"and", .ora, .eor => {
                const rhs = try self.read(state.*, inst.operand, raw);
                state.registers[0] = if (state.registers[0] != null and rhs != null) switch (inst.op) {
                    .@"and" => state.registers[0].? & rhs.?,
                    .ora => state.registers[0].? | rhs.?,
                    else => state.registers[0].? ^ rhs.?,
                } else null;
                state.nz(state.registers[0]);
            },
            .inc, .dec, .asl, .lsr, .rol, .ror => {
                if (inst.operand == .none) {
                    state.registers[0] = null;
                } else if (try self.cell(state.*, inst.operand, raw)) |index| {
                    if (self.watch) |watch| watch.read(state.pending, index);
                    state.cells[index] = null;
                }
                state.nz(null);
                if (inst.op != .inc and inst.op != .dec) state.flags[0] = null;
            },
            .pha, .php, .cld, .nop => {},
            .pla => {
                state.registers[0] = null;
                state.nz(null);
            },
            else => return error.Unproven,
        }
    }

    fn overflow(self: *Engine, target: usize) bool {
        return target + 1 < self.graph.nodes.items.len and layout.isStackOverflowTrap(self.graph.nodes.items, target + 1);
    }

    fn enqueue(self: *Engine, states: []?State, pending: *std.ArrayList(usize), first: usize, index: usize, state: State) !void {
        if (index < first or index - first >= states.len) return error.Unproven;
        const slot = &states[index - first];
        if (slot.*) |*existing| {
            if (!existing.meet(state)) return;
        } else slot.* = try self.copy(state);
        try pending.append(self.a, index);
    }

    fn function(self: *Engine, name: []const u8, incoming: State) anyerror!?State {
        for (self.active.items) |active| if (std.mem.eql(u8, active, name)) return error.Unproven;
        const entry = self.graph.target(name) orelse return error.Unproven;
        if (self.graph.nodes.items[entry].zone == .data) return error.Unproven;
        const source = for (self.functions) |f| {
            if (std.mem.eql(u8, f.name, name)) break f;
        } else {
            // An actual RTS-only helper has no software-memory/register effect.
            if (entry + 1 < self.graph.nodes.items.len and std.mem.eql(u8, self.graph.nodes.items[entry + 1].text, "rts")) return try self.copy(incoming);
            return error.Unproven;
        };
        var end = entry;
        while (end < self.graph.nodes.items.len and self.graph.nodes.items[end].index < source.end) : (end += 1) {}
        if (self.graph.nodes.items[entry].index < source.first or end == entry) return error.Unproven;
        const states = try self.a.alloc(?State, end - entry);
        @memset(states, null);
        var pending: std.ArrayList(usize) = .empty;
        try self.enqueue(states, &pending, entry, entry, incoming);
        try self.active.append(self.a, name);
        defer _ = self.active.pop();
        var returned: ?State = null;
        while (pending.pop()) |index| {
            const node = self.graph.nodes.items[index];
            var state = try self.copy(states[index - entry].?);
            self.recordPointer(node.index, state);
            if (layout.label(node.text) != null) {
                try self.enqueue(states, &pending, entry, index + 1, state);
                continue;
            }
            const inst = machine.Instruction.parse(node.text) orelse return error.Unproven;
            if (inst.op == .rts) {
                if (returned) |*result| {
                    _ = result.meet(state);
                } else returned = try self.copy(state);
                continue;
            }
            if (inst.op == .jsr or inst.op == .jmp or layout.conditional(inst.op)) {
                if (inst.operand != .direct or inst.operand.direct.offset != 0) return error.Unproven;
                const target = self.graph.target(inst.operand.direct.name) orelse return error.Unproven;
                if (inst.op == .jsr) {
                    try self.observeEntry(target, state);
                    state = (try self.function(inst.operand.direct.name, state)) orelse continue;
                } else {
                    const flag: usize = switch (inst.op) {
                        .bcc, .bcs => 0,
                        .beq, .bne => 1,
                        .bmi, .bpl => 2,
                        else => 3,
                    };
                    const want = inst.op == .bcs or inst.op == .beq or inst.op == .bmi or inst.op == .bvs;
                    const decision: ?bool = if (inst.op == .jmp) true else if (state.flags[flag]) |value| value == want else null;
                    if (decision == null or decision.?) {
                        if (!self.overflow(target)) {
                            try self.enqueue(states, &pending, entry, target, state);
                        } else if (self.watch != null) return error.Unproven;
                    }
                    if (inst.op == .jmp or decision == true) continue;
                }
            } else try self.step(&state, inst, node.index);
            try self.enqueue(states, &pending, entry, index + 1, state);
        }
        return returned;
    }
};

/// Constants start unknown at actual main entry. No source FP annotation is
/// treated as a machine fact. Any unproved path/effect declines the certificate.
pub fn prove(a: std.mem.Allocator, graph: layout.Analysis, model: *const storage.Model, domain: private.Domain, functions: []const loops.Function) !?Certificate {
    return proveInternal(a, graph, model, domain, functions, false, false, false);
}

pub fn proveWithLoadedValues(a: std.mem.Allocator, graph: layout.Analysis, model: *const storage.Model, domain: private.Domain, functions: []const loops.Function) !?Certificate {
    return proveInternal(a, graph, model, domain, functions, true, false, false);
}

/// Same unknown-entry value engine for standalone static storage. No SP/FP
/// address is fabricated when the image has no software stack.
pub fn proveStaticWithLoadedValues(a: std.mem.Allocator, graph: layout.Analysis, model: *const storage.Model, functions: []const loops.Function) !?Certificate {
    return proveInternal(a, graph, model, null, functions, true, false, false);
}

pub fn proveStatic(a: std.mem.Allocator, graph: layout.Analysis, model: *const storage.Model, functions: []const loops.Function) !?Certificate {
    return proveInternal(a, graph, model, null, functions, false, false, false);
}

/// Compare previous and incoming bytes for tracked cells. Each consumer
/// must separately prove the destination is private and safe to elide.
/// Equality must hold in every context even when the equal bytes vary between calls.
pub fn proveWithStoredValues(a: std.mem.Allocator, graph: layout.Analysis, model: *const storage.Model, domain: private.Domain, functions: []const loops.Function) !?Certificate {
    return proveInternal(a, graph, model, domain, functions, false, true, false);
}

/// A page proof must cover callers that entered with D set. Treat all
/// ADC/SBC results and affected flags as unknown, including branch inputs.
pub fn proveAllDecimalModes(a: std.mem.Allocator, graph: layout.Analysis, model: *const storage.Model, domain: private.Domain, functions: []const loops.Function) !?Certificate {
    return proveInternal(a, graph, model, domain, functions, false, false, true);
}

/// Static frames follow the arena in the abstract cell array. Use the
/// same layout for nomination and execution, including empty frames.
pub fn staticCell(model: *const storage.Model, domain: ?private.Domain, location: storage.Location) usize {
    var index: usize = if (domain) |d| 256 + d.end - d.start else 256;
    for (model.frames.items[0..location.frame]) |frame| index += frame.bytes;
    return index + location.offset;
}

pub fn observeWrites(a: std.mem.Allocator, graph: layout.Analysis, model: *const storage.Model, domain: ?private.Domain, functions: []const loops.Function, watch: *WriteWatch) !bool {
    if (watch.cells.len > 64 or watch.sites.len != graph.raw.items.len or watch.parameters.len != graph.nodes.items.len) return false;
    for (watch.sites) |site| if (site) |k| {
        if (k >= watch.cells.len) return false;
    };
    const proof = try analyze(a, graph, model, domain, functions, false, false, true, watch) orelse return false;
    proof.deinit(a);
    return true;
}

fn proveInternal(a: std.mem.Allocator, graph: layout.Analysis, model: *const storage.Model, domain: ?private.Domain, functions: []const loops.Function, capture_loads: bool, capture_stores: bool, unknown_decimal: bool) !?Certificate {
    return analyze(a, graph, model, domain, functions, capture_loads, capture_stores, unknown_decimal, null);
}

fn analyze(a: std.mem.Allocator, graph: layout.Analysis, model: *const storage.Model, domain: ?private.Domain, functions: []const loops.Function, capture_loads: bool, capture_stores: bool, unknown_decimal: bool, watch: ?*WriteWatch) !?Certificate {
    var arena = std.heap.ArenaAllocator.init(a);
    defer arena.deinit();
    const scratch = arena.allocator();
    const starts = try scratch.alloc(usize, model.frames.items.len);
    var count: usize = if (domain) |value| @intCast(256 + value.end - value.start) else 256;
    for (model.frames.items, 0..) |frame, index| {
        starts[index] = count;
        count += frame.bytes;
        if (count > 8192) return null;
    }
    var bindings = std.StringHashMap(u16).init(scratch);
    // Resolve literal equates and then aliases. Duplicate names decline even
    // if their values agree. No expression/claim is guessed to be an address.
    var names = std.StringHashMap(void).init(scratch);
    for (graph.raw.items) |raw| {
        const text = std.mem.trim(u8, raw, " \t\r");
        const split = std.mem.indexOf(u8, text, " = ") orelse continue;
        if (split == 0 or text[0] == ';' or text[0] == '*') continue;
        const slot = try names.getOrPut(text[0..split]);
        if (slot.found_existing) return null;
        if (machine.integer(text[split + 3 ..])) |value| if (value <= 65535) try bindings.put(text[0..split], @intCast(value));
    }
    for (0..names.count()) |_| {
        var changed = false;
        for (graph.raw.items) |raw| {
            const text = std.mem.trim(u8, raw, " \t\r");
            const split = std.mem.indexOf(u8, text, " = ") orelse continue;
            if (bindings.contains(text[0..split])) continue;
            if (bindings.get(text[split + 3 ..])) |value| {
                try bindings.put(text[0..split], value);
                changed = true;
            }
        }
        if (!changed) break;
    }
    const accesses = try scratch.alloc(bool, graph.raw.items.len);
    @memset(accesses, false);
    const bounds = try scratch.alloc(PointerBounds, graph.raw.items.len);
    @memset(bounds, .unvisited);
    const fp_bounds = try scratch.alloc(PointerBounds, graph.raw.items.len);
    @memset(fp_bounds, .unvisited);
    const access_bounds = try scratch.alloc(PointerBounds, graph.raw.items.len);
    @memset(access_bounds, .unvisited);
    const loaded_values: []LoadedByte = if (capture_loads) try scratch.alloc(LoadedByte, graph.raw.items.len) else &.{};
    @memset(loaded_values, .unvisited);
    const stored_values: []StoredByte = if (capture_stores) try scratch.alloc(StoredByte, graph.raw.items.len) else &.{};
    @memset(stored_values, .{});
    const sp_address = if (domain != null) bindings.get("zeropage_stack_sp") orelse return null else null;
    const fp_address = if (domain != null) bindings.get("zeropage_stack_fp") orelse return null else null;
    if (sp_address) |address| if (address < 2 or address >= 255) return null;
    if (fp_address) |address| if (address < 2 or address >= 255) return null;
    var engine: Engine = .{ .watch = watch, .unknown_decimal = unknown_decimal, .a = scratch, .graph = graph, .model = model, .domain = domain, .functions = functions, .starts = starts, .bindings = bindings, .accesses = accesses, .stack_pointer_bounds = bounds, .frame_pointer_bounds = fp_bounds, .access_bounds = access_bounds, .loaded_values = if (capture_loads) loaded_values else null, .stored_values = if (capture_stores) stored_values else null, .sp_address = sp_address, .fp_address = fp_address };
    const cells = try scratch.alloc(?u8, count);
    @memset(cells, null);
    const returned = engine.function("main", .{ .cells = cells }) catch |err| switch (err) {
        error.Unproven => return null,
        else => return err,
    };
    if (watch) |w| {
        const final = returned orelse return null;
        // Preserve final resident state. Private software frames expire
        // at main return, after proving all actual reuses along the way.
        w.observed |= final.pending & w.static_mask;
    }
    const trap = if (graph.target("zeropage_stack_overflow_trap")) |target| engine.overflow(target) else false;
    const owned_accesses = try a.dupe(bool, accesses);
    errdefer a.free(owned_accesses);
    const owned_bounds = try a.dupe(PointerBounds, bounds);
    errdefer a.free(owned_bounds);
    const owned_fp_bounds = try a.dupe(PointerBounds, fp_bounds);
    errdefer a.free(owned_fp_bounds);
    const owned_values = try a.dupe(LoadedByte, loaded_values);
    errdefer a.free(owned_values);
    const owned_stores = try a.dupe(StoredByte, stored_values);
    errdefer a.free(owned_stores);
    return .{ .stored_values = owned_stores, .accesses = owned_accesses, .overflow_trap = trap, .stack_pointer_bounds = owned_bounds, .frame_pointer_bounds = owned_fp_bounds, .access_bounds = try a.dupe(PointerBounds, access_bounds), .loaded_values = owned_values };
}

test "shared stack links stop excluding interior addresses after a third context" {
    for ([_][3]u16{ .{ 10, 0, 8 }, .{ 8, 10, 0 }, .{ 8, 0, 10 } }) |values| {
        var b: PointerBounds = .unvisited;
        try std.testing.expect(!b.excludes(8, 9));
        b.include(values[0]);
        b.include(values[1]);
        b.include(values[0]);
        try std.testing.expectEqual(values[2] == 8, b.excludes(8, 9));
        b.include(values[2]);
        try std.testing.expect(!b.excludes(8, 9));
        try std.testing.expect(!b.excludes(4, 7));
        try std.testing.expect(b.excludes(11, 12));
    }
}
