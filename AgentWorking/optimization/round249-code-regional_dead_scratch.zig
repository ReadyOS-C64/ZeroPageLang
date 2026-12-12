const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const values = @import("cfg_dead_values.zig");
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
const Region = struct { name: []const u8, first: usize, end: usize, graph: layout.Analysis };
const Query = struct {
    a: std.mem.Allocator,
    context: regions.Context,
    candidates: []const Region,
    region: Region,
    target: storage.Location,
    removed: []const bool,
    active: std.ArrayList([]const u8) = .empty,
    memo: std.StringHashMap(bool),
    visiting: []bool,
    results: []?bool,
    budget: usize = 20000,
    depth: usize = 0,
    fn avoids(self: *Query, name: []const u8) anyerror!bool {
        if (self.memo.get(name)) |known| return known;
        if (self.active.items.len >= 32) return false;
        for (self.active.items) |n| if (same(n, name)) return false;
        const r = for (self.candidates) |one| {
            if (same(one.name, name)) break one;
        } else return false;
        try self.active.append(self.a, name);
        defer _ = self.active.pop();
        var safe = true;
        for (r.graph.nodes.items) |node| {
            if (self.budget == 0) {
                safe = false;
                break;
            }
            self.budget -= 1;
            if (layout.label(node.text) != null) continue;
            const inst = machine.Instruction.parse(node.text) orelse {
                safe = false;
                break;
            };
            if (inst.op == .jsr) {
                if (inst.operand != .direct or inst.operand.direct.offset != 0 or !try self.avoids(inst.operand.direct.name)) {
                    safe = false;
                    break;
                }
                continue;
            }
            if (inst.op == .rts or inst.op == .jmp or layout.conditional(inst.op)) continue;
            const effect = inst.effects();
            if (effect.barrier or effect.writes & (machine.d | machine.i) != 0) {
                safe = false;
                break;
            }
            if (inst.op == .pha or inst.op == .pla or inst.op == .php) continue;
            if (effect.memory == .stack or (effect.reads | effect.writes) & machine.sp != 0) {
                safe = false;
                break;
            }
            if (effect.memory != .none and !self.disjoint(inst)) {
                safe = false;
                break;
            }
        }
        try self.memo.put(name, safe);
        return safe;
    }
    fn disjoint(self: *Query, inst: machine.Instruction) bool {
        if (inst.operand == .direct) {
            const loc = self.context.model.resolveObject(inst.operand.direct, 1) orelse return false;
            return self.context.model.disjoint(loc, 1, self.target, 1);
        }
        // Full unsigned X/Y domain and NMOS wrong-page reads are included,
        // independent of the logical source array/table length. No indexed
        // write, pointer, unresolved origin, wrap or MMIO read is admitted.
        if (inst.operand == .indexed and inst.effects().memory == .read) {
            const ref = inst.operand.indexed.base;
            const label = self.context.model.labels.get(ref.name) orelse return false;
            const frame = self.context.model.frames.items[label.frame];
            const span = self.context.bounds.frames[label.frame] orelse return false;
            const protected = self.context.bounds.frames[self.target.frame] orelse return false;
            if (!frame.valid or !frame.ordinary_ram or !self.context.model.indexedReadIsRam(ref)) return false;
            const first = @as(i64, span.first) + label.offset + ref.offset - 255;
            const end = @as(i64, span.end) + ref.offset + 255;
            return first >= 0x200 and end <= 0x8000 and (end <= protected.first or first >= protected.end);
        }
        return false;
    }
    fn deadFrom(self: *Query, at: usize) anyerror!bool {
        if (at >= self.region.graph.nodes.items.len or self.budget == 0 or self.depth >= 256) return false;
        self.depth += 1;
        defer self.depth -= 1;
        if (self.results[at]) |result| return result;
        if (self.visiting[at]) return false;
        self.budget -= 1;
        self.visiting[at] = true;
        defer self.visiting[at] = false;
        const node = self.region.graph.nodes.items[at];
        const result = blk: {
            if (self.removed[node.index] or layout.label(node.text) != null) break :blk try self.deadFrom(at + 1);
            const inst = machine.Instruction.parse(node.text) orelse break :blk false;
            if (inst.op == .rts or inst.op == .brk or inst.op == .rti) break :blk false; // final RAM is observable
            if (inst.op == .jsr) {
                if (inst.operand != .direct or inst.operand.direct.offset != 0 or !try self.avoids(inst.operand.direct.name)) break :blk false;
                break :blk try self.deadFrom(at + 1);
            }
            if (inst.op == .jmp or layout.conditional(inst.op)) {
                if (inst.operand != .direct or inst.operand.direct.offset != 0) break :blk false;
                const to = self.region.graph.target(inst.operand.direct.name) orelse break :blk false;
                if (!try self.deadFrom(to)) break :blk false;
                if (inst.op == .jmp) break :blk true;
                break :blk try self.deadFrom(at + 1);
            }
            const effect = inst.effects();
            if (effect.barrier or effect.writes & (machine.d | machine.i) != 0) break :blk false;
            if (inst.op == .pha or inst.op == .pla or inst.op == .php) break :blk try self.deadFrom(at + 1);
            if (effect.memory == .stack or (effect.reads | effect.writes) & machine.sp != 0) break :blk false;
            if (effect.memory != .none) {
                if (inst.operand == .direct) {
                    const loc = self.context.model.resolveObject(inst.operand.direct, 1) orelse break :blk false;
                    if (!self.context.model.disjoint(loc, 1, self.target, 1)) break :blk effect.memory == .write and loc.frame == self.target.frame and loc.offset == self.target.offset and (inst.op == .sta or inst.op == .stx or inst.op == .sty);
                } else if (!self.disjoint(inst)) break :blk false;
            }
            break :blk try self.deadFrom(at + 1);
        };
        self.results[at] = result;
        return result;
    }
};
fn scratch(context: regions.Context, blocked: []const bool, node: layout.Line) ?storage.Location {
    const inst = machine.Instruction.parse(node.text) orelse return null;
    if ((inst.op != .sta and inst.op != .stx and inst.op != .sty) or inst.operand != .direct or inst.operand.direct.offset < 0 or inst.operand.direct.offset > 1) return null;
    const ref = inst.operand.direct;
    const operand = trim(node.text[3..]);
    if (ref.offset == 0) {
        if (!same(operand, ref.name)) return null;
    } else if (operand.len != ref.name.len + 2 or !std.mem.startsWith(u8, operand, ref.name) or !std.mem.endsWith(u8, operand, "+1")) return null;
    const prefix = "zeropage_call_arg_";
    if (!std.mem.startsWith(u8, ref.name, prefix)) return null;
    const n = std.fmt.parseInt(u8, ref.name[prefix.len..], 10) catch return null;
    if (n >= 32) return null;
    const loc = context.model.resolveObject(ref, 1) orelse return null;
    if (blocked[loc.frame]) return null;
    const f = context.model.frames.items[loc.frame];
    const span = context.bounds.frames[loc.frame] orelse return null;
    if (!same(f.owner, "compiler:scratch") or !f.valid or !f.ordinary_ram or span.first < 0x200 or span.end >= 0x8000) return null;
    return loc;
}

// An owned RAM operand alone does not prove a nonvolatile source read.
// Bind the orphan to the original mandatory first call's ordinary identifier
// argument in its exact fixed range, plus the actual first native call packet.
// Casts/dereferences/other expressions keep their reads, even if code is alike.
fn orphanLoads(a: std.mem.Allocator, program: ast.Program, context: regions.Context, r: Region, removed: []bool, fragment: []const u8) !usize {
    const f = program.findFunction(r.name) orelse return 0;
    const ns = r.graph.nodes.items;
    var query = try values.OutputQuery.initWithSourceConsumers(a, fragment);
    var count: usize = 0;
    for (f.body) |stmt| {
        if (stmt != .for_stmt) continue;
        const loop = stmt.for_stmt;
        if (loop.source != .range or loop.source.range != .int or loop.source.range.int == 0 or loop.source.range.int > 255 or loop.body.len == 0 or loop.body[0] != .var_decl) continue;
        const init = loop.body[0].var_decl.init;
        if (init != .call or init.call.args.len != 2 or init.call.args[0] != .value or init.call.args[0].value != .ident) continue;
        const callee = program.findFunction(init.call.target) orelse continue;
        if (callee.exported or callee.params.len != 2 or callee.params[0].ty != .u16) continue;
        const source = try std.fmt.allocPrint(a, "{s}_{s}", .{ r.name, init.call.args[0].value.ident });
        const loc = context.model.resolveObject(.{ .name = source }, 2) orelse continue;
        const frame = context.model.frames.items[loc.frame];
        if (!same(frame.owner, r.name) or !frame.valid or !frame.ordinary_ram or frame.lower < 0x200 or frame.upper > 0x8000) continue;
        const body = r.graph.target(try std.fmt.allocPrint(a, "for_{d}_body", .{loop.id})) orelse continue;
        const next = r.graph.target(try std.fmt.allocPrint(a, "for_{d}_next", .{loop.id})) orelse continue;
        if (next <= body) continue;
        const call = for (ns[body + 1 .. next], body + 1..) |n, i| {
            const op = machine.Instruction.parse(n.text) orelse continue;
            if (op.op == .jsr) break i;
        } else continue;
        const op = machine.Instruction.parse(ns[call].text).?;
        if (op.operand != .direct or op.operand.direct.offset != 0 or !same(op.operand.direct.name, callee.name)) continue;
        var i = body + 1;
        while (i + 1 < call) : (i += 1) {
            const load = machine.Instruction.parse(ns[i].text) orelse continue;
            const store = machine.Instruction.parse(ns[i + 1].text) orelse continue;
            if (!removed[ns[i + 1].index] or removed[ns[i].index] or load.op != .lda or load.operand != .direct or load.operand.direct.offset != 0 or !same(load.operand.direct.name, source) or !same(trim(ns[i].text[3..]), source) or store.op != .sta or store.operand != .direct or store.operand.direct.offset != 0 or !same(store.operand.direct.name, "zeropage_call_arg_0")) continue;
            query.markRemoved(ns[i].index);
            if (try query.deadAfterLine(ns[i].index, machine.a | machine.nz)) {
                removed[ns[i].index] = true;
                count += 1;
            } else query.restoreLine(ns[i].index);
        }
    }
    return count;
}

/// Remove only compiler argument scratch stores with an all-path retained
/// overwrite before any read, callback or exit. Real formal stores/calls remain.
/// Exact fill retains all subsequent code/data allocations and interfaces.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; fixed-extent regional dead scratch ") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const context = try regions.prepare(a, program, assembly) orelse return null;
    // A published formal/storage alias is an observation even when native
    // code never loads the value. Protect its complete containing scratch
    // frame, including word aliases and future consumers of adjacent bytes.
    const blocked = try a.alloc(bool, context.model.frames.items.len);
    @memset(blocked, false);
    for (context.lines) |raw| {
        const text = trim(raw);
        const alias = if (std.mem.startsWith(u8, text, "; zeropage_readonly_parameter_")) true else text.len != 0 and text[0] != ';' and std.mem.indexOfScalar(u8, text, '=') != null;
        if (!alias) continue;
        var labels = context.model.labels.iterator();
        while (labels.next()) |label| if (same(context.model.frames.items[label.value_ptr.frame].owner, "compiler:scratch") and layout.tokenPresent(text, label.key_ptr.*)) {
            blocked[label.value_ptr.frame] = true;
        };
    }
    var candidates: std.ArrayList(Region) = .empty;
    var cursor: usize = 0;
    while (cursor < context.lines.len) : (cursor += 1) {
        const name = storage.sectionOwner(trim(context.lines[cursor]), "code") orelse continue;
        var end = cursor + 1;
        while (end < context.lines.len and !std.mem.startsWith(u8, trim(context.lines[end]), "; zeropage_section_end ")) : (end += 1) {}
        if (end == context.lines.len) return null;
        const part = try std.mem.join(a, "\n", context.lines[cursor .. end + 1]);
        if (std.mem.indexOf(u8, part, "; inline asm") != null) {
            cursor = end;
            continue;
        }
        const graph = try layout.parseForSize(a, part);
        if (context.admits(name, cursor, end, graph)) try candidates.append(a, .{ .name = name, .first = cursor, .end = end, .graph = graph });
        cursor = end;
    }
    var out: std.Io.Writer.Allocating = .init(a);
    var copied: usize = 0;
    var changed = false;
    for (candidates.items) |r| {
        const ns = r.graph.nodes.items;
        const removed = try a.alloc(bool, r.graph.raw.items.len);
        @memset(removed, false);
        var stores: usize = 0;
        // Re-prove after each accepted deletion. A removed store can never be
        // used as an overwrite witness by a later decision, including cycles.
        var i = ns.len;
        while (i > 0) {
            i -= 1;
            const target = scratch(context, blocked, ns[i]) orelse continue;
            const visiting = try a.alloc(bool, ns.len);
            @memset(visiting, false);
            const results = try a.alloc(?bool, ns.len);
            @memset(results, null);
            var q: Query = .{ .a = a, .context = context, .candidates = candidates.items, .region = r, .target = target, .removed = removed, .memo = std.StringHashMap(bool).init(a), .visiting = visiting, .results = results };
            if (try q.deadFrom(i + 1)) {
                removed[ns[i].index] = true;
                stores += 1;
            }
        }
        if (stores == 0) continue;
        var fragment: std.Io.Writer.Allocating = .init(a);
        for (r.graph.raw.items, 0..) |raw, at| {
            if (removed[at]) {
                const inst = machine.Instruction.parse(trim(raw)).?;
                try fragment.writer.print("; dead compiler argument scratch owner={s} target={s} offset={d} bytes=3\n", .{ r.name, inst.operand.direct.name, inst.operand.direct.offset });
            } else try fragment.writer.print("{s}\n", .{raw});
        }
        const loads = try orphanLoads(a, program, context, r, removed, fragment.written());
        if (loads != 0) {
            fragment = .init(a);
            for (r.graph.raw.items, 0..) |raw, at| {
                if (removed[at]) {
                    const inst = machine.Instruction.parse(trim(raw)).?;
                    if (inst.op == .lda) try fragment.writer.print("; dead ordinary argument load owner={s} source={s} bytes=3\n", .{ r.name, inst.operand.direct.name }) else try fragment.writer.print("; dead compiler argument scratch owner={s} target={s} offset={d} bytes=3\n", .{ r.name, inst.operand.direct.name, inst.operand.direct.offset });
                } else try fragment.writer.print("{s}\n", .{raw});
            }
        }
        const dead = try values.rewriteProvedSourceRegion(a, try layout.parseForSize(a, fragment.written()));
        if (!context.admits(r.name, r.first, r.end, try layout.parseForSize(a, dead.assembly))) continue;
        const padding = (stores + loads) * 3 + dead.stats.bytes_saved;
        for (context.lines[copied..r.first]) |raw| try out.writer.print("{s}\n", .{raw});
        try out.writer.writeAll(dead.assembly);
        try out.writer.print("\n; fixed-extent regional dead scratch owner={s} stores={d} dead_values={d} bytes={d}\n    .fill {d},0\n", .{ r.name, stores, dead.stats.removed + loads, padding, padding });
        copied = r.end + 1;
        changed = true;
    }
    if (!changed) return null;
    for (context.lines[copied..]) |raw| try out.writer.print("{s}\n", .{raw});
    if (try regions.prepare(a, program, out.written()) == null) return null;
    return try allocator.dupe(u8, out.written());
}
