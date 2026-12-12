const std = @import("std");
const ast = @import("../../ast.zig");
const machine = @import("instruction.zig");
const layout = @import("branch_layout.zig");
const storage = @import("storage_model.zig");
const frames = @import("frame_layout.zig");
const loops = @import("loop_invariants.zig");
const pointers = @import("stack_pointer_proof.zig");
const private = @import("private_stack_memory.zig");
const image = @import("unreachable_code.zig");
const reachability = @import("reachability.zig");

const ParameterSite = struct { caller: []const u8, index: usize, real_call: bool = false };

fn inlinedSite(graph: layout.Analysis, name: []const u8) ?ParameterSite {
    var caller: ?[]const u8 = null;
    var site: ?ParameterSite = null;
    var user_asm = false;
    for (graph.raw.items, 0..) |raw, index| {
        const text = std.mem.trim(u8, raw, " \t\r");
        if (std.mem.startsWith(u8, text, "; inline asm")) user_asm = true;
        if (std.mem.eql(u8, text, "; end inline asm")) {
            user_asm = false;
            continue;
        }
        if (user_asm) {
            if (text.len != 0 and text[0] != ';' and layout.tokenPresent(text, name)) return null;
            continue;
        }
        if (storage.sectionOwner(text, "code")) |owner| caller = owner;
        if (std.mem.startsWith(u8, text, "; zeropage_section_end ")) caller = null;
        const prefix = "; zeropage_inline_begin function=";
        if (std.mem.startsWith(u8, text, prefix) and std.mem.eql(u8, text[prefix.len..], name)) {
            if (site != null or caller == null or std.mem.eql(u8, caller.?, name)) return null;
            site = .{ .caller = caller.?, .index = index };
        }
        // No real entry, call, address expression, equate or other reference
        // may survive. Parameter-label prefixes are separate identifier tokens.
        if (text.len != 0 and text[0] != ';' and layout.tokenPresent(text, name)) return null;
    }
    return site;
}

// A real private entry needs a separate closed-call proof. Admit only one
// actual JSR and its one owned entry label; every other address/reference,
// including an inline site or user-assembly spelling, keeps the interface.
fn realCallSite(graph: layout.Analysis, name: []const u8) ?ParameterSite {
    var owner: ?[]const u8 = null;
    var site: ?ParameterSite = null;
    var entries: usize = 0;
    var user_asm = false;
    for (graph.raw.items, 0..) |raw, index| {
        const text = std.mem.trim(u8, raw, " \t\r");
        if (std.mem.startsWith(u8, text, "; inline asm")) user_asm = true;
        if (std.mem.eql(u8, text, "; end inline asm")) {
            user_asm = false;
            continue;
        }
        if (user_asm) {
            if (text.len != 0 and text[0] != ';' and layout.tokenPresent(text, name)) return null;
            continue;
        }
        if (storage.sectionOwner(text, "code")) |function| owner = function;
        if (std.mem.startsWith(u8, text, "; zeropage_section_end ")) owner = null;
        const prefix = "; zeropage_inline_begin function=";
        if (std.mem.startsWith(u8, text, prefix) and std.mem.eql(u8, text[prefix.len..], name)) return null;
        if (text.len == 0 or text[0] == ';' or !layout.tokenPresent(text, name)) continue;
        if (layout.label(text)) |label| if (std.mem.eql(u8, label, name)) {
            if (owner == null or !std.mem.eql(u8, owner.?, name)) return null;
            entries += 1;
            continue;
        };
        const inst = machine.Instruction.parse(text) orelse return null;
        if (inst.op != .jsr or inst.operand != .direct or inst.operand.direct.offset != 0 or
            !std.mem.eql(u8, inst.operand.direct.name, name) or site != null or owner == null or
            std.mem.eql(u8, owner.?, name)) return null;
        site = .{ .caller = owner.?, .index = index, .real_call = true };
    }
    return if (entries == 1) site else null;
}

const Local = struct {
    owner: []const u8,
    binding: []const u8,
    label: []const u8,
    location: storage.Location,
    width: u16,
    dead: bool = true,
    writes: usize = 0,
    allocation_label: ?usize = null,
    allocation_data: ?usize = null,
    parameter: ?ParameterSite = null,
    byte_writes: [2]usize = .{ 0, 0 },
};

fn plainStore(inst: machine.Instruction) bool {
    return inst.op == .sta or inst.op == .stx or inst.op == .sty;
}

fn overlaps(local: Local, other: storage.Location) bool {
    return local.location.frame == other.frame and other.offset >= local.location.offset and
        other.offset < local.location.offset + local.width;
}

fn numericDisjoint(model: *const storage.Model, local: Local, bounds: pointers.PointerBounds) bool {
    if (bounds != .known) return false;
    const frame = model.frames.items[local.location.frame];
    // Locations of symbolic objects are intervals until assembly. Checking
    // the entire containing frame also protects moved local addresses.
    return bounds.known.maximum < frame.lower or bounds.known.minimum >= frame.upper;
}

/// Remove only writes to complete, typed, ordinary, source-private static
/// locals with no remaining machine reads. Keep their allocation and all
/// producers. Comments mark exact elided assignments for debugging/proof;
/// they emit no bytes and never introduce a control entry.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteForStorage(a, program, assembly, false, false);
}

/// Reuse the complete unread-local proof, then reclaim only a canonical,
/// exact-width standalone allocation. The source identity remains in comments;
/// no assembler symbol claims an address for an object without storage.
pub fn rewriteWithStorage(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteForStorage(a, program, assembly, true, false);
}

/// After entry forwarding, a real callee may no longer read its byte formal.
/// Keep its actual entry/call and producers; reclaim only the complete unread
/// byte published immediately before the unique private JSR.
pub fn rewriteRealParametersWithStorage(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteForStorage(a, program, assembly, true, true);
}

fn rewriteForStorage(a: std.mem.Allocator, program: ast.Program, assembly: []const u8, reclaim: bool, real_only: bool) !?[]u8 {
    const options = program.zeropage_options;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0) return null;
    for (program.functions) |function| if (function.exported and !std.mem.eql(u8, function.name, "main")) return null;
    var graph = try layout.parseForSize(a, assembly);
    defer graph.deinit(a);
    if (!graph.complete) return null;
    var model = storage.Model.init(a);
    defer model.deinit();
    try model.collectWithPromotedParameters(assembly, graph.raw.items);
    // The first real-call mode is deliberately limited to all-static images.
    // Software-frame bridges and wider argument packets need their own proof.
    var real_parameters = real_only and options.abi.default_frame == .static and std.mem.indexOf(u8, assembly, "zeropage_stack_sp") == null;
    for (program.functions) |function| if (frames.effectivePolicy(program, function.name) != .static) {
        real_parameters = false;
    };
    var locals: std.ArrayList(Local) = .empty;
    defer {
        for (locals.items) |local| a.free(local.label);
        locals.deinit(a);
    }
    for (program.functions) |function| {
        if (frames.effectivePolicy(program, function.name) != .static) continue;
        var plan = frames.planFunction(a, program, function, .static) catch |err| switch (err) {
            error.OutOfMemory => return err,
            else => continue, // Unsupported proof shape is not a language error.
        };
        defer plan.deinit(a);
        var parameter_site = if (!real_only and reachability.rootReason(program, function) == null) inlinedSite(graph, function.name) else null;
        if (parameter_site == null and real_parameters and reachability.rootReason(program, function) == null)
            parameter_site = realCallSite(graph, function.name);
        if (parameter_site) |site| {
            if (program.findFunction(site.caller) == null or frames.effectivePolicy(program, site.caller) != .static) parameter_site = null;
        }
        for (plan.slots) |slot| {
            if (real_only and slot.kind != .param) continue;
            const parameter = slot.kind == .param;
            if ((slot.kind != .local and !parameter) or (parameter and parameter_site == null) or slot.size == 0 or slot.size > 2) continue;
            if (parameter and parameter_site.?.real_call and slot.size != 1) continue;
            switch (slot.ty) {
                .bool, .u8, .i8, .u16, .i16, .usize => {},
                .custom => |name| if (program.findEnum(name) == null) continue,
                else => continue,
            }
            const label = try std.fmt.allocPrint(a, "{s}_{s}", .{ function.name, slot.name });
            errdefer a.free(label);
            const location = model.resolveObject(.{ .name = label }, slot.size) orelse {
                a.free(label);
                continue;
            };
            const frame = model.frames.items[location.frame];
            if (!std.mem.eql(u8, frame.owner, function.name) or !frame.valid or !frame.ordinary_ram or frame.lower < 0x200 or frame.upper > 0xa000) {
                a.free(label);
                continue;
            }
            // Earlier lifetime coalescing can give different source objects
            // the same storage label address. Keep those writes until the
            // logical assignment proof can distinguish the source lifetimes.
            var aliases = model.labels.iterator();
            var unique = true;
            while (aliases.next()) |alias| {
                const other = alias.value_ptr.*;
                if (!std.mem.eql(u8, alias.key_ptr.*, label) and other.frame == location.frame and
                    other.offset >= location.offset and other.offset < location.offset + slot.size) unique = false;
            }
            if (!unique) {
                a.free(label);
                continue;
            }
            try locals.append(a, .{ .owner = function.name, .binding = slot.name, .label = label, .location = location, .width = slot.size, .parameter = if (parameter) parameter_site else null });
        }
    }
    if (locals.items.len == 0) return null;
    // Audit every retained direct read, not just loads in the owning helper.
    // Any non-instruction use (address constant, equate, data expression) of
    // the object's spelling escapes this first proof and keeps its stores.
    var caller: ?[]const u8 = null;
    var user_asm = false;
    for (graph.raw.items, 0..) |raw, index| {
        const text = std.mem.trim(u8, raw, " \t\r");
        if (std.mem.startsWith(u8, text, "; inline asm")) user_asm = true;
        if (std.mem.eql(u8, text, "; end inline asm")) user_asm = false;
        if (!user_asm) {
            if (storage.sectionOwner(text, "code")) |owner| caller = owner;
            if (std.mem.startsWith(u8, text, "; zeropage_section_end ")) caller = null;
        }
        if (text.len == 0 or text[0] == ';') continue;
        const inst = machine.Instruction.parse(text);
        for (locals.items) |*local| {
            if (!local.dead) continue;
            if (layout.label(text)) |label| if (std.mem.eql(u8, label, local.label)) continue;
            if (inst) |op| {
                if (op.operand == .direct) {
                    if (model.resolve(op.operand.direct, 1)) |target| {
                        if (overlaps(local.*, target)) {
                            if (plainStore(op)) {
                                local.writes += 1;
                                local.byte_writes[target.offset - local.location.offset] += 1;
                                if (local.parameter) |site| {
                                    if (user_asm or caller == null or !std.mem.eql(u8, caller.?, site.caller) or index >= site.index) local.dead = false;
                                    // A single byte immediately followed by
                                    // the real JSR has no alternate entry,
                                    // intervening producer or hidden call.
                                    if (site.real_call and index + 1 != site.index) local.dead = false;
                                }
                            } else local.dead = false;
                            continue;
                        }
                    }
                }
            }
            if (layout.tokenPresent(text, local.label)) local.dead = false;
        }
    }
    // A parameter publication must contain every declared byte exactly once
    // at the unique inline or closed real call site. Do not manufacture bits.
    for (locals.items) |*local| if (local.parameter != null) {
        for (local.byte_writes[0..local.width]) |count| if (count != 1) {
            local.dead = false;
        };
    };
    var candidates: usize = 0;
    for (locals.items) |local| if (local.dead and local.writes != 0) {
        candidates += 1;
    };
    if (candidates == 0) return null;
    if (!try image.permitsPrivateStackRewriteWithOverflowTrap(a, graph, program)) return null;
    const has_stack = std.mem.indexOf(u8, assembly, "zeropage_stack_sp") != null;
    const domain: ?private.Domain = if (has_stack) (try private.prove(a, program, graph.raw.items)) orelse return null else null;
    if (!has_stack) {
        if (options.abi.default_frame != .static) return null;
        for (options.abi.functions) |policy| if (policy.frame != .static) return null;
    }
    var functions = try loops.collectFunctions(a, graph.raw.items);
    defer functions.deinit(a);
    const proof = if (domain) |arena| try pointers.prove(a, graph, &model, arena, functions.items) else try pointers.proveStatic(a, graph, &model, functions.items);
    const certificate = proof orelse return null;
    defer certificate.deinit(a);
    for (graph.nodes.items) |node| {
        const inst = machine.Instruction.parse(node.text) orelse continue;
        // Direct cells have exact symbolic identities. Immediate and control
        // operands cannot dereference storage. Every other effective address
        // must be numerically proved disjoint from the candidate frame.
        if (inst.operand == .none or inst.operand == .immediate or inst.op == .jsr or inst.op == .jmp or layout.conditional(inst.op)) continue;
        if (inst.operand == .direct and model.resolve(inst.operand.direct, 1) != null) continue;
        for (locals.items) |*local| if (local.dead and !numericDisjoint(&model, local.*, certificate.access_bounds[node.index])) {
            local.dead = false;
        };
    }
    if (reclaim) for (locals.items) |*local| {
        if (!local.dead or local.writes == 0) continue;
        var end = model.frames.items[local.location.frame].bytes;
        var labels = model.labels.valueIterator();
        while (labels.next()) |other| {
            if (other.frame == local.location.frame and other.offset > local.location.offset)
                end = @min(end, other.offset);
        }
        if (end != local.location.offset + local.width) continue;
        for (graph.raw.items, 0..) |raw, index| {
            const label = layout.label(std.mem.trim(u8, raw, " \t\r")) orelse continue;
            if (!std.mem.eql(u8, label, local.label)) continue;
            var next = index + 1;
            while (next < graph.raw.items.len) : (next += 1) {
                const text = std.mem.trim(u8, graph.raw.items[next], " \t\r");
                if (text.len == 0 or text[0] == ';') continue;
                const canonical = if (local.width == 1) ".byte 0" else ".word 0";
                if (std.mem.eql(u8, text, canonical)) {
                    local.allocation_label = index;
                    local.allocation_data = next;
                }
                break;
            }
            break;
        }
    };
    var out: std.Io.Writer.Allocating = .init(a);
    errdefer out.deinit();
    var changed = false;
    for (graph.raw.items, 0..) |raw, index| {
        var allocation: ?Local = null;
        for (locals.items) |local| if (local.allocation_label == index or local.allocation_data == index) {
            allocation = local;
            break;
        };
        if (allocation) |local| {
            if (local.allocation_label == index) {
                try out.writer.print("    ; zeropage_elided_static_{s} owner={s} binding={s} label={s} width={d}", .{ if (local.parameter != null) "parameter" else "local", local.owner, local.binding, local.label, local.width });
            } else try out.writer.writeAll("    ; zeropage_elided_static_allocation");
            changed = true;
            if (index + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
            continue;
        }
        const inst = machine.Instruction.parse(std.mem.trim(u8, raw, " \t\r"));
        var selected: ?Local = null;
        var byte: u32 = 0;
        if (inst) |op| if (plainStore(op) and op.operand == .direct) {
            if (model.resolve(op.operand.direct, 1)) |target| for (locals.items) |local| {
                if (local.dead and overlaps(local, target)) {
                    selected = local;
                    byte = target.offset - local.location.offset;
                    break;
                }
            };
        };
        if (selected) |local| {
            const reg: u8 = if (inst.?.op == .sta) 'a' else if (inst.?.op == .stx) 'x' else 'y';
            if (local.parameter) |site| {
                try out.writer.print("    ; zeropage_private_parameter_store caller={s} owner={s} binding={s} label={s} byte={d} register={c}", .{ site.caller, local.owner, local.binding, local.label, byte, reg });
            } else try out.writer.print("    ; zeropage_private_local_store owner={s} binding={s} label={s} byte={d} register={c}", .{ local.owner, local.binding, local.label, byte, reg });
            changed = true;
        } else try out.writer.writeAll(raw);
        if (index + 1 < graph.raw.items.len) try out.writer.writeByte('\n');
    }
    if (!changed) {
        out.deinit();
        return null;
    }
    return try out.toOwnedSlice();
}
