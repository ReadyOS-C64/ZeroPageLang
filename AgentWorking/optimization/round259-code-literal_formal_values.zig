const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const regions = @import("regional_control.zig");
const finite = @import("finite_loop_control.zig");
const loops = @import("loop_invariants.zig");
const byte_ranges = @import("byte_ranges.zig");
const origins = @import("source_access_ranges.zig");
const calls = @import("single_call_leaf.zig");
fn same(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
fn trim(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r");
}
pub const Value = struct { owner: []const u8, parameter: []const u8, location: storage.Location, word: u16 };
fn function(fs: []const loops.Function, name: []const u8) ?loops.Function {
    for (fs) |f| if (same(f.name, name)) return f;
    return null;
}
fn graphFor(a: std.mem.Allocator, ctx: regions.Context, f: loops.Function) !layout.Analysis {
    return layout.parseForSize(a, try std.mem.join(a, "\n", ctx.lines[f.first - 1 .. f.end + 1]));
}
// This function is analyzed, not rewritten. Its calls may be opaque: the
// native range engine kills every register/cell fact at an unknown call. What
// matters here is that no other native entry can bypass its unknown-state
// function entry and therefore a later literal initialization/guard.
fn rangeEntrySafe(ctx: regions.Context, f: loops.Function, graph: layout.Analysis) bool {
    if (!graph.complete or graph.nodes.items.len == 0 or !same(layout.label(graph.nodes.items[0].text) orelse return false, f.name)) return false;
    for (ctx.lines, 0..) |raw, i| {
        if (i >= f.first - 1 and i <= f.end) continue;
        const op = machine.Instruction.parse(trim(raw)) orelse continue;
        if (op.op != .jsr and op.op != .jmp and !layout.conditional(op.op)) continue;
        if (op.operand != .direct or op.operand.direct.offset != 0) continue; // complete global controls already checked.
        if (graph.target(op.operand.direct.name)) |entry| if (entry != 0) return false;
    }
    return true;
}
fn overlaps(ctx: regions.Context, loc: storage.Location, other: storage.Location) bool {
    return !ctx.model.disjoint(loc, 2, other, 1);
}
// This uses the original global source/pointer-origin certificate, never a
// parameter type or an array length as a native alias bound. Direct/numeric
// writes are additionally audited in the immutable complete native input.
fn writesOnly(a: std.mem.Allocator, ctx: regions.Context, functions: []const loops.Function, target: storage.Location, permitted: []const usize) !bool {
    const frame = ctx.model.frames.items[target.frame];
    const whole = ctx.bounds.frames[target.frame] orelse return false;
    if (!frame.valid or !frame.ordinary_ram or whole.first < 0x200 or whole.end >= 0x8000) return false;
    // Retain GLOBAL source/immediate-pointer origins. An absolute indexed
    // access does not escape: every actual write below is checked against the
    // target's real byte interval using native register bounds when needed.
    for (ctx.origin_lines) |raw| {
        if (ctx.bounds.disjointOrigins(ctx.model, &.{raw}, whole, ctx.index_bytes)) continue;
        const op = machine.Instruction.parse(trim(raw)) orelse return false;
        if (op.operand != .indexed) return false;
    }
    const physical = @import("leaf_region_layout.zig").Span{ .first = whole.first + target.offset, .end = whole.end - frame.bytes + target.offset + 2 };
    for (ctx.lines, 0..) |raw, i| {
        const op = machine.Instruction.parse(trim(raw)) orelse continue;
        const effect = op.effects();
        if (effect.memory != .write and effect.memory != .read_write) continue;
        if (std.mem.indexOfScalar(usize, permitted, i) != null) continue;
        switch (op.operand) {
            .direct => |ref| {
                if (ctx.model.resolveObject(ref, 1)) |loc| {
                    if (overlaps(ctx, target, loc)) return false;
                } else if (ctx.model.labels.get(ref.name)) |loc| {
                    // Runtime data need not be eligible constant-value RAM.
                    // Its unchanged write is safe when its actual placement
                    // enclosure stays outside the protected ordinary word.
                    const other = ctx.model.frames.items[loc.frame];
                    const span = ctx.bounds.frames[loc.frame] orelse return false;
                    const offset = @as(i64, loc.offset) + ref.offset;
                    if (!other.valid or offset < 0 or offset >= other.bytes) return false;
                    const first = @as(i64, span.first) + offset;
                    const end = @as(i64, span.end) - other.bytes + offset + 1;
                    if (!(end <= physical.first or first >= physical.end)) return false;
                } else if (ctx.bounds.runtime_data_labels.get(ref.name)) |span| {
                    const first = @as(i64, span.first) + ref.offset;
                    const end = @as(i64, span.end) + ref.offset;
                    if (first < 0 or end > 65536 or !(end <= physical.first or first >= physical.end)) return false;
                } else if (!(same(ref.name, "zeropage_ptr_tmp") and (ref.offset == 0 or ref.offset == 1))) return false;
            },
            .address => |at| if (at >= physical.first and at < physical.end) return false,
            .indexed => |ref| {
                // A canonical unsigned native indexed write must stay apart
                // from the complete target frame, including possible wrap.
                const loc = ctx.model.resolveObject(ref.base, 1) orelse return false;
                const span = ctx.bounds.frames[loc.frame] orelse return false;
                const first = @as(i64, span.first) + loc.offset;
                const end = @as(i64, span.end) + ref.base.offset + 255;
                if (first < 0x200 or end > 0x8000) return false;
                // Within a proved monotonic segment, an unsigned absolute
                // indexed write into later storage cannot reach backwards.
                const other_frame = ctx.model.frames.items[loc.frame];
                if (loc.frame > target.frame and frame.domain != 0 and other_frame.domain == frame.domain and other_frame.valid and other_frame.ordinary_ram) continue;
                if (!(end <= physical.first or first >= physical.end)) {
                    const owner = for (functions) |f| {
                        if (i >= f.first and i < f.end) break f;
                    } else return false;
                    const graph = try graphFor(a, ctx, owner);
                    if (!rangeEntrySafe(ctx, owner, graph)) return false;
                    var bounded = (try byte_ranges.analyze(a, ctx.model, ctx.bounds, &.{}, graph)) orelse return false;
                    defer bounded.deinit(a);
                    const node = for (graph.nodes.items, 0..) |n, ni| {
                        if (owner.first - 1 + n.index == i) break ni;
                    } else return false;
                    const regs = bounded.before[node] orelse return false;
                    const index = if (ref.register == machine.x) regs[1] else if (ref.register == machine.y) regs[2] else return false;
                    // A shared frame has one correlated native base even
                    // when independent placement enclosures overlap. Use its
                    // actual byte offsets, never guessed absolute addresses.
                    if (loc.frame == target.frame and ctx.model.disjoint(
                        .{ .frame = loc.frame, .offset = loc.offset + index.lo },
                        @as(u32, index.hi) - index.lo + 1,
                        target,
                        2,
                    )) continue;
                    if (@as(u64, loc.offset) + index.hi < other_frame.bytes and ctx.model.disjoint(
                        .{ .frame = loc.frame, .offset = loc.offset + index.lo },
                        @as(u32, index.hi) - index.lo + 1,
                        target,
                        2,
                    )) continue;
                    const actual_first = @as(u64, span.first) + loc.offset + index.lo;
                    const actual_end = @as(u64, span.end) - ctx.model.frames.items[loc.frame].bytes + loc.offset + index.hi + 1;
                    if (actual_end > 0x8000 or !(actual_end <= physical.first or actual_first >= physical.end)) return false;
                }
            },
            .indirect => |ref| {
                // No new pointer origin is admitted here. Only the original
                // compiler pointer carrier under the complete source/native
                // origin proof can write through a pointer. Unknown carriers,
                // hardware-page addressing and numeric aliases decline.
                if (op.op != .sta or !same(ref, "(zeropage_ptr_tmp),y")) return false;
            },
            .unknown => {
                // The effect parser deliberately leaves numeric indexed
                // addresses opaque. Recognize only canonical absolute NMOS
                // writes here, with an entire nonwrapping unsigned page.
                const t = trim(raw);
                const split = std.mem.indexOfAny(u8, t, " \t") orelse return false;
                var operand = trim(t[split..]);
                if (std.mem.startsWith(u8, operand, "@w ")) operand = trim(operand[3..]);
                const comma = std.mem.indexOfScalar(u8, operand, ',') orelse return false;
                const base = machine.integer(operand[0..comma]) orelse return false;
                const reg = trim(operand[comma + 1 ..]);
                if (base < 0x200 or base + 255 > 65535 or (!same(reg, "x") and !same(reg, "y")) or
                    !(base + 255 < physical.first or base >= physical.end)) return false;
            },
            else => return false,
        }
    }
    return true;
}
fn noControl(ns: []const layout.Line) bool {
    for (ns) |n| {
        const op = machine.Instruction.parse(n.text) orelse return false;
        if (op.op == .jsr or op.op == .jmp or op.op == .rts or layout.conditional(op.op)) return false;
    }
    return true;
}
/// Cheap necessary source shape only, never a value/effect certificate. Keep
/// this before native graph construction, including in the outer consumer.
pub fn potential(program: ast.Program, caller: ast.Function) bool {
    if (caller.exported) return false;
    for (caller.body) |stmt| {
        if (stmt != .for_stmt or stmt.for_stmt.body.len == 0 or stmt.for_stmt.body[0] != .call) continue;
        const call = stmt.for_stmt.body[0].call;
        const callee = program.findFunction(call.target) orelse continue;
        if (callee.exported or same(callee.name, caller.name) or callee.params.len != call.args.len) continue;
        for (callee.params, call.args) |param, arg| if (param.ty == .pointer and arg == .value and arg.value == .ident) return true;
    }
    return false;
}
/// Actual source/native caller loop, immutable full pointer declaration
/// and unique real call/publication. Results borrow ctx's source/model storage.
/// All formal publications and declarations stay; these are read-value facts.
pub fn collect(a: std.mem.Allocator, ctx: regions.Context) ![]const Value {
    var values: std.ArrayList(Value) = .empty;
    if (!try @import("pointer_add_forwarding.zig").permitsStoreSchedulingScratch(a, ctx.program, ctx.lines, ctx.model)) return values.toOwnedSlice(a);
    for (ctx.lines) |raw| {
        const t = trim(raw);
        if (std.mem.indexOf(u8, t, "@b ") != null or std.mem.indexOf(u8, t, "@B ") != null) return values.toOwnedSlice(a);
    }
    const functions = try loops.collectFunctions(a, ctx.lines);
    for (ctx.program.functions) |caller_source| {
        if (!potential(ctx.program, caller_source)) continue;
        const caller = function(functions.items, caller_source.name) orelse continue;
        const graph = try graphFor(a, ctx, caller);
        if (!ctx.admits(caller.name, caller.first - 1, caller.end, graph)) continue;
        const ns = graph.nodes.items;
        for (caller_source.body, 0..) |stmt, si| {
            if (stmt != .for_stmt or stmt.for_stmt.body.len == 0 or stmt.for_stmt.body[0] != .call) continue;
            const loop = stmt.for_stmt;
            const call = loop.body[0].call;
            const callee_source = ctx.program.findFunction(call.target) orelse continue;
            if (callee_source.exported or same(callee_source.name, caller.name) or callee_source.params.len != call.args.len) continue;
            const callee = function(functions.items, callee_source.name) orelse continue;
            const cg = try graphFor(a, ctx, callee);
            if (!ctx.admits(callee.name, callee.first - 1, callee.end, cg)) continue;
            // Equal argument values do not depend on a trip-count or counter
            // range. Bind the actual source loop body and complete publication
            // before its unique real call, rather than borrowing an unrelated
            // global counter-invariance certificate.
            const body = graph.target(try std.fmt.allocPrint(a, "for_{d}_body", .{loop.id})) orelse continue;
            const next = graph.target(try std.fmt.allocPrint(a, "for_{d}_next", .{loop.id})) orelse continue;
            const top = graph.target(try std.fmt.allocPrint(a, "for_{d}_top", .{loop.id})) orelse continue;
            const call_raw = calls.singleDirectCallLine(ctx.lines, callee.name) orelse continue;
            const at = for (ns, 0..) |node, i| {
                if (caller.first - 1 + node.index == call_raw) break i;
            } else continue;
            if (at <= body or at >= next or !noControl(ns[body + 1 .. at])) continue;
            for (callee_source.params, 0..) |param, pi| {
                if (param.ty != .pointer or call.args[pi] != .value or call.args[pi].value != .ident) continue;
                const arg_name = call.args[pi].value.ident;
                var declaration: ?origins.LiteralPointer = null;
                for (caller_source.body[0..si]) |previous| {
                    if (previous != .var_decl or !same(previous.var_decl.name, arg_name)) continue;
                    if (declaration != null) {
                        declaration = null;
                        break;
                    }
                    declaration = origins.fromDeclaration(ctx.program, previous.var_decl);
                }
                const origin = declaration orelse continue;
                const binding = [_]origins.Binding{.{ .name = arg_name, .origin = origin }};
                const incoming = origins.argument(ctx.program, call, pi, &binding) orelse continue;
                const source = try std.fmt.allocPrint(a, "{s}_{s}", .{ caller.name, arg_name });
                const target = try std.fmt.allocPrint(a, "{s}_{s}", .{ callee.name, param.name });
                const source_loc = ctx.model.resolveObject(.{ .name = source }, 2) orelse continue;
                const target_loc = ctx.model.resolveObject(.{ .name = target }, 2) orelse continue;
                if (!same(ctx.model.frames.items[source_loc.frame].owner, caller.name) or !same(ctx.model.frames.items[target_loc.frame].owner, callee.name) or !ctx.model.disjoint(source_loc, 2, target_loc, 2)) continue;
                // Straight-line dominating native initialization of BOTH bytes.
                var init: ?usize = null;
                for (ns[0..top], 0..) |_, i| {
                    if (i + 3 >= top) break;
                    if (finite.immediate(ns[i], .ldx, incoming.base >> 8) and finite.immediate(ns[i + 1], .lda, incoming.base & 255) and finite.direct(ns[i + 2], .sta, source, 0) and finite.direct(ns[i + 3], .stx, source, 1)) init = if (init == null) i else null;
                }
                const initialized = init orelse continue;
                if (!noControl(ns[1 .. initialized + 4])) continue;
                // Bind the complete full-word staging and publication packet.
                var producer: ?usize = null;
                var commit: ?usize = null;
                var scratch: []const u8 = "";
                for (body + 1..at) |i| {
                    if (i + 3 >= at) break;
                    if (!finite.direct(ns[i], .ldx, source, 1) or !finite.direct(ns[i + 1], .lda, source, 0)) continue;
                    const store = machine.Instruction.parse(ns[i + 2].text) orelse continue;
                    if (store.op != .sta or store.operand != .direct or store.operand.direct.offset != 0) continue;
                    const name = store.operand.direct.name;
                    const loc = ctx.model.resolveObject(.{ .name = name }, 2) orelse continue;
                    if (!same(ctx.model.frames.items[loc.frame].owner, "compiler:scratch") or !finite.direct(ns[i + 3], .stx, name, 1)) continue;
                    for (i + 4..at) |j| {
                        if (j + 3 >= at) break;
                        if (finite.direct(ns[j], .lda, name, 0) and finite.direct(ns[j + 1], .sta, target, 0) and finite.direct(ns[j + 2], .lda, name, 1) and finite.direct(ns[j + 3], .sta, target, 1)) {
                            producer = i;
                            commit = j;
                            scratch = name;
                        }
                    }
                }
                const produced = producer orelse continue;
                const committed = commit orelse continue;
                const scratch_loc = ctx.model.resolveObject(.{ .name = scratch }, 2) orelse continue;
                var stable = true;
                for (ns[produced + 4 .. committed]) |n| {
                    const op = machine.Instruction.parse(n.text) orelse {
                        stable = false;
                        break;
                    };
                    if (op.effects().memory == .write or op.effects().memory == .read_write) {
                        if (op.operand != .direct) {
                            stable = false;
                            break;
                        }
                        // Other arguments may read a record through the
                        // canonical, separately certified zero-page carrier.
                        // Those two carrier bytes cannot be argument scratch.
                        if (same(op.operand.direct.name, "zeropage_ptr_tmp") and
                            (op.operand.direct.offset == 0 or op.operand.direct.offset == 1)) continue;
                        const loc = ctx.model.resolveObject(op.operand.direct, 1) orelse {
                            stable = false;
                            break;
                        };
                        if (overlaps(ctx, scratch_loc, loc)) {
                            stable = false;
                            break;
                        }
                    }
                }
                if (!stable or !try writesOnly(a, ctx, functions.items, source_loc, &.{ caller.first - 1 + ns[initialized + 2].index, caller.first - 1 + ns[initialized + 3].index }) or !try writesOnly(a, ctx, functions.items, target_loc, &.{ caller.first - 1 + ns[committed + 1].index, caller.first - 1 + ns[committed + 3].index })) continue;
                try values.append(a, .{ .owner = callee.name, .parameter = param.name, .location = target_loc, .word = incoming.base });
            }
        }
    }
    return values.toOwnedSlice(a);
}
pub fn byte(values: []const Value, ctx: regions.Context, owner: []const u8, ref: machine.Symbol) ?u8 {
    const loc = ctx.model.resolveObject(ref, 1) orelse return null;
    for (values) |value| if (same(value.owner, owner) and loc.frame == value.location.frame and loc.offset >= value.location.offset and loc.offset < value.location.offset + 2) return @truncate(value.word >> @as(u4, @intCast(8 * (loc.offset - value.location.offset))));
    return null;
}
