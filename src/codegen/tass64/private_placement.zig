// Late reachability and layout for the closed, rotated display pipeline.
// Separate a private predicate's dead instructions from its live frame.
// Move only intact groups. Calls, split sections and data stay symbolic.
const std = @import("std");
const ast = @import("../../ast.zig");
const placement = @import("constant_placement.zig");
const layout = @import("branch_layout.zig");
const machine = @import("instruction.zig");
const storage = @import("storage_model.zig");
const loops = @import("loop_invariants.zig");
const Image = placement.Image;
const Plan = @import("rotated_loop.zig").Plan;
const Allocator = std.mem.Allocator;
const Text = []const u8;
const fmt = std.fmt.allocPrint;

fn same(x: Text, y: Text) bool {
    return std.mem.eql(u8, x, y);
}

const Span = struct {
    first: usize,
    end: usize,
    fn contains(s: Span, im: Image, pc: u32) bool {
        return pc >= im.pc[s.first] and pc < im.pc[s.end];
    }
    fn size(s: Span, im: Image) u32 {
        return im.pc[s.end] - im.pc[s.first];
    }
};

// A closure boundary must not admit sequential execution through data,
// padding or the first instruction of a newly adjacent group.
fn terminated(im: Image, first: usize, end: usize) bool {
    var i = end;
    while (i > first) {
        i -= 1;
        const ins = machine.Instruction.parse(im.lines[i]) orelse continue;
        return ins.op == .rts or ins.op == .jmp;
    }
    return false;
}

fn isolated(im: Image, span: Span) bool {
    if (!terminated(im, 0, span.first)) return false;
    for (im.lines, 0..) |line, i| {
        if (i >= span.first and i < span.end) continue;
        const ins = machine.Instruction.parse(line) orelse continue;
        if (ins.op != .jmp and ins.op != .jsr and !layout.conditional(ins.op)) continue;
        if (ins.operand != .direct) continue; // only GETIN passes the address audit
        const target = im.labels.get(ins.operand.direct.name) orelse return false;
        if (span.contains(im, target)) return false;
    }
    return true;
}

const Predicate = struct { name: Text, steps: Text, limit: u32 };
fn predicate(a: Allocator, p: ast.Program, plan: Plan) !?Predicate {
    const owner = p.findFunction(plan.owner) orelse return null;
    for (owner.body) |s| {
        if (s != .for_stmt) continue;
        const loop = s.for_stmt;
        if (loop.source != .range or loop.source.range != .int or loop.body.len != 2 or
            loop.body[0] != .var_decl or loop.body[0].var_decl.init != .call or
            loop.body[1] != .if_stmt or loop.body[1].if_stmt.condition != .call) continue;
        const suffix = try fmt(a, "{s}_{s}_{d}_", .{ owner.name, loop.body[0].var_decl.init.call.target, loop.id });
        if (!same(plan.prefix, try fmt(a, "zeropage_loop_inline_{s}", .{suffix}))) continue;
        const f = p.findFunction(loop.body[1].if_stmt.condition.call.target) orelse return null;
        const n = loop.source.range.int;
        if (@import("reachability.zig").rootReason(p, f) != null or n < 4 or n > 9) return null;
        return .{ .name = f.name, .steps = try fmt(a, "zeropage_loop_step_{s}steps", .{suffix}), .limit = @intCast(n) };
    }
    return null;
}

fn find(im: Image, start: usize, prefix: Text) ?usize {
    for (im.lines[start..], start..) |line, i| if (std.mem.startsWith(u8, line, prefix)) return i;
    return null;
}

// A 256-byte window after either table can include relocated code.
// Recheck the CMP guard on the selector, both certified recurrence
// bodies and the absence of entries into the obsolete out-of-line copy.
fn tableReads(a: Allocator, im: Image, text: Text, plan: Plan, pred: Predicate) !?[]const usize {
    const body = try @import("rotate_publication.zig").emitBody(a, plan, .screen) orelse return null;
    const load = try fmt(a, "    lda @w {s},y\n", .{pred.steps});
    for ([_]Text{ body, plan.replacement }) |region| {
        if (std.mem.count(u8, text, region) != 1 or std.mem.count(u8, region, load) != 1) return null;
    }
    // Reject any new incoming edge that could bypass CMP/BCC at
    // the capture or CPY/BCC on the rotated backedge. Only the
    // two validated absolute jumps may enter the binary seed.
    const rotate = im.labels.get(try fmt(a, "{s}rotate", .{plan.prefix})) orelse return null;
    const binary = im.labels.get(try fmt(a, "{s}binary", .{plan.prefix})) orelse return null;
    const top = layout.label(plan.replacement[0 .. std.mem.indexOfScalar(u8, plan.replacement, '\n') orelse return null]) orelse return null;
    const last = std.mem.lastIndexOfScalar(u8, plan.replacement, '\n') orelse return null;
    const done = layout.label(plan.replacement[last + 1 ..]) orelse return null;
    const lo = im.labels.get(top) orelse return null;
    const hi = im.labels.get(done) orelse return null;
    var entries: usize = 0;
    for (im.lines, 0..) |line, i| {
        const ins = machine.Instruction.parse(line) orelse continue;
        if (ins.op != .jmp and ins.op != .jsr and !layout.conditional(ins.op)) continue;
        if (ins.operand != .direct) continue;
        const dest = im.labels.get(ins.operand.direct.name) orelse return null;
        const pc = im.pc[i];
        if (dest > lo and dest < hi and (pc < lo or pc >= hi)) return null;
        if (dest < rotate or dest >= rotate + plan.width or (pc >= rotate and pc < rotate + plan.width)) continue;
        if (dest != binary or ins.op != .jmp or pc < lo or pc >= hi) return null;
        entries += 1;
    }
    if (entries != 2) return null;
    const first = find(im, 0, "; zeropage_section_begin owner=compiler:loop_step_") orelse return null;
    const end = find(im, first, "; zeropage_section_end owner=compiler:loop_step_") orelse return null;
    const clone = Span{ .first = first, .end = end };
    if (!isolated(im, clone)) return null;
    var bounded: std.ArrayList(usize) = .empty;
    for (im.lines, 0..) |line, i| {
        const ins = machine.Instruction.parse(line) orelse continue;
        if (ins.op != .lda or ins.operand != .indexed) continue;
        const idx = ins.operand.indexed;
        if (idx.base.offset != 0) continue;
        if (same(idx.base.name, pred.steps)) {
            if (im.model.resolveObject(idx.base, pred.limit) == null) return null;
            if (idx.register != machine.y and !clone.contains(im, im.pc[i])) return null;
        } else if (std.mem.startsWith(u8, idx.base.name, "zeropage_selector_add_")) {
            // No labels or intervening instructions can bypass the guard.
            if (idx.register != machine.x or i < 3 or !same(im.lines[i - 1], "    tax")) return null;
            const skip = machine.Instruction.parse(im.lines[i - 2]) orelse return null;
            const cmp = machine.Instruction.parse(im.lines[i - 3]) orelse return null;
            if (skip.op != .bcs or cmp.op != .cmp or cmp.operand != .immediate) return null;
            const n = machine.integer(cmp.operand.immediate) orelse return null;
            if (n == 0 or n > 255 or im.model.resolveObject(idx.base, n) == null) return null;
        } else continue;
        try bounded.append(a, i);
    }
    if (bounded.items.len != 4 or std.mem.count(u8, text, load) != 2) return null;
    return bounded.items;
}

const Group = struct {
    span: Span,
    allowed: [256]bool = @splat(true),

    // Relative branches must remain internal. The taken cost depends on
    // the page of PC+2, including branches at the last byte of a page.
    fn constrain(g: *Group, im: Image, from: u32, to: u32) void {
        const base = im.pc[g.span.first];
        for (&g.allowed, 0..) |*ok, low| {
            if ((low + (from - base)) >> 8 != (low + (to - base)) >> 8) ok.* = false;
        }
    }
};

// Only these four edges differ between the entry-specialized and
// unspecialized streams. Every other branch retains its cost budget.
const SeedBranches = struct {
    added: Text,
    removed: [3]Text,

    fn dropped(self: SeedBranches, line: Text) bool {
        for (self.removed) |t| if (same(line, t)) return true;
        return false;
    }
};

const Search = struct {
    groups: [8]Group = undefined,
    count: usize = 0,
    order: [8]usize = undefined,
    seed: ?SeedBranches = null,
    failed: [256]bool = @splat(false),

    fn group(self: *Search, im: Image, pc: u32) ?*Group {
        for (self.groups[0..self.count]) |*g| if (g.span.contains(im, pc)) return g;
        return null;
    }

    fn costs(self: *Search, im: Image, dead: Span, before: Image) bool {
        var old: usize = 0;
        for (im.lines, 0..) |line, i| {
            const ins = machine.Instruction.parse(line) orelse continue;
            if (layout.conditional(ins.op)) {
                var free = true;
                if (self.seed == null or !same(self.seed.?.added, line)) {
                    while (old < before.lines.len) : (old += 1) {
                        const prior = machine.Instruction.parse(before.lines[old]) orelse continue;
                        if (!layout.conditional(prior.op)) continue;
                        if (self.seed) |seed| if (seed.dropped(before.lines[old])) continue;
                        break;
                    }
                    if (old == before.lines.len or !same(line, before.lines[old])) return false;
                    const dest = before.labels.get(ins.operand.direct.name) orelse return false;
                    free = before.pc[old + 1] >> 8 == dest >> 8;
                    old += 1;
                }
                if (dead.contains(im, im.pc[i])) continue;
                const target = im.labels.get(ins.operand.direct.name) orelse return false;
                const owner = self.group(im, im.pc[i]);
                if (owner != self.group(im, target)) return false;
                if (!free) continue;
                if (owner) |g| {
                    g.constrain(im, im.pc[i + 1], target);
                } else if (im.pc[i + 1] >> 8 != target >> 8) return false;
            } else if (!dead.contains(im, im.pc[i]) and ins.operand == .indexed and ins.op != .sta) {
                const ref = ins.operand.indexed.base;
                const base = im.labels.get(ref.name) orelse return false;
                const g = self.group(im, base) orelse continue;
                if (ref.offset != 0) return false;
                const loc = im.model.resolveObject(ref, 1) orelse return false;
                const bytes = im.model.frames.items[loc.frame].bytes - loc.offset;
                if (bytes == 0 or !g.span.contains(im, base + bytes - 1)) return false;
                g.constrain(im, base, base + bytes - 1);
            }
        }
        for (before.lines[old..]) |line| {
            const prior = machine.Instruction.parse(line) orelse continue;
            if (layout.conditional(prior.op) and (self.seed == null or !self.seed.?.dropped(line))) return false;
        }
        return true;
    }

    // No padding. Every permutation of a subset ends at the same PC,
    // so at most 256 subsets need visiting, in stable source order.
    fn pack(self: *Search, im: Image, pc: u32, used: u8, depth: usize) bool {
        if (depth == self.count) return true;
        if (self.failed[used]) return false;
        for (self.groups[0..self.count], 0..) |*g, i| {
            const bit = @as(u8, 1) << @intCast(i);
            if (used & bit != 0 or !g.allowed[pc & 255]) continue;
            self.order[depth] = i;
            if (self.pack(im, pc + g.span.size(im), used | bit, depth + 1)) return true;
        }
        self.failed[used] = true;
        return false;
    }
};

// Slot insertion splits functions around data and runtime code, so
// their local CFGs are no longer complete. Use the last intact analysis.
// Neither slot insertion nor page carry changes a symbolic indexed
// operation. Require an exact ordered correspondence for all of them.
fn replay(a: Allocator, p: ast.Program, scheduled: Text, im: Image) !?[]const usize {
    const prior = try Image.scan(a, p, scheduled, im.index_bytes) orelse return null;
    const fs = (try loops.collectFunctions(a, prior.lines)).items;
    const checked = try placement.checkedReads(a, p, prior, fs) orelse return null;
    return mapIndexed(a, prior, im, checked);
}

fn mapIndexed(a: Allocator, prior: Image, im: Image, checked: ?[]const usize) !?[]const usize {
    var mapped: std.ArrayList(usize) = .empty;
    var cursor: usize = 0;
    for (prior.lines, 0..) |line, i| {
        const op = machine.Instruction.parse(line) orelse continue;
        if (op.operand != .indexed) continue;
        while (cursor < im.lines.len) : (cursor += 1) {
            const next = machine.Instruction.parse(im.lines[cursor]) orelse continue;
            if (next.operand != .indexed) continue;
            if (!same(line, im.lines[cursor])) return null;
            if (checked == null or std.mem.indexOfScalar(usize, checked.?, i) != null) try mapped.append(a, cursor);
            cursor += 1;
            break;
        } else return null;
    }
    for (im.lines[cursor..]) |line| {
        const op = machine.Instruction.parse(line) orelse continue;
        if (op.operand == .indexed) return null;
    }
    return mapped.items;
}

pub fn rewrite(a: Allocator, p: ast.Program, scheduled: Text, text: Text, index: u32, plan: Plan) !?Text {
    const staged = try optimize(a, p, scheduled, text, index, plan, true) orelse return null;
    const packed_text = try compact(a, p, staged, index, plan) orelse return staged;
    return try specialize(a, p, packed_text, index, plan) orelse packed_text;
}
pub fn optimize(a: Allocator, p: ast.Program, scheduled: Text, text: Text, index: u32, plan: Plan, staging: bool) !?Text {
    if (p.zeropage_module != null or p.zeropage_options.modules != null) return null;
    const pred = try predicate(a, p, plan) orelse return null;
    const proof = try @import("occupancy.zig").prove(a, p) orelse return null;
    const root = try fmt(a, "main_{s}", .{proof.root});
    const im = try Image.scan(a, p, text, index) orelse return null;
    if (!@import("display_slots.zig").privateStack(im)) return null;
    const fs = (try loops.collectFunctions(a, im.lines)).items;
    const f = for (fs) |item| {
        if (same(item.name, pred.name)) break item;
    } else return null;
    const frame = find(im, f.end, "; zeropage_section_begin ") orelse return null;
    if (!same(storage.sectionOwner(im.lines[frame], "static_frame") orelse return null, pred.name)) return null;
    const dead = Span{ .first = f.first - 1, .end = frame };
    if (im.labels.get(pred.name) != im.pc[dead.first] or !isolated(im, dead)) return null;
    const tail = find(im, frame, "; module rodata constants") orelse return null;
    if (im.pc[tail] != im.pc[im.lines.len]) return null;
    const bounded = try tableReads(a, im, text, plan, pred) orelse return null;
    const checked = try replay(a, p, scheduled, im) orelse return null;
    const pruned = try arrange(a, p, im, im, dead, frame, tail, fs, pred, root, checked, bounded, null, null) orelse return null;
    if (!staging) return pruned;
    return try stage(a, p, pruned, index, plan, pred, root) orelse pruned;
}

// The first placement can reorder indexed loads. Bind the second edit to
// the already certified image. Its changes contain no indexed operations.
fn stage(a: Allocator, p: ast.Program, pruned: Text, index: u32, plan: Plan, pred: Predicate, root: Text) !?Text {
    const before = try Image.scan(a, p, pruned, index) orelse return null;
    const text = try @import("display_arguments.zig").rewrite(a, p, before, plan) orelse return null;
    const im = try Image.scan(a, p, text, index) orelse return null;
    const bounded = try tableReads(a, im, text, plan, pred) orelse return null;
    if (before.pc[before.lines.len] != im.pc[im.lines.len] + 22 or im.labels.count() != before.labels.count()) return null;
    const checked = try mapIndexed(a, before, im, null) orelse return null;
    const previous = try mapIndexed(a, im, before, null) orelse return null;
    const old_tables = try tableReads(a, before, pruned, plan, pred) orelse return null;
    if (!@import("display_placement.zig").boundedAddresses(before, im, root, previous, old_tables)) return null;
    const frame = find(im, 0, try fmt(a, "; zeropage_section_begin owner=function:{s} kind=static_frame ", .{pred.name})) orelse return null;
    const tail = find(im, frame, "; module rodata constants") orelse return null;
    const fs = (try loops.collectFunctions(a, im.lines)).items;
    return arrange(a, p, im, before, .{ .first = frame, .end = frame }, frame, tail, fs, pred, root, checked, bounded, null, null);
}

const Tables = struct {
    keep: [2]Span,

    fn bytes(t: Tables, im: Image) u32 {
        return t.keep[0].size(im) + t.keep[1].size(im);
    }
};

// The rotated loop still reads the step table and the decimal fallback
// calls the source function. Only the old native clone and literal padding
// between these two tables and the surrounding functions are disposable.
// This consumes a successfully placed private display image, whose other
// indexed accesses have already passed replay and the address audit.
pub fn compact(a: Allocator, p: ast.Program, text: Text, index: u32, plan: Plan) !?Text {
    if (!@import("word_loop_layout.zig").privateProgram(p)) return null;
    const pred = try predicate(a, p, plan) orelse return null;
    const proof = try @import("occupancy.zig").prove(a, p) orelse return null;
    const root = try fmt(a, "main_{s}", .{proof.root});
    const im = try Image.scan(a, p, text, index) orelse return null;
    const bounded = try tableReads(a, im, text, plan, pred) orelse return null;
    const selector = find(im, 0, "; zeropage_section_begin owner=compiler:selector_add_") orelse return null;
    const code = find(im, 0, "; zeropage_section_begin owner=compiler:loop_step_") orelse return null;
    const end = find(im, code, "; zeropage_section_end owner=compiler:loop_step_") orelse return null;
    const steps = end + 1;
    if (code != selector + 4 or selector < 6 or steps + 6 >= im.lines.len or
        !std.mem.endsWith(u8, im.lines[code], " kind=code lifetime=static address=near") or
        !std.mem.startsWith(u8, im.lines[steps], "; zeropage_section_begin owner=compiler:loop_step_")) return null;
    const tables = Tables{ .keep = .{
        .{ .first = selector, .end = code },
        .{ .first = steps, .end = steps + 4 },
    } };
    const select_name = layout.label(im.lines[selector + 1]) orelse return null;
    if (!same(layout.label(im.lines[steps + 1]) orelse return null, pred.steps)) return null;
    for (tables.keep) |span| {
        const name = layout.label(im.lines[span.first + 1]) orelse return null;
        if (span.size(im) != pred.limit or im.labels.get(name) != im.pc[span.first] or
            !std.mem.endsWith(u8, im.lines[span.end - 1], " kind=rodata") or
            storage.dataBytes(std.mem.trim(u8, im.lines[span.first + 2], " ")) != pred.limit) return null;
    }
    // Derive the removed extent from adjacent numeric zero fills. A
    // marker alone must never license deleting an instruction or label.
    var first = selector;
    while (first >= 2 and std.mem.startsWith(u8, im.lines[first - 2], "; ") and
        !std.mem.startsWith(u8, im.lines[first - 2], "; zeropage_") and
        std.mem.startsWith(u8, im.lines[first - 1], "    .fill ") and
        std.mem.endsWith(u8, im.lines[first - 1], ",0")) first -= 2;
    const frame = steps + 6;
    if (!std.mem.startsWith(u8, im.lines[steps + 4], "; fixed-extent loop word recurrence ") or
        !std.mem.startsWith(u8, im.lines[steps + 5], "    .fill ") or !std.mem.endsWith(u8, im.lines[steps + 5], ",0") or
        storage.sectionOwner(im.lines[frame], "static_frame") == null) return null;
    const dead = Span{ .first = first, .end = frame };
    if (!isolated(im, dead) or dead.size(im) <= tables.bytes(im)) return null;
    var checked: std.ArrayList(usize) = .empty;
    var selectors: usize = 0;
    for (im.lines, 0..) |line, i| {
        const ins = machine.Instruction.parse(line) orelse continue;
        if (ins.operand != .indexed) continue;
        const ref = ins.operand.indexed.base;
        const addr = im.labels.get(ref.name) orelse return null;
        if (dead.contains(im, addr)) {
            if (std.mem.indexOfScalar(usize, bounded, i) == null) return null;
            if (same(ref.name, select_name)) selectors += 1 else if (!same(ref.name, pred.steps)) return null;
        }
        try checked.append(a, i);
    }
    if (selectors != 1) return null;
    const tail = find(im, frame, "; module rodata constants") orelse return null;
    const fs = (try loops.collectFunctions(a, im.lines)).items;
    return arrange(a, p, im, im, dead, frame, tail, fs, pred, root, checked.items, bounded, tables, null);
}

// The input is the successful compacted image. The seed edit deletes
// exactly one bounded table read. No new indexed operations are emitted.
pub fn specialize(a: Allocator, p: ast.Program, text: Text, index: u32, plan: Plan) !?Text {
    const before = try Image.scan(a, p, text, index) orelse return null;
    const pred = try predicate(a, p, plan) orelse return null;
    const proof = try @import("occupancy.zig").prove(a, p) orelse return null;
    const root = try fmt(a, "main_{s}", .{proof.root});
    const candidate = try @import("recurrence_seed.zig").emit(a, p, before, text, plan) orelse return null;
    const im = try Image.scan(a, p, candidate, index) orelse return null;
    if (im.pc[im.lines.len] + 53 != before.pc[before.lines.len]) return null;
    const frame = find(im, 0, try fmt(a, "; zeropage_section_begin owner=function:{s} kind=static_frame ", .{pred.name})) orelse return null;
    const tail = find(im, frame, "; module rodata constants") orelse return null;
    var checked: std.ArrayList(usize) = .empty;
    var bounded: std.ArrayList(usize) = .empty;
    var cursor: usize = 0;
    var steps: usize = 0;
    for (before.lines) |line| {
        const op = machine.Instruction.parse(line) orelse continue;
        if (op.operand != .indexed) continue;
        const name = op.operand.indexed.base.name;
        const step = same(name, pred.steps);
        const table = step or std.mem.startsWith(u8, name, "zeropage_selector_add_");
        if (table and (op.op != .lda or op.operand.indexed.base.offset != 0 or im.labels.get(name) != before.labels.get(name))) return null;
        if (step) {
            steps += 1;
            if (steps == 2) continue;
        }
        while (cursor < im.lines.len) : (cursor += 1) {
            const next = machine.Instruction.parse(im.lines[cursor]) orelse continue;
            if (next.operand != .indexed) continue;
            if (!same(line, im.lines[cursor])) return null;
            try checked.append(a, cursor);
            if (table) try bounded.append(a, cursor);
            cursor += 1;
            break;
        } else return null;
    }
    if (steps != 2 or bounded.items.len != 2) return null;
    for (im.lines[cursor..]) |line| {
        const op = machine.Instruction.parse(line) orelse continue;
        if (op.operand == .indexed) return null;
    }
    const fs = (try loops.collectFunctions(a, im.lines)).items;
    const top = layout.label(std.mem.sliceTo(plan.replacement, '\n')) orelse return null;
    const branches = SeedBranches{
        .added = try fmt(a, "    bcs {s}", .{top}),
        .removed = .{
            try fmt(a, "    bcs {s}decimal", .{plan.prefix}),
            try fmt(a, "    beq {s}seed", .{plan.prefix}),
            try fmt(a, "    bcc {s}publish", .{plan.prefix}),
        },
    };
    return arrange(a, p, im, before, .{ .first = frame, .end = frame }, frame, tail, fs, pred, root, checked.items, bounded.items, null, branches);
}

fn arrange(a: Allocator, p: ast.Program, im: Image, baseline: Image, dead: Span, frame: usize, tail: usize, fs: []const loops.Function, pred: Predicate, root: Text, checked: []const usize, bounded: []const usize, tables: ?Tables, seed: ?SeedBranches) !?Text {
    const index = im.index_bytes;
    var search = Search{ .seed = seed };
    var last: Text = "";
    var start = frame;
    for (fs) |item| {
        if (item.first <= frame or same(last, item.name)) continue;
        if (same(item.name, pred.name) or search.count == search.groups.len or item.end >= tail) return null;
        const line = item.first - 1;
        if (im.labels.get(item.name) != im.pc[line]) return null;
        if (search.count != 0) {
            if (!terminated(im, start, line)) return null;
            search.groups[search.count - 1].span.end = line;
        }
        last = item.name;
        start = line;
        search.groups[search.count] = .{ .span = .{ .first = line, .end = tail } };
        search.count += 1;
    }
    if (search.count == 0 or !terminated(im, start, tail)) return null;
    const removed = dead.size(im) - if (tables) |t| t.bytes(im) else 0;
    const first = search.groups[0].span.first;
    if (!search.costs(im, dead, baseline) or !search.pack(im, im.pc[first] - removed, 0, 0)) return null;
    var lines: std.ArrayList(Text) = .empty;
    try lines.appendSlice(a, im.lines[0..dead.first]);
    if (tables) |t| {
        for (t.keep) |span| try lines.appendSlice(a, im.lines[span.first..span.end]);
    }
    try lines.appendSlice(a, im.lines[frame..first]);
    for (search.order[0..search.count]) |j| {
        const span = search.groups[j].span;
        try lines.appendSlice(a, im.lines[span.first..span.end]);
    }
    try lines.appendSlice(a, im.lines[tail..]);
    const edited = try std.mem.join(a, "\n", lines.items);
    const out = try Image.scan(a, p, edited, index) orelse return null;
    // Verify every old label, including aliases at zero-width boundaries.
    // A new origin, changed encoding width or hidden alignment invalidates
    // the search's page costs even if the overall size still matches.
    var pos: u32 = im.pc[first] - removed;
    var starts: [8]u32 = undefined;
    for (search.order[0..search.count]) |j| {
        starts[j] = pos;
        pos += search.groups[j].span.size(im);
    }
    var labels = im.labels.iterator();
    var kept: usize = 0;
    while (labels.next()) |entry| {
        const pc = entry.value_ptr.*;
        if (dead.contains(im, pc)) continue;
        var expected = if (pc < im.pc[dead.first]) pc else pc - removed;
        for (search.groups[0..search.count], 0..) |*g, j| {
            if (g.span.contains(im, pc)) {
                expected = starts[j] + (pc - im.pc[g.span.first]);
                break;
            }
        }
        if (out.labels.get(entry.key_ptr.*) != expected) return null;
        kept += 1;
    }
    if (tables) |t| {
        // Only these two aliases survive inside the deleted interval.
        // Require every last reachable index on the new base page.
        var addr = im.pc[dead.first];
        for (t.keep) |span| {
            const name = layout.label(im.lines[span.first + 1]) orelse return null;
            const width = span.size(im);
            if (out.labels.get(name) != addr or (addr & 255) + width > 256) return null;
            if (out.model.resolveObject(.{ .name = name }, width) == null) return null;
            addr += width;
            kept += 1;
        }
    }
    if (kept != out.labels.count()) return null;
    if (out.pc[out.lines.len] + removed != im.pc[tail] or !@import("display_placement.zig").boundedAddresses(im, out, root, checked, bounded)) return null;
    return edited;
}
