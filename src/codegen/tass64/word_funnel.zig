const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const finite = @import("finite_loop_control.zig");
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
const Pair = struct { left: []const u8, right: []const u8 };
fn ident(e: ast.Expr) ?[]const u8 {
    return if (e == .value and e.value == .ident) e.value.ident else null;
}
fn number(e: ast.Expr, n: u16) bool {
    return e == .value and e.value == .int and e.value.int == n;
}
fn expression(e: ast.Expr) ?Pair {
    if (e != .bit_or) return null;
    const a = e.bit_or.lhs.*;
    const b = e.bit_or.rhs.*;
    if (a != .shl or b != .shr or !number(a.shl.rhs.*, 1) or !number(b.shr.rhs.*, 15)) return null;
    return .{ .left = ident(a.shl.lhs.*) orelse return null, .right = ident(b.shr.lhs.*) orelse return null };
}
fn collect(a: std.mem.Allocator, body: []const ast.Stmt, pairs: *std.ArrayList(Pair)) !void {
    for (body) |stmt| {
        const e: ?ast.Expr = switch (stmt) {
            .var_decl => |v| v.init,
            .assign => |v| v.value,
            .return_expr => |v| v,
            else => null,
        };
        if (e) |value| if (expression(value)) |pair| try pairs.append(a, pair);
        switch (stmt) {
            .while_stmt => |v| try collect(a, v.body, pairs),
            .for_stmt => |v| try collect(a, v.body, pairs),
            .if_stmt => |v| {
                try collect(a, v.then_body, pairs);
                try collect(a, v.else_body, pairs);
            },
            else => {},
        }
    }
}
fn declarations(body: []const ast.Stmt, name: []const u8) usize {
    var count: usize = 0;
    for (body) |stmt| switch (stmt) {
        .var_decl => |v| {
            if (same(v.name, name)) count += 1;
        },
        .while_stmt => |v| count += declarations(v.body, name),
        .for_stmt => |v| count += declarations(v.body, name),
        .if_stmt => |v| {
            count += declarations(v.then_body, name);
            count += declarations(v.else_body, name);
        },
        else => {},
    };
    return count;
}
fn word(ty: ast.Type) bool {
    return ty == .u16 or ty == .usize;
}
pub fn wordName(p: ast.Program, f: ast.Function, name: []const u8, limit: usize) bool {
    if (limit == 0) return false;
    var count: usize = declarations(f.body, name);
    var found: ?ast.Type = null;
    for (f.params) |param| if (same(param.name, name)) {
        count += 1;
        found = param.ty;
    };
    if (count != 1) return false;
    if (found) |ty| return word(ty);
    // Only top-level, uniquely named storage is admitted in this first
    // source binding. Nested-only/shadowed/inferred arithmetic stays unknown.
    for (f.body, 0..) |stmt, i| {
        if (stmt != .var_decl or !same(stmt.var_decl.name, name)) continue;
        const v = stmt.var_decl;
        if (v.ty) |ty| return word(ty);
        return switch (v.init) {
            .value => |value| value == .ident and wordName(p, f, value.ident, @min(i + 1, limit - 1)),
            .as_cast => |cast| word(cast.ty),
            .call => |call| if (p.findFunction(call.target)) |callee| word(callee.return_type) else false,
            else => false,
        };
    }
    return false;
}
/// Original canonical emitter packet; matching this is not itself permission.
pub fn original(a: std.mem.Allocator, left: []const u8, right: []const u8) ![]u8 {
    return std.fmt.allocPrint(a,
        \\    ldx {s}+1
        \\    lda {s}
        \\    asl
        \\    pha
        \\    txa
        \\    rol
        \\    tax
        \\    pla
        \\    stx zeropage_shift_value+1
        \\    ldx zeropage_shift_value+1
        \\    pha
        \\    txa
        \\    pha
        \\    ldx {s}+1
        \\    lda {s}
        \\    txa
        \\    lsr
        \\    lsr
        \\    lsr
        \\    lsr
        \\    lsr
        \\    lsr
        \\    lsr
        \\    ldx #0
        \\    sta zeropage_math_tmp
        \\    stx zeropage_math_tmp+1
        \\    pla
        \\    tax
        \\    pla
        \\    ora zeropage_math_tmp
        \\    pha
        \\    txa
        \\    ora zeropage_math_tmp+1
        \\    tax
        \\    pla
        \\
    , .{ left, left, right, right });
}
/// Full AXYP/SP/Y, scratch words and final hardware bytes are retained.
/// Restore C from the same old RHS bit6, not from the new high-word ROL.
/// Exact fixed extent keeps every old label, call PC and data address.
pub fn selected(a: std.mem.Allocator, left: []const u8, right: []const u8, done: []const u8, padding: usize) ![]u8 {
    return std.fmt.allocPrint(a,
        \\    lda {s}+1
        \\    asl
        \\    lda {s}
        \\    rol
        \\    pha
        \\    lda {s}+1
        \\    rol
        \\    tax
        \\    stx zeropage_shift_value+1
        \\    pla
        \\    pha
        \\    and #1
        \\    sta zeropage_math_tmp
        \\    lda #0
        \\    sta zeropage_math_tmp+1
        \\    txa
        \\    pha
        \\    pla
        \\    lda {s}+1
        \\    asl
        \\    asl
        \\    pla
        \\    jmp {s}
        \\    .fill {d},0
        \\{s}:
        \\
    , .{ right, left, left, right, done, padding, done });
}
/// Normalized forms differ only in ordinary operand loads whose results are
/// killed before observation. Every accepted form has the same full packet
/// post-state; no scratch store, ALU, stack payload or source value is guessed.
pub fn variant(a: std.mem.Allocator, left: []const u8, right: []const u8, id: usize) ![]u8 {
    var text = try original(a, left, right);
    if (id & 1 != 0) {
        const from = try std.fmt.allocPrint(a, "    ldx {s}+1\n    lda {s}\n    asl\n    pha\n    txa\n", .{ left, left });
        const to = try std.fmt.allocPrint(a, "    lda {s}\n    asl\n    pha\n    lda {s}+1\n", .{ left, left });
        text = try std.mem.replaceOwned(u8, a, text, from, to);
    }
    if (id & 2 != 0) text = try std.mem.replaceOwned(u8, a, text, "    ldx zeropage_shift_value+1\n", "");
    const right_mode = (id % 12) / 4;
    if (right_mode != 0) {
        const from = try std.fmt.allocPrint(a, "    ldx {s}+1\n    lda {s}\n    txa\n", .{ right, right });
        const to = if (right_mode == 1) try std.fmt.allocPrint(a, "    ldx {s}+1\n    txa\n", .{right}) else try std.fmt.allocPrint(a, "    lda {s}+1\n", .{right});
        text = try std.mem.replaceOwned(u8, a, text, from, to);
    }
    if (id >= 12) {
        text = try std.mem.replaceOwned(u8, a, text, "    pha\n    txa\n    rol\n    tax\n    pla\n", "    tay\n    txa\n    rol\n    tax\n    tya\n");
        // The forwarded LDA-high variant has the same live Y result.
        const high = try std.fmt.allocPrint(a, "    pha\n    lda {s}+1\n    rol\n    tax\n    pla\n", .{left});
        const yhigh = try std.fmt.allocPrint(a, "    tay\n    lda {s}+1\n    rol\n    tax\n    tya\n", .{left});
        text = try std.mem.replaceOwned(u8, a, text, high, yhigh);
        text = try std.mem.replaceOwned(u8, a, text, "    ora zeropage_math_tmp\n    pha\n    txa\n    ora zeropage_math_tmp+1\n    tax\n    pla\n", "    ora zeropage_math_tmp\n    tay\n    txa\n    ora zeropage_math_tmp+1\n    tax\n    tya\n");
    }
    return text;
}
/// Y-normalized packet: old Y ends as result-low, and the surviving hardware
/// bytes contain shift-low and shift-high, rather than result-low/high.
pub fn selectedY(a: std.mem.Allocator, left: []const u8, right: []const u8, done: []const u8, padding: usize) ![]u8 {
    return std.fmt.allocPrint(a,
        \\    lda {s}+1
        \\    asl
        \\    lda {s}
        \\    rol
        \\    tay
        \\    lda {s}+1
        \\    rol
        \\    tax
        \\    stx zeropage_shift_value+1
        \\    tya
        \\    and #1
        \\    sta zeropage_math_tmp
        \\    lda #0
        \\    sta zeropage_math_tmp+1
        \\    tya
        \\    and #$fe
        \\    pha
        \\    txa
        \\    pha
        \\    pla
        \\    pla
        \\    lda {s}+1
        \\    asl
        \\    asl
        \\    tya
        \\    jmp {s}
        \\    .fill {d},0
        \\{s}:
        \\
    , .{ right, left, left, right, done, padding, done });
}
const Pattern = struct { left: []const u8, right: []const u8, source: Pair, text: []const u8, nodes: usize, bytes: usize, id: usize };

/// The generic size graph intentionally does not assign a width across a
/// data directive in code. Validate our ONE known literal fill separately,
/// retaining its exact bytes; all selected instructions are ordinary absolute
/// or fixed NMOS forms under the consumer's ownership proof.
pub fn selectedExtent(a: std.mem.Allocator, text: []const u8, padding: usize) !?usize {
    return selectedExtentFor(a, text, padding, 41);
}
pub fn selectedExtentFor(a: std.mem.Allocator, text: []const u8, padding: usize, instructions: usize) !?usize {
    const fill = try std.fmt.allocPrint(a, ".fill {d},0", .{padding});
    var code: std.Io.Writer.Allocating = .init(a);
    var count: usize = 0;
    var lines = std.mem.splitScalar(u8, text, '\n');
    while (lines.next()) |line| {
        if (same(trim(line), fill)) {
            count += 1;
            continue;
        }
        if (std.mem.startsWith(u8, trim(line), ".fill ")) return null;
        try code.writer.print("{s}\n", .{line});
    }
    if (count != 1) return null;
    const graph = try layout.parseForSize(a, code.written());
    const bytes = graph.maxBytes(0, graph.nodes.items.len) orelse return null;
    return if (graph.complete and bytes == instructions) bytes + padding else null;
}

pub fn owned(ctx: regions.Context, owner: []const u8, name: []const u8) !?storage.Location {
    const loc = ctx.model.resolveObject(.{ .name = name }, 2) orelse return null;
    const frame = ctx.model.frames.items[loc.frame];
    const span = ctx.bounds.frames[loc.frame] orelse return null;
    if (!same(frame.owner, owner) or !frame.valid or !frame.ordinary_ram or span.first < 0x200 or span.end >= 0x8000) return null;
    return loc;
}
const Edit = struct { first: usize, end: usize, text: []const u8 };
pub fn rewrite(allocator: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; word funnel owner=") != null) return null;
    var potential = false;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for (program.functions) |f| {
        var pairs: std.ArrayList(Pair) = .empty;
        try collect(a, f.body, &pairs);
        if (pairs.items.len != 0) {
            potential = true;
            break;
        }
    }
    if (!potential) return null;
    const ctx = try regions.prepareStaticRegions(a, program, assembly) orelse return null;
    const math = try owned(ctx, "compiler:scratch", "zeropage_math_tmp") orelse return null;
    const shift = try owned(ctx, "compiler:scratch", "zeropage_shift_value") orelse return null;
    if (!ctx.model.disjoint(math, 2, shift, 2)) return null;
    var edits: std.ArrayList(Edit) = .empty;
    var cursor: usize = 0;
    while (cursor < ctx.lines.len) : (cursor += 1) {
        const owner = storage.sectionOwner(trim(ctx.lines[cursor]), "code") orelse continue;
        const f = program.findFunction(owner) orelse continue;
        if (@import("frame_layout.zig").effectivePolicy(program, owner) != .static) continue;
        var end = cursor + 1;
        while (end < ctx.lines.len and !std.mem.startsWith(u8, trim(ctx.lines[end]), "; zeropage_section_end ")) : (end += 1) {}
        if (end == ctx.lines.len) return null;
        const graph = try layout.parseForSize(a, try std.mem.join(a, "\n", ctx.lines[cursor .. end + 1]));
        if (!ctx.admits(owner, cursor, end, graph) or !finite.branchesFit(graph)) continue;
        var pairs: std.ArrayList(Pair) = .empty;
        try collect(a, f.body, &pairs);
        var patterns: std.ArrayList(Pattern) = .empty;
        for (pairs.items) |pair| {
            if (!wordName(program, f, pair.left, 256) or !wordName(program, f, pair.right, 256)) continue;
            const left = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, pair.left });
            const right = try std.fmt.allocPrint(a, "{s}_{s}", .{ owner, pair.right });
            const l = try owned(ctx, owner, left) orelse continue;
            const r = try owned(ctx, owner, right) orelse continue;
            if (!ctx.model.disjoint(l, 2, math, 2) or !ctx.model.disjoint(l, 2, shift, 2) or !ctx.model.disjoint(r, 2, math, 2) or !ctx.model.disjoint(r, 2, shift, 2)) continue;
            for (0..24) |id| {
                const text = try variant(a, left, right, id);
                const parsed = try layout.parseForSize(a, text);
                const bytes = parsed.maxBytes(0, parsed.nodes.items.len) orelse continue;
                if (!parsed.complete or bytes < 41 or bytes > 56) continue;
                try patterns.append(a, .{ .left = left, .right = right, .source = pair, .text = text, .nodes = parsed.nodes.items.len, .bytes = bytes, .id = id });
            }
        }
        var at: usize = 0;
        while (at < graph.nodes.items.len) : (at += 1) {
            const lead = machine.Instruction.parse(graph.nodes.items[at].text) orelse continue;
            if ((lead.op != .lda and lead.op != .ldx) or lead.operand != .direct) continue;
            for (patterns.items) |pattern| {
                if (at + pattern.nodes > graph.nodes.items.len) continue;
                var lines = std.mem.splitScalar(u8, pattern.text, '\n');
                var count: usize = 0;
                var matched = true;
                while (lines.next()) |line| {
                    if (line.len == 0) continue;
                    const node = graph.nodes.items[at + count];
                    if (node.index != graph.nodes.items[at].index + count or !same(node.text, trim(line))) {
                        matched = false;
                        break;
                    }
                    count += 1;
                }
                if (!matched or count != pattern.nodes) continue;
                const done = try std.fmt.allocPrint(a, "zeropage_word_funnel_{s}_{d}_done", .{ owner, edits.items.len });
                if (std.mem.indexOf(u8, assembly, done) != null) return null;
                const instructions: usize = if (pattern.id >= 12) 45 else 41;
                if (pattern.bytes < instructions) continue;
                const replacement = if (pattern.id >= 12) try selectedY(a, pattern.left, pattern.right, done, pattern.bytes - instructions) else try selected(a, pattern.left, pattern.right, done, pattern.bytes - instructions);
                if (try selectedExtentFor(a, replacement, pattern.bytes - instructions, instructions) != pattern.bytes) return null;
                const text = try std.fmt.allocPrint(a, "; word funnel owner={s} lhs={s} rhs={s} extent={d} variant={d}\n{s}", .{ owner, pattern.source.left, pattern.source.right, pattern.bytes, pattern.id, replacement });
                try edits.append(a, .{ .first = cursor + graph.nodes.items[at].index, .end = cursor + graph.nodes.items[at + pattern.nodes - 1].index + 1, .text = text });
                at += pattern.nodes - 1;
                break;
            }
        }
        cursor = end;
    }
    if (edits.items.len == 0) return null;
    var out: std.Io.Writer.Allocating = .init(a);
    var copied: usize = 0;
    for (edits.items) |edit| {
        for (ctx.lines[copied..edit.first]) |line| try out.writer.print("{s}\n", .{line});
        try out.writer.writeAll(edit.text);
        copied = edit.end;
    }
    for (ctx.lines[copied..]) |line| try out.writer.print("{s}\n", .{line});
    const checked = try regions.prepareStaticRegions(a, program, out.written()) orelse return null;
    // Recollect physical intervals: every original frame and source code
    // enclosure must remain unchanged, rather than assuming fill is enough.
    if (ctx.bounds.frames.len != checked.bounds.frames.len or ctx.bounds.code.items.len != checked.bounds.code.items.len) return null;
    for (ctx.bounds.frames, checked.bounds.frames) |old, new| if (!std.meta.eql(old, new)) return null;
    for (ctx.bounds.code.items, checked.bounds.code.items) |old, new| if (!same(old.owner, new.owner) or !std.meta.eql(old.span, new.span)) return null;
    return try allocator.dupe(u8, out.written());
}
