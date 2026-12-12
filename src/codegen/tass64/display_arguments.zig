// Late call staging in the closed display pipeline. The earlier scheduler
// certified the source loop, invariant formals and pointer domains. At this
// point functions can be split around runtime code, tables and other owners.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const Image = @import("constant_placement.zig").Image;
const Plan = @import("rotated_loop.zig").Plan;
const Text = []const u8;
const Allocator = std.mem.Allocator;
const Inst = machine.Instruction;
const fmt = std.fmt.allocPrint;
const scratch = "zeropage_call_arg_";

fn same(a: Text, b: Text) bool {
    return std.mem.eql(u8, a, b);
}
fn direct(im: Image, ins: Inst) ?u32 {
    if (ins.operand != .direct) return null;
    const ref = ins.operand.direct;
    const pc = im.labels.get(ref.name) orelse return null;
    if (ref.offset < 0) return null;
    return pc + @as(u32, @intCast(ref.offset));
}
fn object(im: Image, name: Text, owner: Text, width: u32) ?u32 {
    const loc = im.model.resolveObject(.{ .name = name }, width) orelse return null;
    if (!same(im.model.frames.items[loc.frame].owner, owner)) return null;
    return im.labels.get(name);
}
fn unique(lines: []const Text, line: Text) ?usize {
    var result: ?usize = null;
    for (lines, 0..) |raw, i| if (same(raw, line)) {
        if (result != null) return null;
        result = i;
    };
    return result;
}

// Each bit means an earlier value can still differ on some incoming path.
// A read is forbidden until all paths have killed that bit. A real JSR
// executes the child with the incoming mask and unions all returning masks.
// A loop may reach an instruction again with additional live differences.
const State = struct { raw: usize, mask: u16 };
const Flow = struct {
    a: Allocator,
    indirect: []const bool,
    im: Image,
    targets: std.StringHashMap(usize),
    bytes: [4]u32,
    invariant: [3]u32,
    removed: usize,
    first: usize,
    counter: u32,
    reset: usize,
    // Keep the first header visit distinct. Once the counter can
    // have changed, both outcomes of the header are reachable again.
    const unknown: u16 = 1 << 15;
    const dirty: u16 = 15 << 10;

    fn run(self: Flow, entry: usize, initial: u16, depth: usize) Allocator.Error!?u16 {
        if (depth > 3) return null;
        const lines = self.im.lines;
        const seen = try self.a.alloc(?u16, 2 * lines.len);
        @memset(seen, null);
        var pending: std.ArrayList(State) = .empty;
        try pending.append(self.a, .{ .raw = entry, .mask = initial });
        var result: ?u16 = null;
        while (pending.pop()) |s| {
            var mask = s.mask;
            var i = s.raw;
            while (i < lines.len) : (i += 1) {
                // Keep the proven zero trip counter separate from later
                // iterations. Merging them would invent an early exit.
                const key = if (mask & unknown == 0) i else lines.len + i;
                if (seen[key]) |prior| {
                    if (prior | mask == prior) break;
                    mask |= prior;
                }
                seen[key] = mask;
                const t = std.mem.trim(u8, lines[i], " \t\r");
                if (t.len == 0 or layout.label(t) != null) continue;
                if (t[0] == ';') {
                    if (std.mem.startsWith(u8, t, "; zeropage_section_") or std.mem.startsWith(u8, t, "; inline asm") or
                        std.mem.indexOf(u8, t, "register=") != null) return null;
                    continue;
                }
                const op = Inst.parse(t) orelse return null;
                if (op.op == .rts) {
                    result = (result orelse 0) | mask;
                    break;
                }
                if (op.op == .jsr or op.op == .jmp or layout.conditional(op.op)) {
                    if (op.operand != .direct or op.operand.direct.offset != 0) return null;
                    const dest = self.targets.get(op.operand.direct.name) orelse return null;
                    if (op.op == .jsr) {
                        mask = try self.run(dest, mask, depth + 1) orelse return null;
                        continue;
                    }
                    if (op.effects().reads & mask != 0) return null;
                    try pending.append(self.a, .{ .raw = dest, .mask = mask });
                    if (op.op == .jmp or (i == self.first and mask & unknown == 0)) break;
                    continue;
                }
                const effect = op.effects();
                if (effect.barrier or effect.reads & mask != 0) return null;
                mask &= ~effect.writes;
                if (op.operand == .direct) {
                    if (same(op.operand.direct.name, "zeropage_ptr_tmp")) continue;
                    const addr = direct(self.im, op) orelse return null;
                    if (std.mem.indexOfScalar(u32, &self.invariant, addr) != null) return null;
                    if (addr == self.counter and effect.memory != .read) {
                        if (i == self.reset) mask &= ~unknown else mask |= unknown;
                    }
                    if (std.mem.indexOfScalar(u32, &self.bytes, addr)) |bit| {
                        const flag = @as(u16, 1) << @intCast(bit + 10);
                        if (effect.memory != .write and mask & flag != 0) return null;
                        if (i == self.removed) mask |= flag else if (effect.memory == .write) mask &= ~flag;
                    }
                } else if (op.operand == .indexed) {
                    // Reads have a checked symbolic extent from placement.
                    const base = op.operand.indexed.base;
                    const loc = self.im.model.labels.get(base.name) orelse return null;
                    if (effect.memory != .read or same(self.im.model.frames.items[loc.frame].owner, "compiler:scratch")) return null;
                } else if (op.operand == .indirect) {
                    // Only certified stores into screen/color RAM survive
                    // scheduling. Indirect readers never cross this proof.
                    if (!self.indirect[i] or op.op != .sta or !same(t, "sta (zeropage_ptr_tmp),y")) return null;
                } else if (op.operand != .none and op.operand != .immediate) return null;
            } else return null;
        }
        return result;
    }
};

fn splitBody(a: Allocator, body: Text) ![]const Text {
    var parts: std.ArrayList(Text) = .empty;
    var lines = std.mem.splitScalar(u8, std.mem.trimEnd(u8, body, "\n"), '\n');
    while (lines.next()) |line| try parts.append(a, line);
    return parts.items;
}

pub fn rewrite(a: Allocator, p: ast.Program, im: Image, plan: Plan) !?Text {
    if (!@import("word_loop_layout.zig").privateProgram(p) or p.zeropage_options.abi.functions.len != 0 or p.zeropage_options.stack != null) return null;
    const lines = im.lines;
    var targets = std.StringHashMap(usize).init(a);
    for (lines, 0..) |line, i| if (layout.label(line)) |name| {
        const e = try targets.getOrPut(name);
        if (e.found_existing) return null;
        e.value_ptr.* = i;
    };
    const owner = plan.owner;
    const callee = p.findFunction(owner) orelse return null;
    if (callee.params.len != 5) return null;
    const caller = for (p.functions) |f| {
        if (f.body.len != 3 or f.body[2] != .for_stmt or f.params.len != 2) continue;
        const body = f.body[2].for_stmt.body;
        if (body.len == 1 and body[0] == .call and same(body[0].call.target, owner)) break f;
    } else return null;
    const loop = caller.body[2].for_stmt;
    if (loop.source != .range or loop.source.range != .int or loop.source.range.int < 2 or loop.source.range.int > 255) return null;
    const start = targets.get(caller.name) orelse return null;
    const entry = targets.get(owner) orelse return null;
    const cursor = try fmt(a, "{s}_{s}", .{ caller.name, caller.params[1].name });
    const cursor_pc = object(im, cursor, caller.name, 1) orelse return null;
    const scheduled = try fmt(a, "zeropage_scheduled_call_{s}_{d}", .{ caller.name, loop.id });
    const tail = targets.get(scheduled) orelse return null;
    const call = try fmt(a, "    jsr {s}", .{owner});
    if (unique(lines, call) != tail + 1 or tail + 8 >= lines.len or start + 47 >= lines.len) return null;
    const marker = try fmt(a, "; loop call scheduling owner={s} callee={s} bytes=7", .{ caller.name, owner });
    const packet = (unique(lines, marker) orelse return null) + 1;
    if (packet != start + 30 or packet + 18 >= lines.len) return null;
    const ptr = packet + 6;
    const cell = ptr + @as(usize, if (caller.params[0].ty == .pointer) 6 else 1);
    const staged = targets.get("zeropage_forward_staged") orelse return null;
    if (staged + 6 >= lines.len) return null;
    const index = try fmt(a, "{s}_for_{d}_index", .{ caller.name, loop.id });
    const outer = try fmt(a, "for_{d}_top", .{loop.id});
    const exit = try fmt(a, "for_{d}_done", .{loop.id});
    // Rebind the exact nonempty loop preheader and surviving transfers.
    if (!same(lines[start + 7], "    ldx #216") or !same(lines[start + 13], try fmt(a, "    lda {s}", .{cursor})) or
        !same(lines[start + 15], "    lda #0") or !same(lines[start + 16], try fmt(a, "    sta {s}", .{index})) or
        targets.get(outer) != start + 19 or !same(lines[start + 20], try fmt(a, "    lda {s}", .{index})) or
        !same(lines[start + 21], try fmt(a, "    cmp #{d}", .{loop.source.range.int})) or
        !same(lines[start + 22], try fmt(a, "    bcs {s}", .{exit})) or
        !same(lines[cell + 4], lines[start + 13]) or !same(lines[cell + 6], try fmt(a, "    jmp {s}", .{scheduled})) or
        !same(lines[tail + 4], try fmt(a, "    inc {s}", .{index})) or !same(lines[tail + 5], try fmt(a, "    jmp {s}", .{outer})) or
        targets.get(exit) != tail + 6 or !same(lines[tail + 8], "    rts")) return null;
    for ([_]Text{ "ldx #4", "sta " ++ scratch ++ "0", "stx " ++ scratch ++ "0+1", "ldx #216", "sta " ++ scratch ++ "1", "stx " ++ scratch ++ "1+1" }, 0..) |t, j|
        if (!same(std.mem.trimStart(u8, lines[packet + j], " "), t)) return null;
    if (!same(lines[cell], "    sta " ++ scratch ++ "2") or !same(lines[cell + 2], "    sty " ++ scratch ++ "3") or
        !same(lines[cell + 5], "    sta " ++ scratch ++ "4")) return null;
    // Both retained publications must still use the original A/X
    // producers. The cell load must establish A and N/Z independently
    // of X and cannot observe a changed slot. The scheduler has bounded
    // the pointer variant to the game record by source occupancy.
    for ([_]usize{ 8, 9, 10, 11, 12, 14, 17, 25, 26, 27, 28 }, [_]machine.Op{ .lda, .sta, .stx, .sta, .stx, .sta, .sta, .sta, .tay, .lda, .sta }) |offset, expected| {
        const op = Inst.parse(lines[start + offset]) orelse return null;
        if (op.op != expected) return null;
    }
    if (!same(lines[start + 28], try fmt(a, "    sta {s}_{s}+1", .{ caller.name, loop.item_name orelse return null }))) return null;
    if (!same(lines[start + 8], "    lda #0") or !same(lines[start + 27], "    lda #0")) return null;
    const value = try fmt(a, "{s}_{s}", .{ owner, callee.params[2].name });
    const item = try fmt(a, "{s}_{s}", .{ owner, callee.params[3].name });
    if (!same(lines[cell + 1], try fmt(a, "    sta {s}", .{value})) or !same(lines[cell + 3], try fmt(a, "    sty {s}", .{item}))) return null;
    if (caller.params[0].ty == .pointer) {
        const source = try fmt(a, "{s}_{s}", .{ caller.name, caller.params[0].name });
        const packet_text = try fmt(a, "    ; zeropage_pointer_read source={s} bytes=1\n    lda {s}\n    sta zeropage_ptr_tmp\n    lda {s}+1\n    sta zeropage_ptr_tmp+1\n    lda (zeropage_ptr_tmp),y", .{ source, source, source });
        if (!same(packet_text, try std.mem.join(a, "\n", lines[ptr..cell]))) return null;
    } else {
        const load = Inst.parse(lines[ptr]) orelse return null;
        if (load.op != .lda or load.operand != .indexed or load.operand.indexed.register != machine.y or load.operand.indexed.base.offset != 0) return null;
        _ = object(im, load.operand.indexed.base.name, caller.name, @intCast(loop.source.range.int)) orelse return null;
    }
    const leaf = for (lines[entry..], entry..) |t, i| {
        if (same(t, "    sta " ++ scratch ++ "0")) break i;
        if (std.mem.startsWith(u8, t, "; zeropage_section_end")) return null;
    } else return null;
    var args: [5]u32 = undefined;
    for (&args, 0..) |*addr, j| addr.* = object(im, try fmt(a, scratch ++ "{d}", .{j}), "compiler:scratch", 2) orelse return null;
    // Counted loop certificate for the first visit to the inner header.
    const init = Inst.parse(lines[staged + 4]) orelse return null;
    if (init.op != .sta or init.operand != .direct or !same(lines[staged + 3], "    lda #0")) return null;
    const counter = direct(im, init) orelse return null;
    const top = layout.label(plan.replacement[0 .. std.mem.indexOfScalar(u8, plan.replacement, '\n') orelse return null]) orelse return null;
    const header = targets.get(top) orelse return null;
    if (header + 5 >= lines.len or staged >= header) return null;
    const compare = Inst.parse(lines[header + 2]) orelse return null;
    if (!same(lines[header + 1], try fmt(a, "    lda {s}", .{init.operand.direct.name})) or compare.op != .cmp or
        compare.operand != .immediate or (machine.integer(compare.operand.immediate) orelse 0) == 0 or
        !std.mem.startsWith(u8, lines[header + 3], "    bcc ")) return null;
    // Only the two already validated recurrence bodies may perform
    // indirect writes. Keep the exact raw line identity even after a JMP.
    const indirect = try a.alloc(bool, lines.len);
    @memset(indirect, false);
    const rotated = try @import("rotate_publication.zig").emitBody(a, plan, .screen) orelse return null;
    for ([_]Text{ rotated, plan.replacement }) |body| {
        const region = try splitBody(a, body);
        const begin = unique(lines, region[0]) orelse return null;
        if (begin + region.len > lines.len) return null;
        for (region, begin..) |raw, i| {
            if (!same(raw, lines[i])) return null;
            indirect[i] = true;
        }
    }
    // The original argument scheduler has already checked the complete
    // caller. Slot insertion split it in two. Recheck both entry ranges,
    // including any alias that would bypass the preheader or the reset.
    if (start >= cell or cell + 6 >= tail or entry >= leaf or leaf >= staged) return null;
    for (lines, 0..) |raw, i| {
        const op = Inst.parse(raw) orelse continue;
        if (op.op != .jmp and op.op != .jsr and !layout.conditional(op.op)) continue;
        if (same(raw, "    jsr $ffe4")) continue;
        const dst = direct(im, op) orelse return null;
        if (dst >= im.pc[start] and dst < im.pc[cell + 7]) {
            if (dst == im.pc[start] and op.op == .jsr) continue;
            if (dst == im.pc[start + 19] and i == tail + 5) continue;
            return null;
        }
        if (dst >= im.pc[tail] and dst < im.pc[tail + 9]) {
            if (i == cell + 6 or i == start + 22) continue;
            return null;
        }
        if (dst == im.pc[entry] and i != tail + 1) return null;
        if (dst > im.pc[entry] and dst <= im.pc[leaf] and (i < entry or i >= leaf)) return null;
        if (dst == im.pc[staged + 4]) return null;
    }
    const flow = Flow{
        .a = a,
        .indirect = indirect,
        .im = im,
        .targets = targets,
        .bytes = .{ args[0], args[0] + 1, args[1], args[2] },
        .invariant = .{ args[1] + 1, args[4], cursor_pc },
        .removed = leaf,
        .first = header + 3,
        .counter = counter,
        .reset = staged + 4,
    };
    const result = try flow.run(entry, Flow.dirty | machine.a | machine.x | machine.nz | Flow.unknown, 0) orelse return null;
    if (result & ~Flow.unknown != 0) return null;
    const edits = try a.dupe(Text, lines);
    edits[start + 12] = try fmt(a, "{s}\n{s}", .{ lines[start + 12], lines[packet + 5] });
    edits[start + 14] = try fmt(a, "{s}\n{s}", .{ lines[start + 14], lines[cell + 5] });
    for (packet..packet + 6) |i| edits[i] = "";
    for ([_]usize{ cell, cell + 4, cell + 5, leaf }) |i| edits[i] = "";
    var kept: usize = 0;
    for (edits, lines) |edit, line| {
        if (edit.len == 0 and line.len != 0) continue;
        edits[kept] = edit;
        kept += 1;
    }
    return try std.mem.join(a, "\n", edits[0..kept]);
}
