const std = @import("std");
const ast = @import("../../ast.zig");
const placement_domains = @import("placement_domains.zig");
const reachability = @import("reachability.zig");
const types = @import("types.zig");

pub const FrameSlotKind = enum {
    param,
    local,
    hidden,
    compiler_scratch,
};

pub const FrameSlot = struct {
    name: []const u8,
    ty: ast.Type,
    kind: FrameSlotKind,
    offset: u16,
    size: u16,
    name_owned: bool = false,
};

pub const FrameLayout = struct {
    function_name: []const u8,
    policy: ast.FramePolicy,
    slots: []FrameSlot,
    byte_size: u16,
    had_reservation: bool = false,
    // The relative literal recipe retains this Y result even when no math
    // cell is allocated. It is an offset value, never a memory operand.
    math_result_offset: ?u16 = null,

    pub fn deinit(self: FrameLayout, allocator: std.mem.Allocator) void {
        for (self.slots) |slot| {
            if (slot.name_owned) allocator.free(slot.name);
        }
        if (self.slots.len != 0) allocator.free(self.slots);
    }

    pub fn findSlot(self: FrameLayout, name: []const u8) ?FrameSlot {
        return findSlotIn(self.slots, name);
    }
};

fn findSlotIn(slots: []const FrameSlot, name: []const u8) ?FrameSlot {
    for (slots) |slot| {
        if (std.mem.eql(u8, slot.name, name)) return slot;
    }
    return null;
}

pub fn effectivePolicy(program: ast.Program, function_name: []const u8) ast.FramePolicy {
    for (program.zeropage_options.abi.functions) |policy| {
        if (std.mem.eql(u8, policy.name, function_name)) return policy.frame;
    }
    return program.zeropage_options.abi.default_frame;
}

// The same decision controls bridge emission and the slots it reserves.
pub fn canForwardArguments(program: ast.Program, slots: []const FrameSlot, size: u16, params: []const ast.Param, args: []const ast.Expr) bool {
    const options = program.zeropage_options;
    const stack = options.stack orelse return false;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0 or
        stack.base < 0x0200 or stack.zp.sp < 2 or stack.zp.fp < 2 or args.len == 0 or params.len != args.len) return false;
    const end = @as(u32, stack.base) + stack.size;
    // Keep effective and wrong-page indexed reads in ordinary C64 RAM.
    if (!(end <= 0xa000 or (stack.base >= 0xc000 and end <= 0xd000))) return false;
    for (params, args) |param, arg| {
        if (arg != .value or arg.value != .ident) return false;
        const slot = findSlotIn(slots, arg.value.ident) orelse return false;
        if (slot.kind != .param and slot.kind != .local) return false;
        if (std.meta.activeTag(slot.ty) != std.meta.activeTag(param.ty)) return false;
        const width: u16 = switch (param.ty) {
            .bool, .u8, .i8 => 1,
            .u16, .i16, .usize => 2,
            .custom => |name| if (std.mem.eql(u8, slot.ty.custom, name) and program.findEnum(name) != null) 1 else return false,
            else => return false,
        };
        if (slot.size != width or @as(u32, slot.offset) + width > size) return false;
    }
    return true;
}

pub fn hasPrivateStackLayout(allocator: std.mem.Allocator, program: ast.Program) !bool {
    const options = program.zeropage_options;
    const stack = options.stack orelse return false;
    if (program.zeropage_module != null or options.modules != null or options.memory.placements.len != 0) return false;
    const end = @as(u32, stack.base) + stack.size;
    // Restrict layout changes to the standalone RAM window above BASIC ROM.
    if (stack.base < 0xc000 or end > 0xd000) return false;
    for (program.functions) |function| {
        if (function.exported and !std.mem.eql(u8, function.name, "main")) return false;
    }
    // Literal memory operations or foreign code can observe private
    // frame addresses or the compiler's zero-page stack pointers.
    return !try placement_domains.observesPrivateStack(allocator, program, .{
        .start = stack.base,
        .end = end,
    });
}

pub fn canRewritePrivateStack(allocator: std.mem.Allocator, program: ast.Program) !bool {
    const image = program.zeropage_options.image;
    return try hasPrivateStackLayout(allocator, program) and
        !try placement_domains.observesMovableImage(allocator, program, .{ .start = image.load_addr, .end = image.address_limit });
}

pub fn canElideLiteralMathScratch(allocator: std.mem.Allocator, program: ast.Program) !bool {
    return program.zeropage_options.image.load_addr >= 0x200 and
        try canRewritePrivateStack(allocator, program) and
        !try placement_domains.observesMovableImage(allocator, program, .{ .start = 0x100, .end = 0x200 });
}

pub const MathOp = enum { add, sub };
pub const LiteralMath = struct { value: ast.Expr, literal: u16, reverse: bool = false };

// Planning and emission must agree before dropping any scratch allocation.
pub fn selectLiteralMath(binary: ast.BinaryExpr, op: MathOp) ?LiteralMath {
    if (types.exprIntLiteral(binary.rhs.*)) |literal|
        return .{ .value = binary.lhs.*, .literal = literal };
    if (types.exprIntLiteral(binary.lhs.*)) |literal|
        return .{ .value = binary.rhs.*, .literal = literal, .reverse = op == .sub };
    return null;
}

pub const DirectOperand = union(enum) { literal: u16, slot: u8 };

fn numericSlot(slots: []const FrameSlot, size: u16, name: []const u8, wide: bool) ?FrameSlot {
    const slot = findSlotIn(slots, name) orelse return null;
    if (slot.kind != .param and slot.kind != .local and slot.kind != .hidden) return null;
    const numeric = if (wide) switch (slot.ty) {
        .u16, .i16, .usize => true,
        else => false,
    } else switch (slot.ty) {
        .u8, .i8 => true,
        else => false,
    };
    const width: u16 = if (wide) 2 else 1;
    if (!numeric or slot.size != width or @as(u32, slot.offset) + width > size or slot.offset > 255 - width) return null;
    return slot;
}

pub fn selectDirectMath(slots: []const FrameSlot, size: u16, lhs: []const u8, rhs: ast.Expr, wide: bool) ?DirectOperand {
    _ = numericSlot(slots, size, lhs, wide) orelse return null;
    return selectDirectMathRhs(slots, size, rhs, wide);
}

// A computed left value may already be in A/X. Use the identical source-slot
// width/kind/bounds checks without manufacturing a left source identifier.
pub fn selectDirectMathRhs(slots: []const FrameSlot, size: u16, rhs: ast.Expr, wide: bool) ?DirectOperand {
    if (rhs != .value) return null;
    return switch (rhs.value) {
        .int => |n| .{ .literal = n },
        .char => |c| if (!wide) .{ .literal = c } else null,
        .ident => |name| .{ .slot = @intCast((numericSlot(slots, size, name, wide) orelse return null).offset) },
        else => null,
    };
}

fn conditionByteOffset(slots: []const FrameSlot, size: u16, expr: ast.Expr) ?u8 {
    if (expr != .value or expr.value != .ident) return null;
    const slot = numericSlot(slots, size, expr.value.ident, false) orelse return null;
    if (slot.ty != .u8 or (slot.kind != .param and slot.kind != .local)) return null;
    return @intCast(slot.offset);
}

pub const DirectCondition = struct { lhs: u8, rhs: DirectOperand };
pub const DirectWordCompare = struct {
    lhs: u8,
    rhs: DirectOperand,
    lhs_is_byte: bool = false,
    rhs_is_byte: bool = false,
};

fn wordCompareSlot(slots: []const FrameSlot, size: u16, name: []const u8) ?FrameSlot {
    if (numericSlot(slots, size, name, true)) |slot| return slot;
    const slot = numericSlot(slots, size, name, false) orelse return null;
    // Only unsigned bytes have the virtual zero high byte. In particular,
    // signed bytes and source character conversions keep their existing path.
    return if (slot.ty == .u8) slot else null;
}

// Private scalar slots and literals are stable across these two reads. Keep
// this selection shared with scratch planning; unknown/effectful operands
// still need the general recursive staging path.
pub fn selectDirectWordCompare(slots: []const FrameSlot, size: u16, binary: ast.BinaryExpr) ?DirectWordCompare {
    if (binary.lhs.* != .value or binary.lhs.value != .ident) return null;
    const lhs = wordCompareSlot(slots, size, binary.lhs.value.ident) orelse return null;
    if (binary.rhs.* != .value) return null;
    var rhs_is_byte = false;
    const rhs: DirectOperand = switch (binary.rhs.value) {
        .int => |n| .{ .literal = n },
        .ident => |name| blk: {
            const slot = wordCompareSlot(slots, size, name) orelse return null;
            rhs_is_byte = slot.size == 1;
            break :blk .{ .slot = @intCast(slot.offset) };
        },
        else => return null,
    };
    // Pure byte comparisons retain the existing byte condition/value path.
    if (lhs.size == 1 and (rhs_is_byte or (rhs == .literal and rhs.literal <= 255))) return null;
    return .{ .lhs = @intCast(lhs.offset), .rhs = rhs, .lhs_is_byte = lhs.size == 1, .rhs_is_byte = rhs_is_byte };
}

pub fn selectDirectCondition(slots: []const FrameSlot, size: u16, expr: ast.Expr) ?DirectCondition {
    const binary = switch (expr) {
        .eq, .ne, .lt, .lte, .gt, .gte => |b| b,
        else => return null,
    };
    const lhs = conditionByteOffset(slots, size, binary.lhs.*) orelse return null;
    if (binary.rhs.* != .value) return null;
    const rhs: DirectOperand = switch (binary.rhs.value) {
        .int => |n| if (n <= 255) .{ .literal = n } else return null,
        .ident => .{ .slot = conditionByteOffset(slots, size, binary.rhs.*) orelse return null },
        else => return null,
    };
    return .{ .lhs = lhs, .rhs = rhs };
}

pub fn planStackFrames(allocator: std.mem.Allocator, program: ast.Program) ![]FrameLayout {
    var layouts: std.ArrayList(FrameLayout) = .empty;
    errdefer {
        for (layouts.items) |layout| layout.deinit(allocator);
        layouts.deinit(allocator);
    }

    for (program.functions) |function| {
        const policy = effectivePolicy(program, function.name);
        if (policy == .stack) {
            try layouts.append(allocator, try planFunction(allocator, program, function, policy));
        }
    }

    return try layouts.toOwnedSlice(allocator);
}

pub fn planFunction(allocator: std.mem.Allocator, program: ast.Program, function: ast.Function, policy: ast.FramePolicy) !FrameLayout {
    return planFunctionInternal(allocator, program, function, policy, false);
}

/// Conservative context-bound view; retains the original word-slot scratch.
/// This breaks allocation/context dependency without mutating the Program.
pub fn planFunctionWithReservedWordScratch(allocator: std.mem.Allocator, program: ast.Program, function: ast.Function, policy: ast.FramePolicy) !FrameLayout {
    return planFunctionInternal(allocator, program, function, policy, true);
}

fn planFunctionInternal(allocator: std.mem.Allocator, program: ast.Program, function: ast.Function, policy: ast.FramePolicy, reserve_word_scratch: bool) !FrameLayout {
    var planner = Planner{
        .allocator = allocator,
        .program = program,
        .function = function,
        .policy = policy,
        .reserve_word_scratch = reserve_word_scratch,
    };
    defer planner.deinitScratch();

    for (function.params) |param| try planner.addSlot(param.name, param.ty, .param, false);
    try validateReturnType(program, function.return_type);
    for (function.body) |stmt| try planner.planStmt(stmt);
    try planner.addScratchSlots();

    return .{
        .function_name = function.name,
        .policy = policy,
        .slots = try planner.slots.toOwnedSlice(allocator),
        .byte_size = planner.next_offset,
        .had_reservation = planner.next_offset != 0 or planner.uses_math_tmp,
        .math_result_offset = planner.math_result_offset,
    };
}

const Planner = struct {
    allocator: std.mem.Allocator,
    program: ast.Program,
    function: ast.Function,
    policy: ast.FramePolicy,
    slots: std.ArrayList(FrameSlot) = .empty,
    next_offset: u16 = 0,
    max_call_arg_temps: usize = 0,
    max_staged_call_args: usize = 0,
    uses_math_tmp: bool = false,
    math_result_offset: ?u16 = null,
    literal_math_elision: ?bool = null,
    reserve_word_scratch: bool = false,
    register_word_scratch: ?bool = null,
    uses_switch_tmp: bool = false,
    uses_pointer_tmp: bool = false,
    uses_optional_tmp: bool = false,

    fn deinitScratch(self: *Planner) void {
        for (self.slots.items) |slot| {
            if (slot.name_owned) self.allocator.free(slot.name);
        }
        self.slots.deinit(self.allocator);
    }

    fn addSlot(self: *Planner, name: []const u8, ty: ast.Type, kind: FrameSlotKind, name_owned: bool) !void {
        const size = try stackSlotSize(self.program, ty);
        try self.addSizedSlot(name, ty, kind, size, name_owned);
    }

    fn addSizedSlot(self: *Planner, name: []const u8, ty: ast.Type, kind: FrameSlotKind, size: u16, name_owned: bool) !void {
        try self.slots.append(self.allocator, .{
            .name = name,
            .ty = ty,
            .kind = kind,
            .offset = self.next_offset,
            .size = size,
            .name_owned = name_owned,
        });
        self.next_offset = try std.math.add(u16, self.next_offset, size);
    }

    fn addGeneratedSlot(self: *Planner, comptime fmt: []const u8, args: anytype, ty: ast.Type, kind: FrameSlotKind) !void {
        const name = try std.fmt.allocPrint(self.allocator, fmt, args);
        errdefer self.allocator.free(name);
        try self.addSlot(name, ty, kind, true);
    }

    fn addScratchSlots(self: *Planner) !void {
        const count = if (self.max_staged_call_args < self.max_call_arg_temps and
            try hasPrivateStackLayout(self.allocator, self.program))
            self.max_staged_call_args
        else
            self.max_call_arg_temps;
        for (0..count) |index| {
            const name = try std.fmt.allocPrint(self.allocator, "zeropage_call_arg_{d}", .{index});
            errdefer self.allocator.free(name);
            try self.addSizedSlot(name, .u16, .compiler_scratch, 2, true);
        }
        if (self.uses_math_tmp) {
            self.math_result_offset = self.next_offset;
            const bytes: u2 = if (self.policy == .stack and try canRewritePrivateStack(self.allocator, self.program))
                try self.mathStmts(self.function.body)
            else
                2;
            if (bytes != 0) try self.addSizedSlot("zeropage_math_tmp", if (bytes == 1) .u8 else .u16, .compiler_scratch, bytes, false);
        }
        if (self.uses_switch_tmp) try self.addSizedSlot("zeropage_switch_value", .u16, .compiler_scratch, 2, false);
        if (self.uses_pointer_tmp) try self.addSizedSlot("zeropage_ptr_tmp", .usize, .compiler_scratch, 2, false);
        if (self.uses_optional_tmp) try self.addSizedSlot("zeropage_optional_tmp", .u8, .compiler_scratch, 3, false);
    }

    fn planStmt(self: *Planner, stmt: ast.Stmt) anyerror!void {
        switch (stmt) {
            .var_decl => |decl| {
                const ty = decl.ty orelse try self.inferExprType(decl.init);
                try self.addSlot(decl.name, ty, .local, false);
                try self.scanExpr(decl.init);
            },
            .string_var => return error.UnsupportedStackFrameString,
            .string_assign => |assign| try self.scanStringExpr(assign.expr),
            .struct_var => return error.UnsupportedStackFrameAggregate,
            .assign => |assign| try self.scanExpr(assign.value),
            inline .add_assign, .sub_assign, .mul_assign, .bit_and_assign, .bit_or_assign, .bit_xor_assign, .shl_assign, .shr_assign => |assign| {
                self.uses_math_tmp = true;
                try self.scanExpr(assign.value);
            },
            .deref_assign => |assign| {
                self.uses_pointer_tmp = true;
                try self.scanExpr(assign.target);
                try self.scanExpr(assign.value);
            },
            .array_assign, .array_add_assign, .array_sub_assign, .array_mul_assign, .array_bit_and_assign, .array_bit_or_assign, .array_bit_xor_assign, .array_shl_assign, .array_shr_assign => |assign| {
                self.uses_pointer_tmp = true;
                try self.scanExpr(assign.index);
                try self.scanExpr(assign.value);
            },
            .array_field_assign => |assign| {
                self.uses_pointer_tmp = true;
                try self.scanExpr(assign.index);
                try self.scanExpr(assign.value);
            },
            .while_stmt => |while_stmt| {
                try self.scanExpr(while_stmt.condition);
                try self.planStmts(while_stmt.body);
            },
            .for_stmt => |for_stmt| {
                try self.planForSlots(for_stmt);
                try self.planStmts(for_stmt.body);
            },
            .switch_stmt => |switch_stmt| {
                self.uses_switch_tmp = true;
                const payload_ty = try self.inferExprType(switch_stmt.operand);
                try self.scanExpr(switch_stmt.operand);
                for (switch_stmt.prongs) |prong| {
                    if (prong.payload_name) |name| try self.addPayloadSlot(name, payload_ty);
                    try self.planStmts(prong.body);
                }
            },
            .if_stmt => |if_stmt| {
                try self.scanExpr(if_stmt.condition);
                if (if_stmt.payload_name) |name| try self.addOptionalPayloadSlot(name, if_stmt.condition);
                try self.planStmts(if_stmt.then_body);
                try self.planStmts(if_stmt.else_body);
            },
            .call => |call| try self.scanCall(call),
            .discard, .return_expr => |expr| try self.scanExpr(expr),
            .break_expr => |break_expr| try self.scanExpr(break_expr.value),
            .break_stmt, .continue_stmt, .inline_asm => {},
            .test6502 => |call| try self.scanTest6502(call),
            .builtin => |builtin| try self.scanBuiltin(builtin),
            .reu => return error.UnsupportedStackFrameRuntimeCall,
            .reu_heap_reset => return error.UnsupportedStackFrameRuntimeCall,
            .heap_reset => return error.UnsupportedStackFrameRuntimeCall,
            .heap_free => return error.UnsupportedStackFrameRuntimeCall,
            .module_unload, .module_unload_dependency, .module_release_dependency, .module_release_dependency_graph => return error.UnsupportedStackFrameRuntimeCall,
            .field_assign => |field| try self.scanExpr(field.value),
        }
    }

    fn planStmts(self: *Planner, stmts: []const ast.Stmt) anyerror!void {
        for (stmts) |stmt| try self.planStmt(stmt);
    }

    fn planForSlots(self: *Planner, for_stmt: ast.ForStmt) !void {
        try self.addGeneratedSlot("{s}_for_{d}_index", .{ self.function.name, for_stmt.id }, .usize, .hidden);
        if (for_stmt.item_name) |name| try self.addSlot(name, try self.forItemType(for_stmt), .hidden, false);
        if (for_stmt.index_name) |name| try self.addSlot(name, .usize, .hidden, false);
    }

    fn forItemType(self: *Planner, for_stmt: ast.ForStmt) !ast.Type {
        return switch (for_stmt.source) {
            .range => .usize,
            .array, .array_indexed => |name| blk: {
                const array = self.program.findArray(name) orelse return error.UnsupportedStackFrameAggregate;
                break :blk arrayElemToType(array.ty.elem);
            },
        };
    }

    fn addPayloadSlot(self: *Planner, name: []const u8, ty: ast.Type) !void {
        switch (ty) {
            .optional => return error.UnsupportedStackFrameOptional,
            .custom => |type_name| {
                if (self.program.findUnion(type_name) != null) return error.UnsupportedStackFrameUnion;
                try self.addSlot(name, ty, .hidden, false);
            },
            .array => return error.UnsupportedStackFrameAggregate,
            else => try self.addSlot(name, ty, .hidden, false),
        }
    }

    fn addOptionalPayloadSlot(self: *Planner, name: []const u8, condition: ast.Expr) !void {
        const ty = try self.inferExprType(condition);
        switch (ty) {
            .optional => |optional| {
                self.uses_optional_tmp = true;
                try self.addSlot(name, optionalChildToType(optional.child), .hidden, false);
            },
            else => {},
        }
    }

    fn mathStmts(self: *Planner, statements: []const ast.Stmt) anyerror!u2 {
        var bytes: u2 = 0;
        for (statements) |stmt| bytes = @max(bytes, try self.mathStmt(stmt));
        return bytes;
    }

    fn mathStmt(self: *Planner, stmt: ast.Stmt) anyerror!u2 {
        return switch (stmt) {
            .var_decl => |decl| self.mathExpr(decl.init, isWordType(decl.ty orelse (self.inferExprType(decl.init) catch return 2))),
            .assign => |assign| self.mathExpr(assign.value, isWordType(self.lookupSlotType(assign.name) orelse return 2)),
            .add_assign, .sub_assign => |assign| self.mathAssign(assign),
            .if_stmt => |branch| @max(try self.mathCondition(branch.condition), @max(try self.mathStmts(branch.then_body), try self.mathStmts(branch.else_body))),
            .while_stmt => |loop| @max(try self.mathCondition(loop.condition), try self.mathStmts(loop.body)),
            .for_stmt => |loop| self.mathStmts(loop.body),
            .switch_stmt => |selection| blk: {
                var bytes = try self.mathExpr(selection.operand, false);
                for (selection.prongs) |prong| bytes = @max(bytes, try self.mathStmts(prong.body));
                break :blk bytes;
            },
            .return_expr => |expr| self.mathExpr(expr, isWordType(self.function.return_type)),
            .discard => |expr| self.mathExpr(expr, false),
            .call => |call| self.mathCall(call),
            .field_assign => |field| self.mathExpr(field.value, false),
            .test6502 => |call| switch (call) {
                .expect_equal_u16 => |expect| self.mathExpr(expect.actual, true),
                .expect_equal_u8, .expect_equal_i8, .expect_equal_bool => |expect| self.mathExpr(expect.actual, false),
                .expect_a, .expect_x, .expect_y, .expect_sp, .expect_p, .expect_mem_u8, .expect_mem_u16, .expect_stack_u8, .mark, .prime_regs, .hit, .expect_hit_count, .snapshot, .pass, .fail => 0,
                else => 2,
            },
            .builtin => |builtin| if (builtin == .console_puts) 0 else 2,
            .break_stmt, .continue_stmt => 0,
            else => 2,
        };
    }

    fn mathCondition(self: *Planner, expr: ast.Expr) anyerror!u2 {
        if (selectDirectCondition(self.slots.items, self.next_offset, expr) != null) return 0;
        return self.mathExpr(expr, false);
    }

    fn mathAssign(self: *Planner, assign: ast.AddAssign) anyerror!u2 {
        const wide = isWordType(self.lookupSlotType(assign.name) orelse return 2);
        if (selectDirectMath(self.slots.items, self.next_offset, assign.name, assign.value, wide)) |selected|
            return self.directMathBytes(selected, wide);
        return @max(@as(u2, if (wide) 2 else 1), try self.mathExpr(assign.value, wide));
    }

    fn directMathBytes(self: *Planner, selected: DirectOperand, wide: bool) anyerror!u2 {
        if (!wide or selected == .literal) return 0;
        if (self.reserve_word_scratch) return 1;
        if (self.register_word_scratch == null)
            self.register_word_scratch = try @import("stack_states.zig").canKeepWordMathInRegisters(self.allocator, self.program, self.function.name);
        return if (self.register_word_scratch.?) 0 else 1;
    }

    fn mathExpr(self: *Planner, expr: ast.Expr, wide: bool) anyerror!u2 {
        return switch (expr) {
            .value, .size_of, .align_of, .offset_of => 0,
            inline .add, .sub => |binary, tag| blk: {
                if (binary.lhs.* == .value and binary.lhs.value == .ident) {
                    if (selectDirectMath(self.slots.items, self.next_offset, binary.lhs.value.ident, binary.rhs.*, wide)) |selected|
                        break :blk try self.directMathBytes(selected, wide);
                }
                if (selectLiteralMath(binary, if (tag == .add) .add else .sub)) |selected| {
                    if (self.literal_math_elision == null)
                        self.literal_math_elision = try canElideLiteralMathScratch(self.allocator, self.program);
                    if (self.literal_math_elision.?) break :blk try self.mathExpr(selected.value, wide);
                }
                break :blk @max(@as(u2, if (wide) 2 else 1), @max(try self.mathExpr(binary.lhs.*, wide), try self.mathExpr(binary.rhs.*, wide)));
            },
            .eq, .ne, .lt, .lte, .gt, .gte => |binary| blk: {
                const lhs = self.inferExprType(binary.lhs.*) catch return 2;
                const rhs = self.inferExprType(binary.rhs.*) catch return 2;
                const compare_wide = isWordType(lhs) or isWordType(rhs);
                if (compare_wide) {
                    if (selectDirectWordCompare(self.slots.items, self.next_offset, binary)) |selected| {
                        if (!selected.lhs_is_byte and !selected.rhs_is_byte) break :blk 0;
                        // The general mixed comparison may spill its low byte
                        // on the hardware stack. Dropping it also requires the
                        // existing hardware-page observer exclusion.
                        if (self.literal_math_elision == null)
                            self.literal_math_elision = try canElideLiteralMathScratch(self.allocator, self.program);
                        if (self.literal_math_elision.?) break :blk 0;
                    }
                }
                break :blk @max(@as(u2, if (compare_wide) 2 else 1), @max(try self.mathExpr(binary.lhs.*, compare_wide), try self.mathExpr(binary.rhs.*, compare_wide)));
            },
            .bool_and, .bool_or => |binary| @max(try self.mathExpr(binary.lhs.*, false), try self.mathExpr(binary.rhs.*, false)),
            .not => |child| self.mathExpr(child.*, false),
            .as_cast => |cast| self.mathExpr(cast.expr.*, isWordType(cast.ty)),
            .call => |call| self.mathCall(call),
            // Unsupported and unproved forms keep the original full scratch.
            else => 2,
        };
    }

    fn mathCall(self: *Planner, call: ast.CallExpr) anyerror!u2 {
        const callee = reachability.findFunctionForCall(self.program, call.target) orelse return 2;
        if (callee.params.len != call.args.len) return 2;
        var bytes: u2 = 0;
        for (callee.params, call.args) |param, arg| bytes = @max(bytes, try self.mathExpr(arg, isWordType(param.ty)));
        return bytes;
    }

    fn scanExpr(self: *Planner, expr: ast.Expr) anyerror!void {
        switch (expr) {
            .value => {},
            .add, .sub, .mul, .bit_and, .bit_or, .bit_xor, .shl, .shr, .eq, .ne, .lt, .lte, .gt, .gte => |binary| {
                self.uses_math_tmp = true;
                try self.scanExpr(binary.lhs.*);
                try self.scanExpr(binary.rhs.*);
            },
            .bool_and, .bool_or => |binary| {
                try self.scanExpr(binary.lhs.*);
                try self.scanExpr(binary.rhs.*);
            },
            .bit_not => |child| {
                self.uses_math_tmp = true;
                try self.scanExpr(child.*);
            },
            .not => |child| try self.scanExpr(child.*),
            .address_of => {
                self.uses_pointer_tmp = true;
            },
            .deref, .ptr_from_int, .int_from_ptr => |child| {
                self.uses_pointer_tmp = true;
                try self.scanExpr(child.*);
            },
            .size_of, .align_of, .offset_of => {},
            .as_cast => |as_cast| try self.scanExpr(as_cast.expr.*),
            .c64_read_petscii, .c64_wait_petscii, .reu_present => {},
            .reu_compare => |transfer| {
                try self.scanExpr(transfer.c64_addr.*);
                try self.scanExpr(transfer.len.*);
            },
            .reu_heap_alloc, .reu_view, .far_view_materialize, .far_view_materialize_range, .module_load, .module_disk_load, .module_load_dependency, .module_acquire_dependency, .module_load_dependency_graph, .module_acquire_dependency_graph, .module_is_loaded, .module_call, .heap_alloc => return error.UnsupportedStackFrameRuntimeCall,
            .if_expr => |if_expr| {
                try self.scanExpr(if_expr.condition.*);
                if (if_expr.payload_name) |name| try self.addOptionalPayloadSlot(name, if_expr.condition.*);
                try self.scanExpr(if_expr.then_expr.*);
                try self.scanExpr(if_expr.else_expr.*);
            },
            .switch_expr => |switch_expr| {
                self.uses_switch_tmp = true;
                const payload_ty = try self.inferExprType(switch_expr.operand.*);
                try self.scanExpr(switch_expr.operand.*);
                for (switch_expr.prongs) |prong| {
                    if (prong.payload_name) |name| try self.addPayloadSlot(name, payload_ty);
                    try self.scanExpr(prong.value);
                }
            },
            .block_expr => |block_expr| try self.planStmts(block_expr.body),
            .call => |call| try self.scanCall(call),
            .array_literal => return error.UnsupportedStackFrameAggregate,
            .array_index => |index| {
                self.uses_pointer_tmp = true;
                try self.scanExpr(index.index.*);
            },
            .array_field_index => |index| {
                self.uses_pointer_tmp = true;
                try self.scanExpr(index.index.*);
            },
            .struct_literal => return error.UnsupportedStackFrameAggregate,
        }
    }

    fn scanCall(self: *Planner, call: ast.CallExpr) !void {
        if (reachability.findFunctionForCall(self.program, call.target)) |callee| {
            if (effectivePolicy(self.program, callee.name) == .stack) {
                self.max_call_arg_temps = @max(self.max_call_arg_temps, call.args.len);
                if (!canForwardArguments(self.program, self.slots.items, self.next_offset, callee.params, call.args))
                    self.max_staged_call_args = @max(self.max_staged_call_args, call.args.len);
            }
        }
        for (call.args) |arg| {
            if (exprContainsCall(arg)) {
                self.max_call_arg_temps = @max(self.max_call_arg_temps, 1);
                self.max_staged_call_args = @max(self.max_staged_call_args, 1);
            }
            try self.scanExpr(arg);
        }
    }

    fn scanStringExpr(self: *Planner, expr: ast.StringExpr) !void {
        for (expr.parts) |part| {
            if (part == .ident) self.uses_pointer_tmp = true;
        }
    }

    fn scanBuiltin(self: *Planner, builtin: ast.BuiltinCall) !void {
        switch (builtin) {
            .put_at => |put| try self.scanExpr(put.ch),
            .hex_at, .hex16_at => |hex| try self.scanExpr(hex.value),
            .console_print => |print| {
                for (print.args) |arg| {
                    if (arg == .value) try self.scanExpr(arg.value);
                }
            },
            .string_append => |append| try self.scanStringExpr(append.expr),
            .sleep_ticks, .sleep_frames => |sleep| try self.scanExpr(sleep.ticks),
            else => {},
        }
    }

    fn scanTest6502(self: *Planner, call: ast.Test6502Call) !void {
        switch (call) {
            .expect_null => |expect| try self.scanExpr(expect.actual),
            .expect_some_u8, .expect_some_u16, .expect_some_bool, .expect_some_ptr, .expect_equal_u8, .expect_equal_i8, .expect_equal_bool, .expect_equal_u16 => |expect| try self.scanExpr(expect.actual),
            .expect_string => {},
            else => {},
        }
    }

    fn inferExprType(self: *Planner, expr: ast.Expr) anyerror!ast.Type {
        return switch (expr) {
            .value => |value| self.valueType(value),
            .add, .sub, .mul, .bit_and, .bit_or, .bit_xor, .shl, .shr => |binary| blk: {
                const lhs = try self.inferExprType(binary.lhs.*);
                const rhs = try self.inferExprType(binary.rhs.*);
                break :blk if (isWordType(lhs) or isWordType(rhs)) ast.Type.u16 else ast.Type.u8;
            },
            .eq, .ne, .lt, .lte, .gt, .gte, .bool_and, .bool_or, .not => .bool,
            .bit_not => |child| try self.inferExprType(child.*),
            .deref => |child| blk: {
                const ptr_ty = try self.inferExprType(child.*);
                break :blk switch (ptr_ty) {
                    .pointer => |ptr| pointerChildToType(ptr.child),
                    else => error.UnsupportedStackFrameType,
                };
            },
            .ptr_from_int, .int_from_ptr, .address_of => .usize,
            .size_of, .align_of, .offset_of => .usize,
            .as_cast => |as_cast| as_cast.ty,
            .c64_read_petscii, .c64_wait_petscii => .u8,
            .reu_present, .reu_compare => .bool,
            .reu_heap_alloc, .reu_view, .far_view_materialize, .far_view_materialize_range, .module_load, .module_disk_load, .module_load_dependency, .module_acquire_dependency, .module_load_dependency_graph, .module_acquire_dependency_graph, .module_is_loaded, .module_call, .heap_alloc => error.UnsupportedStackFrameRuntimeCall,
            .if_expr => |if_expr| try self.inferExprType(if_expr.then_expr.*),
            .switch_expr => |switch_expr| if (switch_expr.prongs.len == 0) error.UnsupportedStackFrameType else try self.inferExprType(switch_expr.prongs[0].value),
            .block_expr => error.UnsupportedStackFrameType,
            .call => |call| blk: {
                const target = reachability.findFunctionForCall(self.program, call.target) orelse return error.UnsupportedStackFrameType;
                break :blk target.return_type;
            },
            .array_literal => error.UnsupportedStackFrameAggregate,
            .array_index => |index| blk: {
                const array = self.program.findArray(index.name) orelse return error.UnsupportedStackFrameAggregate;
                break :blk arrayElemToType(array.ty.elem);
            },
            .array_field_index => error.UnsupportedStackFrameAggregate,
            .struct_literal => error.UnsupportedStackFrameAggregate,
        };
    }

    fn valueType(self: *Planner, value: ast.Value) !ast.Type {
        return switch (value) {
            .int => |n| if (n > 255) ast.Type.u16 else ast.Type.u8,
            .bool => .bool,
            .char => .u8,
            .null => error.UnsupportedStackFrameOptional,
            .ident => |name| self.lookupSlotType(name) orelse error.UnsupportedStackFrameType,
            .field => error.UnsupportedStackFrameAggregate,
            .enum_literal => .u8,
        };
    }

    fn lookupSlotType(self: *Planner, name: []const u8) ?ast.Type {
        for (self.slots.items) |slot| {
            if (std.mem.eql(u8, slot.name, name)) return slot.ty;
        }
        return null;
    }
};

fn validateReturnType(program: ast.Program, ty: ast.Type) !void {
    _ = try stackSlotSize(program, ty);
}

fn stackSlotSize(program: ast.Program, ty: ast.Type) !u16 {
    return switch (ty) {
        .void => 0,
        .bool, .u8, .i8 => 1,
        .u16, .i16, .usize, .pointer => 2,
        .far_bytes, .far_view, .near_view => error.UnsupportedStackFrameAggregate,
        .optional => error.UnsupportedStackFrameOptional,
        .array => error.UnsupportedStackFrameAggregate,
        .custom => |name| {
            if (program.findEnum(name) != null) return 1;
            if (program.findUnion(name) != null) return error.UnsupportedStackFrameUnion;
            return error.UnsupportedStackFrameAggregate;
        },
    };
}

fn arrayElemToType(elem: ast.ArrayElemType) ast.Type {
    return switch (elem) {
        .scalar => |scalar| scalarToType(scalar),
        .custom => |name| .{ .custom = name },
    };
}

fn optionalChildToType(child: ast.OptionalChildType) ast.Type {
    return switch (child) {
        .scalar => |scalar| scalarToType(scalar),
        .custom => |name| .{ .custom = name },
        .pointer => |ptr| .{ .pointer = ptr },
        .far_bytes => .far_bytes,
        .near_view => |view| .{ .near_view = view },
    };
}

fn pointerChildToType(child: ast.PointerChildType) ast.Type {
    return switch (child) {
        .scalar => |scalar| scalarToType(scalar),
        .custom => |name| .{ .custom = name },
    };
}

fn scalarToType(scalar: ast.ScalarType) ast.Type {
    return switch (scalar) {
        .bool => .bool,
        .u8 => .u8,
        .i8 => .i8,
        .u16 => .u16,
        .i16 => .i16,
        .usize => .usize,
    };
}

fn isWordType(ty: ast.Type) bool {
    return switch (ty) {
        .u16, .i16, .usize, .pointer => true,
        else => false,
    };
}

pub fn exprContainsCall(expr: ast.Expr) bool {
    return switch (expr) {
        .call => true,
        .add, .sub, .mul, .bit_and, .bit_or, .bit_xor, .shl, .shr, .eq, .ne, .lt, .lte, .gt, .gte, .bool_and, .bool_or => |binary| exprContainsCall(binary.lhs.*) or exprContainsCall(binary.rhs.*),
        .bit_not, .not, .deref, .ptr_from_int, .int_from_ptr => |child| exprContainsCall(child.*),
        .as_cast => |as_cast| exprContainsCall(as_cast.expr.*),
        .if_expr => |if_expr| exprContainsCall(if_expr.condition.*) or exprContainsCall(if_expr.then_expr.*) or exprContainsCall(if_expr.else_expr.*),
        .switch_expr => |switch_expr| blk: {
            if (exprContainsCall(switch_expr.operand.*)) break :blk true;
            for (switch_expr.prongs) |prong| if (exprContainsCall(prong.value)) break :blk true;
            break :blk false;
        },
        .block_expr => |block_expr| blk: {
            for (block_expr.body) |stmt| if (stmtContainsCall(stmt)) break :blk true;
            break :blk false;
        },
        .array_literal => |array| blk: {
            for (array.values) |value| if (exprContainsCall(value)) break :blk true;
            break :blk false;
        },
        .array_index => |index| exprContainsCall(index.index.*),
        .array_field_index => |index| exprContainsCall(index.index.*),
        .struct_literal => |literal| blk: {
            for (literal.fields) |field| if (exprContainsCall(field.value)) break :blk true;
            break :blk false;
        },
        .reu_compare => |transfer| exprContainsCall(transfer.c64_addr.*) or exprContainsCall(transfer.len.*),
        .reu_heap_alloc, .reu_view, .far_view_materialize, .far_view_materialize_range, .module_load, .module_disk_load, .module_load_dependency, .module_acquire_dependency, .module_load_dependency_graph, .module_acquire_dependency_graph, .module_is_loaded, .module_call, .heap_alloc => true,
        else => false,
    };
}

pub fn stmtContainsCall(stmt: ast.Stmt) bool {
    return switch (stmt) {
        .var_decl => |decl| exprContainsCall(decl.init),
        inline .assign, .add_assign, .sub_assign, .mul_assign, .bit_and_assign, .bit_or_assign, .bit_xor_assign, .shl_assign, .shr_assign => |assign| exprContainsCall(assign.value),
        .deref_assign => |assign| exprContainsCall(assign.target) or exprContainsCall(assign.value),
        .array_assign, .array_add_assign, .array_sub_assign, .array_mul_assign, .array_bit_and_assign, .array_bit_or_assign, .array_bit_xor_assign, .array_shl_assign, .array_shr_assign => |assign| exprContainsCall(assign.index) or exprContainsCall(assign.value),
        .array_field_assign => |assign| exprContainsCall(assign.index) or exprContainsCall(assign.value),
        .while_stmt => |while_stmt| exprContainsCall(while_stmt.condition),
        .if_stmt => |if_stmt| exprContainsCall(if_stmt.condition),
        .switch_stmt => |switch_stmt| exprContainsCall(switch_stmt.operand),
        .call => true,
        .discard, .return_expr => |expr| exprContainsCall(expr),
        .break_expr => |break_expr| exprContainsCall(break_expr.value),
        .field_assign => |field| exprContainsCall(field.value),
        .reu => |call| switch (call) {
            .copy_c64_to_reu, .copy_reu_to_c64, .swap => |transfer| exprContainsCall(transfer.c64_addr.*) or exprContainsCall(transfer.len.*),
            .fill => |fill| exprContainsCall(fill.value.*) or exprContainsCall(fill.len.*),
            .copy_from_c64, .copy_to_c64 => |copy| exprContainsCall(copy.far.*) or exprContainsCall(copy.c64_addr.*) or exprContainsCall(copy.len.*),
        },
        .reu_heap_reset => true,
        .heap_reset => true,
        .heap_free => true,
        .module_unload => true,
        else => false,
    };
}

test "stack frame planner resolves default and per-function policies" {
    const parser = @import("../../parser.zig");
    var parsed = try parser.parseSource(std.testing.allocator,
        \\pub const zeropage_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .abi = .{
        \\        .default_frame = .stack,
        \\        .functions = .{ .math_add8 = .{ .frame = .static } },
        \\    },
        \\};
        \\fn math_add8(a: u8, b: u8) u8 { return a + b; }
        \\export fn main() void {}
    );
    defer parsed.deinit(std.testing.allocator);

    try std.testing.expectEqual(ast.FramePolicy.stack, effectivePolicy(parsed.program, "main"));
    try std.testing.expectEqual(ast.FramePolicy.static, effectivePolicy(parsed.program, "math_add8"));
}

test "stack frame planner lays out scalar params locals and scratch" {
    const parser = @import("../../parser.zig");
    var parsed = try parser.parseSource(std.testing.allocator,
        \\pub const zeropage_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .abi = .{ .default_frame = .stack },
        \\};
        \\fn helper(a: u8, b: u16, c: *u8) u16 {
        \\    var x: bool = true;
        \\    var y: usize = 1024;
        \\    return b + y;
        \\}
        \\export fn main() void {}
    );
    defer parsed.deinit(std.testing.allocator);

    const helper = parsed.program.findFunction("helper") orelse return error.TestExpectedEqual;
    var layout = try planFunction(std.testing.allocator, parsed.program, helper, .stack);
    defer layout.deinit(std.testing.allocator);

    try expectSlot(layout, "a", .param, 0, 1);
    try expectSlot(layout, "b", .param, 1, 2);
    try expectSlot(layout, "c", .param, 3, 2);
    try expectSlot(layout, "x", .local, 5, 1);
    try expectSlot(layout, "y", .local, 6, 2);
    try expectSlot(layout, "zeropage_math_tmp", .compiler_scratch, 8, 1);
    try std.testing.expectEqual(@as(u16, 9), layout.byte_size);
}

test "stack frame planner captures hidden for slots and nested call scratch" {
    const parser = @import("../../parser.zig");
    var parsed = try parser.parseSource(std.testing.allocator,
        \\pub const zeropage_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .abi = .{ .default_frame = .stack },
        \\};
        \\fn add(a: u8, b: u8) u8 { return a + b; }
        \\fn worker(a: u8) u8 {
        \\    var total: u8 = add(add(a, 1), 2);
        \\    for (0..3) |i| {
        \\        total += i;
        \\    }
        \\    return total;
        \\}
        \\export fn main() void {}
    );
    defer parsed.deinit(std.testing.allocator);

    const worker = parsed.program.findFunction("worker") orelse return error.TestExpectedEqual;
    var layout = try planFunction(std.testing.allocator, parsed.program, worker, .stack);
    defer layout.deinit(std.testing.allocator);

    try expectSlot(layout, "a", .param, 0, 1);
    try expectSlot(layout, "total", .local, 1, 1);
    try expectSlot(layout, "worker_for_0_index", .hidden, 2, 2);
    try expectSlot(layout, "i", .hidden, 4, 2);
    try expectSlot(layout, "zeropage_call_arg_0", .compiler_scratch, 6, 2);
    try expectSlot(layout, "zeropage_call_arg_1", .compiler_scratch, 8, 2);
    try expectSlot(layout, "zeropage_math_tmp", .compiler_scratch, 10, 1);
    try std.testing.expectEqual(@as(u16, 11), layout.byte_size);
}

test "stack frame keeps scratch for staged calls and observable layouts" {
    const parser = @import("../../parser.zig");
    const prefix =
        \\const test6502 = @import("test6502");
        \\pub const zeropage_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0100 },
        \\    .abi = .{ .default_frame = .stack, .functions = .{ .main = .{ .frame = .static } } },
        \\};
        \\fn pair(a: u8, b: u16) u16 { if (a == 0) { return 0; } return b; }
        \\fn word(a: u16) u16 { return a; }
        \\fn worker(a: u8, b: u16) u16 {
        \\    const left: u16 = pair(a, b);
        \\    return word(left + 1);
        \\}
        \\fn observe() void {
        \\    asm {
        \\        nop
        \\    }
        \\}
        \\export fn main() void {
        \\    _ = worker(1, 2);
    ;
    for ([_][]const u8{
        prefix ++ "\n}",
        prefix ++ "\n    test6502.expectMemU8(1, 0xc807, 0);\n}",
        prefix ++ "\n    test6502.expectY(1, 0);\n}",
        prefix ++ "\n    observe();\n}",
    }, 0..) |source, index| {
        const parsed = try parser.parseSource(std.testing.allocator, source);
        defer parsed.deinit(std.testing.allocator);
        const worker = parsed.program.findFunction("worker").?;
        const layout = try planFunction(std.testing.allocator, parsed.program, worker, .stack);
        defer layout.deinit(std.testing.allocator);
        try expectSlot(layout, "zeropage_call_arg_0", .compiler_scratch, 5, 2);
        try std.testing.expectEqual(index != 0, layout.findSlot("zeropage_call_arg_1") != null);
        try std.testing.expectEqual(@as(u16, if (index == 0) 7 else 11), layout.byte_size);
    }
}

test "stack frame planner reserves switch pointer and optional scratch categories" {
    const parser = @import("../../parser.zig");
    var parsed = try parser.parseSource(std.testing.allocator,
        \\pub const zeropage_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .abi = .{ .default_frame = .stack },
        \\};
        \\fn maybe() ?u8 {
        \\    return 7;
        \\}
        \\fn worker(ptr: *u8, mode: u8) u8 {
        \\    var total: u8 = if (maybe()) |payload| payload else 0;
        \\    total += ptr.*;
        \\    return switch (mode) {
        \\        0 => total,
        \\        else => 1,
        \\    };
        \\}
        \\export fn main() void {}
    );
    defer parsed.deinit(std.testing.allocator);

    const worker = parsed.program.findFunction("worker") orelse return error.TestExpectedEqual;
    var layout = try planFunction(std.testing.allocator, parsed.program, worker, .stack);
    defer layout.deinit(std.testing.allocator);

    try expectSlot(layout, "payload", .hidden, 4, 1);
    try std.testing.expect(layout.findSlot("zeropage_switch_value") != null);
    try std.testing.expect(layout.findSlot("zeropage_ptr_tmp") != null);
    try std.testing.expect(layout.findSlot("zeropage_optional_tmp") != null);
}

test "stack frame planner rejects aggregate stack contents" {
    const parser = @import("../../parser.zig");
    var parsed = try parser.parseSource(std.testing.allocator,
        \\pub const zeropage_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .abi = .{ .default_frame = .stack },
        \\};
        \\const Point = struct { x: u8, y: u8 };
        \\fn worker(point: Point) u8 { return point.x; }
        \\export fn main() void {}
    );
    defer parsed.deinit(std.testing.allocator);

    const worker = parsed.program.findFunction("worker") orelse return error.TestExpectedEqual;
    try std.testing.expectError(error.UnsupportedStackFrameAggregate, planFunction(std.testing.allocator, parsed.program, worker, .stack));
}

fn expectSlot(layout: FrameLayout, name: []const u8, kind: FrameSlotKind, offset: u16, size: u16) !void {
    const slot = layout.findSlot(name) orelse return error.TestExpectedEqual;
    try std.testing.expectEqual(kind, slot.kind);
    try std.testing.expectEqual(offset, slot.offset);
    try std.testing.expectEqual(size, slot.size);
}

test "private math scratch follows operand selection and expected widths" {
    const parser = @import("../../parser.zig");
    const a = std.testing.allocator;
    const parsed = try parser.parseSource(a,
        \\memory { region frames: c64 at 0xc8ff size 128; stack in frames; }
        \\fn zero(n: u8) callconv(.stack) u8 { return n + 3; }
        \\fn condition(n: u8) callconv(.stack) u8 { if (n < 3) { return 1; } return 0; }
        \\fn value(n: u8) callconv(.stack) bool { return n < 3; }
        \\fn direct(n: u16) callconv(.stack) u16 { return n + 3; }
        \\fn page(n: u16) callconv(.stack) u16 { return n + 0x0100; }
        \\fn nested(n: u16) callconv(.stack) u16 { return n + (n + 1); }
        \\fn byte_nested(n: u8) callconv(.stack) u8 { return n + (n + 1); }
        \\fn explicit() callconv(.stack) u16 { const n: u16 = 1 + 2; return n; }
        \\fn cast() callconv(.stack) u16 { const n: u16 = @as(u16, 1 + 2); return n; }
        \\fn consume(n: u16) callconv(.stack) u16 { return n; }
        \\fn argument() callconv(.stack) u16 { return consume(1 + 2); }
        \\export fn main() void {}
    );
    defer parsed.deinit(a);
    for ([_]struct { name: []const u8, scratch: u16, total: u16 }{
        .{ .name = "zero", .scratch = 0, .total = 1 },
        .{ .name = "condition", .scratch = 0, .total = 1 },
        .{ .name = "value", .scratch = 1, .total = 2 },
        .{ .name = "direct", .scratch = 0, .total = 2 },
        .{ .name = "page", .scratch = 0, .total = 2 },
        .{ .name = "nested", .scratch = 2, .total = 4 },
        .{ .name = "byte_nested", .scratch = 1, .total = 2 },
        .{ .name = "explicit", .scratch = 0, .total = 2 },
        .{ .name = "cast", .scratch = 0, .total = 2 },
        .{ .name = "argument", .scratch = 0, .total = 2 },
    }) |row| {
        const layout = try planFunction(a, parsed.program, parsed.program.findFunction(row.name).?, .stack);
        defer layout.deinit(a);
        const scratch = layout.findSlot("zeropage_math_tmp");
        try std.testing.expectEqual(row.scratch, if (scratch) |slot| slot.size else @as(u16, 0));
        try std.testing.expectEqual(row.total, layout.byte_size);
        try std.testing.expect(layout.had_reservation);
    }
}

test "math scratch retains full width for frame and image observers" {
    const parser = @import("../../parser.zig");
    const a = std.testing.allocator;
    for ([_]u16{ 0xc8ff, 0xf7, 0x0900 }) |address| {
        const source = try std.fmt.allocPrint(a, "const test6502 = @import(\"test6502\");\nmemory {{ region frames: c64 at 0xc8ff size 128; stack in frames; }}\nfn zero(n: u8) callconv(.stack) u8 {{ return n + 3; }}\nexport fn main() void {{ _ = zero(7); test6502.expectMemU8(1, {d}, 0); }}", .{address});
        defer a.free(source);
        const parsed = try parser.parseSource(a, source);
        defer parsed.deinit(a);
        const layout = try planFunction(a, parsed.program, parsed.program.findFunction("zero").?, .stack);
        defer layout.deinit(a);
        try expectSlot(layout, "zeropage_math_tmp", .compiler_scratch, 1, 2);
        try std.testing.expectEqual(@as(u16, 3), layout.byte_size);
    }
}

test "mixed word compare selection rejects signed bytes characters malformed and scratch slots" {
    var slots = [_]FrameSlot{
        .{ .name = "word", .ty = .u16, .kind = .param, .offset = 0, .size = 2 },
        .{ .name = "byte", .ty = .u8, .kind = .param, .offset = 2, .size = 1 },
    };
    var lhs: ast.Expr = .{ .value = .{ .ident = "word" } };
    var rhs: ast.Expr = .{ .value = .{ .ident = "byte" } };
    const binary: ast.BinaryExpr = .{ .lhs = &lhs, .rhs = &rhs };
    const selected = selectDirectWordCompare(&slots, 3, binary).?;
    try std.testing.expect(!selected.lhs_is_byte and selected.rhs_is_byte);
    try std.testing.expectEqual(@as(u8, 2), selected.rhs.slot);
    const reverse = selectDirectWordCompare(&slots, 3, .{ .lhs = &rhs, .rhs = &lhs }).?;
    try std.testing.expect(reverse.lhs_is_byte and !reverse.rhs_is_byte);
    slots[1].ty = .i8;
    try std.testing.expect(selectDirectWordCompare(&slots, 3, binary) == null);
    slots[1].ty = .u8;
    slots[1].kind = .compiler_scratch;
    try std.testing.expect(selectDirectWordCompare(&slots, 3, binary) == null);
    slots[1].kind = .param;
    slots[1].size = 2;
    try std.testing.expect(selectDirectWordCompare(&slots, 4, binary) == null);
    slots[1].size = 1;
    try std.testing.expect(selectDirectWordCompare(&slots, 2, binary) == null);
    rhs = .{ .value = .{ .char = 'A' } };
    try std.testing.expect(selectDirectWordCompare(&slots, 3, binary) == null);
}
