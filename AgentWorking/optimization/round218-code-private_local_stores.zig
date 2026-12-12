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
const closed = @import("readonly_parameter_alias.zig");
const purity = @import("scalar_purity.zig");
const cfg = @import("cfg_dead_values.zig");
const reachability = @import("reachability.zig");

const Mode = enum { general, real_parameters, late_parameters, fixed_pointer_locals, late_const_locals, late_scalar_locals };

const ParameterSite = struct { caller: []const u8, index: usize, real_call: bool = false, span: ?closed.Span = null };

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
    local_span: ?closed.Span = null,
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
    return rewriteForStorage(a, program, assembly, false, .general);
}

/// Reuse the complete unread-local proof, then reclaim only a canonical,
/// exact-width standalone allocation. The source identity remains in comments;
/// no assembler symbol claims an address for an object without storage.
pub fn rewriteWithStorage(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteForStorage(a, program, assembly, true, .general);
}

/// After entry forwarding, a real callee may no longer read its byte formal.
/// Keep its actual entry/call and producers; reclaim only the complete unread
/// byte published immediately before the unique private JSR.
pub fn rewriteRealParametersWithStorage(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    return rewriteForStorage(a, program, assembly, true, .real_parameters);
}

pub fn rewriteLateParametersWithStorage(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; zeropage_inline_begin function=") == null or
        std.mem.indexOf(u8, assembly, "; inline asm") != null or program.zeropage_options.stack != null or
        program.zeropage_options.abi.default_frame != .static) return null;
    for (program.functions) |f| if (frames.effectivePolicy(program, f.name) != .static) return null;
    return rewriteForStorage(a, program, assembly, true, .late_parameters);
}

/// Late scalar snapshots retain original declared type and complete source
/// words; this mode never treats an inferred or pointer binding as an integer.
fn scalarLocal(function: ast.Function, slot: frames.FrameSlot, immutable: bool) ?[]const u8 {
    if (slot.kind != .local) return null;
    switch (slot.ty) {
        .bool, .u8, .i8, .u16, .i16, .usize => {},
        else => return null,
    }
    for (function.body) |stmt| {
        if (stmt != .var_decl or !std.mem.eql(u8, stmt.var_decl.name, slot.name)) continue;
        const declaration = stmt.var_decl;
        const ty = declaration.ty orelse return null;
        if ((immutable and declaration.mutable) or std.meta.activeTag(ty) != std.meta.activeTag(slot.ty)) return null;
        return declaration.name;
    }
    return null;
}

pub fn rewriteLateConstLocalsWithStorage(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; zeropage_inline_begin function=") == null or
        std.mem.indexOf(u8, assembly, "; inline asm") != null or program.zeropage_options.stack != null or
        program.zeropage_options.abi.default_frame != .static) return null;
    for (program.functions) |f| if (frames.effectivePolicy(program, f.name) != .static) return null;
    return rewriteForStorage(a, program, assembly, true, .late_const_locals);
}

/// Complete assignments to unread mutable scalar locals need no storage.
/// Keep their original AST mutability/type and publish every actual assignment.
pub fn rewriteLateScalarLocalsWithStorage(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; inline asm") != null or program.zeropage_options.stack != null or
        program.zeropage_options.abi.default_frame != .static) return null;
    for (program.functions) |f| if (frames.effectivePolicy(program, f.name) != .static) return null;
    return rewriteForStorage(a, program, assembly, true, .late_scalar_locals);
}

// Locals in a retained real body have no call-site publication requirement.
// Seal the whole body instead: unique private JSR/entry, terminal body and
// predecessor, and no external use of any interior label or entry alias.
fn realLocalSpan(graph: layout.Analysis, name: []const u8) ?closed.Span {
    const site = realCallSite(graph, name) orelse return null;
    var begin: ?usize = null;
    var end: ?usize = null;
    var active = false;
    var first: ?usize = null;
    var last: ?machine.Instruction = null;
    var predecessor: ?machine.Instruction = null;
    for (graph.raw.items, 0..) |raw, at| {
        const text = std.mem.trim(u8, raw, " \t\r");
        if (storage.sectionOwner(text, "code")) |owner| {
            if (std.mem.eql(u8, owner, name)) {
                if (begin != null) return null;
                begin = at;
                active = true;
            }
        } else if (active and std.mem.startsWith(u8, text, "; zeropage_section_end ")) {
            end = at;
            active = false;
        }
        if (text.len == 0 or text[0] == ';') continue;
        if (active and first == null) first = at;
        if (machine.Instruction.parse(text)) |inst| {
            if (active) last = inst else if (begin == null) predecessor = inst;
        }
    }
    const b = begin orelse return null;
    const e = end orelse return null;
    const entry = layout.label(std.mem.trim(u8, graph.raw.items[first orelse return null], " \t\r")) orelse return null;
    if (!std.mem.eql(u8, entry, name)) return null;
    const terminal = last orelse return null;
    if (terminal.op != .rts and terminal.op != .jmp) return null;
    if (predecessor) |inst| if (inst.op != .rts and inst.op != .jmp) return null;
    for (graph.raw.items[b + 1 .. e], b + 1..) |raw, at| {
        const label = layout.label(std.mem.trim(u8, raw, " \t\r")) orelse continue;
        for (graph.raw.items, 0..) |other, index| {
            if (index > b and index < e) continue;
            const text = std.mem.trim(u8, other, " \t\r");
            if (text.len == 0 or text[0] == ';' or !layout.tokenPresent(text, label)) continue;
            if (at == first.? and index == site.index) continue;
            return null;
        }
    }
    return .{ .caller = name, .physical = name, .begin = b, .end = e };
}

pub fn logicalOwner(a: std.mem.Allocator, lines: []const []const u8, at: usize) !?[]const u8 {
    var stack: std.ArrayList([]const u8) = .empty;
    defer stack.deinit(a);
    for (lines[0..at]) |raw| {
        const text = std.mem.trim(u8, raw, " \t\r");
        if (storage.sectionOwner(text, "code")) |owner| {
            if (stack.items.len != 0) return null;
            try stack.append(a, owner);
        } else if (std.mem.startsWith(u8, text, "; zeropage_section_end ") and stack.items.len != 0) {
            if (stack.items.len != 1) return null;
            _ = stack.pop();
        } else if (std.mem.startsWith(u8, text, "; zeropage_inline_begin function=")) {
            if (stack.items.len == 0) return null;
            try stack.append(a, text["; zeropage_inline_begin function=".len..]);
        } else if (std.mem.startsWith(u8, text, "; zeropage_inline_end function=")) {
            if (stack.items.len < 2 or !std.mem.eql(u8, stack.items[stack.items.len - 1], text["; zeropage_inline_end function=".len..])) return null;
            _ = stack.pop();
        }
    }
    return if (stack.items.len != 0) stack.items[stack.items.len - 1] else null;
}

/// Pointer cells keep their declared pointer type; only immutable, explicitly
/// typed top-level declarations with a literal near address enter this mode.
fn fixedPointerLocal(function: ast.Function, slot: frames.FrameSlot) ?u16 {
    if (slot.kind != .local or slot.size != 2 or slot.ty != .pointer) return null;
    for (function.body) |stmt| {
        if (stmt != .var_decl) continue;
        const declaration = stmt.var_decl;
        if (!std.mem.eql(u8, declaration.name, slot.name)) continue;
        const ty = declaration.ty orelse return null;
        if (declaration.mutable or ty != .pointer or declaration.init != .ptr_from_int) return null;
        const one = ty.pointer;
        const two = slot.ty.pointer;
        if (one.is_volatile != two.is_volatile or one.is_many != two.is_many or std.meta.activeTag(one.child) != std.meta.activeTag(two.child)) return null;
        switch (one.child) {
            .scalar => |kind| if (kind != two.child.scalar) return null,
            .custom => |name| if (!std.mem.eql(u8, name, two.child.custom)) return null,
        }
        const value = declaration.init.ptr_from_int.*;
        return if (value == .value and value.value == .int) value.value.int else null;
    }
    return null;
}

pub fn rewriteFixedPointerLocalsWithStorage(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    if (std.mem.indexOf(u8, assembly, "; inline asm") != null) return null;
    return rewriteForStorage(a, program, assembly, true, .fixed_pointer_locals);
}

fn rewriteForStorage(a: std.mem.Allocator, program: ast.Program, assembly: []const u8, reclaim: bool, mode: Mode) !?[]u8 {
    const pointer_only = mode == .fixed_pointer_locals;
    const real_only = mode == .real_parameters;
    const late_only = mode == .late_parameters;
    const const_only = mode == .late_const_locals;
    const scalar_only = mode == .late_scalar_locals;
    const closed_mode = late_only or const_only or scalar_only;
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
    var source_purity: ?purity.Analysis = if (closed_mode) try purity.Analysis.init(a, program) else null;
    defer if (source_purity) |*p| p.deinit();
    var source_query: ?cfg.OutputQuery = if (closed_mode) try cfg.OutputQuery.initWithSourceConsumers(a, assembly) else null;
    defer if (source_query) |*q| q.deinit();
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
        const late_span: ?closed.Span = if (closed_mode) blk: {
            if (reachability.rootReason(program, function) != null or (late_only and function.params.len == 0)) continue;
            const span = (try closed.closedSpan(a, program, graph.raw.items, function.name)) orelse
                (if (scalar_only) realLocalSpan(graph, function.name) else null) orelse continue;
            if (!try source_purity.?.isPure(function.name)) continue;
            break :blk span;
        } else null;
        var plan = frames.planFunction(a, program, function, .static) catch |err| switch (err) {
            error.OutOfMemory => return err,
            else => continue, // Unsupported proof shape is not a language error.
        };
        defer plan.deinit(a);
        var parameter_site = if (late_span) |span| ParameterSite{ .caller = span.caller, .index = span.begin, .span = span } else if (!real_only and reachability.rootReason(program, function) == null) inlinedSite(graph, function.name) else null;
        if (parameter_site == null and real_parameters and reachability.rootReason(program, function) == null)
            parameter_site = realCallSite(graph, function.name);
        if (parameter_site) |site| {
            if (program.findFunction(site.caller) == null or frames.effectivePolicy(program, site.caller) != .static) parameter_site = null;
        }
        for (plan.slots) |slot| {
            if ((real_only or late_only) and slot.kind != .param) continue;
            const binding = if (const_only or scalar_only) scalarLocal(function, slot, const_only) orelse continue else slot.name;
            if (pointer_only and fixedPointerLocal(function, slot) == null) continue;
            const parameter = slot.kind == .param;
            if ((slot.kind != .local and !parameter) or (parameter and parameter_site == null) or slot.size == 0 or slot.size > 2) continue;
            if (parameter and parameter_site.?.real_call and slot.size != 1) continue;
            switch (slot.ty) {
                .pointer => if (!pointer_only) continue,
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
            if ((late_only or pointer_only or const_only or scalar_only) and closed.allocation(graph, model, label, location, @intCast(slot.size)) == null) {
                a.free(label);
                continue;
            }
            try locals.append(a, .{ .owner = function.name, .binding = binding, .label = label, .location = location, .width = slot.size, .parameter = if (parameter) parameter_site else null, .local_span = if (const_only or scalar_only) late_span else null });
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
                                if (local.local_span) |span| {
                                    const owner = (try logicalOwner(a, graph.raw.items, index)) orelse {
                                        local.dead = false;
                                        continue;
                                    };
                                    if (index <= span.begin or index >= span.end or !std.mem.eql(u8, owner, local.owner)) local.dead = false;
                                }
                                if (local.parameter) |site| {
                                    if (user_asm or caller == null or !std.mem.eql(u8, caller.?, if (site.span) |span| span.physical orelse return null else site.caller) or index >= site.index) local.dead = false;
                                    if (late_only) {
                                        const owner = (try logicalOwner(a, graph.raw.items, index)) orelse {
                                            local.dead = false;
                                            continue;
                                        };
                                        if (!std.mem.eql(u8, owner, site.caller)) local.dead = false;
                                    }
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
    if (pointer_only or const_only or scalar_only) for (locals.items) |*local| {
        if (!local.dead) continue;
        if ((if (scalar_only) local.byte_writes[0] == 0 else local.byte_writes[0] != 1) or
            (local.width == 2 and local.byte_writes[1] != local.byte_writes[0]))
        {
            local.dead = false;
            continue;
        }
        var first: ?usize = null;
        var packets: usize = 0;
        for (graph.raw.items, 0..) |raw, index| {
            const text = std.mem.trim(u8, raw, " \t\r");
            if (std.mem.startsWith(u8, text, "; zeropage_readonly_parameter_") and layout.tokenPresent(text, local.label)) local.dead = false;
            if ((const_only or scalar_only) and std.mem.startsWith(u8, text, "; zeropage_") and layout.tokenPresent(text, local.label)) local.dead = false;
            const op = machine.Instruction.parse(text) orelse continue;
            if (op.op == .sta and op.operand == .direct and op.operand.direct.offset == 0 and std.mem.eql(u8, op.operand.direct.name, local.label)) {
                first = index;
                packets += 1;
                if (scalar_only and local.width == 2) {
                    const high = if (index + 1 < graph.raw.items.len) machine.Instruction.parse(std.mem.trim(u8, graph.raw.items[index + 1], " \t\r")) else null;
                    if (high == null or high.?.op != .stx or high.?.operand != .direct or
                        high.?.operand.direct.offset != 1 or !std.mem.eql(u8, high.?.operand.direct.name, local.label)) local.dead = false;
                }
            }
        }
        if (scalar_only and packets != local.byte_writes[0]) local.dead = false;
        const low = first orelse {
            local.dead = false;
            continue;
        };
        if (local.width == 2 and low + 1 >= graph.raw.items.len) {
            local.dead = false;
            continue;
        }
        if (local.width == 2) {
            const high = machine.Instruction.parse(std.mem.trim(u8, graph.raw.items[low + 1], " \t\r")) orelse {
                local.dead = false;
                continue;
            };
            if (high.op != .stx or high.operand != .direct or high.operand.direct.offset != 1 or !std.mem.eql(u8, high.operand.direct.name, local.label)) local.dead = false;
        }
        const owner = (try logicalOwner(a, graph.raw.items, low)) orelse {
            local.dead = false;
            continue;
        };
        if (!std.mem.eql(u8, owner, local.owner)) local.dead = false;
    };
    if (late_only) for (locals.items) |*local| {
        if (!local.dead or local.parameter == null) continue;
        var first: ?usize = null;
        for (graph.raw.items, 0..) |raw, index| {
            const text = std.mem.trim(u8, raw, " \t\r");
            if (std.mem.startsWith(u8, text, "; zeropage_readonly_parameter_") and layout.tokenPresent(text, local.label)) local.dead = false;
            const inst = machine.Instruction.parse(text) orelse continue;
            if (inst.op == .sta and inst.operand == .direct and inst.operand.direct.offset == 0 and std.mem.eql(u8, inst.operand.direct.name, local.label)) first = index;
        }
        const stores = first orelse {
            local.dead = false;
            continue;
        };
        if (local.width == 2) {
            if (stores + 1 >= graph.raw.items.len) {
                local.dead = false;
                continue;
            }
            const high = machine.Instruction.parse(std.mem.trim(u8, graph.raw.items[stores + 1], " \t\r")) orelse {
                local.dead = false;
                continue;
            };
            if (high.op != .stx or high.operand != .direct or high.operand.direct.offset != 1 or !std.mem.eql(u8, high.operand.direct.name, local.label)) local.dead = false;
        }
        if (!closed.closedWindow(graph, model, &source_query.?, local.parameter.?.span.?, null, local.location, stores, @intCast(local.width))) local.dead = false;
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

const test_a = std.testing.allocator;
const test_parser = @import("../../parser.zig");
const packet_head = "* = $2000\n; zeropage_section_begin owner=function:run kind=code\nrun:\n    ldx #129\n    lda #3\n    sta leaf_value\n    stx leaf_value+1\n";
const packet_body = "; zeropage_inline_begin function=leaf\n    clc\n    adc #1\n    bcc unread_done\n    inx\nunread_done:\n; zeropage_inline_end function=leaf\n";
const packet_tail = "    rts\n; zeropage_section_end owner=function:run kind=code\n; zeropage_section_begin owner=function:leaf kind=static_frame\nleaf_value:\n    .word 0\n; zeropage_section_end owner=function:leaf kind=static_frame\n";
const packet_source = "fn leaf(value:u16)u16{return value+1;}fn run()u16{return leaf(0x8103);}fn benchmark()callconv(.static)void{_=run();}export fn main()void{benchmark();}";
fn packetCheck(source_text: []const u8, assembly: []const u8, want: bool, caller: []const u8) !void {
    const parsed = try test_parser.parseSource(test_a, source_text);
    defer parsed.deinit(test_a);
    const full = try std.mem.replaceOwned(u8, test_a, assembly, "* = $2000\n", "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr run\n    rts\n; zeropage_section_end owner=function:main kind=code\n");
    defer test_a.free(full);
    const result = try rewriteLateParametersWithStorage(test_a, parsed.program, full);
    defer if (result) |s| test_a.free(s);
    try std.testing.expectEqual(want, result != null);
    if (result) |s| {
        const event = try std.fmt.allocPrint(test_a, "caller={s} owner=leaf binding=value label=leaf_value byte=0 register=a", .{caller});
        defer test_a.free(event);
        try std.testing.expect(std.mem.indexOf(u8, s, event) != null);
        try std.testing.expect(std.mem.indexOf(u8, s, "leaf_value:\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, s, "    sta leaf_value\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, s, "readonly_parameter_") == null);
        // The pass only removes declarations and stores; producers and flags stay.
        try std.testing.expect(std.mem.indexOf(u8, s, "    lda #3\n") != null);
    }
}
test "late unread parameter storage retains actual word publications and CPU producers" {
    try packetCheck(packet_source, packet_head ++ packet_body ++ packet_tail, true, "run");
}
test "late unread word rejects partial snapshots reads clobbers aliases and outside entries" {
    const input = packet_head ++ packet_body ++ packet_tail;
    for ([_][2][]const u8{
        .{ "    stx leaf_value+1\n", "" },
        .{ "    stx leaf_value+1", "    sty leaf_value+1" },
        .{ "    stx leaf_value+1", "    nop\n    stx leaf_value+1" },
        .{ "    adc #1", "    adc leaf_value" },
        .{ "    adc #1", "    adc leaf_value+1" },
        .{ "    adc #1", "    inc leaf_value" },
        .{ "run:\n", "run:\n    jmp unread_done\n" },
        .{ "    adc #1", "    pha\n    pla\n    adc #1" },
        .{ "    adc #1", "    sed\n    adc #1" },
        .{ "leaf_value:\n", "leaf_value:\nextra_alias:\n" },
        .{ "    .word 0", "    .byte 0" },
        .{ "    adc #1", "    lda #<leaf_value\n    adc #1" },
    }) |edit| {
        const text = try std.mem.replaceOwned(u8, test_a, input, edit[0], edit[1]);
        defer test_a.free(text);
        try packetCheck(packet_source, text, false, "run");
    }
}
test "late unread storage retains complete types public configured and impure roots" {
    const input = packet_head ++ packet_body ++ packet_tail;
    for ([_][2][]const u8{
        .{ "fn leaf", "export fn leaf" },
        .{ "fn leaf(value:u16)u16", "fn leaf(value:u16)callconv(.static)u16" },
        .{ "return value+1;", "const p:*volatile u8=@ptrFromInt(0xc100);_=p.*;return value+1;" },
        .{ "value:u16", "value:u8" },
    }) |edit| {
        const text = try std.mem.replaceOwned(u8, test_a, packet_source, edit[0], edit[1]);
        defer test_a.free(text);
        try packetCheck(text, input, false, "run");
    }
    const referenced = input ++ "; zeropage_readonly_parameter_alias caller=run owner=other binding=x label=other_x actual=leaf_value width=2\n";
    try packetCheck(packet_source, referenced, false, "run");
}
test "late unread parameter uses nested logical caller rather than physical owner" {
    const source_text = "fn leaf(value:u8)u8{return value+1;}fn outer()u8{return leaf(3);}fn run()u8{return outer();}fn benchmark()callconv(.static)void{_=run();}export fn main()void{benchmark();}";
    const input = "* = $2000\n; zeropage_section_begin owner=function:run kind=code\nrun:\n; zeropage_inline_begin function=outer\n    lda #3\n    sta leaf_value\n; zeropage_inline_begin function=leaf\n    clc\n    adc #1\n; zeropage_inline_end function=leaf\n; zeropage_inline_end function=outer\n    rts\n; zeropage_section_end owner=function:run kind=code\n; zeropage_section_begin owner=function:leaf kind=static_frame\nleaf_value:\n    .byte 0\n; zeropage_section_end owner=function:leaf kind=static_frame\n";
    try packetCheck(source_text, input, true, "outer");
    const unbalanced = try std.mem.replaceOwned(u8, test_a, input, "inline_end function=leaf", "inline_end function=outer");
    defer test_a.free(unbalanced);
    try packetCheck(source_text, unbalanced, false, "outer");
    const wrong_caller = try std.mem.replaceOwned(u8, test_a, input, "    sta leaf_value", "; zeropage_inline_begin function=run\n    sta leaf_value\n; zeropage_inline_end function=run");
    defer test_a.free(wrong_caller);
    try packetCheck(source_text, wrong_caller, false, "outer");
}

test "late unread parameter widths cover signed size and enum scalars" {
    for ([_][]const u8{ "i16", "usize" }) |ty| {
        const text = try std.mem.replaceOwned(u8, test_a, packet_source, "u16", ty);
        defer test_a.free(text);
        try packetCheck(text, packet_head ++ packet_body ++ packet_tail, true, "run");
    }
    const byte_input = "* = $2000\n; zeropage_section_begin owner=function:run kind=code\nrun:\n    lda #3\n    sta leaf_value\n; zeropage_inline_begin function=leaf\n; zeropage_inline_end function=leaf\n    rts\n; zeropage_section_end owner=function:run kind=code\n; zeropage_section_begin owner=function:leaf kind=static_frame\nleaf_value:\n    .byte 0\n; zeropage_section_end owner=function:leaf kind=static_frame\n";
    for ([_][]const u8{ "u8", "i8" }) |ty| {
        const text = try std.fmt.allocPrint(test_a, "fn leaf(value:{s}){s}{{return value;}}fn run(){s}{{return leaf(3);}}fn benchmark()callconv(.static)void{{_=run();}}export fn main()void{{benchmark();}}", .{ ty, ty, ty });
        defer test_a.free(text);
        try packetCheck(text, byte_input, true, "run");
    }
    const enum_source = "const Cell=enum(u8){a=3,b=4};fn leaf(value:Cell)Cell{return value;}fn run()Cell{return leaf(.a);}fn benchmark()callconv(.static)void{_=run();}export fn main()void{benchmark();}";
    try packetCheck(enum_source, byte_input, true, "run");
    const bool_source = "fn leaf(value:bool)bool{return value;}fn run()bool{return leaf(true);}fn benchmark()callconv(.static)void{_=run();}export fn main()void{benchmark();}";
    const bool_input = try std.mem.replaceOwned(u8, test_a, byte_input, "    lda #3\n", "    lda #3\n    lda #1\n");
    defer test_a.free(bool_input);
    try packetCheck(bool_source, bool_input, true, "run");
}

const pointer_source = "fn f()void{const p:*volatile u8=@ptrFromInt(0xc100);_=p.*;}export fn main()void{f();}";
const pointer_head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n";
const pointer_packet = "    ldx #193\n    lda #0\n    sta f_p\n    stx f_p+1\n";
const pointer_tail = "    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_p:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
fn pointerCheck(source_text: []const u8, body: []const u8, want: bool) !void {
    const parsed = try test_parser.parseSource(test_a, source_text);
    defer parsed.deinit(test_a);
    const input = try std.mem.concat(test_a, u8, &.{ pointer_head, body, pointer_tail });
    defer test_a.free(input);
    const output = try rewriteFixedPointerLocalsWithStorage(test_a, parsed.program, input);
    defer if (output) |s| test_a.free(s);
    try std.testing.expectEqual(want, output != null);
    if (output) |text| {
        try std.testing.expect(std.mem.indexOf(u8, text, "\nf_p:\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, text, "zeropage_elided_static_local owner=f binding=p label=f_p width=2") != null);
        try std.testing.expect(std.mem.indexOf(u8, text, "zeropage_private_local_store owner=f binding=p label=f_p byte=0 register=a") != null);
        try std.testing.expect(std.mem.indexOf(u8, text, "zeropage_private_local_store owner=f binding=p label=f_p byte=1 register=x") != null);
        try std.testing.expect(std.mem.indexOf(u8, text, "    ldx #193\n    lda #0\n") != null);
    }
}
test "fixed pointer locals retain full near pointer qualifiers and actual publications" {
    for ([_][]const u8{ "*u8", "*volatile u8", "*u16", "[*]volatile u8" }) |ty| {
        const text = try std.fmt.allocPrint(test_a, "const Pair=struct{{value:u8}};fn f()void{{const p:{s}=@ptrFromInt(0xc100);_=p.*;}}export fn main()void{{f();}}", .{ty});
        defer test_a.free(text);
        try pointerCheck(text, pointer_packet ++ "    lda $c100\n", true);
    }
}
test "fixed pointer locals reject mutable computed dynamic and parameter values" {
    for ([_][2][]const u8{
        .{ "const p:", "var p:" },
        .{ "@ptrFromInt(0xc100)", "@ptrFromInt(0xc100+1)" },
    }) |edit| {
        const text = try std.mem.replaceOwned(u8, test_a, pointer_source, edit[0], edit[1]);
        defer test_a.free(text);
        try pointerCheck(text, pointer_packet, false);
    }
    const dynamic = "fn f(address:u16)void{const p:*volatile u8=@ptrFromInt(address);_=p;}export fn main()void{f(0xc100);}";
    try pointerCheck(dynamic, pointer_packet, false);
    try pointerCheck("fn f(p:*volatile u8)void{_=p.*;}export fn main()void{f(@ptrFromInt(0xc100));}", pointer_packet, false);
}
test "fixed pointer locals retain every read alias and complete initialization packet" {
    for ([_][]const u8{
        pointer_packet ++ "    lda f_p\n",
        pointer_packet ++ "    ldx f_p+1\n",
        pointer_packet ++ "    inc f_p\n",
        pointer_packet ++ "    sta f_p\n",
        "    ldx #193\n    lda #0\n    sta f_p\n",
        "    ldx #193\n    lda #0\n    sta f_p\n    tax\n    stx f_p+1\n",
        pointer_packet ++ "; zeropage_readonly_parameter_alias caller=f owner=child binding=x label=child_x actual=f_p width=2\n",
        pointer_packet ++ "address_escape = f_p\n",
        pointer_packet ++ "    ldx $c100\n    lda $2000,x\n",
    }) |body| try pointerCheck(pointer_source, body, false);
    try pointerCheck(pointer_source, pointer_packet ++ "    ldx $c100\n    lda $c200\n", true);
    try pointerCheck(pointer_source, pointer_packet ++ "    ldx $c100\n    lda $c200,x\n", false);
}
test "fixed pointer locals preserve public ownership inline asm and source packet boundaries" {
    const exported = try std.mem.replaceOwned(u8, test_a, pointer_source, "fn f()", "export fn f()");
    defer test_a.free(exported);
    try pointerCheck(exported, pointer_packet, false);
    try pointerCheck(pointer_source, "; inline asm\n" ++ pointer_packet ++ "; end inline asm\n", false);
    try pointerCheck(pointer_source, "; zeropage_inline_begin function=other\n" ++ pointer_packet ++ "; zeropage_inline_end function=other\n", false);
    try pointerCheck(pointer_source, "    ldx #193\n    lda #0\n    sta f_p\n; zeropage_private_local_store owner=f binding=other label=f_other byte=0 register=a\n    stx f_p+1\n", false);
}

const const_source = "fn leaf(value:u16)u16{const adjusted:u16=value+0x8100;return adjusted+1;}fn run()u16{return leaf(3);}export fn main()void{_=run();}";
const const_head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr run\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:run kind=code\nrun:\n; zeropage_inline_begin function=leaf\n    lda #3\n    ldx #129\n    sta leaf_adjusted\n    stx leaf_adjusted+1\n    clc\n    adc #1\n; zeropage_inline_end function=leaf\n    rts\n; zeropage_section_end owner=function:run kind=code\n; zeropage_section_begin owner=function:leaf kind=static_frame\nleaf_adjusted:\n    .word 0\n; zeropage_section_end owner=function:leaf kind=static_frame\n";
fn constCheck(src: []const u8, text: []const u8, want: bool) !void {
    const parsed = try test_parser.parseSource(test_a, src);
    defer parsed.deinit(test_a);
    const output = try rewriteLateConstLocalsWithStorage(test_a, parsed.program, text);
    defer if (output) |v| test_a.free(v);
    try std.testing.expectEqual(want, output != null);
    if (output) |v| {
        try std.testing.expect(std.mem.indexOf(u8, v, "elided_static_local owner=leaf binding=adjusted label=leaf_adjusted width=2") != null);
        try std.testing.expect(std.mem.indexOf(u8, v, "private_local_store owner=leaf binding=adjusted label=leaf_adjusted byte=0 register=a") != null);
        try std.testing.expect(std.mem.indexOf(u8, v, "private_local_store owner=leaf binding=adjusted label=leaf_adjusted byte=1 register=x") != null);
        try std.testing.expect(std.mem.indexOf(u8, v, "\nleaf_adjusted:\n") == null);
    }
}
test "late const scalar storage retains full actual word values and original local identity" {
    try constCheck(const_source, const_head, true);
}
test "late const scalar storage rejects mutable roots aliases reads and RAM source dependencies" {
    for ([_][2][]const u8{
        .{ "const adjusted:u16", "var adjusted:u16" },
        .{ "fn leaf(value:u16)u16", "fn leaf(value:u16)callconv(.static)u16" },
        .{ "fn leaf", "export fn leaf" },
    }) |r| {
        const src = try std.mem.replaceOwned(u8, test_a, const_source, r[0], r[1]);
        defer test_a.free(src);
        try constCheck(src, const_head, false);
    }
    for ([_][2][]const u8{
        .{ "    stx leaf_adjusted+1\n", "" },
        .{ "    stx leaf_adjusted+1", "    sty leaf_adjusted+1" },
        .{ "    stx leaf_adjusted+1", "    nop\n    stx leaf_adjusted+1" },
        .{ "    adc #1", "    adc leaf_adjusted" },
        .{ "leaf_adjusted:\n", "alias:\nleaf_adjusted:\n" },
        .{ "    rts\n; zeropage_section_end owner=function:run", "    lda #<leaf_adjusted\n    rts\n; zeropage_section_end owner=function:run" },
        .{ "    clc\n", "; zeropage_private_parameter_store caller=leaf owner=other binding=x label=other_x byte=0 memory=leaf_adjusted\n    clc\n" },
        .{ "    clc\n", "; zeropage_readonly_parameter_alias caller=leaf owner=other binding=x label=other_x actual=leaf_adjusted width=2\n    clc\n" },
    }) |r| {
        const text = try std.mem.replaceOwned(u8, test_a, const_head, r[0], r[1]);
        defer test_a.free(text);
        try constCheck(const_source, text, false);
    }
}

const scalar_source = "fn leaf(value:u16)u16{var adjusted:u16=value;adjusted+=1;adjusted*=2;return adjusted;}export fn main()void{_=leaf(3);}";
const scalar_head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr leaf\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:leaf kind=code\nleaf:\n";
const scalar_packet = "    lda #3\n    ldx #129\n    sta leaf_adjusted\n    stx leaf_adjusted+1\n    clc\n    adc #1\n    sta leaf_adjusted\n    stx leaf_adjusted+1\n    asl\n    sta leaf_adjusted\n    stx leaf_adjusted+1\n";
const scalar_tail = "    rts\n; zeropage_section_end owner=function:leaf kind=code\n; zeropage_section_begin owner=function:leaf kind=static_frame\nleaf_adjusted:\n    .word 0\n; zeropage_section_end owner=function:leaf kind=static_frame\n";
fn scalarCheck(src: []const u8, text: []const u8, want: bool) !void {
    const parsed = try test_parser.parseSource(test_a, src);
    defer parsed.deinit(test_a);
    const output = try rewriteLateScalarLocalsWithStorage(test_a, parsed.program, text);
    defer if (output) |v| test_a.free(v);
    try std.testing.expectEqual(want, output != null);
    if (output) |v| {
        try std.testing.expect(std.mem.indexOf(u8, v, "\nleaf_adjusted:\n") == null);
        try std.testing.expect(std.mem.indexOf(u8, v, "    sta leaf_adjusted") == null);
        try std.testing.expect(std.mem.indexOf(u8, v, "elided_static_local owner=leaf binding=adjusted label=leaf_adjusted width=2") != null);
        try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, v, "private_local_store owner=leaf binding=adjusted label=leaf_adjusted byte=0 register=a"));
        try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, v, "private_local_store owner=leaf binding=adjusted label=leaf_adjusted byte=1 register=x"));
        try std.testing.expect(std.mem.indexOf(u8, v, "    jsr leaf\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, v, "leaf:\n") != null);
    }
}
test "late scalar locals preserve every mutable assignment and retained real ABI" {
    try scalarCheck(scalar_source, scalar_head ++ scalar_packet ++ scalar_tail, true);
    for ([_][]const u8{ "i16", "usize" }) |ty| {
        const src = try std.mem.replaceOwned(u8, test_a, scalar_source, "u16", ty);
        defer test_a.free(src);
        try scalarCheck(src, scalar_head ++ scalar_packet ++ scalar_tail, true);
    }
}
test "late scalar locals reject partial assignments reads escapes and foreign entry" {
    for ([_][2][]const u8{
        .{ "    clc\n", "    sta leaf_adjusted\n    clc\n" },
        .{ "    asl\n", "    stx leaf_adjusted+1\n    asl\n" },
        .{ "    asl\n", "    lda leaf_adjusted+1\n    asl\n" },
        .{ "    asl\n", "    inc leaf_adjusted\n    asl\n" },
        .{ "    stx leaf_adjusted+1\n", "    nop\n    stx leaf_adjusted+1\n" },
        .{ "    stx leaf_adjusted+1\n", "    sty leaf_adjusted+1\n" },
        .{ "    sta leaf_adjusted\n", "    stx leaf_adjusted\n" },
        .{ "main:\n", "main:\n    jmp interior\n" },
        .{ "    asl\n", "interior:\n    asl\n" },
        .{ "    rts\n; zeropage_section_end owner=function:main", "    nop\n; zeropage_section_end owner=function:main" },
        .{ "    rts\n; zeropage_section_end owner=function:leaf", "    nop\n; zeropage_section_end owner=function:leaf" },
        .{ "    asl\n", "; zeropage_private_parameter_store caller=leaf owner=other binding=x label=other_x byte=0 memory=leaf_adjusted\n    asl\n" },
        .{ "    asl\n", "address = leaf_adjusted\n    asl\n" },
        .{ "leaf_adjusted:\n", "alias:\nleaf_adjusted:\n" },
    }) |r| {
        // An unreferenced interior label itself is harmless; make it an external address escape.
        var text = try std.mem.replaceOwned(u8, test_a, scalar_head ++ scalar_packet ++ scalar_tail, r[0], r[1]);
        defer test_a.free(text);
        if (std.mem.eql(u8, r[1], "interior:\n    asl\n")) {
            const changed = try std.mem.concat(test_a, u8, &.{ text, "escaped = interior\n" });
            test_a.free(text);
            text = changed;
        }
        try scalarCheck(scalar_source, text, false);
    }
    for ([_][2][]const u8{
        .{ "fn leaf", "export fn leaf" },
        .{ "fn leaf(value:u16)u16", "fn leaf(value:u16)callconv(.static)u16" },
        .{ "var adjusted:u16=value;", "var adjusted:u16=value;const p:*u16=&adjusted;_=p.*;" },
        .{ "var adjusted:u16=value;", "var adjusted:u16=leaf(value);" },
    }) |r| {
        const src = try std.mem.replaceOwned(u8, test_a, scalar_source, r[0], r[1]);
        defer test_a.free(src);
        try scalarCheck(src, scalar_head ++ scalar_packet ++ scalar_tail, false);
    }
}
