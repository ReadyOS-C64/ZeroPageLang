const std = @import("std");
const ast = @import("../../ast.zig");
const continuation = @import("word_recurrence_continuations.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const physical = @import("leaf_region_layout.zig");
const selector = @import("selector_word_add.zig");
const finite = @import("finite_loop_control.zig");
const placement = @import("placement_domains.zig");
const flag_flow = @import("flag_flow.zig");
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r\n");
}
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn fill(s: []const u8) ?usize {
    const t = trim(s);
    if (!std.mem.startsWith(u8, t, ".fill ") or !std.mem.endsWith(u8, t, ",0")) return null;
    return std.fmt.parseInt(usize, t[6 .. t.len - 2], 10) catch null;
}
fn section(lines: []const []const u8, owner: []const u8) ?struct { first: usize, end: usize } {
    var first: ?usize = null;
    for (lines, 0..) |line, i| {
        if (storage.sectionOwner(trim(line), "code")) |name| if (same(name, owner)) {
            if (first != null) return null;
            first = i;
        };
        if (first != null and i > first.? and std.mem.startsWith(u8, trim(line), "; zeropage_section_end ")) return .{ .first = first.?, .end = i };
    }
    return null;
}

fn numericAlias(lines: []const []const u8, ref: machine.Symbol, depth: usize) ?i64 {
    if (depth >= 8) return null;
    var value: ?i64 = null;
    for (lines) |line| {
        const text = trim(line);
        const eq = std.mem.indexOf(u8, text, " = ") orelse continue;
        if (!same(text[0..eq], ref.name)) continue;
        if (value != null) return null;
        const rhs = machine.parseOperand(trim(text[eq + 3 ..]));
        value = switch (rhs) {
            .address => |n| n,
            .direct => |other| numericAlias(lines, other, depth + 1) orelse return null,
            else => return null,
        };
    }
    return std.math.add(i64, value orelse return null, ref.offset) catch null;
}

// Bind the native side of the hardware-observer policy as well as the AST.
// Existing pushes/pops outside the exact cloned packet keep their equal SP;
// explicit accesses to raw return cells cannot observe eliminated writes.
fn nativeObserversAbsent(lines: []const []const u8, model: storage.Model, bounds: physical.Bounds, region: physical.Span) bool {
    for (lines) |line| {
        const inst = machine.Instruction.parse(trim(line)) orelse continue;
        if (inst.op == .tsx or inst.op == .txs) return false;
        if (inst.effects().memory == .none) continue;
        switch (inst.operand) {
            .address => |address| if ((address >= 0x100 and address < 0x200) or (address >= region.first and address < region.end)) return false,
            .direct, .indexed => {
                const ref = if (inst.operand == .direct) inst.operand.direct else inst.operand.indexed.base;
                if (model.resolve(ref, 1)) |loc| {
                    const span = bounds.frames[loc.frame] orelse return false;
                    if (span.first < 0x200 and span.end > 0x100) return false;
                } else {
                    const address = if (bounds.runtime_data_labels.get(ref.name)) |span| @as(i64, span.first) + ref.offset else numericAlias(lines, ref, 0) orelse return false;
                    if (address < 0 or address > 65535) return false;
                    const end = address + (if (inst.operand == .indexed) @as(i64, 256) else 1);
                    if ((address < 0x200 and end > 0x100) or (address < region.end and region.first < end)) return false;
                }
            },
            .unknown => {
                const indexed = layout.literalIndex(trim(line)) orelse return false;
                const first = indexed.address & 0xff00;
                const end = @as(u64, indexed.address) + 256;
                if (end > 65536 or (first < 0x200 and end > 0x100) or (first < region.end and region.first < end)) return false;
            },
            else => {},
        }
    }
    return true;
}

/// Terminal fixed-extent consumer of the complete original recurrence proof.
/// Copy the actual private recipe into unobservable caller padding. Original
/// normal/private entries and immutable stride storage remain real and intact.
/// Binary returns become JMPs; the decimal continuation becomes a real JSR.
/// No generic source-call, control, table-origin or observer gate is weakened.
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteInternal(allocator, program, assembly, true);
}

pub fn rewriteBeforeFlagFlowForTest(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (!@import("builtin").is_test) return error.TestOnly;
    return rewriteInternal(allocator, program, assembly, false);
}

fn rewriteInternal(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8, enable_flags: bool) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; word recurrence inline ") != null) return null;
    const cert = try continuation.certify(allocator, program, assembly) orelse return null;
    defer cert.deinit(allocator);
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // Source-level pointers, opaque assembly, stack reads, callbacks and code
    // observations retain the existing full-program, original-AST policy.
    _ = try placement.boundedLeafIndexBytes(a, program, .{ .start = 0x100, .end = 0x200 }) orelse return null;
    const index_bytes = try placement.boundedLeafIndexBytes(a, program, .{ .start = program.zeropage_options.image.load_addr, .end = 0x8000 }) orelse return null;
    var lines: std.ArrayList([]const u8) = .empty;
    var split = std.mem.splitScalar(u8, assembly, '\n');
    while (split.next()) |line| try lines.append(a, line);
    const caller = section(lines.items, cert.caller) orelse return null;
    if (cert.call_raw <= caller.first or cert.call_raw >= caller.end) return null;
    // Other physical calls keep their original PCs and return-address bytes.
    for (lines.items[cert.call_raw + 1 .. caller.end]) |line| {
        if (machine.Instruction.parse(trim(line))) |inst| if (inst.op == .jsr) return null;
    }
    const prefix = cert.entry[0 .. cert.entry.len - "entry".len];
    const inline_prefix = try std.mem.replaceOwned(u8, a, prefix, "zeropage_loop_step_", "zeropage_loop_inline_");
    if (same(prefix, inline_prefix) or std.mem.indexOf(u8, assembly, inline_prefix) != null) return null;
    const done = try std.fmt.allocPrint(a, "{s}done", .{inline_prefix});
    const table_load = try std.fmt.allocPrint(a, "lda @w {s},x", .{cert.table});
    // The producer has proved the exact stride packet, private word,
    // binary guard and dead C/V. Keeping the low byte in A also changes
    // N/Z, so check every flag at the actual caller continuation.
    var demand = try @import("cfg_dead_values.zig").OutputQuery.initWithSourceConsumers(a, try std.mem.join(a, "\n", lines.items[caller.first .. caller.end + 1]));
    const keep_low = try demand.deadAfterLine(cert.call_raw - caller.first, machine.nz | machine.c | machine.v);
    // STA leaves A intact. The selector store needs only A, and the
    // first immediate load overwrites N/Z before any flag consumer.
    // Restore the removed three bytes after the first unconditional JMP.
    const reload = if (cert.code_first + 2 < cert.code_end and same(trim(lines.items[cert.code_first + 2]), "lda #9")) cert.capture_reload else null;
    const forwarded_bytes: usize = if (reload != null) 3 else 0;
    var publish: ?usize = null;
    var cloned: std.Io.Writer.Allocating = .init(a);
    var returns: usize = 0;
    var cold: usize = 0;
    var stride: ?usize = null;
    for (lines.items[cert.code_first + 1 .. cert.code_end], cert.code_first + 1..) |line, raw| {
        const text = trim(line);
        if (keep_low and stride != null and raw == stride.? + 4) {
            // Exact emitter sequence after the table load is CLC, ADC low,
            // STA low, LDA high, ADC #0, TAX, STX high, LDA low, RTS.
            // LDX preserves carry. INX implements modulo-256 propagation.
            // Retain the high write even on the no-carry path.
            const high = machine.Instruction.parse(text) orelse return null;
            if (high.op != .lda or high.operand != .direct or high.operand.direct.offset != 1 or
                raw + 5 >= cert.code_end or !same(trim(lines.items[raw + 5]), "rts")) return null;
            const name = high.operand.direct.name;
            try cloned.writer.print(
                \\    ldx {0s}+1
                \\    bcc {1s}publish
                \\    inx
                \\{1s}publish:
                \\    stx {0s}+1
                \\
            , .{ name, inline_prefix });
            publish = raw + 5;
        } else if (publish != null and raw < publish.?) {
            continue;
        } else if (same(text, "rts")) {
            try cloned.writer.print("    jmp {s}\n", .{done});
            // Keep all subsequent branch targets and the decimal JSR at
            // their old PCs. These three bytes have no incoming edge.
            if (publish == raw or (returns == 0 and reload != null)) {
                const padding = (if (publish == raw) @as(usize, 3) else 0) + forwarded_bytes;
                for (0..padding) |_| try cloned.writer.writeAll("    nop\n");
            }
            returns += 1;
        } else if (raw == cert.cold_jump_raw) {
            try cloned.writer.print("    jsr {s}\n", .{cert.helper});
            cold += 1;
        } else if (same(text, table_load)) {
            if (stride != null) return null;
            stride = raw;
            try cloned.writer.print("{s}\n", .{line});
        } else {
            try cloned.writer.print("{s}\n", .{try std.mem.replaceOwned(u8, a, line, prefix, inline_prefix)});
        }
    }
    try cloned.writer.print("{s}:\n", .{done});
    if (returns != 2 or cold != 1 or stride == null) return null;
    // The certificate binds all external call/tail targets. These local
    // views prove encoded sizes and every conditional span, not a fabricated
    // closed function containing declarations for external helpers.
    var clone_graph = try layout.parseForSize(a, cloned.written());
    if (!clone_graph.complete or !finite.branchesFit(clone_graph)) return null;
    const clone_bytes = clone_graph.maxBytes(0, clone_graph.nodes.items.len) orelse return null;
    if (clone_bytes != 57 + forwarded_bytes) return null;
    const growth: u32 = @intCast(clone_bytes - 3 - forwarded_bytes);
    const consumed = try a.alloc(usize, lines.items.len);
    @memset(consumed, 0);
    var remaining: usize = growth;
    for (lines.items[caller.end + 1 ..], caller.end + 1..) |line, raw| {
        const text = trim(line);
        if (text.len == 0) continue;
        // A section/label/data boundary may never be crossed when consuming
        // literal zero fill. Notes alone grant no capacity.
        if (std.mem.startsWith(u8, text, "; zeropage_")) break;
        if (text[0] == ';') continue;
        const bytes = fill(text) orelse break;
        consumed[raw] = @min(bytes, remaining);
        remaining -= consumed[raw];
        if (remaining == 0) break;
    }
    if (remaining != 0) return null;
    var model = storage.Model.init(a);
    try model.collect(assembly);
    var bounds = try physical.collect(a, lines.items, model) orelse return null;
    const lookups = try selector.guardedLookupsWithTail(a, program, lines.items, model, bounds, index_bytes, .{ .raw = cert.cold_jump_raw, .owner = cert.helper }) orelse return null;
    const origins = try a.dupe([]const u8, lines.items);
    for (lookups) |lookup| origins[lookup.raw_load] = "";
    // This load is licensed by the complete finite capture/source/native
    // replay, not by array/table length. Its actual opcode remains untouched.
    origins[stride.?] = "";
    var extended = false;
    for (bounds.code.items) |*code| if (same(code.owner, cert.caller)) {
        if (extended) return null;
        code.span.end = std.math.add(u32, code.span.end, growth) catch return null;
        if (code.span.first < 0x801 or code.span.end >= 0x8000) return null;
        extended = true;
    };
    if (!nativeObserversAbsent(lines.items, model, bounds, bounds.function(cert.caller) orelse return null)) return null;
    if (!extended or !bounds.disjointOriginsWithFollowingIndexed(model, origins, cert.caller, index_bytes)) return null;
    const body = try std.mem.join(a, "\n", lines.items[caller.first .. caller.end + 1]);
    var old_graph = try layout.parseForSize(a, body);
    if (!old_graph.complete or !finite.branchesFit(old_graph)) return null;
    var body_out: std.Io.Writer.Allocating = .init(a);
    for (lines.items[caller.first .. caller.end + 1], caller.first..) |line, raw| {
        if (reload == raw) {
            try body_out.writer.print("; forwarded loop capture owner={s} callee={s}\n", .{ cert.caller, cert.helper });
        } else if (raw == cert.call_raw) {
            try body_out.writer.writeAll(cloned.written());
        } else try body_out.writer.print("{s}\n", .{line});
    }
    const initial_graph = try layout.parseForSize(a, body_out.written());
    if (!initial_graph.complete or !finite.branchesFit(initial_graph)) return null;
    const flag_facts = try flag_flow.analyze(a, initial_graph) orelse return null;
    var edited_body: std.Io.Writer.Allocating = .init(a);
    const removed_flags = try a.alloc(bool, initial_graph.raw.items.len);
    @memset(removed_flags, false);
    var inside = false;
    const inline_entry_label = try std.fmt.allocPrint(a, "{s}entry:", .{inline_prefix});
    var flag_count: usize = 0;
    for (initial_graph.nodes.items, flag_facts.before) |node, facts| {
        if (same(node.text, inline_entry_label)) inside = true;
        if (!enable_flags or !inside or node.zone != .code) continue;
        const inst = machine.Instruction.parse(node.text) orelse continue;
        // Every removed definition already has the exact raw result on EVERY
        // incoming edge, including decimal/direct-entry and loop-back paths.
        // No liveness, caller-clobber, mode or source-consumer exemption.
        if (facts.redundant(inst) and same(node.text, @tagName(inst.op))) {
            removed_flags[node.index] = true;
            flag_count += 1;
        }
    }
    for (initial_graph.raw.items, 0..) |line, raw| {
        if (removed_flags[raw]) continue;
        try edited_body.writer.print("{s}\n", .{line});
    }
    const new_graph = try layout.parseForSize(a, edited_body.written());
    if (!new_graph.complete or !finite.branchesFit(new_graph)) return null;
    const before_bytes = old_graph.maxBytes(0, old_graph.nodes.items.len) orelse return null;
    const after_bytes = new_graph.maxBytes(0, new_graph.nodes.items.len) orelse return null;
    if (after_bytes + flag_count != before_bytes + growth) return null;
    var out: std.Io.Writer.Allocating = .init(allocator);
    errdefer out.deinit();
    for (lines.items, 0..) |line, raw| {
        if (raw == caller.first) {
            // The source/native proof above binds the complete original body.
            // Re-emit that real body with its real clone, never a fake callable
            // entry or a graph assembled from substituted source functions.
            // Keep the old recipe annotation and original caller reservation.
            const annotated = try std.mem.replaceOwned(u8, a, edited_body.written(), try std.fmt.allocPrint(a, "{s}entry:\n", .{inline_prefix}), try std.fmt.allocPrint(a, "; word recurrence inline owner={s} callee={s} growth={d} retained_entries=1\n{s}entry:\n", .{ cert.caller, cert.helper, growth, inline_prefix }));
            try out.writer.writeAll(annotated);
            if (flag_count != 0) try out.writer.print("; exact flag flow owner={s} definitions={d} tail_bytes={d}\n    .fill {d},0\n", .{ cert.caller, flag_count, flag_count, flag_count });
        } else if (raw > caller.first and raw <= caller.end) {
            continue;
        } else if (consumed[raw] != 0) {
            const left = fill(line).? - consumed[raw];
            if (left != 0) try out.writer.print("    .fill {d},0\n", .{left});
        } else {
            try out.writer.print("{s}", .{line});
            if (raw + 1 != lines.items.len) try out.writer.writeByte('\n');
        }
    }
    if (enable_flags and keep_low and publish != null and reload != null) {
        if (try carryGuard(a, program, out.written(), inline_prefix, table_load, index_bytes)) |guarded| {
            const result = try allocator.dupe(u8, guarded);
            out.deinit();
            return result;
        }
    }
    return try out.toOwnedSlice();
}

// The cloned, replayed recipe has no external entry. Only shorten it when
// flag flow already proved C clear at the ADC and the continuation kills
// the seed's changed carry. In binary, $99 + 1 leaves C clear through
// LDX, BEQ and the table load. In decimal it sets C and clears V. LDA
// #$10 restores A and N/Z to the original $09 + 1, CMP #10 fallback.
fn carryGuard(a: std.mem.Allocator, program: ast.Program, assembly: []const u8, prefix: []const u8, table_load: []const u8, index_bytes: u32) !?[]const u8 {
    const Image = @import("constant_placement.zig").Image;
    const before = try Image.scan(a, program, assembly, index_bytes) orelse return null;
    const entry = try std.fmt.allocPrint(a, "{s}entry", .{prefix});

    const old = try std.fmt.allocPrint(a, "{s}:\n    lda #9\n    adc #1\n    cmp #10\n    bne {s}slow\n", .{ entry, prefix });
    const new = try std.fmt.allocPrint(a, "{s}:\n    lda #153\n    adc #1\n    bcs {s}decimal\n", .{ entry, prefix });
    const stride = try std.fmt.allocPrint(a, "    {s}\n", .{table_load});
    const seed = try std.fmt.allocPrint(a, "{s}seed", .{prefix});
    const slow = try std.fmt.allocPrint(a, "{s}slow", .{prefix});
    const begin = std.mem.indexOf(u8, assembly, old) orelse return null;
    const tail = assembly[begin + old.len ..];
    const update = std.mem.indexOf(u8, tail, stride) orelse return null;
    const step = tail[update + stride.len ..];
    const clear = "    clc\n";
    if (!std.mem.startsWith(u8, step, clear ++ "    adc ")) return null;
    const init = std.mem.indexOf(u8, step, try std.fmt.allocPrint(a, "{s}:\n", .{seed})) orelse return null;
    const fallback = std.mem.indexOfPos(u8, step, init, try std.fmt.allocPrint(a, "{s}:\n", .{slow})) orelse return null;
    // Keep every real JSR and the continuation at its old address.
    const result = try std.fmt.allocPrint(a, "{s}{s}{s}{s}    nop\n{s}{s}decimal:\n    lda #16\n{s}", .{
        assembly[0..begin], new, tail[0 .. update + stride.len], step[clear.len..init], step[init..fallback], prefix, step[fallback..],
    });
    const after = try Image.scan(a, program, result, index_bytes) orelse return null;
    if (before.pc[before.lines.len] != after.pc[after.lines.len] or after.labels.count() != before.labels.count() + 1) return null;
    const publish = try std.fmt.allocPrint(a, "{s}publish", .{prefix});
    const decimal = try std.fmt.allocPrint(a, "{s}decimal", .{prefix});
    const start = before.labels.get(entry) orelse return null;
    const call = before.labels.get(slow) orelse return null;
    const restore = after.labels.get(decimal) orelse return null;
    if (restore + 2 != call) return null;
    var labels = before.labels.iterator();
    while (labels.next()) |item| {
        const name = item.key_ptr.*;
        if (same(name, publish) or same(name, seed)) continue;
        if (after.labels.get(name) != item.value_ptr.*) return null;
    }
    // Compare all three real taken edges. No other instruction in
    // the cloned packet has a PC-dependent execution cost.
    var edges: usize = 0;
    for (before.lines, 0..) |line, i| {
        if (before.pc[i] < start or before.pc[i] >= call) continue;
        const inst = machine.Instruction.parse(trim(line)) orelse continue;
        if (!layout.conditional(inst.op)) continue;
        if (inst.operand != .direct) return null;
        const target = inst.operand.direct.name;
        const dest = if (same(target, slow)) decimal else target;
        var checked = false;
        for (after.lines, 0..) |candidate, j| {
            if (after.pc[j] < start or after.pc[j] >= call) continue;
            const op = machine.Instruction.parse(trim(candidate)) orelse continue;
            if (op.op != (if (same(target, slow)) machine.Op.bcs else inst.op) or
                op.operand != .direct or !same(op.operand.direct.name, dest)) continue;
            if (checked or !pageSafe(before.pc[i], before.labels.get(target) orelse return null, after.pc[j], after.labels.get(dest) orelse return null)) return null;
            checked = true;
        }
        if (!checked) return null;
        edges += 1;
    }
    if (edges != 3) return null;
    const done = try std.fmt.allocPrint(a, "{s}done", .{prefix});
    return try @import("selector_register.zig").rewrite(a, program, after, done) orelse result;
}

fn pageSafe(old_pc: u32, old_target: u32, new_pc: u32, new_target: u32) bool {
    return (old_pc + 2) >> 8 != old_target >> 8 or (new_pc + 2) >> 8 == new_target >> 8;
}

test "inline carry guard checks the page from the branch fallthrough PC" {
    for (0..256) |lo| {
        const start: u32 = 0x1000 + @as(u32, @intCast(lo));
        // The old fallthrough wraps at $f8 and the replacement at $fa.
        try std.testing.expectEqual(lo != 0xf8 and lo != 0xf9, pageSafe(start + 6, start + 56, start + 4, start + 54));
        try std.testing.expectEqual(lo != 0xf3 and lo != 0xf4, pageSafe(start + 11, start + 41, start + 9, start + 39));
        try std.testing.expectEqual(lo != 0xe6, pageSafe(start + 26, start + 29, start + 23, start + 26));
    }
}
