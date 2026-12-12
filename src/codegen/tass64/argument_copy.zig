// A private wrapper copies two words straight into another call. Reuse
// registers from every incoming call without moving stores across a JSR.
const std = @import("std");
const ast = @import("../../ast.zig");
const image = @import("word_loop_layout.zig");
const layout = @import("branch_layout.zig");
const links = @import("saved_frame_links.zig");
const loops = @import("loop_invariants.zig");
const frames = @import("frame_layout.zig");
const Context = @import("loop_register_carry.zig").Context;
const machine = @import("instruction.zig");
const Inst = machine.Instruction;
const Text = []const u8;
const Allocator = std.mem.Allocator;

fn same(x: Text, y: Text) bool {
    return std.mem.eql(u8, x, y);
}
fn imm(line: layout.Line, op: machine.Op) ?u8 {
    const inst = Inst.parse(line.text) orelse return null;
    if (inst.op != op or inst.operand != .immediate) return null;
    return std.math.cast(u8, machine.integer(inst.operand.immediate) orelse return null);
}

fn words(f: ast.Function) bool {
    if (f.exported or same(f.name, "main") or f.params.len != 2) return false;
    for (f.params) |arg| if (arg.ty != .u16 and arg.ty != .i16) return false;
    return true;
}

// Match direct formal stores at the JSR. The conditional INX can only
// change the high byte, which is itself stored last on both paths.
fn supplied(ctx: Context, at: usize, stack: bool, top: u16, low: Text, high: Text) bool {
    const ns = ctx.graph.nodes.items;
    const width: usize = if (stack) 16 else 9;
    if (at < width) return false;
    const w = ns[at - width .. at];
    if (w[0].scope != ns[at].scope or w[0].index + width != ns[at].index - @as(usize, if (stack) 0 else 1)) return false;
    if (!same(w[width - 2].text, low) or !same(w[width - 1].text, high)) return false;
    const start: usize = if (stack) 7 else 1;
    if (imm(w[start], .ldx) == null or !same(w[start + 2].text, "inx") or !same(w[start + 4].text, "clc") or !same(w[start + 5].text, "clv")) return false;
    const branch = Inst.parse(w[start + 1].text) orelse return false;
    const dest = at - width + start + 3;
    if (branch.op != .bcc or branch.operand != .direct or branch.operand.direct.offset != 0 or
        ctx.graph.target(branch.operand.direct.name) != dest or !ctx.referencesOnly(dest, dest - 2)) return false;
    if (!stack) return same(w[0].text, "tay");
    const proof = ctx.stack.?.proof;
    if (links.singleton(proof.stack_pointer_bounds[ns[at].index]) != top or imm(w[0], .ldy) != @as(u8, @truncate(top)) or
        !same(w[1].text, "sty zeropage_stack_sp") or !same(w[13].text, "ora #0")) return false;
    // Y must survive the intervening argument computation.
    for (w[2..7]) |n| {
        const inst = Inst.parse(n.text) orelse return false;
        switch (inst.op) {
            .sta, .stx, .lda, .clc, .adc => {},
            else => return false,
        }
    }
    return true;
}

const Edit = struct {
    start: usize,
    lines: [5]Text,
    stack: bool,
};

fn select(a: Allocator, p: ast.Program, ctx: Context, functions: []const loops.Function, f: loops.Function) !?Edit {
    const outer = p.findFunction(f.name) orelse return null;
    if (!words(outer)) return null;
    const stack = ctx.stack != null;
    const policy: ast.FramePolicy = if (stack) .stack else .static;
    if (frames.effectivePolicy(p, f.name) != policy) return null;
    const ns = ctx.graph.nodes.items;
    const raw = ctx.graph.raw.items;
    const entry = ctx.graph.target(f.name) orelse return null;
    if (entry == 0 or ns[entry].index != f.first or ns[entry].runtime or ns[entry].zone != .code) return null;
    if (ns[entry - 1].zone != .data and !same(ns[entry - 1].text, "rts")) return null;
    const start = entry + @as(usize, if (stack) 3 else 1);
    const call = start + @as(usize, if (stack) 12 else 8);
    if (call >= ns.len or ns[call].index >= f.end or ns[call].scope != ns[entry].scope) return null;
    if (stack) {
        if (!links.guard(ns[entry + 2].text) or !ctx.referencesOnly(entry + 1, null) or !ctx.referencesOnly(entry + 2, null)) return null;
    }
    const site = Inst.parse(ns[call].text) orelse return null;
    if (site.op != .jsr or site.operand != .direct or site.operand.direct.offset != 0) return null;
    const inner = p.findFunction(site.operand.direct.name) orelse return null;
    if (!words(inner) or same(inner.name, f.name) or frames.effectivePolicy(p, inner.name) != policy or !links.calls(p, outer.body, inner.name)) return null;
    const first = ns[start].index;
    if (first != f.first + start - entry or ns[start + 5].index != first + 5) return null;
    for (raw[first + 6 .. ns[call].index]) |line| {
        const note = std.mem.trim(u8, line, " \t\r");
        if (std.mem.startsWith(u8, note, ";") and !std.mem.startsWith(u8, note, "; call input dead value ")) return null;
    }
    var src: [4]Text = undefined;
    var dst: [4]Text = undefined;
    var top: u16 = 0;
    if (ctx.stack) |arena| {
        const proof = arena.proof;
        const fp = links.singleton(proof.frame_pointer_bounds[first]) orelse return null;
        top = links.singleton(proof.stack_pointer_bounds[first]) orelse return null;
        const parent = try frames.planFunction(a, p, outer, .stack);
        const child = try frames.planFunction(a, p, inner, .stack);
        const nested = @as(u32, top) + 2;
        const end = nested + child.byte_size;
        if (fp < arena.domain.start or @as(u32, fp) + parent.byte_size != top or end > arena.domain.end or
            (links.singleton(proof.frame_pointer_bounds[ns[call].index]) orelse return null) != nested or
            (links.singleton(proof.stack_pointer_bounds[ns[call].index]) orelse return null) != end) return null;
        for (0..2) |i| {
            const x = parent.findSlot(outer.params[i].name) orelse return null;
            const y = child.findSlot(inner.params[i].name) orelse return null;
            if (x.kind != .param or y.kind != .param or x.offset != i * 2 or y.offset != i * 2 or x.size != 2 or y.size != 2) return null;
        }
        for (0..4) |i| {
            src[i] = try std.fmt.allocPrint(a, "${x:0>4}", .{fp + i});
            dst[i] = try std.fmt.allocPrint(a, "${x:0>4}", .{nested + i});
        }
        // Restore Y before either second-argument store. The following
        // immediate LDA kills NZ unconditionally before the call.
        if (imm(ns[start + 8], .lda) != @as(u8, @truncate(nested)) or !same(ns[start + 9].text, "sta zeropage_stack_fp") or
            imm(ns[start + 10], .lda) != @as(u8, @truncate(end)) or !same(ns[start + 11].text, "sta zeropage_stack_sp")) return null;
    } else {
        var loc: [4]@import("storage_model.zig").Location = undefined;
        for ([_]ast.Function{ outer, inner }, 0..) |fn_, k| {
            const slots = if (k == 0) &src else &dst;
            for (fn_.params, 0..) |arg, i| {
                const name = try std.fmt.allocPrint(a, "{s}_{s}", .{ fn_.name, arg.name });
                const obj = ctx.model.resolveObject(.{ .name = name }, 2) orelse return null;
                const owner = ctx.model.frames.items[obj.frame];
                if (!same(owner.owner, fn_.name) or owner.lower < 0x200 or owner.upper > 0xa000) return null;
                for (loc[0 .. k * 2 + i]) |other| if (!ctx.model.disjoint(obj, 2, other, 2)) return null;
                loc[k * 2 + i] = obj;
                slots[i * 2] = name;
                slots[i * 2 + 1] = try std.mem.concat(a, u8, &.{ name, "+1" });
            }
        }
    }
    const old = if (stack) [_]Text{ "lda", "sta", "lda", "sta", "ldx", "lda", "sta", "stx" } else [_]Text{ "ldx", "lda", "sta", "stx", "ldx", "lda", "sta", "stx" };
    const args = if (stack) [_]Text{ src[0], dst[0], src[1], dst[1], src[3], src[2], dst[2], dst[3] } else [_]Text{ src[1], src[0], dst[0], dst[1], src[3], src[2], dst[2], dst[3] };
    for (old, args, 0..) |op, arg, i| {
        if (!same(ns[start + i].text, try std.fmt.allocPrint(a, "{s} {s}", .{ op, arg }))) return null;
    }
    const low = try std.mem.concat(a, u8, &.{ "sta ", src[2] });
    const high = try std.mem.concat(a, u8, &.{ "stx ", src[3] });
    var found = false;
    for (ns, 0..) |n, i| {
        if (i == entry or !layout.tokenPresent(n.text, f.name)) continue;
        if (n.zone != .code or n.runtime or !same(n.text, try std.mem.concat(a, u8, &.{ "jsr ", f.name }))) return null;
        if (!supplied(ctx, i, stack, top, low, high)) return null;
        if (ctx.stack) |arena| if (links.singleton(arena.proof.frame_pointer_bounds[n.index]) != links.singleton(arena.proof.frame_pointer_bounds[first])) return null;
        for (functions) |parent| {
            if (n.index < parent.first or n.index >= parent.end) continue;
            const caller = p.findFunction(parent.name) orelse return null;
            if (!links.calls(p, caller.body, f.name)) return null;
            found = true;
            break;
        } else return null;
    }
    if (!found) return null;
    var edit = Edit{ .start = first, .lines = undefined, .stack = stack };
    for ([_]Text{ src[0], dst[0], src[1], dst[1] }, 0..) |arg, j| {
        const op: Text = if (stack) (if (j % 2 == 0) "ldy" else "sty") else (if (j % 2 == 0) "lda" else "sta");
        edit.lines[j] = try std.fmt.allocPrint(a, "    {s} {s}", .{ op, arg });
    }
    edit.lines[4] = if (stack) try std.fmt.allocPrint(a, "    ldy #${x:0>2}", .{@as(u8, @truncate(top))}) else "    tya";
    return edit;
}

pub fn rewrite(allocator: Allocator, p: ast.Program, text: Text) !?[]u8 {
    if (!image.privateProgram(p) or std.mem.indexOf(u8, text, "    bcc zeropage_stack_bias_carry_") == null or std.mem.indexOf(u8, text, "; inline asm") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try Context.buildForMode(a, p, text, true) orelse return null;
    if (!image.movable(ctx)) return null;
    const raw = ctx.graph.raw.items;
    const functions = try loops.collectFunctions(a, raw);
    for (functions.items) |f| {
        const edit = try select(a, p, ctx, functions.items, f) orelse continue;
        var out: std.Io.Writer.Allocating = .init(a);
        const map = try a.alloc(usize, raw.len - 1);
        var k: usize = 0;
        for (raw, 0..) |line, i| {
            if (i == edit.start + 5) continue;
            if (k != 0) try out.writer.writeByte('\n');
            const changed = i >= edit.start and i < edit.start + 5;
            try out.writer.writeAll(if (changed) edit.lines[i - edit.start] else line);
            map[k] = i;
            k += 1;
        }
        const final = try image.verifyMapped(a, p, ctx, out.written(), map, edit.start + 4) orelse continue;
        if (ctx.pcs[ctx.pcs.len - 1] - final.end != @as(u32, if (edit.stack) 4 else 5)) continue;
        return try allocator.dupe(u8, final.text);
    }
    return null;
}

// ADC is commutative, including carry-in and the resulting flags. Where
// every caller leaves the right operand in A/X we can add the left from
// memory instead. Installing a child frame can overwrite A but preserves X.
const Addition = struct {
    start: usize,
    low: Text,
    high: Text,
    reuse_high: bool,
};

fn incomingAdd(a: Allocator, p: ast.Program, ctx: Context, functions: []const loops.Function, f: loops.Function) !?Addition {
    const fun = p.findFunction(f.name) orelse return null;
    const stack = ctx.stack != null;
    if (!words(fun) or frames.effectivePolicy(p, f.name) != (if (stack) ast.FramePolicy.stack else ast.FramePolicy.static)) return null;
    const ns = ctx.graph.nodes.items;
    const entry = ctx.graph.target(f.name) orelse return null;
    const start = entry + @as(usize, if (stack) 2 else 1);
    if (entry == 0 or start + 9 > ns.len or ns[entry].index != f.first or ns[entry].runtime or ns[entry].zone != .code) return null;
    if (ns[entry - 1].zone != .data and !same(ns[entry - 1].text, "rts")) return null;
    if (stack and !same(ns[entry + 1].text, "ldy zeropage_stack_fp")) return null;
    const w = ns[start..][0..9];
    if (w[8].index >= f.end or w[8].scope != ns[entry].scope or w[8].index != f.first + start - entry + 8) return null;
    if (!same(w[2].text, "clc") or !same(w[5].text, "txa") or
        !(same(w[4].text, "pha") or (!stack and same(w[4].text, "tay")))) return null;

    var args: [4]Text = undefined;
    var frame_bytes: u16 = 0;
    var page: u16 = 0;
    if (ctx.stack) |arena| {
        const frame = try frames.planFunction(a, p, fun, .stack);
        frame_bytes = frame.byte_size;
        for (fun.params, 0..) |param, i| {
            const slot = frame.findSlot(param.name) orelse return null;
            if (slot.kind != .param or slot.offset != 2 * i or slot.size != 2) return null;
        }
        page = @intCast(arena.domain.start & 0xff00);
        for (&args, 0..) |*arg, i| arg.* = try std.fmt.allocPrint(a, "${x:0>4},y", .{page + i});
    } else {
        var loc: [2]@import("storage_model.zig").Location = undefined;
        for (fun.params, 0..) |param, i| {
            const name = try std.fmt.allocPrint(a, "{s}_{s}", .{ f.name, param.name });
            loc[i] = ctx.model.resolveObject(.{ .name = name }, 2) orelse return null;
            const owner = ctx.model.frames.items[loc[i].frame];
            if (!same(owner.owner, f.name) or owner.lower < 0x200 or owner.upper > 0xa000) return null;
            args[2 * i] = name;
            args[2 * i + 1] = try std.mem.concat(a, u8, &.{ name, "+1" });
        }
        if (!ctx.model.disjoint(loc[0], 2, loc[1], 2)) return null;
    }
    for ([_]usize{ 0, 1, 3, 6 }, [_]Text{ "ldx ", "lda ", "adc ", "adc " }, [_]usize{ 1, 0, 2, 3 }) |i, op, slot| {
        if (!same(w[i].text, try std.mem.concat(a, u8, &.{ op, args[slot] }))) return null;
    }
    // X now holds the other addend until overwritten.
    if (!same(w[7].text, "tax") and !(same(w[7].text, "pha") and
        same(w[8].text, try std.mem.concat(a, u8, &.{ "ldx ", args[3] })))) return null;

    // The commuted high ADC leaves X equal to the right high byte.
    // A PHA only touches the hardware stack. If a low load immediately
    // replaces N/Z, the reload after the push is redundant too.
    const reuse_high = same(w[7].text, "pha") and start + 9 < ns.len and
        ns[start + 9].index == w[8].index + 1 and ns[start + 9].index < f.end and
        same(ns[start + 9].text, try std.mem.concat(a, u8, &.{ "lda ", args[2] }));
    const call = try std.mem.concat(a, u8, &.{ "jsr ", f.name });
    var found = false;
    for (ns, 0..) |n, i| {
        if (i == entry or !layout.tokenPresent(n.text, f.name)) continue;
        if (n.zone != .code or n.runtime or !same(n.text, call)) return null;
        var end = i;
        var low = args[2];
        var high = args[3];
        if (ctx.stack) |arena| {
            const fp = links.singleton(arena.proof.frame_pointer_bounds[n.index]) orelse return null;
            const sp = links.singleton(arena.proof.stack_pointer_bounds[n.index]) orelse return null;
            if (fp < arena.domain.start or sp > arena.domain.end or @as(u32, fp) + frame_bytes != sp or (fp & 0xff00) != page or (fp & 255) > 252) return null;
            low = try std.fmt.allocPrint(a, "${x:0>4}", .{fp + 2});
            high = try std.fmt.allocPrint(a, "${x:0>4}", .{fp + 3});
            if (i >= 4 and same(ns[i - 1].text, "sta zeropage_stack_sp")) {
                if (imm(ns[i - 2], .lda) != @as(u8, @truncate(sp)) or !same(ns[i - 3].text, "sta zeropage_stack_fp") or imm(ns[i - 4], .lda) != @as(u8, @truncate(fp))) return null;
                end -= 4;
            }
        }
        if (end < 2 or ns[end - 2].scope != n.scope or !same(ns[end - 2].text, try std.mem.concat(a, u8, &.{ "sta ", low })) or
            !same(ns[end - 1].text, try std.mem.concat(a, u8, &.{ "stx ", high }))) return null;
        for (ns[end - 2 .. i], end - 2..) |line, j| {
            for (ctx.graph.raw.items[line.index + 1 .. ns[j + 1].index]) |note| {
                if (!std.mem.startsWith(u8, std.mem.trim(u8, note, " \t\r"), "; call input dead value ")) return null;
            }
        }
        for (functions) |parent| {
            if (ns[end - 2].index < parent.first or n.index >= parent.end) continue;
            const caller = p.findFunction(parent.name) orelse return null;
            if (!links.calls(p, caller.body, f.name)) return null;
            found = true;
            break;
        } else return null;
    }
    if (!found) return null;
    return .{ .start = w[0].index, .reuse_high = reuse_high, .low = try std.mem.concat(a, u8, &.{ "    adc ", args[0] }), .high = try std.mem.concat(a, u8, &.{ "    adc ", args[1] }) };
}

pub fn addition(allocator: Allocator, p: ast.Program, text: Text) !?[]u8 {
    if (!image.privateProgram(p) or std.mem.indexOf(u8, text, "    txa\n    adc ") == null or std.mem.indexOf(u8, text, "; inline asm") != null) return null;
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const ctx = try Context.buildForMode(a, p, text, true) orelse return null;
    if (!image.movable(ctx)) return null;
    const raw = ctx.graph.raw.items;
    const functions = try loops.collectFunctions(a, raw);
    const prefix: usize = if (ctx.stack != null) 1 else 2;
    for (functions.items) |f| {
        const edit = try incomingAdd(a, p, ctx, functions.items, f) orelse continue;
        // Try both layouts if deleting the extra load introduces a
        // new branch page crossing. Keep the original entry proof.
        var reuse = edit.reuse_high;
        while (true) {
            if (try renderAdd(a, p, ctx, edit, prefix, reuse)) |text_out| return try allocator.dupe(u8, text_out);
            if (!reuse) break;
            reuse = false;
        }
    }
    return null;
}

fn renderAdd(a: Allocator, p: ast.Program, ctx: Context, edit: Addition, prefix: usize, reuse: bool) !?Text {
    const raw = ctx.graph.raw.items;
    const removed = prefix + @as(usize, @intFromBool(reuse));
    var out: std.Io.Writer.Allocating = .init(a);
    const map = try a.alloc(usize, raw.len - removed);
    var k: usize = 0;
    for (raw, 0..) |line, i| {
        if (i >= edit.start and i < edit.start + prefix) continue;
        if (reuse and i == edit.start + 8) continue;
        if (k != 0) try out.writer.writeByte('\n');
        // Bind each commuted ADC to the old read of that same byte
        // for the independent width, frame and access-range check.
        const low = prefix == 2 and i == edit.start + 3;
        const high = i == edit.start + 6;
        map[k] = if (high) edit.start else if (low) edit.start + 1 else i;
        try out.writer.writeAll(if (high) edit.high else if (low) edit.low else line);
        k += 1;
    }
    const final = try image.verifyShortening(a, p, ctx, out.written(), map) orelse return null;
    if (ctx.pcs[ctx.pcs.len - 1] - final.end == removed * 3) return final.text;
    return null;
}
