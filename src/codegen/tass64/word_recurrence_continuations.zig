const std = @import("std");
const ast = @import("../../ast.zig");
const generator = @import("loop_word_recurrence.zig");
const selector = @import("selector_word_add.zig");

fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r\n");
}
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, trim(a), trim(b));
}
fn unique(lines: []const []const u8, text: []const u8) ?usize {
    var result: ?usize = null;
    for (lines, 0..) |line, i| if (same(line, text)) {
        if (result != null) return null;
        result = i;
    };
    return result;
}
fn sameAssembly(a: []const u8, b: []const u8) bool {
    var left = std.mem.splitScalar(u8, a, '\n');
    var right = std.mem.splitScalar(u8, b, '\n');
    while (true) {
        const one = while (left.next()) |s| {
            if (trim(s).len != 0) break s;
        } else null;
        const two = while (right.next()) |s| {
            if (trim(s).len != 0) break s;
        } else null;
        if (one == null or two == null) return one == null and two == null;
        if (!same(one.?, two.?)) return false;
    }
}

/// A real generated JSR entry and its cold tail continuation, bound to the
/// complete original producer proof. No consumer may treat the JMP as JSR or
/// manufacture an ordinary source function/entry for this callable packet.
pub const Certificate = struct {
    caller: []const u8,
    helper: []const u8,
    entry: []const u8,
    slow: []const u8,
    table: []const u8,
    count: u8,
    call_raw: usize,
    capture_reload: ?usize,
    cold_jump_raw: usize,
    code_first: usize,
    code_end: usize,
    table_first: usize,
    table_end: usize,

    pub fn deinit(self: Certificate, a: std.mem.Allocator) void {
        a.free(self.entry);
        a.free(self.slow);
        a.free(self.table);
    }
};

// The producer replay binds the capture to a protected, absolute RAM word
// and the selector to the helper's byte formal. Require straight-line
// adjacency at the actual call as well. No labels or source events may
// intervene, even when a note would be harmless to the original call.
fn captureReload(a: std.mem.Allocator, lines: []const []const u8, call_note: usize, owner: []const u8, item: []const u8, helper: []const u8, selector_name: []const u8) !?usize {
    const capture = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, item });
    const pattern = [_][]const u8{
        try std.fmt.allocPrint(a, "sta {s}_{s}", .{ helper, selector_name }),
        try std.fmt.allocPrint(a, "lda {s}", .{capture}),
        try std.fmt.allocPrint(a, "sta {s}", .{capture}),
        try std.fmt.allocPrint(a, "; zeropage_loop_capture source={s}", .{capture}),
    };
    var i = call_note;
    var reload: ?usize = null;
    for (pattern, 0..) |expected, k| {
        while (i > 0) {
            i -= 1;
            const text = trim(lines[i]);
            if (text.len == 0 or std.mem.startsWith(u8, text, "; dead ordinary argument load ") or
                std.mem.startsWith(u8, text, "; dead compiler argument scratch ")) continue;
            if (!same(text, expected)) return null;
            if (k == 1) reload = i;
            break;
        } else return null;
    }
    return reload;
}

/// Reprove the unchanged producer against the actual current complete source
/// and original native helper/caller. The temporary input restores retired
/// padding and the producer's source call only for replay. Exact replay must
/// reconstruct every actual instruction, source note, label, table and fill.
/// Actual control consumers still receive the real JSR/JMP edges above; this
/// supplies no blanket jump, source-effect, index-bound or relocation licence.
pub fn certify(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?Certificate {
    if (std.mem.indexOf(u8, assembly, "; loop word recurrence owner=") == null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var lines: std.ArrayList([]const u8) = .empty;
    var split = std.mem.splitScalar(u8, assembly, '\n');
    while (split.next()) |line| try lines.append(a, line);
    var annotations: usize = 0;
    for (lines.items) |line| if (std.mem.startsWith(u8, trim(line), "; loop word recurrence owner=")) {
        annotations += 1;
    };
    if (annotations != 1) return null;
    for (program.functions) |caller| for (caller.body) |stmt| {
        if (stmt != .for_stmt) continue;
        const loop = stmt.for_stmt;
        if (loop.source != .range or loop.source.range != .int or loop.source.range.int < 2 or loop.source.range.int > 32 or
            loop.body.len == 0 or loop.body[0] != .var_decl or loop.body[0].var_decl.init != .call) continue;
        const call = loop.body[0].var_decl.init.call;
        const helper = program.findFunction(call.target) orelse continue;
        const count: u8 = @intCast(loop.source.range.int);
        const projection = selector.recurrenceProjection(helper, count) orelse continue;
        const prefix = try std.fmt.allocPrint(a, "zeropage_loop_step_{s}_{s}_{d}_", .{ caller.name, helper.name, loop.id });
        const entry = try std.fmt.allocPrint(a, "{s}entry", .{prefix});
        const state = try std.fmt.allocPrint(a, "{s}_{s}", .{ helper.name, projection.state });
        const note = try std.fmt.allocPrint(a, "; loop word recurrence owner={s} callee={s} count={d} cache={s} width=2 dead_cv=1", .{ caller.name, helper.name, count, state });
        const call_note = unique(lines.items, note) orelse continue;
        const actual_call = call_note + 1;
        if (actual_call >= lines.items.len or !same(lines.items[actual_call], try std.fmt.allocPrint(a, "jsr {s}", .{entry}))) continue;
        const code = try generator.emitEntry(a, projection, helper.name, prefix);
        var code_lines = std.mem.splitScalar(u8, trim(code), '\n');
        const begin = code_lines.next() orelse continue;
        const code_first = unique(lines.items, begin) orelse continue;
        var end = code_first;
        var at = std.mem.splitScalar(u8, trim(code), '\n');
        var valid = true;
        while (at.next()) |expected| {
            if (end >= lines.items.len or !same(lines.items[end], expected)) {
                valid = false;
                break;
            }
            end += 1;
        }
        if (!valid) continue;
        const code_end = end - 1;
        const table_first = end;
        const table = try std.fmt.allocPrint(a, "{s}steps", .{prefix});
        var table_text: std.Io.Writer.Allocating = .init(a);
        try table_text.writer.print("; zeropage_section_begin owner=compiler:loop_step_{s} kind=rodata lifetime=static address=near\n{s}:\n    .byte 0", .{ helper.name, table });
        for (projection.steps[0 .. count - 1]) |step| try table_text.writer.print(",{d}", .{step});
        try table_text.writer.print("\n; zeropage_section_end owner=compiler:loop_step_{s} kind=rodata", .{helper.name});
        var ts = std.mem.splitScalar(u8, table_text.written(), '\n');
        while (ts.next()) |expected| {
            if (end >= lines.items.len or !same(lines.items[end], expected)) {
                valid = false;
                break;
            }
            end += 1;
        }
        if (!valid or end + 1 >= lines.items.len) continue;
        const table_end = end - 1;
        const used = 53 + @as(usize, count);
        if (!same(lines.items[end], try std.fmt.allocPrint(a, "; fixed-extent loop word recurrence bytes={d}", .{used}))) continue;
        end += 1;
        const padding = trim(lines.items[end]);
        if (!std.mem.startsWith(u8, padding, ".fill ") or !std.mem.endsWith(u8, padding, ",0")) continue;
        const remaining = std.fmt.parseInt(usize, padding[6 .. padding.len - 2], 10) catch continue;
        const total = std.math.add(usize, used, remaining) catch continue;
        if (total > 65536 or (actual_call >= code_first and actual_call <= end)) continue;
        // R255 also omits three concrete redundant pointer operations in a
        // consecutive source-store pair. Restore only that exact packet for
        // producer replay; the producer must independently delete precisely
        // those operations again under all of its original alias/CFG proofs.
        const caller_begin = unique(lines.items, try std.fmt.allocPrint(a, "; zeropage_section_begin owner=function:{s} kind=code lifetime=static address=near", .{caller.name})) orelse continue;
        const caller_end = unique(lines.items, try std.fmt.allocPrint(a, "; zeropage_section_end owner=function:{s} kind=code", .{caller.name})) orelse continue;
        if (actual_call <= caller_begin or actual_call >= caller_end) continue;
        const offset = try std.fmt.allocPrint(a, "{s}_{s}", .{ caller.name, loop.body[0].var_decl.name });
        const offset_load = try std.fmt.allocPrint(a, "lda {s}", .{offset});
        const restore = try a.alloc(bool, lines.items.len);
        @memset(restore, false);
        var restored: usize = 0;
        for (lines.items, 0..) |line, raw| {
            if (raw <= actual_call or raw + 7 >= caller_end or !same(line, offset_load) or
                !same(lines.items[raw + 1], "clc") or !same(lines.items[raw + 2], "adc #0") or
                !same(lines.items[raw + 3], "txa") or !same(lines.items[raw + 5], "sta zeropage_ptr_tmp+1") or
                !same(lines.items[raw + 7], "sta (zeropage_ptr_tmp),y")) continue;
            // Only the originally optimized equal-zero-low-byte address form
            // is reconstructed here. Canonical source proof still binds both
            // complete pointers, word, store values and all previous effects.
            if (raw < 10 or !same(lines.items[raw - 10], offset_load) or !same(lines.items[raw - 9], "clc") or
                !same(lines.items[raw - 8], "adc #0") or !same(lines.items[raw - 7], "sta zeropage_ptr_tmp") or
                !same(lines.items[raw - 6], "txa") or !same(lines.items[raw - 4], "sta zeropage_ptr_tmp+1") or
                !same(lines.items[raw - 3], "ldy #0") or !same(lines.items[raw - 1], "sta (zeropage_ptr_tmp),y")) continue;
            restore[raw] = true;
            restored += 1;
        }
        var reuse_note: ?usize = null;
        if (restored != 0) {
            reuse_note = unique(lines.items, try std.fmt.allocPrint(a, "; loop pointer reuse owner={s} pairs={d} bytes={d}", .{ caller.name, restored, 7 * restored })) orelse continue;
            if (reuse_note.? + 1 >= lines.items.len or !same(lines.items[reuse_note.? + 1], try std.fmt.allocPrint(a, ".fill {d},0", .{7 * restored}))) continue;
        }
        var replay_input: std.Io.Writer.Allocating = .init(a);
        for (lines.items, 0..) |line, raw| {
            if (raw == code_first) try replay_input.writer.print("    .fill {d},0\n", .{total});
            if (raw >= code_first and raw <= end) continue;
            if (raw == call_note) continue;
            if (reuse_note) |r| if (raw == r or raw == r + 1) continue;
            if (restore[raw]) try replay_input.writer.print("    ldx {s}+1\n", .{offset});
            if (raw == actual_call) try replay_input.writer.print("    jsr {s}\n", .{helper.name}) else try replay_input.writer.print("{s}\n", .{line});
            if (raw >= 2 and restore[raw - 2]) try replay_input.writer.writeAll("    sta zeropage_ptr_tmp\n");
            if (raw >= 5 and restore[raw - 5]) try replay_input.writer.writeAll("    ldy #0\n");
        }
        const replay = try generator.rewrite(a, program, replay_input.written()) orelse continue;
        if (!sameAssembly(assembly, replay)) continue;
        const slow = try std.fmt.allocPrint(a, "{s}slow", .{prefix});
        const jump = unique(lines.items, try std.fmt.allocPrint(a, "jmp {s}", .{helper.name})) orelse continue;
        if (jump <= code_first or jump >= code_end or !same(lines.items[jump - 1], try std.fmt.allocPrint(a, "{s}:", .{slow}))) continue;
        const reload = try captureReload(a, lines.items, call_note, caller.name, loop.item_name orelse continue, helper.name, projection.selector);
        const owned_entry = try allocator.dupe(u8, entry);
        errdefer allocator.free(owned_entry);
        const owned_slow = try allocator.dupe(u8, slow);
        errdefer allocator.free(owned_slow);
        const owned_table = try allocator.dupe(u8, table);
        errdefer allocator.free(owned_table);
        return .{ .caller = caller.name, .helper = helper.name, .entry = owned_entry, .slow = owned_slow, .table = owned_table, .count = count, .call_raw = actual_call, .capture_reload = reload, .cold_jump_raw = jump, .code_first = code_first, .code_end = code_end, .table_first = table_first, .table_end = table_end };
    };
    return null;
}
