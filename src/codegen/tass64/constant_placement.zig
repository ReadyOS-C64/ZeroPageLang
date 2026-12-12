// Reuse inaccessible padding without shifting the instructions or writable
// objects around it. Only whole, final, read-only sections can leave the tail.
const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const physical = @import("leaf_region_layout.zig");
const ranges = @import("byte_ranges.zig");
const loops = @import("loop_invariants.zig");
const regions = @import("regional_control.zig");
const Allocator = std.mem.Allocator;
const Text = []const u8;

fn trim(s: Text) Text {
    return std.mem.trim(u8, s, " \t\r");
}
fn same(a: Text, b: Text) bool {
    return std.mem.eql(u8, a, b);
}
fn starts(a: Text, b: Text) bool {
    return std.mem.startsWith(u8, a, b);
}
fn fill(t: Text) ?u32 {
    if (!starts(t, ".fill ") or !std.mem.endsWith(u8, t, ",0")) return null;
    return std.fmt.parseInt(u32, t[6 .. t.len - 2], 10) catch null;
}

pub const Image = struct {
    lines: []const Text,
    model: storage.Model,
    bounds: physical.Bounds,
    pc: []u32,
    labels: std.StringHashMap(u32),
    index_bytes: u32,

    // The general bounds deliberately overestimate absolute and zero-page
    // widths. Page cost needs the exact address. Accept only the compiler's
    // resident RAM subset, including its conditional clear-loop alignment.
    pub fn scan(a: Allocator, p: ast.Program, assembly: Text, index_bytes: u32) !?Image {
        var lines: std.ArrayList(Text) = .empty;
        var it = std.mem.splitScalar(u8, assembly, '\n');
        while (it.next()) |line| try lines.append(a, line);
        var model = storage.Model.init(a);
        try model.collect(assembly);
        if (!try regions.globalControls(a, lines.items, model)) return null;
        const bounds = try physical.collect(a, lines.items, model) orelse return null;
        var result = Image{ .lines = lines.items, .model = model, .bounds = bounds, .pc = try a.alloc(u32, lines.items.len + 1), .labels = .init(a), .index_bytes = index_bytes };
        var at: u32 = 0;
        var executing = false;
        var carrier = false;
        var skip: usize = 0;
        var depth: usize = 0;
        for (lines.items, 0..) |line, i| {
            const t = trim(line);
            if (at >= 0x8000) return null;
            result.pc[i] = at;
            if (starts(t, "; zeropage_") and !starts(t, "; zeropage_section_") and
                !same(t, "; zeropage_zero_page_runtime_anchor") and !starts(t, "; zeropage_selector_word_add ") and
                !@import("cfg_dead_values.zig").sourceNoteKnown(t)) return null;
            if (t.len == 0 or t[0] == ';') continue;
            if (starts(t, ".if ")) {
                if (!same(t, ".if (* & $ff) > $f0")) return null;
                depth += 1;
                if (skip == 0 and at & 255 <= 240) skip = depth;
                continue;
            }
            if (same(t, ".endif")) {
                if (depth == 0) return null;
                if (depth == skip) skip = 0;
                depth -= 1;
                continue;
            }
            if (depth != 0) {
                if (same(t, "jmp clearScreenLoop")) {
                    if (skip == 0) at += 3;
                } else if (same(t, ".fill (($100 - (* & $ff)) & $ff),0")) {
                    if (skip == 0) at = std.mem.alignForward(u32, at, 256);
                } else return null;
                continue;
            }
            if (starts(t, "* = ")) {
                if (executing) return null;
                const origin = machine.integer(t[4..]) orelse return null;
                if (origin < at or origin < p.zeropage_options.image.load_addr) return null;
                at = origin;
            } else if (layout.label(t)) |name| {
                try result.labels.put(name, at);
            } else if (std.mem.indexOf(u8, t, " = ")) |eq| {
                if (executing or !starts(t, "zeropage_")) return null;
                if (same(t, "zeropage_kernal_ptr = zeropage_string_src_ptr")) continue;
                const v = machine.integer(t[eq + 3 ..]) orelse return null;
                if (v > 254) return null;
                if (same(t[0..eq], "zeropage_ptr_tmp")) {
                    if (carrier or v != 251) return null;
                    carrier = true;
                }
            } else if (fill(t)) |n| {
                if (n > 32767) return null;
                at += n;
            } else if (storage.dataBytes(t)) |n| {
                at += n;
            } else if (!executing and (same(t, ".word basic_next") or starts(t, ".text "))) {
                at += physical.dataWidth(t) orelse return null;
            } else {
                executing = true;
                const inst = machine.Instruction.parse(t) orelse return null;
                if (!carrier and layout.tokenPresent(t, "zeropage_ptr_tmp")) return null;
                at += result.width(inst, t) orelse return null;
            }
        }
        result.pc[lines.items.len] = at;
        if (depth != 0 or at >= 0x8000) return null;
        for (lines.items, 0..) |line, i| {
            const op = machine.Instruction.parse(trim(line)) orelse continue;
            if (!layout.conditional(op.op) and op.op != .jmp and op.op != .jsr) continue;
            if (op.operand == .address and op.op == .jsr and op.operand.address >= 0xe000) continue;
            if (op.operand != .direct or op.operand.direct.offset != 0) return null;
            const dest = result.labels.get(op.operand.direct.name) orelse return null;
            if (layout.conditional(op.op)) {
                const delta = @as(i64, dest) - result.pc[i] - 2;
                if (delta < -128 or delta > 127) return null;
            }
        }
        return result;
    }

    fn width(self: Image, inst: machine.Instruction, t: Text) ?u32 {
        if (layout.conditional(inst.op)) return 2;
        if (inst.op == .jsr or inst.op == .jmp) return 3;
        if (inst.op == .rti or inst.op == .brk or inst.op == .txs) return null;
        switch (inst.operand) {
            .none => return if (same(t, @tagName(inst.op))) 1 else null,
            .immediate => |v| {
                if ((machine.integer(v) orelse 256) <= 255) return 2;
                if (v.len < 2 or (v[0] != '<' and v[0] != '>')) return null;
                const arg = machine.parseOperand(v[1..]);
                if (arg != .direct or self.model.resolve(arg.direct, 1) == null) return null;
                return 2;
            },
            .address => |at| return if (at < 256 and std.mem.indexOf(u8, t, "@w ") == null) 2 else 3,
            .direct => |ref| {
                if (same(ref.name, "zeropage_ptr_tmp") and (ref.offset == 0 or ref.offset == 1) and std.mem.indexOf(u8, t, "@w") == null) return 2;
                if (self.model.resolve(ref, 1) == null and !(ref.offset == 0 and self.bounds.runtime_data_labels.contains(ref.name))) return null;
                return 3;
            },
            .indexed => |ref| return if (self.model.indexedReadIsRam(ref.base)) 3 else null,
            .indirect => |s| return if (same(s, "(zeropage_ptr_tmp),y")) 2 else null,
            .unknown => return if (@import("absolute_index_bounds.zig").parse(t) != null) 3 else null,
        }
    }
};

const Span = physical.Span;
const Group = struct { first: usize, end: usize, frame: usize, len: u32, location: ?usize = null, base: u32 = 0 };
const Gap = struct { raw: usize, end: usize, bytes: u32, used: u32 = 0 };
const Access = struct { raw: usize, frame: usize, offset: i32, hi: u8 };
const Reader = struct { first: usize, analysis: ranges.Analysis, graph: layout.Analysis };

// Use the normal per-function dataflow solver. A callee summary can
// preserve an index across calls, but an unknown write kills the fact.
// Bind the proved range to one actual object, including a biased base.
fn readers(a: Allocator, p: ast.Program, image: Image, fs: []const loops.Function, groups: []const Group, copies: []const usize) !?[]Access {
    var graphs: std.ArrayList(ranges.Function) = .empty;
    for (fs) |f| {
        const graph = try layout.parseForSize(a, try std.mem.join(a, "\n", image.lines[f.first - 1 .. f.end + 1]));
        if (graph.complete) try graphs.append(a, .{ .name = f.name, .graph = graph });
    }
    var cached: std.ArrayList(Reader) = .empty;
    var accesses: std.ArrayList(Access) = .empty;
    for (image.lines, 0..) |raw, i| {
        const t = trim(raw);
        const op = machine.Instruction.parse(t) orelse continue;
        if (op.operand != .indexed) continue;
        if (std.mem.indexOfScalar(usize, copies, i) != null) continue;
        const operand = op.operand.indexed;
        const base = image.model.labels.get(operand.base.name) orelse return null;
        const group = for (groups) |g| {
            if (base.frame == g.frame) break g;
        } else continue;
        if (op.effects().memory != .read or (op.op != .lda and op.op != .ldx and op.op != .ldy)) return null;
        const f = for (fs) |f| {
            if (i >= f.first and i < f.end) break f;
        } else return null;
        const reader = for (cached.items) |r| {
            if (r.first == f.first - 1) break r;
        } else blk: {
            const graph = for (graphs.items) |g| {
                if (same(g.name, f.name)) break g.graph;
            } else return null;
            if (!@import("pointer_add_forwarding.zig").regionControls(p, graph, image.lines, f.first - 1, f.end, null, f.name)) return null;
            const analysis = try ranges.analyze(a, image.model, image.bounds, graphs.items, graph) orelse return null;
            const item = Reader{ .first = f.first - 1, .graph = graph, .analysis = analysis };
            try cached.append(a, item);
            break :blk item;
        };
        const ni = for (reader.graph.nodes.items, 0..) |node, n| {
            if (node.index + reader.first == i) break n;
        } else return null;
        const regs = reader.analysis.before[ni] orelse return null;
        const bound = regs[if (operand.register == machine.x) @as(usize, 1) else 2];
        const off = @as(i64, base.offset) + operand.base.offset;
        if (off + bound.lo < base.offset or off + bound.hi >= group.len) return null;
        const width: u32 = @intCast(off + bound.hi + 1 - base.offset);
        _ = image.model.resolveObject(.{ .name = operand.base.name }, width) orelse return null;
        try accesses.append(a, .{ .raw = i, .frame = base.frame, .offset = @intCast(off), .hi = bound.hi });
    }
    return accesses.items;
}

fn overlaps(span: Span, first: i64, end: i64) bool {
    return first < 0 or end > 65536 or (first < span.end and span.first < end);
}

// An unrelated index can run past its own object. Do not assume a type
// bound. Check its full unsigned reach, including writes into old padding.
// Bounded source pointers also keep the whole original frame enclosure.
fn private(image: Image, span: Span, accesses: []const Access) bool {
    if (span.first < 0x200 or span.end >= 0x8000) return false;
    for (image.lines, 0..) |line, i| {
        const t = trim(line);
        const op = machine.Instruction.parse(t) orelse continue;
        if (op.op == .jmp or op.op == .jsr or layout.conditional(op.op)) continue;
        switch (op.operand) {
            .immediate => |value| {
                if (value.len < 2 or (value[0] != '<' and value[0] != '>')) continue;
                const ref = machine.parseOperand(value[1..]);
                if (ref != .direct) return false;
                const loc = image.model.resolve(ref.direct, 1) orelse return false;
                const source = image.bounds.frames[loc.frame] orelse return false;
                if (overlaps(span, source.first -| 255, @as(i64, source.end) + image.index_bytes)) return false;
            },
            .address => |v| if (overlaps(span, v, @as(i64, v) + 1)) return false,
            .unknown => {
                const idx = @import("absolute_index_bounds.zig").parse(t) orelse return false;
                if (overlaps(span, idx.address, @as(i64, idx.address) + 256)) return false;
            },
            .indexed, .direct => {
                const indexed = op.operand == .indexed;
                if (indexed) {
                    for (accesses) |access| {
                        if (access.raw == i) break;
                    } else {
                        const ref = op.operand.indexed.base;
                        const addr = image.labels.get(ref.name) orelse return false;
                        const base = @as(i64, addr) + ref.offset;
                        if (overlaps(span, base, base + 256)) return false;
                    }
                } else {
                    const ref = op.operand.direct;
                    if (same(ref.name, "zeropage_ptr_tmp")) continue;
                    const addr = image.labels.get(ref.name) orelse return false;
                    const base = @as(i64, addr) + ref.offset;
                    if (overlaps(span, base, base + 1)) return false;
                }
            },
            else => {},
        }
    }
    return true;
}

pub fn unobserved(image: Image, start: u32, end: u32) bool {
    return start < end and private(image, .{ .first = start, .end = end }, &.{});
}

fn pageSafe(base: u32, group: Group, accesses: []const Access) bool {
    var seen = false;
    for (accesses) |access| {
        if (access.frame != group.frame) continue;
        seen = true;
        const actual = @as(i64, base) + access.offset;
        if (actual < 0x200 or (actual & 255) + access.hi > 255) return false;
    }
    return seen;
}

fn tail(a: Allocator, image: Image) !?[]Group {
    const lines = image.lines;
    var end = lines.len;
    while (end > 0 and (trim(lines[end - 1]).len == 0 or starts(trim(lines[end - 1]), ";"))) {
        if (starts(trim(lines[end - 1]), "; zeropage_section_end ")) break;
        end -= 1;
    }
    var groups: std.ArrayList(Group) = .empty;
    while (end >= 4) {
        const marker = trim(lines[end - 1]);
        const owner: Text = if (same(marker, "; zeropage_section_end owner=compiler kind=rodata")) "compiler" else if (same(marker, "; zeropage_section_end owner=module:main kind=rodata")) "module:main" else break;
        const begin = try std.fmt.allocPrint(a, "; zeropage_section_begin owner={s} kind=rodata lifetime=static address=near", .{owner});
        var first = end - 2;
        while (first > 0 and !same(trim(lines[first]), begin)) : (first -= 1) {
            const t = trim(lines[first]);
            if (layout.label(t)) |name| {
                if (!starts(name, if (same(owner, "compiler")) "zeropage_lookup_" else "zeropage_arr_")) return null;
            } else if (!starts(t, ".byte ") or storage.dataBytes(t) == null) return null;
        }
        if (first == 0 or first + 3 >= end) return null;
        const label = layout.label(trim(lines[first + 1])) orelse return null;
        const loc = image.model.labels.get(label) orelse return null;
        const frame = image.model.frames.items[loc.frame];
        if (!frame.valid or !frame.ordinary_ram or loc.offset != 0 or frame.bytes == 0 or frame.bytes != image.pc[end] - image.pc[first]) return null;
        try groups.append(a, .{ .first = first, .end = end, .frame = loc.frame, .len = frame.bytes });
        end = first;
    }
    return if (groups.items.len > 0) groups.items else null;
}

// Only unlabelled zero fill between a terminating RTS and its own static
// frame qualifies. Global control validation excludes computed and interior
// entries. No control transfer is redirected by moving the section.
fn gaps(a: Allocator, image: Image, fs: []const loops.Function) ![]Gap {
    var result: std.ArrayList(Gap) = .empty;
    for (fs) |f| {
        var prev = f.end;
        while (prev > f.first and trim(image.lines[prev - 1]).len == 0) prev -= 1;
        if (prev <= f.first or !same(trim(image.lines[prev - 1]), "rts")) continue;
        var i = f.end + 1;
        var first_fill: ?usize = null;
        var total: u32 = 0;
        while (i < image.lines.len) : (i += 1) {
            const t = trim(image.lines[i]);
            if (t.len == 0 or (t[0] == ';' and !starts(t, "; zeropage_"))) continue;
            if (fill(t)) |n| {
                if (first_fill == null) first_fill = i;
                total += n;
                continue;
            }
            break;
        }
        const start = first_fill orelse continue;
        if (i >= image.lines.len or !same(storage.sectionOwner(trim(image.lines[i]), "static_frame") orelse continue, f.name)) continue;
        if (total == 0 or total != image.pc[i] - image.pc[start]) continue;
        try result.append(a, .{ .raw = start, .bytes = total, .end = i });
    }
    return result.items;
}

fn transform(a: Allocator, p: ast.Program, image: Image) !?Text {
    const groups = try tail(a, image) orelse return null;
    const fs = try loops.collectFunctions(a, image.lines);
    const available = try gaps(a, image, fs.items);
    if (available.len == 0) return null;
    const accesses = try readers(a, p, image, fs.items, groups, &.{}) orelse return null;
    // Only assessed indexed loads may name a tail object. Even a negative
    // addend that points outside the old span will move with its symbol.
    for (image.lines, 0..) |raw, i| {
        const t = trim(raw);
        if (t.len == 0 or t[0] == ';' or layout.label(t) != null) continue;
        for (accesses) |access| {
            if (access.raw == i) break;
        } else {
            for (groups) |g| {
                for (image.lines[g.first + 1 .. g.end - 1]) |line| {
                    const name = layout.label(trim(line)) orelse continue;
                    if (layout.tokenPresent(t, name)) return null;
                }
            }
        }
    }
    const old = Span{ .first = image.pc[groups[groups.len - 1].first], .end = image.pc[groups[0].end] };
    if (!private(image, old, accesses)) return null;
    var saved: u32 = 0;
    var cut = image.lines.len;
    // Pack right to left. The next real label closes each section in the
    // map, so any leftover fill must stay before the relocated objects.
    for (groups) |*group| {
        for (available, 0..) |*gap, j| {
            if (gap.bytes - gap.used < group.len or gap.end > group.first) continue;
            const end = image.pc[gap.end] - gap.used;
            const base = end - group.len;
            if (!pageSafe(base, group.*, accesses) or !private(image, .{ .first = base, .end = end }, accesses)) continue;
            group.location = j;
            gap.used += group.len;
            group.base = base;
            cut = group.first;
            saved += group.len;
            break;
        } else break;
    }
    if (saved == 0) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    const w = &out.writer;
    var i: usize = 0;
    while (i < image.lines.len) {
        if (i == cut) {
            try w.print("; placed immutable tables bytes={d} extent=tail\n", .{saved});
            i = groups[0].end;
            continue;
        }
        for (available, 0..) |gap, index| {
            if (i != gap.raw or gap.used == 0) continue;
            for (image.lines[gap.raw..gap.end]) |line| {
                if (fill(trim(line)) == null) try w.print("{s}\n", .{line});
            }
            if (gap.bytes > gap.used) try w.print("    .fill {d},0\n", .{gap.bytes - gap.used});
            var n = groups.len;
            while (n > 0) {
                n -= 1;
                const group = groups[n];
                if (group.location != index) continue;
                for (image.lines[group.first..group.end]) |line| try w.print("{s}\n", .{line});
            }
            i = gap.end;
            break;
        } else {
            try w.writeAll(image.lines[i]);
            i += 1;
            if (i < image.lines.len) try w.writeByte('\n');
        }
    }
    const final = try Image.scan(a, p, out.written(), image.index_bytes) orelse return null;
    if (final.labels.count() != image.labels.count() or final.pc[final.lines.len] + saved != image.pc[image.lines.len]) return null;
    var entries = image.labels.iterator();
    while (entries.next()) |e| {
        const addr = e.value_ptr.*;
        var expected = addr;
        for (groups) |group| {
            if (group.location == null) continue;
            if (addr >= image.pc[group.first] and addr < image.pc[group.end]) expected = group.base + (addr - image.pc[group.first]);
        }
        if (final.labels.get(e.key_ptr.*) != expected) return null;
    }
    return out.written();
}

pub fn rewrite(allocator: Allocator, p: ast.Program, assembly: Text) !?[]u8 {
    return rewriteWithRotation(allocator, p, assembly, null);
}

pub fn rewriteWithRotation(allocator: Allocator, p: ast.Program, assembly: Text, rotation: ?@import("rotated_loop.zig").Plan) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; fixed-extent regional control ") == null or
        std.mem.indexOf(u8, assembly, "; placed immutable tables ") != null or
        (std.mem.indexOf(u8, assembly, "zeropage_lookup_") == null and std.mem.indexOf(u8, assembly, "zeropage_arr_") == null)) return null;
    const options = p.zeropage_options;
    if (p.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or options.zero_page.declared or options.image.load_addr < 0x0801 or options.stack != null or options.abi.functions.len != 0 or options.abi.default_frame != .static) return null;
    for (p.functions) |f| if (f.exported and !same(f.name, "main")) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const index_bytes = try @import("placement_domains.zig").boundedLeafIndexBytes(a, p, .{ .start = options.image.load_addr, .end = 0x8000 }) orelse return null;
    const image = try Image.scan(a, p, assembly, index_bytes) orelse return null;
    const result = try transform(a, p, image) orelse return null;
    const startup = try @import("startup_placement.zig").rewrite(a, p, result, index_bytes);
    if (startup) |placed| {
        if (rotation) |r| {
            if (try r.apply(a, p, placed, index_bytes)) |edited| {
                const packed_display = try @import("display_placement.zig").indirect(a, p, edited, index_bytes);
                const display_text = packed_display orelse return try allocator.dupe(u8, edited);
                const published = try @import("rotate_publication.zig").rewrite(a, p, display_text, index_bytes, r);
                const final = published orelse return try allocator.dupe(u8, display_text);
                const calls = try @import("display_calls.zig").rewrite(a, p, final, index_bytes, r.owner);
                const scheduled = calls orelse return try allocator.dupe(u8, final);
                const compact = try @import("display_slots.zig").rewrite(a, p, scheduled, index_bytes, r.owner);
                const packed_text = compact orelse return try allocator.dupe(u8, scheduled);
                const screen = try @import("screen_page.zig").rewrite(a, p, packed_text, index_bytes, r);
                const proven = screen orelse return try allocator.dupe(u8, packed_text);
                const pruned = try @import("private_placement.zig").rewrite(a, p, scheduled, proven, index_bytes, r);
                return try allocator.dupe(u8, pruned orelse proven);
            }
        }
    }
    return try allocator.dupe(u8, startup orelse result);
}

test "constant placement checks the biased base on both sides of a page" {
    const g = Group{ .first = 1, .end = 5, .frame = 2, .len = 8 };
    const uses = [_]Access{.{ .raw = 10, .frame = 2, .offset = -1, .hi = 8 }};
    try std.testing.expect(pageSafe(0x17f8, g, &uses));
    try std.testing.expect(!pageSafe(0x17f9, g, &uses));
    try std.testing.expect(!pageSafe(0x1800, g, &uses));
    try std.testing.expect(pageSafe(0x1801, g, &uses));
    try std.testing.expect(!pageSafe(0x1801, g, &.{}));
}

// Reuse the source-independent native index proof for every relocated
// table and for reads of caller-owned value copies. Exact X copy loops
// are handled separately, since their destination is writable.
pub fn checkedReads(a: Allocator, p: ast.Program, image: Image, fs: []const loops.Function) !?[]const usize {
    var groups: std.ArrayList(Group) = .empty;
    var checked: std.ArrayList(usize) = .empty;
    for (image.lines, 0..) |line, i| {
        const inst = machine.Instruction.parse(trim(line)) orelse continue;
        if (inst.operand != .indexed) continue;
        const ref = inst.operand.indexed.base;
        if (@import("startup_placement.zig").copyWidth(image, i)) |width| {
            _ = image.model.resolveObject(ref, width) orelse return null;
            try checked.append(a, i);
            continue;
        }
        if (inst.effects().memory != .read) return null;
        const loc = image.model.labels.get(ref.name) orelse return null;
        const f = image.model.frames.items[loc.frame];
        // These compiler tables have nonlocal entries. Check the entire
        // 256-byte reach independently of register values instead.
        if (starts(f.owner, "compiler:selector_add_") or starts(f.owner, "compiler:loop_step_")) continue;
        for (groups.items) |g| {
            if (g.frame == loc.frame) break;
        } else try groups.append(a, .{ .frame = loc.frame, .first = 0, .end = 0, .len = f.bytes });
    }
    const accesses = try readers(a, p, image, fs, groups.items, checked.items) orelse return null;
    for (accesses) |access| try checked.append(a, access.raw);
    return checked.items;
}
