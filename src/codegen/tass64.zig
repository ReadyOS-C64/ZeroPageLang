const std = @import("std");
const ast = @import("../ast.zig");
const inline_asm = @import("../inline_asm.zig");
const petscii = @import("../petscii.zig");

pub fn emitProgram(allocator: std.mem.Allocator, program: ast.Program) ![]u8 {
    var emitter = Emitter{
        .allocator = allocator,
        .program = program,
        .out = .init(allocator),
        .test_hook_labels = .init(allocator),
    };
    errdefer emitter.out.deinit();
    defer emitter.loop_stack.deinit(allocator);
    defer emitter.block_stack.deinit(allocator);
    defer emitter.deinitTestHooks();
    try emitter.emit();
    return try emitter.out.toOwnedSlice();
}

const LoopLabels = struct {
    kind: enum { while_loop, for_loop },
    id: usize,
};

const BlockExprLabels = struct {
    label: []const u8,
    id: usize,
    result_ty: ast.Type,
};

const StringBufferRef = struct {
    function_name: []const u8,
    name: []const u8,
    capacity: u8,
};

const StringSource = union(enum) {
    constant: ast.StringConstant,
    buffer: StringBufferRef,
};

const Binding = struct {
    ty: ast.Type,
    mutable: bool,
    inline_asm_allowed: bool = true,
};

const ArrayRef = struct {
    ty: ast.ArrayType,
    mutable: bool,
    label: []const u8,
    label_owned: bool = false,

    fn deinit(self: ArrayRef, allocator: std.mem.Allocator) void {
        if (self.label_owned) allocator.free(self.label);
    }
};

const AddressTarget = struct {
    pointer_ty: ast.Type,
    label: []const u8,
    offset: u16 = 0,
    label_owned: bool = false,

    fn deinit(self: AddressTarget, allocator: std.mem.Allocator) void {
        if (self.label_owned) allocator.free(self.label);
    }
};

const SwitchCoveredRange = struct {
    first: u16,
    last: u16,
};

const Emitter = struct {
    allocator: std.mem.Allocator,
    program: ast.Program,
    out: std.Io.Writer.Allocating,
    label_id: usize = 0,
    control_label_id: usize = 0,
    uses_hex: bool = false,
    uses_math_tmp: bool = false,
    uses_console: bool = false,
    uses_string_runtime: bool = false,
    uses_kernal_string: bool = false,
    uses_sleep: bool = false,
    uses_sleep_frames: bool = false,
    uses_screen_tmp: bool = false,
    uses_multiply: bool = false,
    uses_shift: bool = false,
    uses_switch: bool = false,
    uses_pointer: bool = false,
    uses_keyboard_wait: bool = false,
    inline_asm_id: usize = 0,
    call_arg_depth: usize = 0,
    max_call_arg_temps: usize = 0,
    loop_stack: std.ArrayList(LoopLabels) = .empty,
    block_stack: std.ArrayList(BlockExprLabels) = .empty,
    test_hook_labels: std.StringHashMap(void),
    test_hook_order: std.ArrayList([]const u8) = .empty,

    fn deinitTestHooks(self: *Emitter) void {
        for (self.test_hook_order.items) |label| self.allocator.free(label);
        self.test_hook_order.deinit(self.allocator);
        self.test_hook_labels.deinit();
    }

    fn emit(self: *Emitter) !void {
        const w = &self.out.writer;
        try emitBasicStub(w);
        try w.writeAll("\nzag64_console_ptr = $fb\nzag64_string_dst_ptr = $fb\nzag64_ptr_tmp = $fb\nzag64_string_ptr = $fd\nzag64_string_src_ptr = $fd\nzag64_kernal_ptr = zag64_string_src_ptr\n* = $080d\n");

        const main = self.program.findFunction("main") orelse return error.MissingMain;
        try self.emitFunction(main);
        for (self.program.functions) |function| {
            if (!std.mem.eql(u8, function.name, "main")) try self.emitFunction(function);
        }

        if (self.uses_console) self.uses_hex = true;
        try self.emitClearScreenRoutine();
        if (self.uses_console) try self.emitConsoleRoutines();
        if (self.uses_string_runtime) try self.emitStringRuntimeRoutine();
        if (self.uses_kernal_string) try self.emitKernalStringRoutine();
        if (self.uses_hex) try self.emitHexNibbleRoutine();
        if (self.uses_multiply) try self.emitMultiplyRoutine();
        if (self.uses_shift) try self.emitShiftRoutines();
        if (self.uses_keyboard_wait) try self.emitKeyboardWaitRoutine();
        if (self.uses_sleep) try self.emitSleepRoutine();
        if (self.uses_sleep_frames) try self.emitSleepFramesRoutine();
        try self.emitTest6502Stubs();
        try self.emitVarSlots();
        try self.emitStringConstants();
        try self.emitArrayConstants();
    }

    fn emitFunction(self: *Emitter, function: ast.Function) !void {
        const w = &self.out.writer;
        try w.print("{s}:\n", .{function.name});
        try self.emitStmtList(function.name, function.body);
        if (std.mem.eql(u8, function.name, "main")) try w.writeAll("zag64_test_exit:\n");
        try w.writeAll("    rts\n\n");
    }

    fn emitStmtList(self: *Emitter, function_name: []const u8, statements: []const ast.Stmt) anyerror!void {
        for (statements) |stmt| try self.emitStmt(function_name, stmt);
    }

    fn emitStmt(self: *Emitter, function_name: []const u8, stmt: ast.Stmt) anyerror!void {
        const w = &self.out.writer;
        switch (stmt) {
            .var_decl => |decl| try self.emitVarDecl(function_name, decl),
            .string_var => |decl| try self.emitStringVar(function_name, decl),
            .string_assign => |assign| try self.emitStringAssign(function_name, assign),
            .struct_var => |struct_var| try self.emitStructVar(function_name, struct_var),
            .assign => |assign| {
                const binding = try self.expectBinding(function_name, assign.name);
                if (!binding.mutable) return error.ImmutableLocalMutation;
                if (isArrayType(binding.ty)) return error.UnsupportedArrayByValue;
                if (self.isStructType(binding.ty)) {
                    const type_name = binding.ty.custom;
                    try self.emitStructExprToStorage(function_name, assign.name, type_name, assign.value);
                    return;
                }
                if (isWideValueType(binding.ty)) {
                    try self.emitExprToAXExpected(function_name, assign.value, binding.ty);
                    try w.print("    sta {s}_{s}\n    stx {s}_{s}+1\n", .{ function_name, assign.name, function_name, assign.name });
                } else {
                    try self.emitExprToAExpected(function_name, assign.value, binding.ty);
                    try w.print("    sta {s}_{s}\n", .{ function_name, assign.name });
                }
            },
            .deref_assign => |assign| try self.emitDerefAssign(function_name, assign),
            .add_assign => |add| {
                const binding = try self.expectBinding(function_name, add.name);
                if (!binding.mutable) return error.ImmutableLocalMutation;
                if (isWordType(binding.ty)) {
                    self.uses_math_tmp = true;
                    try self.emitExprToAX(function_name, add.value);
                    try w.writeAll("    sta zag64_math_tmp\n    stx zag64_math_tmp+1\n");
                    try w.print(
                        "    lda {s}_{s}\n    clc\n    adc zag64_math_tmp\n    sta {s}_{s}\n    lda {s}_{s}+1\n    adc zag64_math_tmp+1\n    sta {s}_{s}+1\n",
                        .{ function_name, add.name, function_name, add.name, function_name, add.name, function_name, add.name },
                    );
                } else {
                    try self.emitExprToA(function_name, add.value);
                    try w.print("    clc\n    adc {s}_{s}\n    sta {s}_{s}\n", .{ function_name, add.name, function_name, add.name });
                }
            },
            .sub_assign => |sub| {
                const binding = try self.expectBinding(function_name, sub.name);
                if (!binding.mutable) return error.ImmutableLocalMutation;
                self.uses_math_tmp = true;
                if (isWordType(binding.ty)) {
                    try self.emitExprToAX(function_name, sub.value);
                    try w.writeAll("    sta zag64_math_tmp\n    stx zag64_math_tmp+1\n");
                    try w.print(
                        "    lda {s}_{s}\n    sec\n    sbc zag64_math_tmp\n    sta {s}_{s}\n    lda {s}_{s}+1\n    sbc zag64_math_tmp+1\n    sta {s}_{s}+1\n",
                        .{ function_name, sub.name, function_name, sub.name, function_name, sub.name, function_name, sub.name },
                    );
                } else {
                    try self.emitExprToA(function_name, sub.value);
                    try w.print("    sta zag64_math_tmp\n    lda {s}_{s}\n    sec\n    sbc zag64_math_tmp\n    sta {s}_{s}\n", .{ function_name, sub.name, function_name, sub.name });
                }
            },
            .mul_assign => |mul| {
                const binding = try self.expectBinding(function_name, mul.name);
                if (!binding.mutable) return error.ImmutableLocalMutation;
                try self.validateMultiplicationTypes(binding.ty, try self.exprType(function_name, mul.value));
                try self.emitMulAssign(function_name, mul, binding);
                if (isWordType(binding.ty)) {
                    try w.print("    sta {s}_{s}\n    stx {s}_{s}+1\n", .{ function_name, mul.name, function_name, mul.name });
                } else {
                    try w.print("    sta {s}_{s}\n", .{ function_name, mul.name });
                }
            },
            .bit_and_assign => |assign| try self.emitBitwiseAssign(function_name, assign, .bit_and),
            .bit_or_assign => |assign| try self.emitBitwiseAssign(function_name, assign, .bit_or),
            .bit_xor_assign => |assign| try self.emitBitwiseAssign(function_name, assign, .bit_xor),
            .shl_assign => |assign| try self.emitShiftAssign(function_name, assign, .shl),
            .shr_assign => |assign| try self.emitShiftAssign(function_name, assign, .shr),
            .array_assign => |assign| try self.emitArrayAssign(function_name, assign),
            .array_add_assign => |assign| try self.emitArrayMathAssign(function_name, assign, .add),
            .array_sub_assign => |assign| try self.emitArrayMathAssign(function_name, assign, .sub),
            .array_mul_assign => |assign| try self.emitArrayMulAssign(function_name, assign),
            .array_bit_and_assign => |assign| try self.emitArrayBitwiseAssign(function_name, assign, .bit_and),
            .array_bit_or_assign => |assign| try self.emitArrayBitwiseAssign(function_name, assign, .bit_or),
            .array_bit_xor_assign => |assign| try self.emitArrayBitwiseAssign(function_name, assign, .bit_xor),
            .array_shl_assign => |assign| try self.emitArrayShiftAssign(function_name, assign, .shl),
            .array_shr_assign => |assign| try self.emitArrayShiftAssign(function_name, assign, .shr),
            .while_stmt => |while_stmt| {
                const id = self.nextControlLabel();
                try w.print("while_{d}_top:\n", .{id});
                try self.expectBoolExpr(function_name, while_stmt.condition);
                try self.emitExprToA(function_name, while_stmt.condition);
                try w.print("    cmp #0\n    bne while_{d}_body\n", .{id});
                try w.print("    jmp while_{d}_done\nwhile_{d}_body:\n", .{ id, id });
                try self.loop_stack.append(self.allocator, .{ .kind = .while_loop, .id = id });
                defer _ = self.loop_stack.pop();
                try self.emitStmtList(function_name, while_stmt.body);
                try w.print("    jmp while_{d}_top\nwhile_{d}_done:\n", .{ id, id });
            },
            .for_stmt => |for_stmt| try self.emitForStmt(function_name, for_stmt),
            .switch_stmt => |switch_stmt| try self.emitSwitchStmt(function_name, switch_stmt),
            .if_stmt => |if_stmt| {
                const id = self.nextControlLabel();
                try self.expectBoolExpr(function_name, if_stmt.condition);
                try self.emitExprToA(function_name, if_stmt.condition);
                try w.print("    cmp #0\n    bne if_{d}_then\n", .{id});
                try w.print("    jmp if_{d}_else\nif_{d}_then:\n", .{ id, id });
                try self.emitStmtList(function_name, if_stmt.then_body);
                try w.print("    jmp if_{d}_done\nif_{d}_else:\n", .{ id, id });
                try self.emitStmtList(function_name, if_stmt.else_body);
                try w.print("if_{d}_done:\n", .{id});
            },
            .call => |call| {
                try self.emitCall(function_name, call);
                try w.writeAll("    ; discard return value\n");
            },
            .discard => |expr| {
                if (try self.exprNeedsWord(function_name, expr)) {
                    try self.emitExprToAX(function_name, expr);
                } else {
                    try self.emitExprToA(function_name, expr);
                }
                try w.writeAll("    ; discard expression value\n");
            },
            .return_expr => |expr| {
                const function = self.findFunction(function_name) orelse return error.UnknownFunction;
                if (self.isStructType(function.return_type)) {
                    try self.emitStructExprToStorage(function_name, "return", function.return_type.custom, expr);
                } else if (isWideValueType(function.return_type)) {
                    try self.emitExprToAXExpected(function_name, expr, function.return_type);
                } else {
                    try self.emitExprToAExpected(function_name, expr, function.return_type);
                }
                try w.writeAll("    rts\n");
            },
            .break_stmt => {
                const loop = self.currentLoop() orelse return error.BreakOutsideLoop;
                try self.emitLoopBreak(loop);
            },
            .break_expr => |break_expr| try self.emitBlockBreakExpr(function_name, break_expr),
            .continue_stmt => {
                const loop = self.currentLoop() orelse return error.ContinueOutsideLoop;
                try self.emitLoopContinue(loop);
            },
            .inline_asm => |block| try self.emitInlineAsm(function_name, block),
            .test6502 => |call| try self.emitTest6502Call(function_name, call),
            .builtin => |builtin| try self.emitBuiltin(function_name, builtin),
            .field_assign => |field| {
                switch (field.path) {
                    .c64_vic_border => {
                        try self.emitExprToA(function_name, field.value);
                        try w.writeAll("    sta $d020\n");
                    },
                }
            },
        }
    }

    fn emitVarDecl(self: *Emitter, function_name: []const u8, decl: ast.VarDecl) !void {
        const w = &self.out.writer;
        const ty = try self.localDeclType(function_name, decl);
        switch (ty) {
            .array => |array_ty| try self.emitArrayVarDecl(function_name, decl, array_ty),
            .custom => |custom| {
                if (self.program.findStruct(custom) != null) {
                    try self.emitStructExprToStorage(function_name, decl.name, custom, decl.init);
                } else {
                    try self.emitExprToAExpected(function_name, decl.init, ty);
                    try w.print("    sta {s}_{s}\n", .{ function_name, decl.name });
                }
            },
            .u16, .i16, .usize, .pointer => {
                try self.emitExprToAXExpected(function_name, decl.init, ty);
                try w.print("    sta {s}_{s}\n    stx {s}_{s}+1\n", .{ function_name, decl.name, function_name, decl.name });
            },
            else => {
                try self.emitExprToAExpected(function_name, decl.init, ty);
                try w.print("    sta {s}_{s}\n", .{ function_name, decl.name });
            },
        }
    }

    fn emitForStmt(self: *Emitter, function_name: []const u8, for_stmt: ast.ForStmt) !void {
        switch (for_stmt.source) {
            .array => |name| try self.emitArrayForStmt(function_name, for_stmt, name, false),
            .array_indexed => |name| try self.emitArrayForStmt(function_name, for_stmt, name, true),
            .range => |range| try self.emitRangeForStmt(function_name, for_stmt, range),
        }
    }

    fn emitArrayForStmt(self: *Emitter, function_name: []const u8, for_stmt: ast.ForStmt, name: []const u8, indexed: bool) !void {
        const array_ref = try self.resolveArray(function_name, name);
        defer array_ref.deinit(self.allocator);
        const index_label = try self.forIndexLabel(function_name, for_stmt.id);
        defer self.allocator.free(index_label);
        const elem_ty = arrayElemToType(array_ref.ty.elem);

        try self.out.writer.print("    lda #0\n    sta {s}\n    sta {s}+1\n", .{ index_label, index_label });
        try self.out.writer.print("for_{d}_top:\n", .{for_stmt.id});
        try self.out.writer.print("    lda {s}\n    cmp #{d}\n    bcc for_{d}_body\n    jmp for_{d}_done\nfor_{d}_body:\n", .{ index_label, @as(u8, @truncate(array_ref.ty.len)), for_stmt.id, for_stmt.id, for_stmt.id });

        if (for_stmt.item_name) |item_name| {
            if (isWordType(elem_ty)) {
                try self.out.writer.print("    lda {s}\n    asl\n    tay\n    lda {s},y\n    sta {s}_{s}\n    iny\n    lda {s},y\n    sta {s}_{s}+1\n", .{ index_label, array_ref.label, function_name, item_name, array_ref.label, function_name, item_name });
            } else {
                try self.out.writer.print("    ldy {s}\n    lda {s},y\n    sta {s}_{s}\n", .{ index_label, array_ref.label, function_name, item_name });
            }
        }
        if (indexed) {
            if (for_stmt.index_name) |index_name| {
                try self.out.writer.print("    lda {s}\n    sta {s}_{s}\n    lda #0\n    sta {s}_{s}+1\n", .{ index_label, function_name, index_name, function_name, index_name });
            }
        }

        try self.loop_stack.append(self.allocator, .{ .kind = .for_loop, .id = for_stmt.id });
        defer _ = self.loop_stack.pop();
        try self.emitStmtList(function_name, for_stmt.body);
        try self.out.writer.print("for_{d}_next:\n    inc {s}\n    jmp for_{d}_top\nfor_{d}_done:\n", .{ for_stmt.id, index_label, for_stmt.id, for_stmt.id });
    }

    fn emitRangeForStmt(self: *Emitter, function_name: []const u8, for_stmt: ast.ForStmt, range: ast.ForRangeEnd) !void {
        const end = try self.forRangeEndValue(function_name, range);
        const index_label = try self.forIndexLabel(function_name, for_stmt.id);
        defer self.allocator.free(index_label);

        try self.out.writer.print("    lda #0\n    sta {s}\n    sta {s}+1\n", .{ index_label, index_label });
        try self.out.writer.print("for_{d}_top:\n", .{for_stmt.id});
        try self.out.writer.print("    lda {s}\n    cmp #{d}\n    bcc for_{d}_body\n    jmp for_{d}_done\nfor_{d}_body:\n", .{ index_label, end, for_stmt.id, for_stmt.id, for_stmt.id });
        if (for_stmt.item_name) |item_name| {
            try self.out.writer.print("    lda {s}\n    sta {s}_{s}\n    lda #0\n    sta {s}_{s}+1\n", .{ index_label, function_name, item_name, function_name, item_name });
        }

        try self.loop_stack.append(self.allocator, .{ .kind = .for_loop, .id = for_stmt.id });
        defer _ = self.loop_stack.pop();
        try self.emitStmtList(function_name, for_stmt.body);
        try self.out.writer.print("for_{d}_next:\n    inc {s}\n    jmp for_{d}_top\nfor_{d}_done:\n", .{ for_stmt.id, index_label, for_stmt.id, for_stmt.id });
    }

    fn forRangeEndValue(self: *Emitter, function_name: []const u8, range: ast.ForRangeEnd) !u8 {
        return switch (range) {
            .int => |n| std.math.cast(u8, n) orelse error.UnsupportedForRange,
            .array_len => |name| blk: {
                const array_ref = try self.resolveArray(function_name, name);
                defer array_ref.deinit(self.allocator);
                break :blk std.math.cast(u8, array_ref.ty.len) orelse error.UnsupportedForRange;
            },
        };
    }

    fn forIndexLabel(self: *Emitter, function_name: []const u8, id: usize) ![]u8 {
        return try std.fmt.allocPrint(self.allocator, "{s}_for_{d}_index", .{ function_name, id });
    }

    fn emitSwitchStmt(self: *Emitter, function_name: []const u8, switch_stmt: ast.SwitchStmt) !void {
        const id = self.nextLabel();
        const operand_ty = try self.prepareSwitchOperand(function_name, switch_stmt.operand);
        try self.validateSwitchProngs(function_name, operand_ty, switch_stmt.prongs, null);
        const else_index = switchStmtElseIndex(switch_stmt.prongs);
        for (switch_stmt.prongs, 0..) |prong, prong_index| {
            if (prongHasElse(prong.selectors)) continue;
            try self.emitSwitchSelectorTests("switch", operand_ty, prong.selectors, id, prong_index);
        }
        if (else_index) |index| {
            try self.out.writer.print("    jmp switch_{d}_case_{d}\n", .{ id, index });
        } else {
            try self.out.writer.print("    jmp switch_{d}_done\n", .{id});
        }
        for (switch_stmt.prongs, 0..) |prong, prong_index| {
            try self.out.writer.print("switch_{d}_case_{d}:\n", .{ id, prong_index });
            try self.emitStmtList(function_name, prong.body);
            try self.out.writer.print("    jmp switch_{d}_done\n", .{id});
        }
        try self.out.writer.print("switch_{d}_done:\n", .{id});
    }

    fn prepareSwitchOperand(self: *Emitter, function_name: []const u8, operand: ast.Expr) !ast.Type {
        self.uses_switch = true;
        const operand_ty = try self.exprType(function_name, operand);
        if (!isScalarSwitchType(operand_ty)) return error.UnsupportedSwitchType;
        if (operand_ty == .custom and !self.isEnumType(operand_ty)) return error.UnsupportedSwitchType;
        if (isWordType(operand_ty)) {
            try self.emitExprToAX(function_name, operand);
            try self.out.writer.writeAll("    sta zag64_switch_value\n    stx zag64_switch_value+1\n");
        } else {
            try self.emitExprToA(function_name, operand);
            try self.out.writer.writeAll("    sta zag64_switch_value\n    lda #0\n    sta zag64_switch_value+1\n");
        }
        return operand_ty;
    }

    fn emitStringVar(self: *Emitter, function_name: []const u8, decl: ast.StringVar) !void {
        _ = decl.capacity;
        try self.out.writer.print("    lda #0\n    sta {s}_{s}_len\n", .{ function_name, decl.name });
    }

    fn emitStringAssign(self: *Emitter, function_name: []const u8, assign: ast.StringAssign) !void {
        const buffer = self.findStringBuffer(function_name, assign.name) orelse return error.UnknownStringBuffer;
        try self.out.writer.print("    lda #0\n    sta {s}_{s}_len\n", .{ function_name, assign.name });
        try self.emitAppendStringExpr(function_name, buffer, assign.expr);
    }

    fn emitInlineAsm(self: *Emitter, function_name: []const u8, block: ast.InlineAsm) !void {
        const analyzed = try inline_asm.analyze(self.allocator, block);
        defer analyzed.deinit(self.allocator);

        const function = self.findFunction(function_name) orelse return error.UnknownFunction;
        const id = self.inline_asm_id;
        self.inline_asm_id += 1;

        const save_a = analyzed.clobbers.a or analyzed.clobbers.x or analyzed.clobbers.y;
        const save_x = analyzed.clobbers.x;
        const save_y = analyzed.clobbers.y;
        const save_p = analyzed.clobbers.flags or save_a or save_x or save_y;
        const w = &self.out.writer;

        try w.print("    ; inline asm from Zag64 line {d}\n", .{block.source_line});
        if (save_p) try w.writeAll("    php\n");
        if (save_a) try w.writeAll("    pha\n");
        if (save_x) try w.writeAll("    txa\n    pha\n");
        if (save_y) try w.writeAll("    tya\n    pha\n");

        for (analyzed.lines) |line| {
            switch (line) {
                .label => |label| try w.print("zag64_asm_{d}_{s}:\n", .{ id, label }),
                .instruction => |inst| try self.emitInlineAsmInstruction(function, analyzed, id, inst),
            }
        }

        if (save_y) try w.writeAll("    pla\n    tay\n");
        if (save_x) try w.writeAll("    pla\n    tax\n");
        if (save_a) try w.writeAll("    pla\n");
        if (save_p) try w.writeAll("    plp\n");
        try w.writeAll("    ; end inline asm\n");
    }

    fn emitInlineAsmInstruction(self: *Emitter, function: ast.Function, analyzed: inline_asm.AnalyzedBlock, id: usize, inst: inline_asm.Instruction) !void {
        const w = &self.out.writer;
        if (inst.operand.len != 0 and inline_asm.isLabelReference(analyzed, inst.operand)) {
            try w.print("    {s} zag64_asm_{d}_{s}\n", .{ inst.mnemonic, id, inst.operand });
        } else if (inst.operand.len != 0) {
            const operand = try self.rewriteInlineAsmOperand(function, inst.mnemonic, inst.operand);
            defer self.allocator.free(operand);
            try w.print("    {s} {s}\n", .{ inst.mnemonic, operand });
        } else {
            try w.print("    {s}\n", .{inst.mnemonic});
        }
    }

    fn emitTest6502Call(self: *Emitter, function_name: []const u8, call: ast.Test6502Call) !void {
        const label = try self.test6502Label(call);
        const stable_label = try self.ensureTest6502Hook(label);
        switch (call) {
            .expect_equal_u8 => |expect| try self.emitExprToA(function_name, expect.actual),
            .expect_equal_i8 => |expect| try self.emitExprToA(function_name, expect.actual),
            .expect_equal_bool => |expect| try self.emitExprToA(function_name, expect.actual),
            .expect_equal_u16 => |expect| try self.emitExprToAX(function_name, expect.actual),
            .expect_string => |expect| {
                const source = try self.resolveStringSource(function_name, expect.actual);
                try self.emitLoadStringSourcePointer("zag64_string_ptr", source);
                try self.emitStringSourceLenToA(source);
            },
            else => {},
        }
        try self.out.writer.print("    jsr {s}\n", .{stable_label});
    }

    fn test6502Label(self: *Emitter, call: ast.Test6502Call) ![]const u8 {
        return switch (call) {
            .mark => |id| std.fmt.allocPrint(self.allocator, "zag64_test6502_mark_{x:0>4}", .{id}),
            .prime_regs => |prime| std.fmt.allocPrint(self.allocator, "zag64_test6502_prime_regs_{x:0>4}_{x:0>4}_{x:0>4}_{x:0>4}_{x:0>4}", .{ prime.id, prime.a, prime.x, prime.y, prime.p }),
            .hit => |id| std.fmt.allocPrint(self.allocator, "zag64_test6502_hit_{x:0>4}", .{id}),
            .expect_hit_count => |expect| std.fmt.allocPrint(self.allocator, "zag64_test6502_expect_hit_count_{x:0>4}_{x:0>4}", .{ expect.id, expect.expected }),
            .snapshot => |id| std.fmt.allocPrint(self.allocator, "zag64_test6502_snapshot_{x:0>4}", .{id}),
            .expect_equal_u8 => |expect| std.fmt.allocPrint(self.allocator, "zag64_test6502_expect_equal_u8_{x:0>4}_{x:0>4}", .{ expect.id, expect.expected }),
            .expect_equal_i8 => |expect| std.fmt.allocPrint(self.allocator, "zag64_test6502_expect_equal_i8_{x:0>4}_{x:0>4}", .{ expect.id, expect.expected }),
            .expect_equal_bool => |expect| std.fmt.allocPrint(self.allocator, "zag64_test6502_expect_equal_bool_{x:0>4}_{x:0>4}", .{ expect.id, expect.expected }),
            .expect_equal_u16 => |expect| std.fmt.allocPrint(self.allocator, "zag64_test6502_expect_equal_u16_{x:0>4}_{x:0>4}", .{ expect.id, expect.expected }),
            .expect_string => |expect| try self.test6502StringLabel(expect),
            .expect_a => |expect| std.fmt.allocPrint(self.allocator, "zag64_test6502_expect_a_{x:0>4}_{x:0>4}", .{ expect.id, expect.expected }),
            .expect_x => |expect| std.fmt.allocPrint(self.allocator, "zag64_test6502_expect_x_{x:0>4}_{x:0>4}", .{ expect.id, expect.expected }),
            .expect_y => |expect| std.fmt.allocPrint(self.allocator, "zag64_test6502_expect_y_{x:0>4}_{x:0>4}", .{ expect.id, expect.expected }),
            .expect_sp => |expect| std.fmt.allocPrint(self.allocator, "zag64_test6502_expect_sp_{x:0>4}_{x:0>4}", .{ expect.id, expect.expected }),
            .expect_p => |expect| std.fmt.allocPrint(self.allocator, "zag64_test6502_expect_p_{x:0>4}_{x:0>4}_{x:0>4}", .{ expect.id, expect.mask, expect.expected }),
            .expect_mem_u8 => |expect| std.fmt.allocPrint(self.allocator, "zag64_test6502_expect_mem_u8_{x:0>4}_{x:0>4}_{x:0>4}", .{ expect.id, expect.addr, expect.expected }),
            .expect_mem_u16 => |expect| std.fmt.allocPrint(self.allocator, "zag64_test6502_expect_mem_u16_{x:0>4}_{x:0>4}_{x:0>4}", .{ expect.id, expect.addr, expect.expected }),
            .expect_stack_u8 => |expect| std.fmt.allocPrint(self.allocator, "zag64_test6502_expect_stack_u8_{x:0>4}_{x:0>4}_{x:0>4}", .{ expect.id, expect.offset, expect.expected }),
            .pass => std.fmt.allocPrint(self.allocator, "zag64_test6502_pass", .{}),
            .fail => |code| std.fmt.allocPrint(self.allocator, "zag64_test6502_fail_{x:0>4}", .{code}),
        };
    }

    fn test6502StringLabel(self: *Emitter, expect: ast.ExpectString) ![]const u8 {
        var hex: std.ArrayList(u8) = .empty;
        defer hex.deinit(self.allocator);
        for (expect.expected) |byte| {
            var buf: [2]u8 = undefined;
            _ = try std.fmt.bufPrint(&buf, "{x:0>2}", .{byte});
            try hex.appendSlice(self.allocator, &buf);
        }
        return std.fmt.allocPrint(self.allocator, "zag64_test6502_expect_string_{x:0>4}_{x:0>4}_{s}", .{ expect.id, expect.expected.len, hex.items });
    }

    fn ensureTest6502Hook(self: *Emitter, label: []const u8) ![]const u8 {
        if (self.test_hook_labels.getKey(label)) |existing| {
            self.allocator.free(label);
            return existing;
        }
        try self.test_hook_labels.put(label, {});
        try self.test_hook_order.append(self.allocator, label);
        return label;
    }

    fn emitTest6502Stubs(self: *Emitter) !void {
        if (self.test_hook_order.items.len == 0) return;
        const w = &self.out.writer;
        try w.writeAll("\n; host emulator test hooks\n");
        for (self.test_hook_order.items) |label| {
            try w.print("{s}:\n    rts\n", .{label});
        }
    }

    fn rewriteInlineAsmOperand(self: *Emitter, function: ast.Function, mnemonic: []const u8, operand: []const u8) ![]u8 {
        var rewritten: std.ArrayList(u8) = .empty;
        errdefer rewritten.deinit(self.allocator);

        var i: usize = 0;
        while (i < operand.len) {
            if (operand[i] != '@') {
                try rewritten.append(self.allocator, operand[i]);
                i += 1;
                continue;
            }

            const plain_immediate = i > 0 and operand[i - 1] == '#';
            const pointer_immediate = i >= 2 and operand[i - 2] == '#' and (operand[i - 1] == '<' or operand[i - 1] == '>');
            const any_immediate = plain_immediate or pointer_immediate;
            const name_start = i + 1;
            var name_end = name_start;
            while (name_end < operand.len and (std.ascii.isAlphanumeric(operand[name_end]) or operand[name_end] == '_')) : (name_end += 1) {}
            if (name_end == name_start) return error.InvalidInlineAsmVariableOperand;

            const name = operand[name_start..name_end];
            if (name_end < operand.len and operand[name_end] == '.') {
                const suffix_start = name_end + 1;
                var suffix_end = suffix_start;
                while (suffix_end < operand.len and (std.ascii.isAlphanumeric(operand[suffix_end]) or operand[suffix_end] == '_')) : (suffix_end += 1) {}
                if (suffix_end == suffix_start) return error.UnsupportedInlineAsmStringOperand;

                const suffix = operand[suffix_start..suffix_end];
                if (std.mem.eql(u8, suffix, "data")) {
                    if (plain_immediate) return error.UnsupportedInlineAsmStringOperand;
                    if (self.program.findString(name)) |_| {
                        if (inlineAsmMnemonicWritesMemory(mnemonic, operand)) return error.UnsupportedInlineAsmConstStringWrite;
                        const symbol = try std.fmt.allocPrint(self.allocator, "zag64_str_{s}", .{name});
                        defer self.allocator.free(symbol);
                        try rewritten.appendSlice(self.allocator, symbol);
                    } else if (self.findStringBuffer(function.name, name)) |buffer| {
                        const symbol = try std.fmt.allocPrint(self.allocator, "{s}_{s}_data", .{ buffer.function_name, buffer.name });
                        defer self.allocator.free(symbol);
                        try rewritten.appendSlice(self.allocator, symbol);
                    } else {
                        return error.UnknownInlineAsmStringOperand;
                    }
                    i = suffix_end;
                    continue;
                }

                if (std.mem.eql(u8, suffix, "len")) {
                    if (self.program.findString(name)) |constant| {
                        if (!plain_immediate) return error.UnsupportedInlineAsmStringOperand;
                        const len_text = try std.fmt.allocPrint(self.allocator, "{d}", .{constant.bytes.len});
                        defer self.allocator.free(len_text);
                        try rewritten.appendSlice(self.allocator, len_text);
                    } else if (self.findStringBuffer(function.name, name)) |buffer| {
                        if (any_immediate) return error.UnsupportedInlineAsmRuntimeStringLenImmediate;
                        const symbol = try std.fmt.allocPrint(self.allocator, "{s}_{s}_len", .{ buffer.function_name, buffer.name });
                        defer self.allocator.free(symbol);
                        try rewritten.appendSlice(self.allocator, symbol);
                    } else {
                        return error.UnknownInlineAsmStringOperand;
                    }
                    i = suffix_end;
                    continue;
                }

                return error.UnsupportedInlineAsmStringOperand;
            }

            if (any_immediate) return error.InvalidInlineAsmVariableOperand;
            if (self.program.findString(name) != null or self.findStringBuffer(function.name, name) != null) return error.UnsupportedInlineAsmStringOperand;
            const binding = try self.expectBinding(function.name, name);
            if (!binding.inline_asm_allowed) return error.UnsupportedInlineAsmConstOperand;
            if (!isInlineAsmByteType(binding.ty)) return error.UnsupportedInlineAsmVariableType;
            const symbol = try std.fmt.allocPrint(self.allocator, "{s}_{s}", .{ function.name, name });
            defer self.allocator.free(symbol);
            try rewritten.appendSlice(self.allocator, symbol);
            i = name_end;
        }

        return try rewritten.toOwnedSlice(self.allocator);
    }

    fn inlineAsmMnemonicWritesMemory(mnemonic: []const u8, operand: []const u8) bool {
        if (inlineAsmMnemonicIn(mnemonic, &.{ "sta", "stx", "sty", "inc", "dec" })) return true;
        if (inlineAsmMnemonicIn(mnemonic, &.{ "asl", "lsr", "rol", "ror" })) {
            const trimmed = std.mem.trim(u8, operand, " \t\r");
            return trimmed.len != 0 and !std.ascii.eqlIgnoreCase(trimmed, "a");
        }
        return false;
    }

    fn inlineAsmMnemonicIn(mnemonic: []const u8, list: []const []const u8) bool {
        for (list) |candidate| {
            if (std.ascii.eqlIgnoreCase(mnemonic, candidate)) return true;
        }
        return false;
    }

    fn expectBinding(self: *Emitter, function_name: []const u8, name: []const u8) anyerror!Binding {
        return (try self.findBinding(function_name, name)) orelse error.UnknownVariable;
    }

    fn findBinding(self: *Emitter, function_name: []const u8, name: []const u8) anyerror!?Binding {
        const function = self.findFunction(function_name) orelse return error.UnknownFunction;
        for (function.params) |param| {
            if (std.mem.eql(u8, param.name, name)) return .{ .ty = param.ty, .mutable = true };
            if (self.isStructType(param.ty) and std.mem.startsWith(u8, name, param.name) and name.len > param.name.len and name[param.name.len] == '_') {
                const suffix = name[param.name.len + 1 ..];
                if (try self.resolveStructPathType(param.ty.custom, suffix)) |ty| return .{ .ty = ty, .mutable = true };
            }
        }
        return try self.findBindingInStmts(function_name, function.body, name);
    }

    fn findBindingInStmts(self: *Emitter, function_name: []const u8, statements: []const ast.Stmt, name: []const u8) anyerror!?Binding {
        for (statements) |stmt| {
            switch (stmt) {
                .var_decl => |decl| {
                    if (std.mem.eql(u8, decl.name, name)) {
                        const decl_ty = try self.localDeclType(function_name, decl);
                        return .{
                            .ty = decl_ty,
                            .mutable = decl.mutable,
                            .inline_asm_allowed = decl.mutable,
                        };
                    }
                    if (std.mem.startsWith(u8, name, decl.name) and name.len > decl.name.len and name[decl.name.len] == '_') {
                        const decl_ty = try self.localDeclType(function_name, decl);
                        const suffix = name[decl.name.len + 1 ..];
                        if (self.isStructType(decl_ty)) {
                            if (try self.resolveStructPathType(decl_ty.custom, suffix)) |ty| return .{ .ty = ty, .mutable = decl.mutable };
                        }
                    }
                    if (try self.findBindingInExpr(function_name, decl.init, name)) |binding| return binding;
                },
                .assign => |assign| if (try self.findBindingInExpr(function_name, assign.value, name)) |binding| return binding,
                .add_assign => |assign| if (try self.findBindingInExpr(function_name, assign.value, name)) |binding| return binding,
                .sub_assign => |assign| if (try self.findBindingInExpr(function_name, assign.value, name)) |binding| return binding,
                .mul_assign => |assign| if (try self.findBindingInExpr(function_name, assign.value, name)) |binding| return binding,
                .bit_and_assign => |assign| if (try self.findBindingInExpr(function_name, assign.value, name)) |binding| return binding,
                .bit_or_assign => |assign| if (try self.findBindingInExpr(function_name, assign.value, name)) |binding| return binding,
                .bit_xor_assign => |assign| if (try self.findBindingInExpr(function_name, assign.value, name)) |binding| return binding,
                .shl_assign => |assign| if (try self.findBindingInExpr(function_name, assign.value, name)) |binding| return binding,
                .shr_assign => |assign| if (try self.findBindingInExpr(function_name, assign.value, name)) |binding| return binding,
                .deref_assign => |assign| {
                    if (try self.findBindingInExpr(function_name, assign.target, name)) |binding| return binding;
                    if (try self.findBindingInExpr(function_name, assign.value, name)) |binding| return binding;
                },
                .array_assign => |assign| if (try self.findBindingInArrayAssign(function_name, assign, name)) |binding| return binding,
                .array_add_assign => |assign| if (try self.findBindingInArrayAssign(function_name, assign, name)) |binding| return binding,
                .array_sub_assign => |assign| if (try self.findBindingInArrayAssign(function_name, assign, name)) |binding| return binding,
                .array_mul_assign => |assign| if (try self.findBindingInArrayAssign(function_name, assign, name)) |binding| return binding,
                .array_bit_and_assign => |assign| if (try self.findBindingInArrayAssign(function_name, assign, name)) |binding| return binding,
                .array_bit_or_assign => |assign| if (try self.findBindingInArrayAssign(function_name, assign, name)) |binding| return binding,
                .array_bit_xor_assign => |assign| if (try self.findBindingInArrayAssign(function_name, assign, name)) |binding| return binding,
                .array_shl_assign => |assign| if (try self.findBindingInArrayAssign(function_name, assign, name)) |binding| return binding,
                .array_shr_assign => |assign| if (try self.findBindingInArrayAssign(function_name, assign, name)) |binding| return binding,
                .discard => |expr| if (try self.findBindingInExpr(function_name, expr, name)) |binding| return binding,
                .while_stmt => |while_stmt| {
                    if (try self.findBindingInExpr(function_name, while_stmt.condition, name)) |binding| return binding;
                    if (try self.findBindingInStmts(function_name, while_stmt.body, name)) |binding| return binding;
                },
                .for_stmt => |for_stmt| {
                    if (for_stmt.item_name) |item_name| {
                        if (std.mem.eql(u8, item_name, name)) return .{ .ty = try self.forItemType(function_name, for_stmt), .mutable = false };
                    }
                    if (for_stmt.index_name) |index_name| {
                        if (std.mem.eql(u8, index_name, name)) return .{ .ty = .usize, .mutable = false };
                    }
                    if (try self.findBindingInStmts(function_name, for_stmt.body, name)) |binding| return binding;
                },
                .switch_stmt => |switch_stmt| {
                    if (try self.findBindingInExpr(function_name, switch_stmt.operand, name)) |binding| return binding;
                    for (switch_stmt.prongs) |prong| {
                        if (try self.findBindingInStmts(function_name, prong.body, name)) |binding| return binding;
                    }
                },
                .if_stmt => |if_stmt| {
                    if (try self.findBindingInExpr(function_name, if_stmt.condition, name)) |binding| return binding;
                    if (try self.findBindingInStmts(function_name, if_stmt.then_body, name)) |binding| return binding;
                    if (try self.findBindingInStmts(function_name, if_stmt.else_body, name)) |binding| return binding;
                },
                .call => |call| for (call.args) |arg| {
                    if (try self.findBindingInExpr(function_name, arg, name)) |binding| return binding;
                },
                .return_expr => |expr| if (try self.findBindingInExpr(function_name, expr, name)) |binding| return binding,
                .break_expr => |break_expr| if (try self.findBindingInExpr(function_name, break_expr.value, name)) |binding| return binding,
                .test6502 => |call| if (try self.findBindingInTest6502Call(function_name, call, name)) |binding| return binding,
                .builtin => |builtin| if (try self.findBindingInBuiltin(function_name, builtin, name)) |binding| return binding,
                .field_assign => |field| if (try self.findBindingInExpr(function_name, field.value, name)) |binding| return binding,
                .struct_var => |struct_var| {
                    if (std.mem.eql(u8, struct_var.name, name)) return .{ .ty = .{ .custom = struct_var.type_name }, .mutable = struct_var.mutable };
                    if (std.mem.startsWith(u8, name, struct_var.name) and name.len > struct_var.name.len and name[struct_var.name.len] == '_') {
                        const suffix = name[struct_var.name.len + 1 ..];
                        if (try self.resolveStructPathType(struct_var.type_name, suffix)) |ty| return .{ .ty = ty, .mutable = struct_var.mutable };
                    }
                    for (struct_var.fields) |field| {
                        if (try self.findBindingInExpr(function_name, field.value, name)) |binding| return binding;
                    }
                },
                else => {},
            }
        }
        return null;
    }

    fn resolveStructPathType(self: *Emitter, struct_name: []const u8, suffix: []const u8) !?ast.Type {
        const decl = self.program.findStruct(struct_name) orelse return error.UnsupportedStruct;
        for (decl.fields) |field| {
            if (std.mem.eql(u8, suffix, field.name)) return field.ty;
            if (std.mem.startsWith(u8, suffix, field.name) and suffix.len > field.name.len and suffix[field.name.len] == '_') {
                const rest = suffix[field.name.len + 1 ..];
                switch (field.ty) {
                    .custom => |nested| {
                        if (self.program.findStruct(nested) != null) {
                            if (try self.resolveStructPathType(nested, rest)) |ty| return ty;
                        }
                    },
                    else => {},
                }
            }
        }
        return null;
    }

    fn findBindingInExpr(self: *Emitter, function_name: []const u8, expr: ast.Expr, name: []const u8) anyerror!?Binding {
        return switch (expr) {
            .add, .sub, .mul, .bit_and, .bit_or, .bit_xor, .shl, .shr, .eq, .ne, .lt, .lte, .gt, .gte, .bool_and, .bool_or => |binary| blk: {
                if (try self.findBindingInExpr(function_name, binary.lhs.*, name)) |binding| break :blk binding;
                if (try self.findBindingInExpr(function_name, binary.rhs.*, name)) |binding| break :blk binding;
                break :blk null;
            },
            .not, .bit_not, .deref, .ptr_from_int, .int_from_ptr => |child| try self.findBindingInExpr(function_name, child.*, name),
            .as_cast => |as_cast| try self.findBindingInExpr(function_name, as_cast.expr.*, name),
            .address_of => null,
            .if_expr => |if_expr| blk: {
                if (try self.findBindingInExpr(function_name, if_expr.condition.*, name)) |binding| break :blk binding;
                if (try self.findBindingInExpr(function_name, if_expr.then_expr.*, name)) |binding| break :blk binding;
                if (try self.findBindingInExpr(function_name, if_expr.else_expr.*, name)) |binding| break :blk binding;
                break :blk null;
            },
            .switch_expr => |switch_expr| blk: {
                if (try self.findBindingInExpr(function_name, switch_expr.operand.*, name)) |binding| break :blk binding;
                for (switch_expr.prongs) |prong| {
                    if (try self.findBindingInExpr(function_name, prong.value, name)) |binding| break :blk binding;
                }
                break :blk null;
            },
            .block_expr => |block_expr| try self.findBindingInStmts(function_name, block_expr.body, name),
            .call => |call| blk: {
                for (call.args) |arg| {
                    if (try self.findBindingInExpr(function_name, arg, name)) |binding| break :blk binding;
                }
                break :blk null;
            },
            .array_literal => |literal| blk: {
                for (literal.values) |value| {
                    if (try self.findBindingInExpr(function_name, value, name)) |binding| break :blk binding;
                }
                break :blk null;
            },
            .struct_literal => |literal| blk: {
                for (literal.fields) |field| {
                    if (try self.findBindingInExpr(function_name, field.value, name)) |binding| break :blk binding;
                }
                break :blk null;
            },
            .array_index => |index| try self.findBindingInExpr(function_name, index.index.*, name),
            .value, .c64_read_petscii, .c64_wait_petscii => null,
        };
    }

    fn findBindingInArrayAssign(self: *Emitter, function_name: []const u8, assign: ast.ArrayAssign, name: []const u8) anyerror!?Binding {
        if (try self.findBindingInExpr(function_name, assign.index, name)) |binding| return binding;
        return try self.findBindingInExpr(function_name, assign.value, name);
    }

    fn findBindingInTest6502Call(self: *Emitter, function_name: []const u8, call: ast.Test6502Call, name: []const u8) anyerror!?Binding {
        return switch (call) {
            .expect_equal_u8 => |expect| try self.findBindingInExpr(function_name, expect.actual, name),
            .expect_equal_i8 => |expect| try self.findBindingInExpr(function_name, expect.actual, name),
            .expect_equal_bool => |expect| try self.findBindingInExpr(function_name, expect.actual, name),
            .expect_equal_u16 => |expect| try self.findBindingInExpr(function_name, expect.actual, name),
            else => null,
        };
    }

    fn findBindingInBuiltin(self: *Emitter, function_name: []const u8, builtin: ast.BuiltinCall, name: []const u8) anyerror!?Binding {
        return switch (builtin) {
            .put_at => |put| try self.findBindingInExpr(function_name, put.ch, name),
            .hex_at => |hex| try self.findBindingInExpr(function_name, hex.value, name),
            .hex16_at => |hex| try self.findBindingInExpr(function_name, hex.value, name),
            .console_print => |print| blk: {
                for (print.args) |arg| switch (arg) {
                    .value => |expr| if (try self.findBindingInExpr(function_name, expr, name)) |binding| break :blk binding,
                    .string => {},
                };
                break :blk null;
            },
            .sleep_ticks => |sleep| try self.findBindingInExpr(function_name, sleep.ticks, name),
            .sleep_frames => |sleep| try self.findBindingInExpr(function_name, sleep.ticks, name),
            else => null,
        };
    }

    fn localDeclType(self: *Emitter, function_name: []const u8, decl: ast.VarDecl) anyerror!ast.Type {
        if (decl.ty) |ty| return ty;
        return try self.exprType(function_name, decl.init);
    }

    fn isWordType(ty: ast.Type) bool {
        return switch (ty) {
            .u16, .i16, .usize => true,
            else => false,
        };
    }

    fn isPointerType(ty: ast.Type) bool {
        return switch (ty) {
            .pointer => true,
            else => false,
        };
    }

    fn isWideValueType(ty: ast.Type) bool {
        return isWordType(ty) or isPointerType(ty);
    }

    fn isArrayType(ty: ast.Type) bool {
        return switch (ty) {
            .array => true,
            else => false,
        };
    }

    fn isSignedType(ty: ast.Type) bool {
        return switch (ty) {
            .i8, .i16 => true,
            else => false,
        };
    }

    fn isBoolType(ty: ast.Type) bool {
        return switch (ty) {
            .bool => true,
            else => false,
        };
    }

    fn isEnumType(self: *Emitter, ty: ast.Type) bool {
        return switch (ty) {
            .custom => |name| self.program.findEnum(name) != null,
            else => false,
        };
    }

    fn isStructType(self: *Emitter, ty: ast.Type) bool {
        return switch (ty) {
            .custom => |name| self.program.findStruct(name) != null,
            else => false,
        };
    }

    fn pointerChildToType(child: ast.PointerChildType) ast.Type {
        return switch (child) {
            .scalar => |scalar| scalarTypeToType(scalar),
            .custom => |name| .{ .custom = name },
        };
    }

    fn pointerChildTypesEqual(a: ast.PointerChildType, b: ast.PointerChildType) bool {
        return switch (a) {
            .scalar => |a_scalar| switch (b) {
                .scalar => |b_scalar| a_scalar == b_scalar,
                else => false,
            },
            .custom => |a_name| switch (b) {
                .custom => |b_name| std.mem.eql(u8, a_name, b_name),
                else => false,
            },
        };
    }

    fn validatePointerChildType(self: *Emitter, child: ast.PointerChildType) !ast.Type {
        const ty = pointerChildToType(child);
        if (self.isStructType(ty) or isArrayType(ty)) return error.UnsupportedPointerType;
        if (ty == .custom and !self.isEnumType(ty)) return error.UnsupportedPointerType;
        return ty;
    }

    fn validateAsTargetType(self: *Emitter, ty: ast.Type) !void {
        switch (ty) {
            .bool, .u8, .i8, .u16, .i16, .usize => {},
            .custom => {
                if (!self.isEnumType(ty)) return error.UnsupportedCast;
            },
            .pointer => |ptr| {
                _ = try self.validatePointerChildType(ptr.child);
            },
            else => return error.UnsupportedCast,
        }
    }

    fn intLiteralFitsType(ty: ast.Type, literal: u16) bool {
        return switch (ty) {
            .u8, .i8 => literal <= 255,
            .u16, .i16, .usize => true,
            else => false,
        };
    }

    fn isUnsignedIntegerType(ty: ast.Type) bool {
        return switch (ty) {
            .u8, .u16, .usize => true,
            else => false,
        };
    }

    fn validateAsCast(self: *Emitter, function_name: []const u8, cast: ast.AsCast) !ast.Type {
        try self.validateAsTargetType(cast.ty);
        if (cast.ty == .pointer) {
            switch (cast.expr.*) {
                .ptr_from_int, .address_of => {
                    _ = try self.exprTypeAllowContext(function_name, cast.expr.*, cast.ty);
                },
                else => {
                    const actual_ty = try self.exprType(function_name, cast.expr.*);
                    if (!typesEqual(actual_ty, cast.ty)) return error.UnsupportedPointerCast;
                },
            }
            return cast.ty;
        }
        if (self.isEnumType(cast.ty)) {
            const actual_ty = try self.exprTypeAllowContext(function_name, cast.expr.*, cast.ty);
            if (!typesEqual(actual_ty, cast.ty)) return error.UnsupportedEnumLiteral;
            return cast.ty;
        }
        if (isBoolType(cast.ty)) {
            if (!isBoolType(try self.exprType(function_name, cast.expr.*))) return error.UnsupportedCast;
            return cast.ty;
        }
        if (exprIntLiteral(cast.expr.*)) |literal| {
            if (!intLiteralFitsType(cast.ty, literal)) return error.Overflow;
            return cast.ty;
        }
        const actual_ty = try self.exprType(function_name, cast.expr.*);
        if (!isNumericScalarType(cast.ty) or !isNumericScalarType(actual_ty)) return error.UnsupportedCast;
        if (typesEqual(cast.ty, actual_ty)) return cast.ty;
        if (isSignedType(cast.ty) or isSignedType(actual_ty)) return error.UnsupportedCast;
        if (isUnsignedIntegerType(cast.ty) and isUnsignedIntegerType(actual_ty)) {
            if (cast.ty == .u8 and actual_ty != .u8) return error.Overflow;
            if (cast.ty == .u16 and actual_ty == .usize) return error.Overflow;
            return cast.ty;
        }
        return error.UnsupportedCast;
    }

    fn canUseTypedValueAs(self: *Emitter, value_ty: ast.Type, expected_ty: ast.Type) bool {
        if (typesEqual(value_ty, expected_ty)) return true;
        if (self.isEnumType(value_ty) or self.isEnumType(expected_ty)) return false;
        if (isBoolType(value_ty) or isBoolType(expected_ty)) return false;
        if (isSignedType(value_ty) or isSignedType(expected_ty)) return false;
        if (!isNumericScalarType(value_ty) or !isNumericScalarType(expected_ty)) return false;
        if (expected_ty == .u8 and value_ty != .u8) return false;
        if (expected_ty == .u16 and value_ty == .usize) return false;
        return true;
    }

    fn maybeManyPointerIndexChildType(self: *Emitter, function_name: []const u8, name: []const u8, index: ast.Expr) !?ast.Type {
        if (try self.findBinding(function_name, name)) |binding| {
            if (binding.ty == .pointer) {
                if (!binding.ty.pointer.is_many) return error.UnsupportedPointerTarget;
                const child_ty = try self.validatePointerChildType(binding.ty.pointer.child);
                try self.validatePointerIndexExpr(function_name, index);
                return child_ty;
            }
        }
        return null;
    }

    fn expectManyPointerIndex(self: *Emitter, function_name: []const u8, name: []const u8, index: ast.Expr) !struct { ptr_ty: ast.Type, child_ty: ast.Type } {
        const binding = try self.expectBinding(function_name, name);
        if (binding.ty != .pointer or !binding.ty.pointer.is_many) return error.UnsupportedPointerTarget;
        const child_ty = try self.validatePointerChildType(binding.ty.pointer.child);
        try self.validatePointerIndexExpr(function_name, index);
        return .{ .ptr_ty = binding.ty, .child_ty = child_ty };
    }

    fn validatePointerIndexExpr(self: *Emitter, function_name: []const u8, index: ast.Expr) !void {
        const index_ty = try self.exprType(function_name, index);
        if (!isNumericScalarType(index_ty) or isBoolType(index_ty) or isSignedType(index_ty)) return error.UnsupportedArrayIndex;
    }

    fn enumTagValue(self: *Emitter, enum_name: []const u8, tag_name: []const u8) !u8 {
        const decl = self.program.findEnum(enum_name) orelse return error.UnsupportedEnumLiteral;
        for (decl.tags) |tag| {
            if (std.mem.eql(u8, tag.name, tag_name)) return tag.value;
        }
        return error.UnsupportedEnumLiteral;
    }

    fn enumLiteralValue(self: *Emitter, expected_ty: ast.Type, literal: ast.EnumLiteral) !u8 {
        const enum_name = switch (expected_ty) {
            .custom => |name| name,
            else => return error.UnsupportedEnumLiteral,
        };
        if (literal.enum_name) |actual_name| {
            if (!std.mem.eql(u8, actual_name, enum_name)) return error.UnsupportedEnumLiteral;
        }
        return try self.enumTagValue(enum_name, literal.tag);
    }

    fn isInlineAsmByteType(ty: ast.Type) bool {
        return switch (ty) {
            .u8, .i8, .bool => true,
            else => false,
        };
    }

    fn forItemType(self: *Emitter, function_name: []const u8, for_stmt: ast.ForStmt) !ast.Type {
        return switch (for_stmt.source) {
            .array => |name| blk: {
                const array_ref = try self.resolveArray(function_name, name);
                defer array_ref.deinit(self.allocator);
                break :blk arrayElemToType(array_ref.ty.elem);
            },
            .array_indexed => |name| blk: {
                const array_ref = try self.resolveArray(function_name, name);
                defer array_ref.deinit(self.allocator);
                break :blk arrayElemToType(array_ref.ty.elem);
            },
            .range => .usize,
        };
    }

    fn emitStructVar(self: *Emitter, function_name: []const u8, struct_var: ast.StructVar) !void {
        try self.emitStructLiteralFields(function_name, struct_var.name, struct_var.type_name, struct_var.fields);
    }

    fn emitStructLiteralFields(self: *Emitter, function_name: []const u8, prefix: []const u8, type_name: []const u8, fields: []const ast.StructFieldInit) anyerror!void {
        try self.emitStructLiteralFieldsFrom(function_name, function_name, prefix, type_name, fields);
    }

    fn emitStructLiteralFieldsFrom(self: *Emitter, dest_function: []const u8, eval_function: []const u8, prefix: []const u8, type_name: []const u8, fields: []const ast.StructFieldInit) anyerror!void {
        const decl = self.program.findStruct(type_name) orelse return error.UnsupportedStruct;
        for (decl.fields) |field_decl| {
            const init = findStructFieldInit(fields, field_decl.name) orelse return error.UnsupportedStruct;
            const field_name = try std.fmt.allocPrint(self.allocator, "{s}_{s}", .{ prefix, field_decl.name });
            defer self.allocator.free(field_name);
            switch (field_decl.ty) {
                .array => |array_ty| {
                    const literal = switch (init.value) {
                        .array_literal => |literal| literal,
                        else => return error.UnsupportedArrayLiteral,
                    };
                    try self.validateArrayLiteral(eval_function, array_ty, literal);
                    for (literal.values, 0..) |value, index| {
                        const label = try std.fmt.allocPrint(self.allocator, "{s}_{s}", .{ dest_function, field_name });
                        defer self.allocator.free(label);
                        const array_ref = ArrayRef{ .ty = array_ty, .mutable = true, .label = label };
                        try self.validateArrayElementValue(eval_function, array_ty, value);
                        try self.emitStoreArrayElement(eval_function, array_ref, .{ .value = .{ .int = @as(u16, @intCast(index)) } }, value);
                    }
                },
                .custom => |custom| {
                    if (self.program.findStruct(custom) != null) {
                        try self.emitStructExprToFunctionStorage(dest_function, field_name, eval_function, custom, init.value);
                    } else if (self.program.findEnum(custom) != null) {
                        try self.emitExprToAExpected(eval_function, init.value, field_decl.ty);
                        try self.out.writer.print("    sta {s}_{s}\n", .{ dest_function, field_name });
                    } else {
                        return error.UnsupportedStruct;
                    }
                },
                .u16, .i16, .usize => {
                    try self.emitExprToAX(eval_function, init.value);
                    try self.out.writer.print("    sta {s}_{s}\n    stx {s}_{s}+1\n", .{ dest_function, field_name, dest_function, field_name });
                },
                else => {
                    try self.emitExprToAExpected(eval_function, init.value, field_decl.ty);
                    try self.out.writer.print("    sta {s}_{s}\n", .{ dest_function, field_name });
                },
            }
        }
        for (fields) |init| {
            if (findStructFieldDecl(decl, init.name) == null) return error.UnsupportedStruct;
        }
    }

    fn emitStructExprToStorage(self: *Emitter, function_name: []const u8, dest_prefix: []const u8, type_name: []const u8, expr: ast.Expr) anyerror!void {
        try self.emitStructExprToFunctionStorage(function_name, dest_prefix, function_name, type_name, expr);
    }

    fn emitStructExprToFunctionStorage(self: *Emitter, dest_function: []const u8, dest_prefix: []const u8, source_function: []const u8, type_name: []const u8, expr: ast.Expr) anyerror!void {
        switch (expr) {
            .struct_literal => |literal| {
                if (!std.mem.eql(u8, literal.type_name, type_name)) return error.UnsupportedStruct;
                try self.emitStructLiteralFieldsFrom(dest_function, source_function, dest_prefix, type_name, literal.fields);
            },
            .value => |value| switch (value) {
                .ident => |ident| {
                    const binding = try self.expectBinding(source_function, ident);
                    if (!typesEqual(binding.ty, .{ .custom = type_name })) return error.UnsupportedStruct;
                    try self.emitCopyStructStorage(dest_function, dest_prefix, source_function, ident, type_name);
                },
                .field => |field| {
                    const source_prefix = try std.fmt.allocPrint(self.allocator, "{s}_{s}", .{ field.base, field.field });
                    defer self.allocator.free(source_prefix);
                    const source_ty = try self.valueType(source_function, value);
                    if (!typesEqual(source_ty, .{ .custom = type_name })) return error.UnsupportedStruct;
                    try self.emitCopyStructStorage(dest_function, dest_prefix, source_function, source_prefix, type_name);
                },
                else => return error.UnsupportedStruct,
            },
            .call => |call| {
                const callee = try self.functionForCall(call);
                if (!typesEqual(callee.return_type, .{ .custom = type_name })) return error.UnsupportedStruct;
                try self.emitCall(source_function, call);
                try self.emitCopyStructStorage(dest_function, dest_prefix, callee.name, "return", type_name);
            },
            else => return error.UnsupportedStruct,
        }
    }

    fn emitCopyStructStorage(self: *Emitter, dest_function: []const u8, dest_prefix: []const u8, source_function: []const u8, source_prefix: []const u8, type_name: []const u8) !void {
        const decl = self.program.findStruct(type_name) orelse return error.UnsupportedStruct;
        for (decl.fields) |field| {
            const dest_field = try std.fmt.allocPrint(self.allocator, "{s}_{s}", .{ dest_prefix, field.name });
            defer self.allocator.free(dest_field);
            const source_field = try std.fmt.allocPrint(self.allocator, "{s}_{s}", .{ source_prefix, field.name });
            defer self.allocator.free(source_field);
            switch (field.ty) {
                .array => |array_ty| try self.emitCopyArrayStorage(dest_function, dest_field, source_function, source_field, arrayStorageBytes(array_ty)),
                .custom => |custom| {
                    if (self.program.findStruct(custom) != null) {
                        try self.emitCopyStructStorage(dest_function, dest_field, source_function, source_field, custom);
                    } else {
                        try self.out.writer.print("    lda {s}_{s}\n    sta {s}_{s}\n", .{ source_function, source_field, dest_function, dest_field });
                    }
                },
                .u16, .i16, .usize => try self.out.writer.print(
                    "    lda {s}_{s}\n    sta {s}_{s}\n    lda {s}_{s}+1\n    sta {s}_{s}+1\n",
                    .{ source_function, source_field, dest_function, dest_field, source_function, source_field, dest_function, dest_field },
                ),
                else => try self.out.writer.print("    lda {s}_{s}\n    sta {s}_{s}\n", .{ source_function, source_field, dest_function, dest_field }),
            }
        }
    }

    fn emitCopyArrayStorage(self: *Emitter, dest_function: []const u8, dest_name: []const u8, source_function: []const u8, source_name: []const u8, byte_count: u16) !void {
        for (0..byte_count) |offset| {
            try self.out.writer.print("    lda {s}_{s}+{d}\n    sta {s}_{s}+{d}\n", .{ source_function, source_name, offset, dest_function, dest_name, offset });
        }
    }

    fn emitArrayVarDecl(self: *Emitter, function_name: []const u8, decl: ast.VarDecl, array_ty: ast.ArrayType) !void {
        const literal = switch (decl.init) {
            .array_literal => |literal| literal,
            else => return error.UnsupportedArrayLiteral,
        };
        try self.validateArrayLiteral(function_name, array_ty, literal);
        for (literal.values, 0..) |value, index| {
            try self.emitStoreArrayElementImmediate(function_name, decl.name, array_ty, @as(u16, @intCast(index)), value);
        }
    }

    fn emitArrayAssign(self: *Emitter, function_name: []const u8, assign: ast.ArrayAssign) !void {
        if (try self.maybeManyPointerIndexChildType(function_name, assign.name, assign.index)) |elem_ty| {
            try self.emitStorePointerIndexElement(function_name, assign, elem_ty);
            return;
        }
        const array_ref = try self.resolveArray(function_name, assign.name);
        defer array_ref.deinit(self.allocator);
        if (!array_ref.mutable) return error.ImmutableLocalMutation;
        try self.validateArrayElementValue(function_name, array_ref.ty, assign.value);
        try self.validateArrayIndexLiteral(array_ref.ty, assign.index);
        try self.emitStoreArrayElement(function_name, array_ref, assign.index, assign.value);
    }

    fn emitDerefAssign(self: *Emitter, function_name: []const u8, assign: ast.DerefAssign) !void {
        const ptr_expr = switch (assign.target) {
            .deref => |child| child.*,
            else => return error.UnsupportedPointerTarget,
        };
        const ptr_ty = try self.exprType(function_name, ptr_expr);
        if (ptr_ty != .pointer) return error.UnsupportedPointerTarget;
        const child_ty = try self.validatePointerChildType(ptr_ty.pointer.child);
        self.uses_pointer = true;
        if (isWordType(child_ty)) {
            try self.emitExprToAX(function_name, assign.value);
            try self.out.writer.writeAll("    sta zag64_ptr_value\n    stx zag64_ptr_value+1\n");
        } else {
            try self.emitExprToAExpected(function_name, assign.value, child_ty);
            try self.out.writer.writeAll("    sta zag64_ptr_value\n");
        }
        try self.emitExprToAXExpected(function_name, ptr_expr, ptr_ty);
        try self.out.writer.writeAll("    sta zag64_ptr_tmp\n    stx zag64_ptr_tmp+1\n    ldy #0\n");
        if (isWordType(child_ty)) {
            try self.out.writer.writeAll("    lda zag64_ptr_value\n    sta (zag64_ptr_tmp),y\n    iny\n    lda zag64_ptr_value+1\n    sta (zag64_ptr_tmp),y\n");
        } else {
            try self.out.writer.writeAll("    lda zag64_ptr_value\n    sta (zag64_ptr_tmp),y\n");
        }
    }

    fn emitArrayMathAssign(self: *Emitter, function_name: []const u8, assign: ast.ArrayAssign, op: MathOp) !void {
        if (try self.maybeManyPointerIndexChildType(function_name, assign.name, assign.index)) |elem_ty| {
            try self.validatePointerElementValue(function_name, elem_ty, assign.value);
            const lhs = try self.arrayIndexExpr(assign.name, assign.index);
            defer {
                ast.freeExpr(self.allocator, lhs.index.*);
                self.allocator.destroy(lhs.index);
            }
            const value_node = try self.allocator.create(ast.Expr);
            value_node.* = try self.cloneExpr(assign.value);
            defer {
                ast.freeExpr(self.allocator, value_node.*);
                self.allocator.destroy(value_node);
            }
            const lhs_node = try self.allocator.create(ast.Expr);
            lhs_node.* = .{ .array_index = lhs };
            defer self.allocator.destroy(lhs_node);
            const combined = switch (op) {
                .add => ast.Expr{ .add = .{ .lhs = lhs_node, .rhs = value_node } },
                .sub => ast.Expr{ .sub = .{ .lhs = lhs_node, .rhs = value_node } },
            };
            if (isWordType(elem_ty)) {
                try self.emitExprToAX(function_name, combined);
            } else {
                try self.emitExprToA(function_name, combined);
            }
            lhs_node.* = .{ .value = .{ .int = 0 } };
            try self.emitStorePointerIndexElementFromResult(function_name, assign.name, assign.index, elem_ty);
            return;
        }
        const array_ref = try self.resolveArray(function_name, assign.name);
        defer array_ref.deinit(self.allocator);
        if (!array_ref.mutable) return error.ImmutableLocalMutation;
        const elem_ty = arrayElemToType(array_ref.ty.elem);
        try self.validateArrayElementValue(function_name, array_ref.ty, assign.value);
        try self.validateArrayIndexLiteral(array_ref.ty, assign.index);
        const lhs = try self.arrayIndexExpr(assign.name, assign.index);
        defer {
            ast.freeExpr(self.allocator, lhs.index.*);
            self.allocator.destroy(lhs.index);
        }
        const value_node = try self.allocator.create(ast.Expr);
        value_node.* = try self.cloneExpr(assign.value);
        defer {
            ast.freeExpr(self.allocator, value_node.*);
            self.allocator.destroy(value_node);
        }
        const lhs_node = try self.allocator.create(ast.Expr);
        lhs_node.* = .{ .array_index = lhs };
        defer self.allocator.destroy(lhs_node);
        const combined = switch (op) {
            .add => ast.Expr{ .add = .{ .lhs = lhs_node, .rhs = value_node } },
            .sub => ast.Expr{ .sub = .{ .lhs = lhs_node, .rhs = value_node } },
        };
        if (isWordType(elem_ty)) {
            try self.emitExprToAX(function_name, combined);
        } else {
            try self.emitExprToA(function_name, combined);
        }
        lhs_node.* = .{ .value = .{ .int = 0 } };
        try self.emitStoreArrayElementFromResult(function_name, array_ref, assign.index, elem_ty);
    }

    fn emitArrayMulAssign(self: *Emitter, function_name: []const u8, assign: ast.ArrayAssign) !void {
        if (try self.maybeManyPointerIndexChildType(function_name, assign.name, assign.index)) |elem_ty| {
            try self.validateMultiplicationTypes(elem_ty, try self.exprType(function_name, assign.value));
            var index_copy = assign.index;
            try self.emitPointerIndexToAX(function_name, .{ .name = assign.name, .index = &index_copy });
            try self.out.writer.writeAll("    sta zag64_mul_lhs\n    stx zag64_mul_lhs+1\n");
            try self.emitExprToAX(function_name, assign.value);
            try self.out.writer.writeAll("    sta zag64_mul_rhs\n    stx zag64_mul_rhs+1\n    jsr zag64_mul16\n");
            self.uses_multiply = true;
            try self.emitStorePointerIndexElementFromResult(function_name, assign.name, assign.index, elem_ty);
            return;
        }
        const array_ref = try self.resolveArray(function_name, assign.name);
        defer array_ref.deinit(self.allocator);
        if (!array_ref.mutable) return error.ImmutableLocalMutation;
        const elem_ty = arrayElemToType(array_ref.ty.elem);
        try self.validateArrayIndexLiteral(array_ref.ty, assign.index);
        try self.validateMultiplicationTypes(elem_ty, try self.exprType(function_name, assign.value));
        try self.emitArrayIndexToAX(function_name, array_ref, assign.index);
        try self.out.writer.writeAll("    sta zag64_mul_lhs\n    stx zag64_mul_lhs+1\n");
        try self.emitExprToAX(function_name, assign.value);
        try self.out.writer.writeAll("    sta zag64_mul_rhs\n    stx zag64_mul_rhs+1\n    jsr zag64_mul16\n");
        self.uses_multiply = true;
        try self.emitStoreArrayElementFromResult(function_name, array_ref, assign.index, elem_ty);
    }

    fn emitArrayBitwiseAssign(self: *Emitter, function_name: []const u8, assign: ast.ArrayAssign, op: BitwiseOp) !void {
        if (try self.maybeManyPointerIndexChildType(function_name, assign.name, assign.index)) |elem_ty| {
            try self.validateBitwiseTypes(elem_ty, try self.exprType(function_name, assign.value));
            const lhs = try self.arrayIndexExpr(assign.name, assign.index);
            defer {
                ast.freeExpr(self.allocator, lhs.index.*);
                self.allocator.destroy(lhs.index);
            }
            const value_node = try self.allocator.create(ast.Expr);
            value_node.* = try self.cloneExpr(assign.value);
            defer {
                ast.freeExpr(self.allocator, value_node.*);
                self.allocator.destroy(value_node);
            }
            const lhs_node = try self.allocator.create(ast.Expr);
            lhs_node.* = .{ .array_index = lhs };
            defer self.allocator.destroy(lhs_node);
            const combined = switch (op) {
                .bit_and => ast.Expr{ .bit_and = .{ .lhs = lhs_node, .rhs = value_node } },
                .bit_or => ast.Expr{ .bit_or = .{ .lhs = lhs_node, .rhs = value_node } },
                .bit_xor => ast.Expr{ .bit_xor = .{ .lhs = lhs_node, .rhs = value_node } },
            };
            if (isWordType(elem_ty)) {
                try self.emitExprToAX(function_name, combined);
            } else {
                try self.emitExprToA(function_name, combined);
            }
            lhs_node.* = .{ .value = .{ .int = 0 } };
            try self.emitStorePointerIndexElementFromResult(function_name, assign.name, assign.index, elem_ty);
            return;
        }
        const array_ref = try self.resolveArray(function_name, assign.name);
        defer array_ref.deinit(self.allocator);
        if (!array_ref.mutable) return error.ImmutableLocalMutation;
        const elem_ty = arrayElemToType(array_ref.ty.elem);
        try self.validateArrayIndexLiteral(array_ref.ty, assign.index);
        try self.validateBitwiseTypes(elem_ty, try self.exprType(function_name, assign.value));
        const lhs = try self.arrayIndexExpr(assign.name, assign.index);
        defer {
            ast.freeExpr(self.allocator, lhs.index.*);
            self.allocator.destroy(lhs.index);
        }
        const value_node = try self.allocator.create(ast.Expr);
        value_node.* = try self.cloneExpr(assign.value);
        defer {
            ast.freeExpr(self.allocator, value_node.*);
            self.allocator.destroy(value_node);
        }
        const lhs_node = try self.allocator.create(ast.Expr);
        lhs_node.* = .{ .array_index = lhs };
        defer self.allocator.destroy(lhs_node);
        const combined = switch (op) {
            .bit_and => ast.Expr{ .bit_and = .{ .lhs = lhs_node, .rhs = value_node } },
            .bit_or => ast.Expr{ .bit_or = .{ .lhs = lhs_node, .rhs = value_node } },
            .bit_xor => ast.Expr{ .bit_xor = .{ .lhs = lhs_node, .rhs = value_node } },
        };
        if (isWordType(elem_ty)) {
            try self.emitExprToAX(function_name, combined);
        } else {
            try self.emitExprToA(function_name, combined);
        }
        lhs_node.* = .{ .value = .{ .int = 0 } };
        try self.emitStoreArrayElementFromResult(function_name, array_ref, assign.index, elem_ty);
    }

    fn emitArrayShiftAssign(self: *Emitter, function_name: []const u8, assign: ast.ArrayAssign, op: ShiftOp) !void {
        if (try self.maybeManyPointerIndexChildType(function_name, assign.name, assign.index)) |elem_ty| {
            try self.validateShiftTypes(elem_ty, try self.exprType(function_name, assign.value), assign.value);
            self.uses_shift = true;
            try self.emitExprToA(function_name, assign.value);
            try self.out.writer.writeAll("    sta zag64_shift_count\n");
            var index_copy = assign.index;
            try self.emitPointerIndexToAX(function_name, .{ .name = assign.name, .index = &index_copy });
            try self.out.writer.print("    jsr {s}\n", .{shiftRoutineName(op)});
            try self.emitStorePointerIndexElementFromResult(function_name, assign.name, assign.index, elem_ty);
            return;
        }
        const array_ref = try self.resolveArray(function_name, assign.name);
        defer array_ref.deinit(self.allocator);
        if (!array_ref.mutable) return error.ImmutableLocalMutation;
        const elem_ty = arrayElemToType(array_ref.ty.elem);
        try self.validateArrayIndexLiteral(array_ref.ty, assign.index);
        try self.validateShiftTypes(elem_ty, try self.exprType(function_name, assign.value), assign.value);
        self.uses_shift = true;
        try self.emitExprToA(function_name, assign.value);
        try self.out.writer.writeAll("    sta zag64_shift_count\n");
        try self.emitArrayIndexToAX(function_name, array_ref, assign.index);
        try self.out.writer.print("    jsr {s}\n", .{shiftRoutineName(op)});
        try self.emitStoreArrayElementFromResult(function_name, array_ref, assign.index, elem_ty);
    }

    fn emitArrayIndexToAOwned(self: *Emitter, function_name: []const u8, index: ast.ArrayIndex) !void {
        const array_ref = self.resolveArray(function_name, index.name) catch |err| switch (err) {
            error.UnknownVariable => {
                try self.emitPointerIndexToA(function_name, index);
                return;
            },
            else => return err,
        };
        defer array_ref.deinit(self.allocator);
        try self.emitArrayIndexToA(function_name, array_ref, index.index.*);
    }

    fn emitArrayIndexToAXOwned(self: *Emitter, function_name: []const u8, index: ast.ArrayIndex) !void {
        const array_ref = self.resolveArray(function_name, index.name) catch |err| switch (err) {
            error.UnknownVariable => {
                try self.emitPointerIndexToAX(function_name, index);
                return;
            },
            else => return err,
        };
        defer array_ref.deinit(self.allocator);
        try self.emitArrayIndexToAX(function_name, array_ref, index.index.*);
    }

    fn emitArrayIndexToA(self: *Emitter, function_name: []const u8, array_ref: ArrayRef, index: ast.Expr) !void {
        try self.validateArrayIndexLiteral(array_ref.ty, index);
        const offset = arrayOffsetLiteral(array_ref.ty, index);
        if (offset) |literal_offset| {
            try self.out.writer.print("    lda {s}+{d}\n", .{ array_ref.label, literal_offset });
            return;
        }
        try self.emitExprToA(function_name, index);
        if (arrayElemIsWord(array_ref.ty.elem)) try self.out.writer.writeAll("    asl\n");
        try self.out.writer.print("    tay\n    lda {s},y\n", .{array_ref.label});
    }

    fn emitArrayIndexToAX(self: *Emitter, function_name: []const u8, array_ref: ArrayRef, index: ast.Expr) !void {
        try self.validateArrayIndexLiteral(array_ref.ty, index);
        if (!arrayElemIsWord(array_ref.ty.elem)) {
            try self.emitArrayIndexToA(function_name, array_ref, index);
            try self.out.writer.writeAll("    ldx #0\n");
            return;
        }
        const offset = arrayOffsetLiteral(array_ref.ty, index);
        if (offset) |literal_offset| {
            try self.out.writer.print("    ldx {s}+{d}\n    lda {s}+{d}\n", .{ array_ref.label, literal_offset + 1, array_ref.label, literal_offset });
            return;
        }
        try self.emitExprToA(function_name, index);
        try self.out.writer.print("    asl\n    tay\n    lda {s},y\n    pha\n    iny\n    lda {s},y\n    tax\n    pla\n", .{ array_ref.label, array_ref.label });
    }

    fn emitStoreArrayElementImmediate(self: *Emitter, function_name: []const u8, name: []const u8, array_ty: ast.ArrayType, index: u16, value: ast.Expr) !void {
        const label = try std.fmt.allocPrint(self.allocator, "{s}_{s}", .{ function_name, name });
        defer self.allocator.free(label);
        const array_ref = ArrayRef{ .ty = array_ty, .mutable = true, .label = label };
        try self.validateArrayElementValue(function_name, array_ty, value);
        try self.emitStoreArrayElement(function_name, array_ref, .{ .value = .{ .int = index } }, value);
    }

    fn emitStoreArrayElement(self: *Emitter, function_name: []const u8, array_ref: ArrayRef, index: ast.Expr, value: ast.Expr) !void {
        const elem_ty = arrayElemToType(array_ref.ty.elem);
        if (isWordType(elem_ty)) {
            try self.emitExprToAX(function_name, value);
        } else {
            try self.emitExprToAExpected(function_name, value, elem_ty);
        }
        try self.emitStoreArrayElementFromResult(function_name, array_ref, index, elem_ty);
    }

    fn emitStoreArrayElementFromResult(self: *Emitter, function_name: []const u8, array_ref: ArrayRef, index: ast.Expr, elem_ty: ast.Type) !void {
        try self.validateArrayIndexLiteral(array_ref.ty, index);
        if (isWordType(elem_ty)) {
            self.uses_math_tmp = true;
            try self.out.writer.writeAll("    sta zag64_math_tmp\n    stx zag64_math_tmp+1\n");
        } else {
            try self.out.writer.writeAll("    pha\n");
        }
        const offset = arrayOffsetLiteral(array_ref.ty, index);
        if (offset) |literal_offset| {
            if (isWordType(elem_ty)) {
                try self.out.writer.print("    lda zag64_math_tmp\n    sta {s}+{d}\n    lda zag64_math_tmp+1\n    sta {s}+{d}\n", .{ array_ref.label, literal_offset, array_ref.label, literal_offset + 1 });
            } else {
                try self.out.writer.print("    pla\n    sta {s}+{d}\n", .{ array_ref.label, literal_offset });
            }
            return;
        }
        try self.emitExprToA(function_name, index);
        if (isWordType(elem_ty)) {
            try self.out.writer.print("    asl\n    tay\n    lda zag64_math_tmp\n    sta {s},y\n    iny\n    lda zag64_math_tmp+1\n    sta {s},y\n", .{ array_ref.label, array_ref.label });
        } else {
            try self.out.writer.print("    tay\n    pla\n    sta {s},y\n", .{array_ref.label});
        }
    }

    fn resolveArray(self: *Emitter, function_name: []const u8, name: []const u8) !ArrayRef {
        if (try self.findBinding(function_name, name)) |binding| {
            if (binding.ty == .array) {
                const label = try std.fmt.allocPrint(self.allocator, "{s}_{s}", .{ function_name, name });
                return .{ .ty = binding.ty.array, .mutable = binding.mutable, .label = label, .label_owned = true };
            }
        }
        if (self.program.findArray(name)) |constant| {
            const label = try std.fmt.allocPrint(self.allocator, "zag64_arr_{s}", .{constant.name});
            return .{ .ty = constant.ty, .mutable = false, .label = label, .label_owned = true };
        }
        return error.UnknownVariable;
    }

    fn resolveAddressTarget(self: *Emitter, function_name: []const u8, address: ast.AddressOf) !AddressTarget {
        if (address.index) |literal_index| {
            const array_ref = try self.resolveArray(function_name, address.name);
            if (!array_ref.mutable) {
                array_ref.deinit(self.allocator);
                return error.UnsupportedPointerTarget;
            }
            if (literal_index >= array_ref.ty.len) {
                array_ref.deinit(self.allocator);
                return error.UnsupportedArrayIndex;
            }
            const child_ty = arrayElemToType(array_ref.ty.elem);
            if (isArrayType(child_ty) or self.isStructType(child_ty)) {
                array_ref.deinit(self.allocator);
                return error.UnsupportedPointerTarget;
            }
            const pointer_ty = ast.Type{ .pointer = .{
                .child = arrayElemToPointerChild(array_ref.ty.elem),
                .is_volatile = false,
            } };
            return .{ .pointer_ty = pointer_ty, .label = array_ref.label, .offset = literal_index * arrayElemSize(array_ref.ty.elem), .label_owned = array_ref.label_owned };
        }
        const binding = try self.expectBinding(function_name, address.name);
        if (!binding.mutable) return error.UnsupportedPointerTarget;
        if (isArrayType(binding.ty) or self.isStructType(binding.ty)) return error.UnsupportedPointerTarget;
        if (binding.ty == .pointer) return error.UnsupportedPointerTarget;
        const pointer_ty = ast.Type{ .pointer = .{
            .child = try self.typeToPointerChild(binding.ty),
            .is_volatile = false,
        } };
        const label = try std.fmt.allocPrint(self.allocator, "{s}_{s}", .{ function_name, address.name });
        return .{ .pointer_ty = pointer_ty, .label = label, .label_owned = true };
    }

    fn typeToPointerChild(self: *Emitter, ty: ast.Type) !ast.PointerChildType {
        return switch (ty) {
            .bool => .{ .scalar = .bool },
            .u8 => .{ .scalar = .u8 },
            .i8 => .{ .scalar = .i8 },
            .u16 => .{ .scalar = .u16 },
            .i16 => .{ .scalar = .i16 },
            .usize => .{ .scalar = .usize },
            .custom => |name| blk: {
                if (self.program.findEnum(name) == null) return error.UnsupportedPointerType;
                break :blk .{ .custom = name };
            },
            else => error.UnsupportedPointerType,
        };
    }

    fn arrayIndexExpr(self: *Emitter, name: []const u8, index: ast.Expr) !ast.ArrayIndex {
        const index_node = try self.allocator.create(ast.Expr);
        index_node.* = try self.cloneExpr(index);
        return .{ .name = name, .index = index_node };
    }

    fn cloneExpr(self: *Emitter, expr: ast.Expr) anyerror!ast.Expr {
        return switch (expr) {
            .value => |value| .{ .value = value },
            .c64_read_petscii => .c64_read_petscii,
            .c64_wait_petscii => .c64_wait_petscii,
            .not => |child| .{ .not = try self.cloneExprPtr(child.*) },
            .bit_not => |child| .{ .bit_not = try self.cloneExprPtr(child.*) },
            .deref => |child| .{ .deref = try self.cloneExprPtr(child.*) },
            .ptr_from_int => |child| .{ .ptr_from_int = try self.cloneExprPtr(child.*) },
            .int_from_ptr => |child| .{ .int_from_ptr = try self.cloneExprPtr(child.*) },
            .as_cast => |as_cast| .{ .as_cast = .{ .ty = as_cast.ty, .expr = try self.cloneExprPtr(as_cast.expr.*) } },
            .address_of => |address| .{ .address_of = .{
                .name = if (address.name_owned) try self.allocator.dupe(u8, address.name) else address.name,
                .name_owned = address.name_owned,
                .index = address.index,
            } },
            .add, .sub, .mul, .bit_and, .bit_or, .bit_xor, .shl, .shr, .eq, .ne, .lt, .lte, .gt, .gte, .bool_and, .bool_or => |binary| try self.cloneBinaryExpr(expr, binary),
            .if_expr => |if_expr| .{ .if_expr = .{
                .condition = try self.cloneExprPtr(if_expr.condition.*),
                .then_expr = try self.cloneExprPtr(if_expr.then_expr.*),
                .else_expr = try self.cloneExprPtr(if_expr.else_expr.*),
            } },
            .switch_expr, .block_expr, .array_literal => return error.UnsupportedArrayLiteral,
            .struct_literal => return error.UnsupportedStruct,
            .call => |call| blk: {
                var args: std.ArrayList(ast.Expr) = .empty;
                errdefer {
                    for (args.items) |arg| ast.freeExpr(self.allocator, arg);
                    args.deinit(self.allocator);
                }
                for (call.args) |arg| try args.append(self.allocator, try self.cloneExpr(arg));
                break :blk .{ .call = .{ .target = call.target, .args = try args.toOwnedSlice(self.allocator) } };
            },
            .array_index => |index| .{ .array_index = .{
                .name = if (index.name_owned) try self.allocator.dupe(u8, index.name) else index.name,
                .name_owned = index.name_owned,
                .index = try self.cloneExprPtr(index.index.*),
            } },
        };
    }

    fn cloneExprPtr(self: *Emitter, expr: ast.Expr) !*ast.Expr {
        const ptr = try self.allocator.create(ast.Expr);
        ptr.* = try self.cloneExpr(expr);
        return ptr;
    }

    fn cloneBinaryExpr(self: *Emitter, original: ast.Expr, binary: ast.BinaryExpr) !ast.Expr {
        const cloned = ast.BinaryExpr{
            .lhs = try self.cloneExprPtr(binary.lhs.*),
            .rhs = try self.cloneExprPtr(binary.rhs.*),
        };
        return switch (original) {
            .add => .{ .add = cloned },
            .sub => .{ .sub = cloned },
            .mul => .{ .mul = cloned },
            .bit_and => .{ .bit_and = cloned },
            .bit_or => .{ .bit_or = cloned },
            .bit_xor => .{ .bit_xor = cloned },
            .shl => .{ .shl = cloned },
            .shr => .{ .shr = cloned },
            .eq => .{ .eq = cloned },
            .ne => .{ .ne = cloned },
            .lt => .{ .lt = cloned },
            .lte => .{ .lte = cloned },
            .gt => .{ .gt = cloned },
            .gte => .{ .gte = cloned },
            .bool_and => .{ .bool_and = cloned },
            .bool_or => .{ .bool_or = cloned },
            else => unreachable,
        };
    }

    fn emitExprToA(self: *Emitter, function_name: []const u8, expr: ast.Expr) anyerror!void {
        const w = &self.out.writer;
        switch (expr) {
            .value => |value| try self.emitValueToA(function_name, value),
            .add => |add| try self.emitByteBinaryMath(function_name, add, .add),
            .sub => |sub| try self.emitByteBinaryMath(function_name, sub, .sub),
            .mul => |mul| try self.emitMulToAX(function_name, mul),
            .bit_and => |bit_and| try self.emitBitwiseToAX(function_name, bit_and, .bit_and),
            .bit_or => |bit_or| try self.emitBitwiseToAX(function_name, bit_or, .bit_or),
            .bit_xor => |bit_xor| try self.emitBitwiseToAX(function_name, bit_xor, .bit_xor),
            .shl => |shl| try self.emitShiftToAX(function_name, shl, .shl),
            .shr => |shr| try self.emitShiftToAX(function_name, shr, .shr),
            .eq => |eq| try self.emitCompareToA(function_name, eq, .eq),
            .ne => |ne| try self.emitCompareToA(function_name, ne, .ne),
            .lt => |lt| try self.emitCompareToA(function_name, lt, .lt),
            .lte => |lte| try self.emitCompareToA(function_name, lte, .lte),
            .gt => |gt| try self.emitCompareToA(function_name, gt, .gt),
            .gte => |gte| try self.emitCompareToA(function_name, gte, .gte),
            .bool_and => |and_expr| try self.emitLogicalToA(function_name, and_expr, .bool_and),
            .bool_or => |or_expr| try self.emitLogicalToA(function_name, or_expr, .bool_or),
            .not => |child| {
                const id = self.nextLabel();
                try self.expectBoolExpr(function_name, child.*);
                try self.emitExprToA(function_name, child.*);
                try w.print("    cmp #0\n    beq bool_not_{d}_true\n", .{id});
                try w.print("    jmp bool_not_{d}_false\nbool_not_{d}_true:\n", .{ id, id });
                try w.print("    lda #1\n    jmp bool_not_{d}_done\nbool_not_{d}_false:\n    lda #0\nbool_not_{d}_done:\n", .{ id, id, id });
            },
            .bit_not => |child| try self.emitBitNotToAX(function_name, child),
            .c64_read_petscii => try self.emitKeyboardReadPetscii(),
            .c64_wait_petscii => try self.emitKeyboardWaitPetscii(),
            .deref => |child| try self.emitDerefToA(function_name, child.*),
            .int_from_ptr => |child| try self.emitExprToAXExpected(function_name, child.*, try self.exprType(function_name, child.*)),
            .address_of, .ptr_from_int => return error.UnsupportedPointerCast,
            .as_cast => |as_cast| {
                _ = try self.validateAsCast(function_name, as_cast);
                if (isWideValueType(as_cast.ty)) {
                    try self.emitExprToAXExpected(function_name, as_cast.expr.*, as_cast.ty);
                } else {
                    try self.emitExprToAExpected(function_name, as_cast.expr.*, as_cast.ty);
                }
            },
            .if_expr => |if_expr| try self.emitIfExprToA(function_name, if_expr),
            .switch_expr => |switch_expr| try self.emitSwitchExprToA(function_name, switch_expr),
            .block_expr => |block_expr| try self.emitBlockExprToA(function_name, block_expr),
            .call => |call| try self.emitCall(function_name, call),
            .array_index => |index| try self.emitArrayIndexToAOwned(function_name, index),
            .array_literal => return error.UnsupportedArrayByValue,
            .struct_literal => return error.UnsupportedStruct,
        }
    }

    fn emitExprToAExpected(self: *Emitter, function_name: []const u8, expr: ast.Expr, expected_ty: ast.Type) anyerror!void {
        if (self.isStructType(expected_ty)) return error.UnsupportedStruct;
        switch (expr) {
            .value => |value| switch (value) {
                .enum_literal => |literal| {
                    try self.out.writer.print("    lda #{d}\n", .{try self.enumLiteralValue(expected_ty, literal)});
                    return;
                },
                else => {},
            },
            .if_expr => |if_expr| {
                try self.emitIfExprToAExpected(function_name, if_expr, expected_ty);
                return;
            },
            .switch_expr => |switch_expr| {
                try self.emitSwitchExprToAExpected(function_name, switch_expr, expected_ty);
                return;
            },
            .block_expr => |block_expr| {
                try self.emitBlockExprToAExpected(function_name, block_expr, expected_ty);
                return;
            },
            .as_cast => |as_cast| {
                _ = try self.validateAsCast(function_name, as_cast);
                if (!self.canUseTypedValueAs(as_cast.ty, expected_ty)) return error.UnsupportedCast;
                try self.emitExprToAExpected(function_name, as_cast.expr.*, as_cast.ty);
                return;
            },
            else => {},
        }
        try self.emitExprToA(function_name, expr);
        const actual_ty = try self.exprType(function_name, expr);
        if (self.isEnumType(expected_ty) and !typesEqual(expected_ty, actual_ty)) return error.UnsupportedEnumLiteral;
    }

    fn emitExprToAXExpected(self: *Emitter, function_name: []const u8, expr: ast.Expr, expected_ty: ast.Type) anyerror!void {
        if (expected_ty == .pointer) {
            _ = try self.exprTypeAllowContext(function_name, expr, expected_ty);
            switch (expr) {
                .ptr_from_int => |child| {
                    const child_ty = try self.exprType(function_name, child.*);
                    if (!isNumericScalarType(child_ty) or isBoolType(child_ty) or isSignedType(child_ty)) return error.UnsupportedPointerCast;
                    try self.emitExprToAX(function_name, child.*);
                    return;
                },
                .address_of => |address| {
                    try self.emitAddressOfToAX(function_name, address, expected_ty);
                    return;
                },
                else => {},
            }
        }
        switch (expr) {
            .as_cast => |as_cast| {
                _ = try self.validateAsCast(function_name, as_cast);
                if (isPointerType(expected_ty)) {
                    if (!typesEqual(as_cast.ty, expected_ty)) return error.UnsupportedPointerCast;
                    try self.emitExprToAXExpected(function_name, as_cast.expr.*, as_cast.ty);
                    return;
                }
                if (!self.canUseTypedValueAs(as_cast.ty, expected_ty)) return error.UnsupportedCast;
                if (isWideValueType(as_cast.ty)) {
                    try self.emitExprToAXExpected(function_name, as_cast.expr.*, as_cast.ty);
                } else {
                    try self.emitExprToAExpected(function_name, as_cast.expr.*, as_cast.ty);
                    try self.out.writer.writeAll("    ldx #0\n");
                }
                return;
            },
            else => {},
        }
        try self.emitExprToAX(function_name, expr);
    }

    const MathOp = enum { add, sub };
    const BitwiseOp = enum { bit_and, bit_or, bit_xor };
    const ShiftOp = enum { shl, shr };
    const CompareOp = enum { eq, ne, lt, lte, gt, gte };
    const LogicalOp = enum { bool_and, bool_or };

    fn emitByteBinaryMath(self: *Emitter, function_name: []const u8, binary: ast.BinaryExpr, op: MathOp) !void {
        self.uses_math_tmp = true;
        try self.validateAddSub(function_name, binary);
        try self.emitExprToA(function_name, binary.lhs.*);
        try self.out.writer.writeAll("    pha\n");
        try self.emitExprToA(function_name, binary.rhs.*);
        try self.out.writer.writeAll("    sta zag64_math_tmp\n    pla\n");
        switch (op) {
            .add => try self.out.writer.writeAll("    clc\n    adc zag64_math_tmp\n"),
            .sub => try self.out.writer.writeAll("    sec\n    sbc zag64_math_tmp\n"),
        }
    }

    fn emitMulAssign(self: *Emitter, function_name: []const u8, assign: ast.AddAssign, binding: Binding) !void {
        const w = &self.out.writer;
        self.uses_multiply = true;
        try self.emitExprToAX(function_name, assign.value);
        try w.writeAll("    sta zag64_mul_rhs\n    stx zag64_mul_rhs+1\n");
        if (isWordType(binding.ty)) {
            try w.print("    lda {s}_{s}\n    sta zag64_mul_lhs\n    lda {s}_{s}+1\n    sta zag64_mul_lhs+1\n", .{ function_name, assign.name, function_name, assign.name });
        } else {
            try w.print("    lda {s}_{s}\n    sta zag64_mul_lhs\n    lda #0\n    sta zag64_mul_lhs+1\n", .{ function_name, assign.name });
        }
        try w.writeAll("    jsr zag64_mul16\n");
    }

    fn emitMulToAX(self: *Emitter, function_name: []const u8, binary: ast.BinaryExpr) !void {
        self.uses_multiply = true;
        try self.validateMultiplication(function_name, binary);
        try self.emitExprToAX(function_name, binary.lhs.*);
        try self.out.writer.writeAll("    pha\n    txa\n    pha\n");
        try self.emitExprToAX(function_name, binary.rhs.*);
        try self.out.writer.writeAll("    sta zag64_mul_rhs\n    stx zag64_mul_rhs+1\n    pla\n    sta zag64_mul_lhs+1\n    pla\n    sta zag64_mul_lhs\n    jsr zag64_mul16\n");
    }

    fn emitBitwiseAssign(self: *Emitter, function_name: []const u8, assign: ast.AddAssign, op: BitwiseOp) !void {
        const w = &self.out.writer;
        const binding = try self.expectBinding(function_name, assign.name);
        if (!binding.mutable) return error.ImmutableLocalMutation;
        try self.validateBitwiseTypes(binding.ty, try self.exprType(function_name, assign.value));
        self.uses_math_tmp = true;
        try self.emitExprToAX(function_name, assign.value);
        try w.writeAll("    sta zag64_math_tmp\n    stx zag64_math_tmp+1\n");
        if (isWordType(binding.ty)) {
            try w.print("    lda {s}_{s}\n", .{ function_name, assign.name });
            try self.emitBitwiseAccumulatorWithTmp(op, false);
            try w.print("    sta {s}_{s}\n    lda {s}_{s}+1\n", .{ function_name, assign.name, function_name, assign.name });
            try self.emitBitwiseAccumulatorWithTmp(op, true);
            try w.print("    sta {s}_{s}+1\n", .{ function_name, assign.name });
        } else {
            try w.print("    lda {s}_{s}\n", .{ function_name, assign.name });
            try self.emitBitwiseAccumulatorWithTmp(op, false);
            try w.print("    sta {s}_{s}\n", .{ function_name, assign.name });
        }
    }

    fn emitShiftAssign(self: *Emitter, function_name: []const u8, assign: ast.AddAssign, op: ShiftOp) !void {
        const w = &self.out.writer;
        const binding = try self.expectBinding(function_name, assign.name);
        if (!binding.mutable) return error.ImmutableLocalMutation;
        try self.validateShiftTypes(binding.ty, try self.exprType(function_name, assign.value), assign.value);
        self.uses_shift = true;
        try self.emitExprToA(function_name, assign.value);
        try w.writeAll("    sta zag64_shift_count\n");
        if (isWordType(binding.ty)) {
            try w.print("    lda {s}_{s}\n    ldx {s}_{s}+1\n", .{ function_name, assign.name, function_name, assign.name });
        } else {
            try w.print("    lda {s}_{s}\n    ldx #0\n", .{ function_name, assign.name });
        }
        try w.print("    jsr {s}\n", .{shiftRoutineName(op)});
        if (isWordType(binding.ty)) {
            try w.print("    sta {s}_{s}\n    stx {s}_{s}+1\n", .{ function_name, assign.name, function_name, assign.name });
        } else {
            try w.print("    sta {s}_{s}\n", .{ function_name, assign.name });
        }
    }

    fn emitBitwiseToAX(self: *Emitter, function_name: []const u8, binary: ast.BinaryExpr, op: BitwiseOp) !void {
        self.uses_math_tmp = true;
        try self.validateBitwise(function_name, binary);
        try self.emitExprToAX(function_name, binary.lhs.*);
        try self.out.writer.writeAll("    pha\n    txa\n    pha\n");
        try self.emitExprToAX(function_name, binary.rhs.*);
        try self.out.writer.writeAll("    sta zag64_math_tmp\n    stx zag64_math_tmp+1\n    pla\n    tax\n    pla\n");
        try self.emitBitwiseAccumulatorWithTmp(op, false);
        try self.out.writer.writeAll("    pha\n    txa\n");
        try self.emitBitwiseAccumulatorWithTmp(op, true);
        try self.out.writer.writeAll("    tax\n    pla\n");
    }

    fn emitBitNotToAX(self: *Emitter, function_name: []const u8, child: *ast.Expr) !void {
        try self.validateBitwiseUnary(function_name, child.*);
        const ty = try self.exprType(function_name, child.*);
        try self.emitExprToAX(function_name, child.*);
        if (isWordType(ty)) {
            try self.out.writer.writeAll("    eor #$ff\n    pha\n    txa\n    eor #$ff\n    tax\n    pla\n");
        } else {
            try self.out.writer.writeAll("    eor #$ff\n    ldx #0\n");
        }
    }

    fn emitShiftToAX(self: *Emitter, function_name: []const u8, binary: ast.BinaryExpr, op: ShiftOp) !void {
        self.uses_shift = true;
        try self.validateShift(function_name, binary);
        try self.emitExprToAX(function_name, binary.lhs.*);
        try self.out.writer.writeAll("    pha\n    txa\n    pha\n");
        try self.emitExprToA(function_name, binary.rhs.*);
        try self.out.writer.writeAll("    sta zag64_shift_count\n    pla\n    tax\n    pla\n");
        try self.out.writer.print("    jsr {s}\n", .{shiftRoutineName(op)});
    }

    fn emitBitwiseAccumulatorWithTmp(self: *Emitter, op: BitwiseOp, high: bool) !void {
        const suffix = if (high) "+1" else "";
        switch (op) {
            .bit_and => try self.out.writer.print("    and zag64_math_tmp{s}\n", .{suffix}),
            .bit_or => try self.out.writer.print("    ora zag64_math_tmp{s}\n", .{suffix}),
            .bit_xor => try self.out.writer.print("    eor zag64_math_tmp{s}\n", .{suffix}),
        }
    }

    fn emitCompareToA(self: *Emitter, function_name: []const u8, binary: ast.BinaryExpr, op: CompareOp) !void {
        const w = &self.out.writer;
        try self.validateComparison(function_name, binary, op);
        const id = self.nextLabel();
        if (try self.comparisonNeedsWord(function_name, binary)) {
            try self.emitWordCompare(function_name, binary);
        } else {
            const lhs_ty_maybe = self.exprType(function_name, binary.lhs.*) catch |err| switch (err) {
                error.UnsupportedEnumLiteral => null,
                else => return err,
            };
            const rhs_ty_maybe = self.exprType(function_name, binary.rhs.*) catch |err| switch (err) {
                error.UnsupportedEnumLiteral => null,
                else => return err,
            };
            const lhs_ty = if (lhs_ty_maybe) |ty|
                ty
            else if (rhs_ty_maybe) |ty|
                try self.exprTypeAllowContext(function_name, binary.lhs.*, ty)
            else
                return error.UnsupportedEnumLiteral;
            const rhs_ty = if (rhs_ty_maybe) |ty|
                ty
            else
                try self.exprTypeAllowContext(function_name, binary.rhs.*, lhs_ty);
            self.uses_math_tmp = true;
            try self.emitExprToAExpected(function_name, binary.lhs.*, rhs_ty);
            try w.writeAll("    pha\n");
            try self.emitExprToAExpected(function_name, binary.rhs.*, lhs_ty);
            try w.writeAll("    sta zag64_math_tmp\n    pla\n    cmp zag64_math_tmp\n");
        }
        switch (op) {
            .eq => try w.print("    beq cmp_{d}_true\n", .{id}),
            .ne => try w.print("    bne cmp_{d}_true\n", .{id}),
            .lt => try w.print("    bcc cmp_{d}_true\n", .{id}),
            .lte => try w.print("    beq cmp_{d}_true\n    bcc cmp_{d}_true\n", .{ id, id }),
            .gt => try w.print("    bne cmp_{d}_maybe\n    jmp cmp_{d}_false\ncmp_{d}_maybe:\n    bcs cmp_{d}_true\n", .{ id, id, id, id }),
            .gte => try w.print("    bcs cmp_{d}_true\n", .{id}),
        }
        try w.print("cmp_{d}_false:\n    lda #0\n    jmp cmp_{d}_done\ncmp_{d}_true:\n    lda #1\ncmp_{d}_done:\n", .{ id, id, id, id });
    }

    fn emitLogicalToA(self: *Emitter, function_name: []const u8, binary: ast.BinaryExpr, op: LogicalOp) !void {
        const w = &self.out.writer;
        try self.expectBoolExpr(function_name, binary.lhs.*);
        try self.expectBoolExpr(function_name, binary.rhs.*);
        const id = self.nextLabel();
        switch (op) {
            .bool_and => {
                try self.emitExprToA(function_name, binary.lhs.*);
                try w.print("    cmp #0\n    bne bool_and_{d}_rhs\n    jmp bool_and_{d}_false\nbool_and_{d}_rhs:\n", .{ id, id, id });
                try self.emitExprToA(function_name, binary.rhs.*);
                try w.print("    cmp #0\n    bne bool_and_{d}_true\n    jmp bool_and_{d}_false\nbool_and_{d}_true:\n    lda #1\n    jmp bool_and_{d}_done\nbool_and_{d}_false:\n    lda #0\nbool_and_{d}_done:\n", .{ id, id, id, id, id, id });
            },
            .bool_or => {
                try self.emitExprToA(function_name, binary.lhs.*);
                try w.print("    cmp #0\n    beq bool_or_{d}_rhs\n    jmp bool_or_{d}_true\nbool_or_{d}_rhs:\n", .{ id, id, id });
                try self.emitExprToA(function_name, binary.rhs.*);
                try w.print("    cmp #0\n    beq bool_or_{d}_false\n    jmp bool_or_{d}_true\nbool_or_{d}_false:\n    lda #0\n    jmp bool_or_{d}_done\nbool_or_{d}_true:\n    lda #1\nbool_or_{d}_done:\n", .{ id, id, id, id, id, id });
            },
        }
    }

    fn emitIfExprToA(self: *Emitter, function_name: []const u8, if_expr: ast.IfExpr) anyerror!void {
        const w = &self.out.writer;
        const result_ty = try self.ifExprType(function_name, if_expr);
        try self.expectBoolExpr(function_name, if_expr.condition.*);
        const id = self.nextLabel();
        try self.emitExprToA(function_name, if_expr.condition.*);
        try w.print("    cmp #0\n    beq if_expr_{d}_else\n", .{id});
        try self.emitExprToAExpected(function_name, if_expr.then_expr.*, result_ty);
        try w.print("    jmp if_expr_{d}_done\nif_expr_{d}_else:\n", .{ id, id });
        try self.emitExprToAExpected(function_name, if_expr.else_expr.*, result_ty);
        try w.print("if_expr_{d}_done:\n", .{id});
    }

    fn emitIfExprToAExpected(self: *Emitter, function_name: []const u8, if_expr: ast.IfExpr, expected_ty: ast.Type) anyerror!void {
        const w = &self.out.writer;
        try self.expectBoolExpr(function_name, if_expr.condition.*);
        _ = try self.exprTypeAllowContext(function_name, if_expr.then_expr.*, expected_ty);
        _ = try self.exprTypeAllowContext(function_name, if_expr.else_expr.*, expected_ty);
        const id = self.nextLabel();
        try self.emitExprToA(function_name, if_expr.condition.*);
        try w.print("    cmp #0\n    beq if_expr_{d}_else\n", .{id});
        try self.emitExprToAExpected(function_name, if_expr.then_expr.*, expected_ty);
        try w.print("    jmp if_expr_{d}_done\nif_expr_{d}_else:\n", .{ id, id });
        try self.emitExprToAExpected(function_name, if_expr.else_expr.*, expected_ty);
        try w.print("if_expr_{d}_done:\n", .{id});
    }

    fn emitBlockExprToA(self: *Emitter, function_name: []const u8, block_expr: ast.BlockExpr) anyerror!void {
        const result_ty = try self.blockExprType(function_name, block_expr);
        const id = self.nextLabel();
        try self.block_stack.append(self.allocator, .{ .label = block_expr.label, .id = id, .result_ty = result_ty });
        defer _ = self.block_stack.pop();
        try self.emitStmtList(function_name, block_expr.body);
        try self.out.writer.print("block_expr_{d}_done:\n", .{id});
    }

    fn emitBlockExprToAExpected(self: *Emitter, function_name: []const u8, block_expr: ast.BlockExpr, expected_ty: ast.Type) anyerror!void {
        _ = try self.blockExprTypeExpected(function_name, block_expr, expected_ty);
        const id = self.nextLabel();
        try self.block_stack.append(self.allocator, .{ .label = block_expr.label, .id = id, .result_ty = expected_ty });
        defer _ = self.block_stack.pop();
        try self.emitStmtList(function_name, block_expr.body);
        try self.out.writer.print("block_expr_{d}_done:\n", .{id});
    }

    fn emitAddressOfToAX(self: *Emitter, function_name: []const u8, address: ast.AddressOf, expected_ty: ast.Type) !void {
        const target = try self.resolveAddressTarget(function_name, address);
        defer target.deinit(self.allocator);
        if (!typesEqual(expected_ty, target.pointer_ty)) return error.UnsupportedPointerTarget;
        const offset = target.offset;
        try self.out.writer.print("    ldx #>{s}+{d}\n    lda #<{s}+{d}\n", .{ target.label, offset, target.label, offset });
    }

    fn emitDerefToA(self: *Emitter, function_name: []const u8, ptr_expr: ast.Expr) !void {
        const ptr_ty = try self.exprType(function_name, ptr_expr);
        if (ptr_ty != .pointer) return error.UnsupportedPointerTarget;
        _ = try self.validatePointerChildType(ptr_ty.pointer.child);
        self.uses_pointer = true;
        try self.emitExprToAXExpected(function_name, ptr_expr, ptr_ty);
        try self.out.writer.writeAll("    sta zag64_ptr_tmp\n    stx zag64_ptr_tmp+1\n    ldy #0\n    lda (zag64_ptr_tmp),y\n");
    }

    fn emitDerefToAX(self: *Emitter, function_name: []const u8, ptr_expr: ast.Expr) !void {
        const ptr_ty = try self.exprType(function_name, ptr_expr);
        if (ptr_ty != .pointer) return error.UnsupportedPointerTarget;
        const child_ty = try self.validatePointerChildType(ptr_ty.pointer.child);
        if (!isWordType(child_ty)) {
            try self.emitDerefToA(function_name, ptr_expr);
            try self.out.writer.writeAll("    ldx #0\n");
            return;
        }
        self.uses_pointer = true;
        try self.emitExprToAXExpected(function_name, ptr_expr, ptr_ty);
        try self.out.writer.writeAll("    sta zag64_ptr_tmp\n    stx zag64_ptr_tmp+1\n    ldy #0\n    lda (zag64_ptr_tmp),y\n    pha\n    iny\n    lda (zag64_ptr_tmp),y\n    tax\n    pla\n");
    }

    fn emitPointerIndexAddressToTmp(self: *Emitter, function_name: []const u8, name: []const u8, index: ast.Expr, ptr_ty: ast.Type, child_ty: ast.Type) !void {
        self.uses_pointer = true;
        try self.emitExprToAXExpected(function_name, .{ .value = .{ .ident = name } }, ptr_ty);
        try self.out.writer.writeAll("    sta zag64_ptr_tmp\n    stx zag64_ptr_tmp+1\n");
        try self.emitExprToAX(function_name, index);
        if (isWordType(child_ty)) {
            try self.out.writer.writeAll("    asl\n    sta zag64_ptr_value\n    txa\n    rol\n    tax\n    lda zag64_ptr_value\n");
        }
        try self.out.writer.writeAll(
            "    sta zag64_ptr_value\n    stx zag64_ptr_value+1\n" ++
                "    clc\n    lda zag64_ptr_tmp\n    adc zag64_ptr_value\n    sta zag64_ptr_tmp\n" ++
                "    lda zag64_ptr_tmp+1\n    adc zag64_ptr_value+1\n    sta zag64_ptr_tmp+1\n",
        );
    }

    fn emitPointerIndexToA(self: *Emitter, function_name: []const u8, index: ast.ArrayIndex) !void {
        const resolved = try self.expectManyPointerIndex(function_name, index.name, index.index.*);
        try self.emitPointerIndexAddressToTmp(function_name, index.name, index.index.*, resolved.ptr_ty, resolved.child_ty);
        try self.out.writer.writeAll("    ldy #0\n    lda (zag64_ptr_tmp),y\n");
    }

    fn emitPointerIndexToAX(self: *Emitter, function_name: []const u8, index: ast.ArrayIndex) !void {
        const resolved = try self.expectManyPointerIndex(function_name, index.name, index.index.*);
        if (!isWordType(resolved.child_ty)) {
            try self.emitPointerIndexToA(function_name, index);
            try self.out.writer.writeAll("    ldx #0\n");
            return;
        }
        try self.emitPointerIndexAddressToTmp(function_name, index.name, index.index.*, resolved.ptr_ty, resolved.child_ty);
        try self.out.writer.writeAll("    ldy #0\n    lda (zag64_ptr_tmp),y\n    pha\n    iny\n    lda (zag64_ptr_tmp),y\n    tax\n    pla\n");
    }

    fn emitStorePointerIndexElement(self: *Emitter, function_name: []const u8, assign: ast.ArrayAssign, elem_ty: ast.Type) !void {
        try self.validatePointerElementValue(function_name, elem_ty, assign.value);
        if (isWordType(elem_ty)) {
            try self.emitExprToAXExpected(function_name, assign.value, elem_ty);
        } else {
            try self.emitExprToAExpected(function_name, assign.value, elem_ty);
        }
        try self.emitStorePointerIndexElementFromResult(function_name, assign.name, assign.index, elem_ty);
    }

    fn emitStorePointerIndexElementFromResult(self: *Emitter, function_name: []const u8, name: []const u8, index: ast.Expr, elem_ty: ast.Type) !void {
        const resolved = try self.expectManyPointerIndex(function_name, name, index);
        if (!typesEqual(elem_ty, resolved.child_ty)) return error.UnsupportedPointerTarget;
        if (isWordType(elem_ty)) {
            self.uses_math_tmp = true;
            try self.out.writer.writeAll("    sta zag64_math_tmp\n    stx zag64_math_tmp+1\n");
        } else {
            try self.out.writer.writeAll("    pha\n");
        }
        try self.emitPointerIndexAddressToTmp(function_name, name, index, resolved.ptr_ty, resolved.child_ty);
        if (isWordType(elem_ty)) {
            try self.out.writer.writeAll("    ldy #0\n    lda zag64_math_tmp\n    sta (zag64_ptr_tmp),y\n    iny\n    lda zag64_math_tmp+1\n    sta (zag64_ptr_tmp),y\n");
        } else {
            try self.out.writer.writeAll("    ldy #0\n    pla\n    sta (zag64_ptr_tmp),y\n");
        }
    }

    fn emitExprToAX(self: *Emitter, function_name: []const u8, expr: ast.Expr) anyerror!void {
        const w = &self.out.writer;
        switch (expr) {
            .value => |value| try self.emitValueToAX(function_name, value),
            .add => |add| {
                self.uses_math_tmp = true;
                try self.validateAddSub(function_name, add);
                try self.emitExprToAX(function_name, add.lhs.*);
                try w.writeAll("    pha\n    txa\n    pha\n");
                try self.emitExprToAX(function_name, add.rhs.*);
                try w.writeAll("    sta zag64_math_tmp\n    stx zag64_math_tmp+1\n    pla\n    tax\n    pla\n");
                try w.writeAll(
                    \\    clc
                    \\    adc zag64_math_tmp
                    \\    sta zag64_math_tmp
                    \\    txa
                    \\    adc zag64_math_tmp+1
                    \\    tax
                    \\    lda zag64_math_tmp
                    \\
                );
            },
            .mul => |mul| try self.emitMulToAX(function_name, mul),
            .bit_and => |bit_and| try self.emitBitwiseToAX(function_name, bit_and, .bit_and),
            .bit_or => |bit_or| try self.emitBitwiseToAX(function_name, bit_or, .bit_or),
            .bit_xor => |bit_xor| try self.emitBitwiseToAX(function_name, bit_xor, .bit_xor),
            .shl => |shl| try self.emitShiftToAX(function_name, shl, .shl),
            .shr => |shr| try self.emitShiftToAX(function_name, shr, .shr),
            .sub => |sub| {
                self.uses_math_tmp = true;
                try self.validateAddSub(function_name, sub);
                try self.emitExprToAX(function_name, sub.lhs.*);
                try w.writeAll("    pha\n    txa\n    pha\n");
                try self.emitExprToAX(function_name, sub.rhs.*);
                try w.writeAll("    sta zag64_math_tmp\n    stx zag64_math_tmp+1\n    pla\n    tax\n    pla\n");
                try w.writeAll(
                    \\    sec
                    \\    sbc zag64_math_tmp
                    \\    sta zag64_math_tmp
                    \\    txa
                    \\    sbc zag64_math_tmp+1
                    \\    tax
                    \\    lda zag64_math_tmp
                    \\
                );
            },
            .eq => |eq| {
                try self.emitExprToA(function_name, .{ .eq = eq });
                try w.writeAll("    ldx #0\n");
            },
            .ne => |ne| {
                try self.emitExprToA(function_name, .{ .ne = ne });
                try w.writeAll("    ldx #0\n");
            },
            .lt => |lt| {
                try self.emitExprToA(function_name, .{ .lt = lt });
                try w.writeAll("    ldx #0\n");
            },
            .lte => |lte| {
                try self.emitExprToA(function_name, .{ .lte = lte });
                try w.writeAll("    ldx #0\n");
            },
            .gt => |gt| {
                try self.emitExprToA(function_name, .{ .gt = gt });
                try w.writeAll("    ldx #0\n");
            },
            .gte => |gte| {
                try self.emitExprToA(function_name, .{ .gte = gte });
                try w.writeAll("    ldx #0\n");
            },
            .bool_and => |and_expr| {
                try self.emitExprToA(function_name, .{ .bool_and = and_expr });
                try w.writeAll("    ldx #0\n");
            },
            .bool_or => |or_expr| {
                try self.emitExprToA(function_name, .{ .bool_or = or_expr });
                try w.writeAll("    ldx #0\n");
            },
            .not => |child| {
                try self.emitExprToA(function_name, .{ .not = child });
                try w.writeAll("    ldx #0\n");
            },
            .bit_not => |child| try self.emitBitNotToAX(function_name, child),
            .c64_read_petscii => {
                try self.emitKeyboardReadPetscii();
                try w.writeAll("    ldx #0\n");
            },
            .c64_wait_petscii => {
                try self.emitKeyboardWaitPetscii();
                try w.writeAll("    ldx #0\n");
            },
            .address_of => |address| try self.emitAddressOfToAX(function_name, address, try self.exprType(function_name, .{ .address_of = address })),
            .ptr_from_int => return error.UnsupportedPointerCast,
            .int_from_ptr => |child| try self.emitExprToAXExpected(function_name, child.*, try self.exprType(function_name, child.*)),
            .as_cast => |as_cast| {
                _ = try self.validateAsCast(function_name, as_cast);
                if (isWideValueType(as_cast.ty)) {
                    try self.emitExprToAXExpected(function_name, as_cast.expr.*, as_cast.ty);
                } else {
                    try self.emitExprToAExpected(function_name, as_cast.expr.*, as_cast.ty);
                    try self.out.writer.writeAll("    ldx #0\n");
                }
            },
            .deref => |child| try self.emitDerefToAX(function_name, child.*),
            .if_expr => |if_expr| try self.emitIfExprToAX(function_name, if_expr),
            .switch_expr => |switch_expr| try self.emitSwitchExprToAX(function_name, switch_expr),
            .block_expr => |block_expr| try self.emitBlockExprToAX(function_name, block_expr),
            .call => |call| try self.emitCall(function_name, call),
            .array_index => |index| try self.emitArrayIndexToAXOwned(function_name, index),
            .array_literal => return error.UnsupportedArrayByValue,
            .struct_literal => return error.UnsupportedStruct,
        }
    }

    fn emitIfExprToAX(self: *Emitter, function_name: []const u8, if_expr: ast.IfExpr) anyerror!void {
        const w = &self.out.writer;
        _ = try self.ifExprType(function_name, if_expr);
        try self.expectBoolExpr(function_name, if_expr.condition.*);
        const id = self.nextLabel();
        try self.emitExprToA(function_name, if_expr.condition.*);
        try w.print("    cmp #0\n    beq if_expr_{d}_else\n", .{id});
        try self.emitExprToAX(function_name, if_expr.then_expr.*);
        try w.print("    jmp if_expr_{d}_done\nif_expr_{d}_else:\n", .{ id, id });
        try self.emitExprToAX(function_name, if_expr.else_expr.*);
        try w.print("if_expr_{d}_done:\n", .{id});
    }

    fn emitBlockExprToAX(self: *Emitter, function_name: []const u8, block_expr: ast.BlockExpr) anyerror!void {
        const result_ty = try self.blockExprType(function_name, block_expr);
        const id = self.nextLabel();
        try self.block_stack.append(self.allocator, .{ .label = block_expr.label, .id = id, .result_ty = result_ty });
        defer _ = self.block_stack.pop();
        try self.emitStmtList(function_name, block_expr.body);
        try self.out.writer.print("block_expr_{d}_done:\n", .{id});
        if (!isWordType(result_ty)) try self.out.writer.writeAll("    ldx #0\n");
    }

    fn emitSwitchExprToA(self: *Emitter, function_name: []const u8, switch_expr: ast.SwitchExpr) anyerror!void {
        const result_ty = try self.switchExprType(function_name, switch_expr);
        const id = self.nextLabel();
        const operand_ty = try self.prepareSwitchOperand(function_name, switch_expr.operand.*);
        try self.validateSwitchProngs(function_name, operand_ty, null, switch_expr.prongs);
        const else_index = switchExprElseIndex(switch_expr.prongs);
        for (switch_expr.prongs, 0..) |prong, prong_index| {
            if (prongHasElse(prong.selectors)) continue;
            try self.emitSwitchSelectorTests("switch_expr", operand_ty, prong.selectors, id, prong_index);
        }
        if (else_index) |index| {
            try self.out.writer.print("    jmp switch_expr_{d}_case_{d}\n", .{ id, index });
        } else {
            try self.out.writer.print("    jmp switch_expr_{d}_done\n", .{id});
        }
        for (switch_expr.prongs, 0..) |prong, prong_index| {
            try self.out.writer.print("switch_expr_{d}_case_{d}:\n", .{ id, prong_index });
            if (isWordType(result_ty)) {
                try self.emitExprToAX(function_name, prong.value);
            } else {
                try self.emitExprToAExpected(function_name, prong.value, result_ty);
            }
            try self.out.writer.print("    jmp switch_expr_{d}_done\n", .{id});
        }
        try self.out.writer.print("switch_expr_{d}_done:\n", .{id});
    }

    fn emitSwitchExprToAExpected(self: *Emitter, function_name: []const u8, switch_expr: ast.SwitchExpr, expected_ty: ast.Type) anyerror!void {
        const id = self.nextLabel();
        const operand_ty = try self.prepareSwitchOperand(function_name, switch_expr.operand.*);
        try self.validateSwitchProngs(function_name, operand_ty, null, switch_expr.prongs);
        for (switch_expr.prongs) |prong| _ = try self.exprTypeAllowContext(function_name, prong.value, expected_ty);
        const else_index = switchExprElseIndex(switch_expr.prongs);
        for (switch_expr.prongs, 0..) |prong, prong_index| {
            if (prongHasElse(prong.selectors)) continue;
            try self.emitSwitchSelectorTests("switch_expr", operand_ty, prong.selectors, id, prong_index);
        }
        if (else_index) |index| {
            try self.out.writer.print("    jmp switch_expr_{d}_case_{d}\n", .{ id, index });
        } else {
            try self.out.writer.print("    jmp switch_expr_{d}_done\n", .{id});
        }
        for (switch_expr.prongs, 0..) |prong, prong_index| {
            try self.out.writer.print("switch_expr_{d}_case_{d}:\n", .{ id, prong_index });
            if (isWordType(expected_ty)) {
                try self.emitExprToAX(function_name, prong.value);
            } else {
                try self.emitExprToAExpected(function_name, prong.value, expected_ty);
            }
            try self.out.writer.print("    jmp switch_expr_{d}_done\n", .{id});
        }
        try self.out.writer.print("switch_expr_{d}_done:\n", .{id});
    }

    fn emitSwitchExprToAX(self: *Emitter, function_name: []const u8, switch_expr: ast.SwitchExpr) anyerror!void {
        const result_ty = try self.switchExprType(function_name, switch_expr);
        try self.emitSwitchExprToA(function_name, switch_expr);
        if (!isWordType(result_ty)) try self.out.writer.writeAll("    ldx #0\n");
    }

    fn emitSwitchSelectorTests(self: *Emitter, prefix: []const u8, operand_ty: ast.Type, selectors: []const ast.SwitchSelector, switch_id: usize, prong_index: usize) !void {
        for (selectors, 0..) |selector, selector_index| {
            const next_label = try std.fmt.allocPrint(self.allocator, "{s}_{d}_test_{d}_{d}_next", .{ prefix, switch_id, prong_index, selector_index });
            defer self.allocator.free(next_label);
            const target_label = try std.fmt.allocPrint(self.allocator, "{s}_{d}_case_{d}", .{ prefix, switch_id, prong_index });
            defer self.allocator.free(target_label);
            switch (selector) {
                .scalar => |value| try self.emitSwitchScalarTest(operand_ty, value, next_label, target_label),
                .range => |range| try self.emitSwitchRangeTest(operand_ty, range, next_label, target_label),
                .else_prong => {},
            }
            try self.out.writer.print("{s}:\n", .{next_label});
        }
    }

    fn emitSwitchScalarTest(self: *Emitter, operand_ty: ast.Type, value: ast.Value, next_label: []const u8, target_label: []const u8) !void {
        const literal = try self.validateSwitchSelectorValue(operand_ty, value);
        if (isWordType(operand_ty)) {
            try self.out.writer.print(
                "    lda zag64_switch_value+1\n    cmp #{d}\n    bne {s}\n    lda zag64_switch_value\n    cmp #{d}\n    beq {s}\n    jmp {s}\n",
                .{ @as(u8, @truncate(literal >> 8)), next_label, @as(u8, @truncate(literal)), target_label, next_label },
            );
        } else {
            try self.out.writer.print(
                "    lda zag64_switch_value\n    cmp #{d}\n    beq {s}\n",
                .{ @as(u8, @truncate(literal)), target_label },
            );
        }
    }

    fn emitSwitchRangeTest(self: *Emitter, operand_ty: ast.Type, range: ast.SwitchRange, next_label: []const u8, target_label: []const u8) !void {
        const first = try switchSelectorLiteral(range.first);
        const last = try switchSelectorLiteral(range.last);
        if (isWordType(operand_ty)) {
            const low_ok = try std.fmt.allocPrint(self.allocator, "{s}_low_ok", .{next_label});
            defer self.allocator.free(low_ok);
            const high_check = try std.fmt.allocPrint(self.allocator, "{s}_high_check", .{next_label});
            defer self.allocator.free(high_check);
            try self.out.writer.print(
                "    lda zag64_switch_value+1\n    cmp #{d}\n    bcc {s}\n    bne {s}\n    lda zag64_switch_value\n    cmp #{d}\n    bcc {s}\n{s}:\n    lda zag64_switch_value+1\n    cmp #{d}\n    bcc {s}\n    bne {s}\n    lda zag64_switch_value\n    cmp #{d}\n    beq {s}\n    bcc {s}\n    jmp {s}\n{s}:\n    jmp {s}\n",
                .{
                    @as(u8, @truncate(first >> 8)), next_label, low_ok,
                    @as(u8, @truncate(first)), next_label, low_ok,
                    @as(u8, @truncate(last >> 8)), target_label, high_check,
                    @as(u8, @truncate(last)), target_label, target_label, next_label,
                    high_check, next_label,
                },
            );
        } else {
            const low_ok = try std.fmt.allocPrint(self.allocator, "{s}_low_ok", .{next_label});
            defer self.allocator.free(low_ok);
            try self.out.writer.print(
                "    lda zag64_switch_value\n    cmp #{d}\n    bcc {s}\n{s}:\n    cmp #{d}\n    beq {s}\n    bcc {s}\n",
                .{ @as(u8, @truncate(first)), next_label, low_ok, @as(u8, @truncate(last)), target_label, target_label },
            );
        }
    }

    fn emitBlockBreakExpr(self: *Emitter, function_name: []const u8, break_expr: ast.BreakExpr) anyerror!void {
        const block = self.currentBlockExpr(break_expr.label) orelse return error.UnsupportedBlockExpressionBreak;
        if (isWordType(block.result_ty)) {
            try self.emitExprToAX(function_name, break_expr.value);
        } else {
            try self.emitExprToAExpected(function_name, break_expr.value, block.result_ty);
        }
        try self.out.writer.print("    jmp block_expr_{d}_done\n", .{block.id});
    }

    fn emitCall(self: *Emitter, function_name: []const u8, call: ast.CallExpr) anyerror!void {
        const w = &self.out.writer;
        const target_label = try self.labelForTarget(call.target);
        defer self.allocator.free(target_label);

        const callee = self.findFunction(target_label) orelse return error.UnknownFunction;
        if (callee.params.len != call.args.len) return error.ArgumentCountMismatch;

        const base = self.call_arg_depth;
        self.call_arg_depth += call.args.len;
        if (self.call_arg_depth > self.max_call_arg_temps) self.max_call_arg_temps = self.call_arg_depth;
        defer self.call_arg_depth = base;

        for (call.args, 0..) |arg, index| {
            const param = callee.params[index];
            if (self.isStructType(param.ty)) {
                continue;
            } else if (isWideValueType(param.ty)) {
                try self.emitExprToAXExpected(function_name, arg, param.ty);
                try w.print("    sta zag64_call_arg_{d}\n    stx zag64_call_arg_{d}+1\n", .{ base + index, base + index });
            } else {
                try self.emitExprToAExpected(function_name, arg, param.ty);
                try w.print("    sta zag64_call_arg_{d}\n", .{base + index});
            }
        }
        for (callee.params, 0..) |param, index| {
            if (self.isStructType(param.ty)) {
                try self.emitStructExprToFunctionStorage(callee.name, param.name, function_name, param.ty.custom, call.args[index]);
            } else if (isWideValueType(param.ty)) {
                try w.print("    lda zag64_call_arg_{d}\n    sta {s}_{s}\n    lda zag64_call_arg_{d}+1\n    sta {s}_{s}+1\n", .{ base + index, callee.name, param.name, base + index, callee.name, param.name });
            } else {
                try w.print("    lda zag64_call_arg_{d}\n    sta {s}_{s}\n", .{ base + index, callee.name, param.name });
            }
        }
        try w.print("    jsr {s}\n", .{target_label});
    }

    fn emitValueToA(self: *Emitter, function_name: []const u8, value: ast.Value) !void {
        const w = &self.out.writer;
        switch (value) {
            .int => |n| try w.print("    lda #{d}\n", .{@as(u8, @truncate(n))}),
            .bool => |b| try w.print("    lda #{d}\n", .{@intFromBool(b)}),
            .char => |ch| try w.print("    lda #{d}\n", .{screenCode(ch)}),
            .ident => |ident| {
                const binding = try self.expectBinding(function_name, ident);
                if (isArrayType(binding.ty)) return error.UnsupportedArrayByValue;
                try w.print("    lda {s}_{s}\n", .{ function_name, ident });
            },
            .field => |field| {
                if (self.program.findEnum(field.base)) |_| {
                    try w.print("    lda #{d}\n", .{try self.enumTagValue(field.base, field.field)});
                } else {
                    try self.emitFieldToA(function_name, field);
                }
            },
            .enum_literal => return error.UnsupportedEnumLiteral,
        }
    }

    fn emitValueToAX(self: *Emitter, function_name: []const u8, value: ast.Value) !void {
        const w = &self.out.writer;
        switch (value) {
            .int => |n| try w.print("    ldx #{d}\n    lda #{d}\n", .{ @as(u8, @truncate(n >> 8)), @as(u8, @truncate(n)) }),
            .bool => |b| try w.print("    ldx #0\n    lda #{d}\n", .{@intFromBool(b)}),
            .char => |ch| try w.print("    ldx #0\n    lda #{d}\n", .{screenCode(ch)}),
            .ident => |ident| {
                const binding = try self.expectBinding(function_name, ident);
                if (isArrayType(binding.ty)) return error.UnsupportedArrayByValue;
                if (isWideValueType(binding.ty)) {
                    try w.print("    ldx {s}_{s}+1\n    lda {s}_{s}\n", .{ function_name, ident, function_name, ident });
                } else {
                    try w.print("    ldx #0\n    lda {s}_{s}\n", .{ function_name, ident });
                }
            },
            .field => |field| {
                if (self.program.findEnum(field.base)) |_| {
                    try w.print("    ldx #0\n    lda #{d}\n", .{try self.enumTagValue(field.base, field.field)});
                } else {
                    try self.emitFieldToAX(function_name, field);
                }
            },
            .enum_literal => return error.UnsupportedEnumLiteral,
        }
    }

    fn emitFieldToA(self: *Emitter, function_name: []const u8, field: ast.FieldRef) !void {
        if (std.mem.eql(u8, field.field, "len")) {
            const array_ref = self.resolveArray(function_name, field.base) catch |err| switch (err) {
                error.UnknownVariable => null,
                else => return err,
            };
            if (array_ref) |ref| {
                defer ref.deinit(self.allocator);
                try self.out.writer.print("    lda #{d}\n", .{@as(u8, @truncate(ref.ty.len))});
                return;
            }
        }
        try self.out.writer.print("    lda {s}_{s}_{s}\n", .{ function_name, field.base, field.field });
    }

    fn emitFieldToAX(self: *Emitter, function_name: []const u8, field: ast.FieldRef) !void {
        if (std.mem.eql(u8, field.field, "len")) {
            const array_ref = self.resolveArray(function_name, field.base) catch |err| switch (err) {
                error.UnknownVariable => null,
                else => return err,
            };
            if (array_ref) |ref| {
                defer ref.deinit(self.allocator);
                try self.out.writer.print("    ldx #{d}\n    lda #{d}\n", .{ @as(u8, @truncate(ref.ty.len >> 8)), @as(u8, @truncate(ref.ty.len)) });
                return;
            }
        }
        const ty = try self.valueType(function_name, .{ .field = field });
        if (isWordType(ty)) {
            try self.out.writer.print("    ldx {s}_{s}_{s}+1\n    lda {s}_{s}_{s}\n", .{ function_name, field.base, field.field, function_name, field.base, field.field });
        } else {
            try self.out.writer.print("    ldx #0\n    lda {s}_{s}_{s}\n", .{ function_name, field.base, field.field });
        }
    }

    fn emitWordCompare(self: *Emitter, function_name: []const u8, binary: ast.BinaryExpr) !void {
        self.uses_math_tmp = true;
        try self.emitExprToAX(function_name, binary.lhs.*);
        try self.out.writer.writeAll("    pha\n    txa\n    pha\n");
        try self.emitExprToAX(function_name, binary.rhs.*);
        try self.out.writer.writeAll("    sta zag64_math_tmp\n    stx zag64_math_tmp+1\n    pla\n    tax\n    pla\n");
        const id = self.nextLabel();
        try self.out.writer.print(
            "    cpx zag64_math_tmp+1\n    bne cmp_word_{d}_done\n    cmp zag64_math_tmp\ncmp_word_{d}_done:\n",
            .{ id, id },
        );
    }

    fn comparisonNeedsWord(self: *Emitter, function_name: []const u8, binary: ast.BinaryExpr) !bool {
        const lhs_ty_maybe = self.exprType(function_name, binary.lhs.*) catch |err| switch (err) {
            error.UnsupportedEnumLiteral => null,
            else => return err,
        };
        const rhs_ty_maybe = self.exprType(function_name, binary.rhs.*) catch |err| switch (err) {
            error.UnsupportedEnumLiteral => null,
            else => return err,
        };
        const lhs_ty = if (lhs_ty_maybe) |ty|
            ty
        else if (rhs_ty_maybe) |ty|
            try self.exprTypeAllowContext(function_name, binary.lhs.*, ty)
        else
            return error.UnsupportedEnumLiteral;
        const rhs_ty = if (rhs_ty_maybe) |ty|
            ty
        else
            try self.exprTypeAllowContext(function_name, binary.rhs.*, lhs_ty);
        return isWordType(lhs_ty) or isWordType(rhs_ty);
    }

    fn exprNeedsWord(self: *Emitter, function_name: []const u8, expr: ast.Expr) !bool {
        return switch (expr) {
            .value => |value| switch (value) {
                .int => |n| n > 255,
                else => isWideValueType(try self.valueType(function_name, value)),
            },
            .add, .sub => true,
            .mul => |mul| blk: {
                const ty = try self.exprType(function_name, .{ .mul = mul });
                break :blk isWordType(ty);
            },
            .bit_and => |bit_and| isWordType(try self.exprType(function_name, .{ .bit_and = bit_and })),
            .bit_or => |bit_or| isWordType(try self.exprType(function_name, .{ .bit_or = bit_or })),
            .bit_xor => |bit_xor| isWordType(try self.exprType(function_name, .{ .bit_xor = bit_xor })),
            .shl => |shl| isWordType(try self.exprType(function_name, .{ .shl = shl })),
            .shr => |shr| isWordType(try self.exprType(function_name, .{ .shr = shr })),
            .bit_not => |child| isWordType(try self.exprType(function_name, .{ .bit_not = child })),
            .call => |call| isWideValueType((try self.functionForCall(call)).return_type),
            .eq, .ne, .lt, .lte, .gt, .gte, .bool_and, .bool_or, .not, .c64_read_petscii, .c64_wait_petscii => false,
            .address_of, .ptr_from_int, .int_from_ptr => true,
            .as_cast => |as_cast| isWideValueType(try self.validateAsCast(function_name, as_cast)),
            .deref => |child| isWideValueType(try self.exprType(function_name, .{ .deref = child })),
            .if_expr => |if_expr| isWideValueType(try self.ifExprType(function_name, if_expr)),
            .switch_expr => |switch_expr| isWideValueType(try self.switchExprType(function_name, switch_expr)),
            .block_expr => |block_expr| isWideValueType(try self.blockExprType(function_name, block_expr)),
            .array_index => |index| isWordType(try self.exprType(function_name, .{ .array_index = index })),
            .array_literal => return error.UnsupportedArrayByValue,
            .struct_literal => return error.UnsupportedStruct,
        };
    }

    fn validateComparison(self: *Emitter, function_name: []const u8, binary: ast.BinaryExpr, op: CompareOp) !void {
        const lhs_ty_raw = self.exprType(function_name, binary.lhs.*) catch |err| switch (err) {
            error.UnsupportedEnumLiteral => try self.exprType(function_name, binary.rhs.*),
            else => return err,
        };
        const rhs_ty = try self.exprTypeAllowContext(function_name, binary.rhs.*, lhs_ty_raw);
        const lhs_ty = try self.exprTypeAllowContext(function_name, binary.lhs.*, rhs_ty);
        if (isPointerType(lhs_ty) or isPointerType(rhs_ty)) return error.UnsupportedPointerCast;
        if ((self.isEnumType(lhs_ty) or self.isEnumType(rhs_ty)) and !typesEqual(lhs_ty, rhs_ty)) return error.UnsupportedEnumLiteral;
        switch (op) {
            .eq, .ne => {
                if (self.isEnumType(lhs_ty) or self.isEnumType(rhs_ty)) return;
            },
            .lt, .lte, .gt, .gte => {
                if (self.isEnumType(lhs_ty) or self.isEnumType(rhs_ty)) return error.UnsupportedSwitchRange;
                if (isBoolType(lhs_ty) or isBoolType(rhs_ty)) return error.UnsupportedBoolOrderedComparison;
                if (isSignedType(lhs_ty) or isSignedType(rhs_ty)) return error.UnsupportedSignedOrderedComparison;
            },
        }
    }

    fn validateMultiplication(self: *Emitter, function_name: []const u8, binary: ast.BinaryExpr) !void {
        try self.validateMultiplicationTypes(
            try self.exprType(function_name, binary.lhs.*),
            try self.exprType(function_name, binary.rhs.*),
        );
    }

    fn validateAddSub(self: *Emitter, function_name: []const u8, binary: ast.BinaryExpr) !void {
        const lhs_ty = try self.exprType(function_name, binary.lhs.*);
        const rhs_ty = try self.exprType(function_name, binary.rhs.*);
        if (isPointerType(lhs_ty) or isPointerType(rhs_ty)) return error.UnsupportedPointerCast;
    }

    fn validateMultiplicationTypes(self: *Emitter, lhs_ty: ast.Type, rhs_ty: ast.Type) !void {
        _ = self;
        if (isBoolType(lhs_ty) or isBoolType(rhs_ty)) return error.UnsupportedBoolMultiplication;
        if (isSignedType(lhs_ty) or isSignedType(rhs_ty)) return error.UnsupportedSignedMultiplication;
        if (!isNumericScalarType(lhs_ty) or !isNumericScalarType(rhs_ty)) return error.UnsupportedMultiplicationType;
    }

    fn validateBitwise(self: *Emitter, function_name: []const u8, binary: ast.BinaryExpr) !void {
        try self.validateBitwiseTypes(
            try self.exprType(function_name, binary.lhs.*),
            try self.exprType(function_name, binary.rhs.*),
        );
    }

    fn validateBitwiseUnary(self: *Emitter, function_name: []const u8, expr: ast.Expr) !void {
        const ty = try self.exprType(function_name, expr);
        if (isBoolType(ty)) return error.UnsupportedBoolBitwise;
        if (isSignedType(ty)) return error.UnsupportedSignedBitwise;
        if (!isNumericScalarType(ty)) return error.UnsupportedBitwiseType;
    }

    fn validateBitwiseTypes(self: *Emitter, lhs_ty: ast.Type, rhs_ty: ast.Type) !void {
        _ = self;
        if (isBoolType(lhs_ty) or isBoolType(rhs_ty)) return error.UnsupportedBoolBitwise;
        if (isSignedType(lhs_ty) or isSignedType(rhs_ty)) return error.UnsupportedSignedBitwise;
        if (!isNumericScalarType(lhs_ty) or !isNumericScalarType(rhs_ty)) return error.UnsupportedBitwiseType;
    }

    fn validateShift(self: *Emitter, function_name: []const u8, binary: ast.BinaryExpr) !void {
        try self.validateShiftTypes(
            try self.exprType(function_name, binary.lhs.*),
            try self.exprType(function_name, binary.rhs.*),
            binary.rhs.*,
        );
    }

    fn validateShiftTypes(self: *Emitter, lhs_ty: ast.Type, rhs_ty: ast.Type, rhs: ast.Expr) !void {
        _ = self;
        if (isBoolType(lhs_ty) or isBoolType(rhs_ty)) return error.UnsupportedBoolShift;
        if (isSignedType(lhs_ty) or isSignedType(rhs_ty)) return error.UnsupportedSignedShift;
        if (!isNumericScalarType(lhs_ty) or !isNumericScalarType(rhs_ty)) return error.UnsupportedShiftType;
        if (exprIntLiteral(rhs)) |count| {
            const width: u16 = if (isWordType(lhs_ty)) 16 else 8;
            if (count >= width) return error.UnsupportedOversizedShift;
        }
    }

    fn validateArrayLiteral(self: *Emitter, function_name: []const u8, array_ty: ast.ArrayType, literal: ast.ArrayLiteral) !void {
        if (literal.ty) |literal_ty| {
            if (!arrayTypesEqual(array_ty, literal_ty)) return error.UnsupportedArrayLiteral;
        }
        if (literal.values.len != array_ty.len) return error.UnsupportedArrayLiteral;
        for (literal.values) |value| try self.validateArrayElementValue(function_name, array_ty, value);
    }

    fn validateArrayElementValue(self: *Emitter, function_name: []const u8, array_ty: ast.ArrayType, value: ast.Expr) !void {
        const elem_ty = arrayElemToType(array_ty.elem);
        if (self.isEnumType(elem_ty)) {
            switch (value) {
                .value => |v| switch (v) {
                    .field => |field| {
                        if (self.program.findEnum(field.base)) |_| {
                            _ = try self.enumTagValue(field.base, field.field);
                            if (!typesEqual(elem_ty, .{ .custom = field.base })) return error.UnsupportedArrayLiteral;
                            return;
                        }
                    },
                    .enum_literal => |literal| {
                        _ = try self.enumLiteralValue(elem_ty, literal);
                        return;
                    },
                    else => {},
                },
                else => {},
            }
            const value_ty = try self.exprTypeAllowContext(function_name, value, elem_ty);
            if (!typesEqual(elem_ty, value_ty)) return error.UnsupportedArrayLiteral;
            return;
        }
        const value_ty = try self.exprType(function_name, value);
        if (isBoolType(elem_ty)) {
            if (!isBoolType(value_ty)) return error.UnsupportedArrayLiteral;
            return;
        }
        if (isSignedType(elem_ty)) {
            if (isSignedType(value_ty) or exprIntLiteral(value) != null) return;
            return error.UnsupportedArrayLiteral;
        }
        if (isBoolType(value_ty) or isSignedType(value_ty)) return error.UnsupportedArrayLiteral;
        _ = try commonScalarBranchType(elem_ty, value_ty, error.UnsupportedArrayLiteral);
    }

    fn validatePointerElementValue(self: *Emitter, function_name: []const u8, elem_ty: ast.Type, value: ast.Expr) !void {
        if (self.isEnumType(elem_ty)) {
            const value_ty = try self.exprTypeAllowContext(function_name, value, elem_ty);
            if (!typesEqual(elem_ty, value_ty)) return error.UnsupportedPointerType;
            return;
        }
        const value_ty = try self.exprType(function_name, value);
        if (isBoolType(elem_ty)) {
            if (!isBoolType(value_ty)) return error.UnsupportedPointerType;
            return;
        }
        if (isSignedType(elem_ty)) {
            if (isSignedType(value_ty) or exprIntLiteral(value) != null) return;
            return error.UnsupportedPointerType;
        }
        if (isBoolType(value_ty) or isSignedType(value_ty)) return error.UnsupportedPointerType;
        _ = try commonScalarBranchType(elem_ty, value_ty, error.UnsupportedPointerType);
    }

    fn validateArrayIndexLiteral(self: *Emitter, array_ty: ast.ArrayType, index: ast.Expr) !void {
        _ = self;
        if (exprIntLiteral(index)) |literal| {
            if (literal >= array_ty.len) return error.UnsupportedArrayIndex;
        }
    }

    fn expectBoolExpr(self: *Emitter, function_name: []const u8, expr: ast.Expr) !void {
        if (!isBoolType(try self.exprType(function_name, expr))) return error.UnsupportedNonBoolCondition;
    }

    fn exprType(self: *Emitter, function_name: []const u8, expr: ast.Expr) anyerror!ast.Type {
        return switch (expr) {
            .value => |value| try self.valueType(function_name, value),
            .add, .sub => |binary| blk: {
                try self.validateAddSub(function_name, binary);
                const lhs_ty = try self.exprType(function_name, binary.lhs.*);
                const rhs_ty = try self.exprType(function_name, binary.rhs.*);
                if (isWordType(lhs_ty)) break :blk lhs_ty;
                if (isWordType(rhs_ty)) break :blk rhs_ty;
                break :blk .u8;
            },
            .mul => |binary| blk: {
                try self.validateMultiplication(function_name, binary);
                const lhs_ty = try self.exprType(function_name, binary.lhs.*);
                const rhs_ty = try self.exprType(function_name, binary.rhs.*);
                if (isUsizeType(lhs_ty) or isUsizeType(rhs_ty)) break :blk .usize;
                if (isWordType(lhs_ty) or isWordType(rhs_ty)) break :blk .u16;
                break :blk .u8;
            },
            .bit_and, .bit_or, .bit_xor => |binary| blk: {
                try self.validateBitwise(function_name, binary);
                const lhs_ty = try self.exprType(function_name, binary.lhs.*);
                const rhs_ty = try self.exprType(function_name, binary.rhs.*);
                if (isUsizeType(lhs_ty) or isUsizeType(rhs_ty)) break :blk .usize;
                if (isWordType(lhs_ty) or isWordType(rhs_ty)) break :blk .u16;
                break :blk .u8;
            },
            .shl, .shr => |binary| blk: {
                try self.validateShift(function_name, binary);
                break :blk try self.exprType(function_name, binary.lhs.*);
            },
            .bit_not => |child| blk: {
                try self.validateBitwiseUnary(function_name, child.*);
                break :blk try self.exprType(function_name, child.*);
            },
            .eq, .ne, .lt, .lte, .gt, .gte, .bool_and, .bool_or, .not => .bool,
            .c64_read_petscii, .c64_wait_petscii => .u8,
            .address_of => |address| blk: {
                const target = try self.resolveAddressTarget(function_name, address);
                defer target.deinit(self.allocator);
                break :blk target.pointer_ty;
            },
            .ptr_from_int => return error.UnsupportedPointerCast,
            .int_from_ptr => |child| blk: {
                const ptr_ty = try self.exprType(function_name, child.*);
                if (ptr_ty != .pointer) return error.UnsupportedPointerCast;
                break :blk ast.Type.usize;
            },
            .as_cast => |as_cast| try self.validateAsCast(function_name, as_cast),
            .deref => |child| blk: {
                const ptr_ty = try self.exprType(function_name, child.*);
                if (ptr_ty != .pointer) return error.UnsupportedPointerTarget;
                break :blk try self.validatePointerChildType(ptr_ty.pointer.child);
            },
            .if_expr => |if_expr| try self.ifExprType(function_name, if_expr),
            .switch_expr => |switch_expr| try self.switchExprType(function_name, switch_expr),
            .block_expr => |block_expr| try self.blockExprType(function_name, block_expr),
            .call => |call| (try self.functionForCall(call)).return_type,
            .array_literal => |literal| blk: {
                if (literal.ty) |ty| break :blk .{ .array = ty };
                break :blk error.UnsupportedArrayLiteral;
            },
            .struct_literal => return error.UnsupportedStruct,
            .array_index => |index| blk: {
                const array_ref = self.resolveArray(function_name, index.name) catch |err| switch (err) {
                    error.UnknownVariable => {
                        if (try self.maybeManyPointerIndexChildType(function_name, index.name, index.index.*)) |child_ty| break :blk child_ty;
                        return err;
                    },
                    else => return err,
                };
                defer array_ref.deinit(self.allocator);
                try self.validateArrayIndexLiteral(array_ref.ty, index.index.*);
                break :blk arrayElemToType(array_ref.ty.elem);
            },
        };
    }

    fn exprTypeAllowContext(self: *Emitter, function_name: []const u8, expr: ast.Expr, expected_ty: ast.Type) anyerror!ast.Type {
        switch (expr) {
            .value => |value| switch (value) {
                .enum_literal => |literal| {
                    _ = try self.enumLiteralValue(expected_ty, literal);
                    return expected_ty;
                },
                else => {},
            },
            .if_expr => |if_expr| {
                try self.expectBoolExpr(function_name, if_expr.condition.*);
                _ = try self.exprTypeAllowContext(function_name, if_expr.then_expr.*, expected_ty);
                _ = try self.exprTypeAllowContext(function_name, if_expr.else_expr.*, expected_ty);
                return expected_ty;
            },
            .switch_expr => |switch_expr| {
                const operand_ty = try self.exprType(function_name, switch_expr.operand.*);
                try self.validateSwitchProngs(function_name, operand_ty, null, switch_expr.prongs);
                for (switch_expr.prongs) |prong| _ = try self.exprTypeAllowContext(function_name, prong.value, expected_ty);
                return expected_ty;
            },
            .block_expr => |block_expr| return try self.blockExprTypeExpected(function_name, block_expr, expected_ty),
            .as_cast => |as_cast| {
                _ = try self.validateAsCast(function_name, as_cast);
                if (isPointerType(expected_ty)) {
                    if (!typesEqual(as_cast.ty, expected_ty)) return error.UnsupportedPointerCast;
                    return expected_ty;
                }
                if (!self.canUseTypedValueAs(as_cast.ty, expected_ty)) return error.UnsupportedCast;
                return expected_ty;
            },
            .ptr_from_int => |child| {
                if (expected_ty != .pointer) return error.UnsupportedPointerCast;
                _ = try self.validatePointerChildType(expected_ty.pointer.child);
                const child_ty = try self.exprType(function_name, child.*);
                if (!isNumericScalarType(child_ty) or isBoolType(child_ty) or isSignedType(child_ty)) return error.UnsupportedPointerCast;
                return expected_ty;
            },
            .address_of => |address| {
                if (expected_ty != .pointer) return error.UnsupportedPointerTarget;
                const target = try self.resolveAddressTarget(function_name, address);
                defer target.deinit(self.allocator);
                if (!typesEqual(expected_ty, target.pointer_ty)) return error.UnsupportedPointerTarget;
                return expected_ty;
            },
            else => {},
        }
        return try self.exprType(function_name, expr);
    }

    fn ifExprType(self: *Emitter, function_name: []const u8, if_expr: ast.IfExpr) !ast.Type {
        try self.expectBoolExpr(function_name, if_expr.condition.*);
        const then_ty = try self.exprType(function_name, if_expr.then_expr.*);
        const else_ty = try self.exprType(function_name, if_expr.else_expr.*);
        return commonScalarBranchType(then_ty, else_ty, error.UnsupportedIfExpressionBranches);
    }

    fn blockExprType(self: *Emitter, function_name: []const u8, block_expr: ast.BlockExpr) !ast.Type {
        var result_ty: ?ast.Type = null;
        try self.collectBlockBreakTypes(function_name, block_expr.body, block_expr.label, &result_ty);
        return result_ty orelse error.UnsupportedBlockExpressionMissingBreak;
    }

    fn blockExprTypeExpected(self: *Emitter, function_name: []const u8, block_expr: ast.BlockExpr, expected_ty: ast.Type) !ast.Type {
        var found = false;
        try self.collectBlockBreakTypesExpected(function_name, block_expr.body, block_expr.label, expected_ty, &found);
        if (!found) return error.UnsupportedBlockExpressionMissingBreak;
        return expected_ty;
    }

    fn switchExprType(self: *Emitter, function_name: []const u8, switch_expr: ast.SwitchExpr) !ast.Type {
        const operand_ty = try self.exprType(function_name, switch_expr.operand.*);
        try self.validateSwitchProngs(function_name, operand_ty, null, switch_expr.prongs);
        var result_ty: ?ast.Type = null;
        for (switch_expr.prongs) |prong| {
            const next_ty = try self.exprType(function_name, prong.value);
            result_ty = if (result_ty) |existing|
                try commonScalarBranchType(existing, next_ty, error.UnsupportedSwitchResult)
            else
                next_ty;
        }
        return result_ty orelse error.UnsupportedSwitchResult;
    }

    fn validateSwitchProngs(self: *Emitter, function_name: []const u8, operand_ty: ast.Type, stmt_prongs: ?[]const ast.SwitchStmtProng, expr_prongs: ?[]const ast.SwitchExprProng) !void {
        _ = function_name;
        if (!isScalarSwitchType(operand_ty)) return error.UnsupportedSwitchType;
        if (operand_ty == .custom and !self.isEnumType(operand_ty)) return error.UnsupportedSwitchType;
        var ranges: std.ArrayList(SwitchCoveredRange) = .empty;
        defer ranges.deinit(self.allocator);
        var has_else = false;
        if (stmt_prongs) |prongs| {
            for (prongs) |prong| try self.validateSwitchSelectors(operand_ty, prong.selectors, &ranges, &has_else);
        }
        if (expr_prongs) |prongs| {
            for (prongs) |prong| try self.validateSwitchSelectors(operand_ty, prong.selectors, &ranges, &has_else);
        }
        if (isBoolType(operand_ty)) {
            if (!has_else and !coversBoolBoth(ranges.items)) return error.UnsupportedSwitchMissingElse;
        } else if (!has_else) {
            return error.UnsupportedSwitchMissingElse;
        }
    }

    fn validateSwitchSelectors(self: *Emitter, operand_ty: ast.Type, selectors: []const ast.SwitchSelector, ranges: *std.ArrayList(SwitchCoveredRange), has_else: *bool) !void {
        for (selectors) |selector| {
            const covered = switch (selector) {
                .else_prong => blk: {
                    if (has_else.*) return error.UnsupportedSwitchDuplicateSelector;
                    has_else.* = true;
                    break :blk null;
                },
                .scalar => |value| blk: {
                    const literal = try self.validateSwitchSelectorValue(operand_ty, value);
                    break :blk SwitchCoveredRange{ .first = literal, .last = literal };
                },
                .range => |range| blk: {
                    if (isBoolType(operand_ty) or isSignedType(operand_ty)) return error.UnsupportedSwitchRange;
                    const first = try self.validateSwitchSelectorValue(operand_ty, range.first);
                    const last = try self.validateSwitchSelectorValue(operand_ty, range.last);
                    if (first > last) return error.UnsupportedSwitchRange;
                    break :blk SwitchCoveredRange{ .first = first, .last = last };
                },
            };
            if (covered) |range| {
                for (ranges.items) |existing| {
                    if (rangesOverlap(existing, range)) return error.UnsupportedSwitchDuplicateSelector;
                }
                try ranges.append(self.allocator, range);
            }
        }
    }

    fn validateSwitchSelectorValue(self: *Emitter, operand_ty: ast.Type, value: ast.Value) !u16 {
        const literal = if (self.isEnumType(operand_ty))
            switch (value) {
                .field => |field| blk: {
                    if (self.program.findEnum(field.base)) |_| {
                        if (!typesEqual(operand_ty, .{ .custom = field.base })) return error.UnsupportedSwitchSelector;
                        break :blk @as(u16, try self.enumTagValue(field.base, field.field));
                    }
                    return error.UnsupportedSwitchSelector;
                },
                .enum_literal => |enum_literal| @as(u16, try self.enumLiteralValue(operand_ty, enum_literal)),
                else => return error.UnsupportedSwitchSelector,
            }
        else
            try switchSelectorLiteral(value);
        switch (operand_ty) {
            .bool => if (literal > 1) return error.UnsupportedSwitchSelector,
            .u8, .i8 => if (literal > 255) return error.UnsupportedSwitchSelector,
            .u16, .i16, .usize => {},
            .custom => {},
            else => return error.UnsupportedSwitchType,
        }
        if (isBoolType(operand_ty) and !switchSelectorIsBool(value)) return error.UnsupportedSwitchSelector;
        if (!isBoolType(operand_ty) and switchSelectorIsBool(value)) return error.UnsupportedSwitchSelector;
        return literal;
    }

    fn collectBlockBreakTypes(self: *Emitter, function_name: []const u8, statements: []const ast.Stmt, label: []const u8, result_ty: *?ast.Type) anyerror!void {
        for (statements) |stmt| {
            switch (stmt) {
                .break_expr => |break_expr| {
                    if (!std.mem.eql(u8, break_expr.label, label)) continue;
                    const next_ty = try self.exprType(function_name, break_expr.value);
                    result_ty.* = if (result_ty.*) |existing|
                        try commonScalarBranchType(existing, next_ty, error.UnsupportedBlockExpressionResult)
                    else
                        next_ty;
                },
                .while_stmt => |while_stmt| try self.collectBlockBreakTypes(function_name, while_stmt.body, label, result_ty),
                .for_stmt => |for_stmt| try self.collectBlockBreakTypes(function_name, for_stmt.body, label, result_ty),
                .switch_stmt => |switch_stmt| for (switch_stmt.prongs) |prong| try self.collectBlockBreakTypes(function_name, prong.body, label, result_ty),
                .if_stmt => |if_stmt| {
                    try self.collectBlockBreakTypes(function_name, if_stmt.then_body, label, result_ty);
                    try self.collectBlockBreakTypes(function_name, if_stmt.else_body, label, result_ty);
                },
                else => {},
            }
        }
    }

    fn collectBlockBreakTypesExpected(self: *Emitter, function_name: []const u8, statements: []const ast.Stmt, label: []const u8, expected_ty: ast.Type, found: *bool) anyerror!void {
        for (statements) |stmt| {
            switch (stmt) {
                .break_expr => |break_expr| {
                    if (!std.mem.eql(u8, break_expr.label, label)) continue;
                    _ = try self.exprTypeAllowContext(function_name, break_expr.value, expected_ty);
                    found.* = true;
                },
                .while_stmt => |while_stmt| try self.collectBlockBreakTypesExpected(function_name, while_stmt.body, label, expected_ty, found),
                .for_stmt => |for_stmt| try self.collectBlockBreakTypesExpected(function_name, for_stmt.body, label, expected_ty, found),
                .switch_stmt => |switch_stmt| for (switch_stmt.prongs) |prong| try self.collectBlockBreakTypesExpected(function_name, prong.body, label, expected_ty, found),
                .if_stmt => |if_stmt| {
                    try self.collectBlockBreakTypesExpected(function_name, if_stmt.then_body, label, expected_ty, found);
                    try self.collectBlockBreakTypesExpected(function_name, if_stmt.else_body, label, expected_ty, found);
                },
                else => {},
            }
        }
    }

    fn commonScalarBranchType(then_ty: ast.Type, else_ty: ast.Type, incompatible_err: anyerror) !ast.Type {
        if (typesEqual(then_ty, else_ty)) return then_ty;
        if (isBoolType(then_ty) or isBoolType(else_ty)) return incompatible_err;
        if (isSignedType(then_ty) or isSignedType(else_ty)) return incompatible_err;
        if (!isNumericScalarType(then_ty) or !isNumericScalarType(else_ty)) return incompatible_err;
        if (isUsizeType(then_ty) or isUsizeType(else_ty)) return .usize;
        if (isWordType(then_ty) or isWordType(else_ty)) return .u16;
        return .u8;
    }

    fn typesEqual(a: ast.Type, b: ast.Type) bool {
        return switch (a) {
            .void => b == .void,
            .bool => b == .bool,
            .u8 => b == .u8,
            .i8 => b == .i8,
            .u16 => b == .u16,
            .i16 => b == .i16,
            .usize => b == .usize,
            .array => |a_array| switch (b) {
                .array => |b_array| arrayTypesEqual(a_array, b_array),
                else => false,
            },
            .pointer => |a_ptr| switch (b) {
                .pointer => |b_ptr| a_ptr.is_volatile == b_ptr.is_volatile and a_ptr.is_many == b_ptr.is_many and pointerChildTypesEqual(a_ptr.child, b_ptr.child),
                else => false,
            },
            .custom => |a_name| switch (b) {
                .custom => |b_name| std.mem.eql(u8, a_name, b_name),
                else => false,
            },
        };
    }

    fn isNumericScalarType(ty: ast.Type) bool {
        return switch (ty) {
            .u8, .i8, .u16, .i16, .usize => true,
            else => false,
        };
    }

    fn isUsizeType(ty: ast.Type) bool {
        return switch (ty) {
            .usize => true,
            else => false,
        };
    }

    fn valueType(self: *Emitter, function_name: []const u8, value: ast.Value) anyerror!ast.Type {
        return switch (value) {
            .int => |n| if (n > 255) ast.Type.u16 else ast.Type.u8,
            .bool => .bool,
            .char => .u8,
            .ident => |ident| blk: {
                break :blk (try self.expectBinding(function_name, ident)).ty;
            },
            .field => |field| blk: {
                if (self.program.findEnum(field.base)) |_| break :blk .{ .custom = field.base };
                const maybe_binding = self.findBinding(function_name, field.base) catch |err| switch (err) {
                    error.UnknownVariable => null,
                    else => return err,
                };
                if (maybe_binding) |binding| {
                    if (binding.ty == .pointer and std.mem.eql(u8, field.field, "len")) return error.UnsupportedPointerTarget;
                    if (self.isStructType(binding.ty)) {
                        if (try self.resolveStructPathType(binding.ty.custom, field.field)) |ty| break :blk ty;
                    }
                }
                if (std.mem.eql(u8, field.field, "len")) {
                    const maybe_ref: ?ArrayRef = self.resolveArray(function_name, field.base) catch |err| switch (err) {
                        error.UnknownVariable => null,
                        else => return err,
                    };
                    if (maybe_ref) |ref| {
                        defer ref.deinit(self.allocator);
                        break :blk ast.Type.usize;
                    }
                }
                break :blk ast.Type.u8;
            },
            .enum_literal => return error.UnsupportedEnumLiteral,
        };
    }

    fn functionForCall(self: *Emitter, call: ast.CallExpr) !ast.Function {
        const target_label = try self.labelForTarget(call.target);
        defer self.allocator.free(target_label);
        return self.findFunction(target_label) orelse error.UnknownFunction;
    }

    fn emitCmp(self: *Emitter, function_name: []const u8, value: ast.Value) !void {
        const w = &self.out.writer;
        switch (value) {
            .int => |n| try w.print("    cmp #{d}\n", .{@as(u8, @truncate(n))}),
            .bool => |b| try w.print("    cmp #{d}\n", .{@intFromBool(b)}),
            .char => |ch| try w.print("    cmp #{d}\n", .{screenCode(ch)}),
            .ident => |ident| try w.print("    cmp {s}_{s}\n", .{ function_name, ident }),
            .field => |field| try w.print("    cmp {s}_{s}_{s}\n", .{ function_name, field.base, field.field }),
        }
    }

    fn emitAdc(self: *Emitter, function_name: []const u8, value: ast.Value) !void {
        const w = &self.out.writer;
        switch (value) {
            .int => |n| try w.print("    adc #{d}\n", .{@as(u8, @truncate(n))}),
            .bool => |b| try w.print("    adc #{d}\n", .{@intFromBool(b)}),
            .char => |ch| try w.print("    adc #{d}\n", .{screenCode(ch)}),
            .ident => |ident| try w.print("    adc {s}_{s}\n", .{ function_name, ident }),
            .field => |field| try w.print("    adc {s}_{s}_{s}\n", .{ function_name, field.base, field.field }),
        }
    }

    fn emitBuiltin(self: *Emitter, function_name: []const u8, builtin: ast.BuiltinCall) !void {
        switch (builtin) {
            .screen_clear => try self.out.writer.writeAll("    jsr clearScreen\n"),
            .puts_at => |puts| try self.emitPutsAt(puts),
            .put_at => |put| try self.emitPutAt(function_name, put),
            .hex_at => |hex| try self.emitHexAt(function_name, hex),
            .hex16_at => |hex| try self.emitHex16At(function_name, hex),
            .console_clear => try self.emitConsoleClear(),
            .console_print => |print| try self.emitConsolePrint(function_name, print),
            .console_puts => |value| try self.emitConsolePuts(function_name, value),
            .string_append => |append| try self.emitStringAppend(function_name, append),
            .string_clear => |value| try self.emitStringClear(function_name, value),
            .kernal_puts => |value| try self.emitKernalPuts(function_name, value),
            .kernal_set_name => |value| try self.emitKernalSetName(function_name, value),
            .sleep_ticks => |sleep| try self.emitSleepTicks(function_name, sleep),
            .sleep_frames => |sleep| try self.emitSleepFrames(function_name, sleep),
        }
    }

    fn emitConsoleClear(self: *Emitter) !void {
        self.uses_console = true;
        try self.out.writer.writeAll("    jsr consoleClear\n");
    }

    fn emitConsolePrint(self: *Emitter, function_name: []const u8, print: ast.ConsolePrint) !void {
        self.uses_console = true;
        var arg_index: usize = 0;
        var i: usize = 0;
        while (i < print.format.len) {
            if (print.format[i] == '\\' and i + 1 < print.format.len and print.format[i + 1] == 'n') {
                try self.out.writer.writeAll("    jsr consoleNewline\n");
                i += 2;
            } else if (print.format[i] == '{') {
                if (std.mem.startsWith(u8, print.format[i..], "{s}")) {
                    const arg = try nextPrintArg(print, &arg_index);
                    switch (arg) {
                        .string => |text| try self.emitConsoleLiteral(text),
                        .value => |expr| try self.emitConsoleStringExpr(function_name, expr),
                    }
                    i += 3;
                } else if (std.mem.startsWith(u8, print.format[i..], "{x16}")) {
                    const arg = try nextPrintArg(print, &arg_index);
                    switch (arg) {
                        .value => |expr| try self.emitConsoleHex16Expr(function_name, expr),
                        else => return error.UnsupportedFormatArgument,
                    }
                    i += 5;
                } else if (std.mem.startsWith(u8, print.format[i..], "{x}")) {
                    const arg = try nextPrintArg(print, &arg_index);
                    switch (arg) {
                        .value => |expr| try self.emitConsoleHexExpr(function_name, expr),
                        else => return error.UnsupportedFormatArgument,
                    }
                    i += 3;
                } else {
                    return error.UnsupportedFormatString;
                }
            } else {
                try self.emitConsoleChar(print.format[i]);
                i += 1;
            }
        }
        if (arg_index != print.args.len) return error.UnusedFormatArgument;
    }

    fn emitConsoleLiteral(self: *Emitter, text: []const u8) !void {
        var i: usize = 0;
        while (i < text.len) {
            if (text[i] == '\\' and i + 1 < text.len and text[i + 1] == 'n') {
                try self.out.writer.writeAll("    jsr consoleNewline\n");
                i += 2;
            } else {
                try self.emitConsoleChar(text[i]);
                i += 1;
            }
        }
    }

    fn emitConsoleChar(self: *Emitter, ch: u8) !void {
        try self.out.writer.print("    lda #{d}\n    jsr consolePutChar\n", .{screenCode(ch)});
    }

    fn emitConsolePuts(self: *Emitter, function_name: []const u8, value: ast.Value) !void {
        self.uses_console = true;
        const source = try self.resolveStringSource(function_name, value);
        try self.emitLoadStringSourcePointer("zag64_string_ptr", source);
        try self.emitStringSourceLenToA(source);
        try self.out.writer.writeAll("    jsr consolePutString\n");
    }

    fn emitConsoleStringExpr(self: *Emitter, function_name: []const u8, expr: ast.Expr) !void {
        const value = try exprAsValue(expr);
        try self.emitConsolePuts(function_name, value);
    }

    fn emitStringAppend(self: *Emitter, function_name: []const u8, append: ast.StringAppend) !void {
        const buffer = try self.expectStringBuffer(function_name, append.target);
        try self.emitAppendStringExpr(function_name, buffer, append.expr);
    }

    fn emitStringClear(self: *Emitter, function_name: []const u8, value: ast.Value) !void {
        const buffer = try self.expectStringBuffer(function_name, value);
        try self.out.writer.print("    lda #0\n    sta {s}_{s}_len\n", .{ buffer.function_name, buffer.name });
    }

    fn emitKernalPuts(self: *Emitter, function_name: []const u8, value: ast.Value) !void {
        self.uses_kernal_string = true;
        const source = try self.resolveStringSource(function_name, value);
        try self.emitLoadStringSourcePointer("zag64_kernal_ptr", source);
        try self.emitStringSourceLenToA(source);
        try self.out.writer.writeAll("    jsr kernalPutString\n");
    }

    fn emitKernalSetName(self: *Emitter, function_name: []const u8, value: ast.Value) !void {
        const source = try self.resolveStringSource(function_name, value);
        try self.emitStringSourceLenToA(source);
        switch (source) {
            .constant => |constant| try self.out.writer.print(
                "    ldx #<zag64_str_{s}\n    ldy #>zag64_str_{s}\n    jsr $ffbd\n",
                .{ constant.name, constant.name },
            ),
            .buffer => |buffer| try self.out.writer.print(
                "    ldx #<{s}_{s}_data\n    ldy #>{s}_{s}_data\n    jsr $ffbd\n",
                .{ buffer.function_name, buffer.name, buffer.function_name, buffer.name },
            ),
        }
    }

    fn emitAppendStringExpr(self: *Emitter, function_name: []const u8, buffer: StringBufferRef, expr: ast.StringExpr) !void {
        for (expr.parts) |part| {
            switch (part) {
                .literal => |bytes| {
                    for (bytes) |byte| try self.emitAppendByteToBuffer(buffer, byte);
                },
                .ident => |ident| {
                    const source = try self.resolveStringIdent(function_name, ident);
                    try self.emitAppendStringSource(buffer, source);
                },
            }
        }
    }

    fn emitAppendByteToBuffer(self: *Emitter, buffer: StringBufferRef, byte: u8) !void {
        const w = &self.out.writer;
        const id = self.nextLabel();
        try w.print("    lda {s}_{s}_len\n    cmp #{d}\n    bcs string_byte_{d}_done\n", .{ buffer.function_name, buffer.name, buffer.capacity, id });
        try w.print("    tay\n    lda #{d}\n    sta {s}_{s}_data,y\n", .{ byte, buffer.function_name, buffer.name });
        try w.print("    inc {s}_{s}_len\nstring_byte_{d}_done:\n", .{ buffer.function_name, buffer.name, id });
    }

    fn emitAppendStringSource(self: *Emitter, buffer: StringBufferRef, source: StringSource) !void {
        self.uses_string_runtime = true;
        try self.emitLoadStringSourcePointer("zag64_string_src_ptr", source);
        try self.out.writer.print(
            "    lda #<{s}_{s}_data\n    sta zag64_string_dst_ptr\n    lda #>{s}_{s}_data\n    sta zag64_string_dst_ptr+1\n",
            .{ buffer.function_name, buffer.name, buffer.function_name, buffer.name },
        );
        try self.emitStringSourceLenToA(source);
        try self.out.writer.writeAll("    sta zag64_string_src_len\n");
        try self.out.writer.print(
            "    lda {s}_{s}_len\n    sta zag64_string_dst_len\n    lda #{d}\n    sta zag64_string_dst_cap\n    jsr stringAppend\n    lda zag64_string_dst_len\n    sta {s}_{s}_len\n",
            .{ buffer.function_name, buffer.name, buffer.capacity, buffer.function_name, buffer.name },
        );
    }

    fn emitLoadStringSourcePointer(self: *Emitter, pointer_name: []const u8, source: StringSource) !void {
        switch (source) {
            .constant => |constant| try self.out.writer.print(
                "    lda #<zag64_str_{s}\n    sta {s}\n    lda #>zag64_str_{s}\n    sta {s}+1\n",
                .{ constant.name, pointer_name, constant.name, pointer_name },
            ),
            .buffer => |buffer| try self.out.writer.print(
                "    lda #<{s}_{s}_data\n    sta {s}\n    lda #>{s}_{s}_data\n    sta {s}+1\n",
                .{ buffer.function_name, buffer.name, pointer_name, buffer.function_name, buffer.name, pointer_name },
            ),
        }
    }

    fn emitStringSourceLenToA(self: *Emitter, source: StringSource) !void {
        switch (source) {
            .constant => |constant| try self.out.writer.print("    lda #{d}\n", .{constant.bytes.len}),
            .buffer => |buffer| try self.out.writer.print("    lda {s}_{s}_len\n", .{ buffer.function_name, buffer.name }),
        }
    }

    fn resolveStringSource(self: *Emitter, function_name: []const u8, value: ast.Value) !StringSource {
        return switch (value) {
            .ident => |ident| try self.resolveStringIdent(function_name, ident),
            else => error.UnsupportedFormatArgument,
        };
    }

    fn resolveStringIdent(self: *Emitter, function_name: []const u8, ident: []const u8) !StringSource {
        if (self.program.findString(ident)) |constant| return .{ .constant = constant };
        if (self.findStringBuffer(function_name, ident)) |buffer| return .{ .buffer = buffer };
        return error.UnknownStringConstant;
    }

    fn expectStringBuffer(self: *Emitter, function_name: []const u8, value: ast.Value) !StringBufferRef {
        return switch (value) {
            .ident => |ident| self.findStringBuffer(function_name, ident) orelse return error.UnknownStringBuffer,
            else => error.UnsupportedFormatArgument,
        };
    }

    fn emitConsoleHexExpr(self: *Emitter, function_name: []const u8, expr: ast.Expr) !void {
        self.uses_hex = true;
        if (self.exprNamesStringConstant(expr)) return error.UnsupportedFormatArgument;
        try self.emitExprToA(function_name, expr);
        try self.out.writer.writeAll("    jsr consolePutHexByte\n");
    }

    fn emitConsoleHex16Expr(self: *Emitter, function_name: []const u8, expr: ast.Expr) !void {
        self.uses_hex = true;
        const value = try exprAsValue(expr);
        if (self.valueNamesStringConstant(value)) return error.UnsupportedFormatArgument;
        switch (value) {
            .int => |n| {
                try self.out.writer.print("    lda #{d}\n    jsr consolePutHexByte\n", .{@as(u8, @truncate(n >> 8))});
                try self.out.writer.print("    lda #{d}\n    jsr consolePutHexByte\n", .{@as(u8, @truncate(n))});
            },
            .ident => |ident| {
                try self.out.writer.print("    lda {s}_{s}+1\n    jsr consolePutHexByte\n", .{ function_name, ident });
                try self.out.writer.print("    lda {s}_{s}\n    jsr consolePutHexByte\n", .{ function_name, ident });
            },
            .field => |field| {
                try self.out.writer.writeAll("    lda #0\n    jsr consolePutHexByte\n");
                try self.out.writer.print("    lda {s}_{s}_{s}\n    jsr consolePutHexByte\n", .{ function_name, field.base, field.field });
            },
            else => return error.UnsupportedExpression,
        }
    }

    fn exprNamesStringConstant(self: *Emitter, expr: ast.Expr) bool {
        return switch (expr) {
            .value => |value| self.valueNamesStringConstant(value),
            else => false,
        };
    }

    fn valueNamesStringConstant(self: *Emitter, value: ast.Value) bool {
        return switch (value) {
            .ident => |ident| self.program.findString(ident) != null,
            else => false,
        };
    }

    fn emitSleepTicks(self: *Emitter, function_name: []const u8, sleep: ast.SleepTicks) !void {
        self.uses_sleep = true;
        try self.emitExprToA(function_name, sleep.ticks);
        try self.out.writer.writeAll("    jsr sleepTicks\n");
    }

    fn emitSleepFrames(self: *Emitter, function_name: []const u8, sleep: ast.SleepTicks) !void {
        self.uses_sleep_frames = true;
        try self.emitExprToA(function_name, sleep.ticks);
        try self.out.writer.writeAll("    jsr sleepFrames\n");
    }

    fn emitKeyboardReadPetscii(self: *Emitter) !void {
        try self.out.writer.writeAll("    jsr $ffe4\n");
    }

    fn emitKeyboardWaitPetscii(self: *Emitter) !void {
        self.uses_keyboard_wait = true;
        try self.out.writer.writeAll("    jsr keyboardWaitPetscii\n");
    }

    fn emitPutsAt(self: *Emitter, puts: ast.PutsAt) !void {
        const w = &self.out.writer;
        const x = try constU8(puts.x);
        const y = try constU8(puts.y);
        const screen_start = screenAddress(x, y);
        const color_start = colorAddress(x, y);
        for (puts.text, 0..) |ch, i| {
            try w.print("    lda #{d}\n    sta ${x:0>4}\n", .{ screenCode(ch), screen_start + @as(u16, @intCast(i)) });
            try w.print("    lda #1\n    sta ${x:0>4}\n", .{color_start + @as(u16, @intCast(i))});
        }
    }

    fn emitPutAt(self: *Emitter, function_name: []const u8, put: ast.PutAt) !void {
        const w = &self.out.writer;
        const y = try constU8(put.y);
        switch (put.x) {
            .value => |value| switch (value) {
                .int => |n| {
                    const x = std.math.cast(u8, n) orelse return error.Overflow;
                    try self.emitExprToA(function_name, put.ch);
                    try w.print("    sta ${x:0>4}\n", .{screenAddress(x, y)});
                    try w.print("    lda #3\n    sta ${x:0>4}\n", .{colorAddress(x, y)});
                },
                else => {
                    self.uses_screen_tmp = true;
                    try self.emitExprToA(function_name, put.ch);
                    try w.writeAll("    sta zag64_screen_tmp\n");
                    try self.emitValueToX(function_name, value);
                    try w.writeAll("    lda zag64_screen_tmp\n");
                    try w.print("    sta ${x:0>4},x\n", .{screenAddress(0, y)});
                    try w.print("    lda #3\n    sta ${x:0>4},x\n", .{colorAddress(0, y)});
                },
            },
            .base_plus => |base_plus| {
                self.uses_screen_tmp = true;
                try self.emitExprToA(function_name, put.ch);
                try w.writeAll("    sta zag64_screen_tmp\n");
                try self.emitValueToX(function_name, base_plus.offset);
                try w.writeAll("    lda zag64_screen_tmp\n");
                try w.print("    sta ${x:0>4},x\n", .{screenAddress(base_plus.base, y)});
                try w.print("    lda #3\n    sta ${x:0>4},x\n", .{colorAddress(base_plus.base, y)});
            },
        }
    }

    fn emitHexAt(self: *Emitter, function_name: []const u8, hex: ast.HexAt) !void {
        self.uses_hex = true;
        const x = try constU8(hex.x);
        const y = try constU8(hex.y);
        try self.emitExprToA(function_name, hex.value);
        try self.emitHexByteAt(screenAddress(x, y));
    }

    fn emitHex16At(self: *Emitter, function_name: []const u8, hex: ast.HexAt) !void {
        self.uses_hex = true;
        const x = try constU8(hex.x);
        const y = try constU8(hex.y);
        const screen_start = screenAddress(x, y);
        const value = try exprAsValue(hex.value);

        switch (value) {
            .int => |n| {
                try self.out.writer.print("    lda #{d}\n", .{@as(u8, @truncate(n >> 8))});
                try self.emitHexByteAt(screen_start);
                try self.out.writer.print("    lda #{d}\n", .{@as(u8, @truncate(n))});
                try self.emitHexByteAt(screen_start + 2);
            },
            .ident => |ident| {
                try self.out.writer.print("    lda {s}_{s}+1\n", .{ function_name, ident });
                try self.emitHexByteAt(screen_start);
                try self.out.writer.print("    lda {s}_{s}\n", .{ function_name, ident });
                try self.emitHexByteAt(screen_start + 2);
            },
            .field => |field| {
                try self.out.writer.writeAll("    lda #0\n");
                try self.emitHexByteAt(screen_start);
                try self.out.writer.print("    lda {s}_{s}_{s}\n", .{ function_name, field.base, field.field });
                try self.emitHexByteAt(screen_start + 2);
            },
            else => return error.UnsupportedExpression,
        }
    }

    fn emitHexByteAt(self: *Emitter, screen_start: u16) !void {
        const w = &self.out.writer;
        try w.writeAll("    sta zag64_hex_tmp\n");
        try w.writeAll("    lsr\n    lsr\n    lsr\n    lsr\n    jsr hexNibbleToScreen\n");
        try w.print("    sta ${x:0>4}\n", .{screen_start});
        try w.writeAll("    lda zag64_hex_tmp\n    jsr hexNibbleToScreen\n");
        try w.print("    sta ${x:0>4}\n", .{screen_start + 1});
        try w.print("    lda #7\n    sta ${x:0>4}\n    sta ${x:0>4}\n", .{ colorAddressFromScreen(screen_start), colorAddressFromScreen(screen_start + 1) });
    }

    fn emitValueToX(self: *Emitter, function_name: []const u8, value: ast.Value) !void {
        try self.emitValueToA(function_name, value);
        try self.out.writer.writeAll("    tax\n");
    }

    fn emitClearScreenRoutine(self: *Emitter) !void {
        try self.out.writer.writeAll(
            \\clearScreen:
            \\    ldx #0
            \\    lda #32
            \\clearScreenLoop:
            \\    sta $0400,x
            \\    sta $0500,x
            \\    sta $0600,x
            \\    sta $06e8,x
            \\    inx
            \\    bne clearScreenLoop
            \\    rts
            \\
        );
    }

    fn emitConsoleRoutines(self: *Emitter) !void {
        try self.out.writer.writeAll(
            \\consoleClear:
            \\    jsr clearScreen
            \\    lda #0
            \\    sta zag64_console_x
            \\    sta zag64_console_y
            \\    rts
            \\
            \\consolePutChar:
            \\    sta zag64_console_char_tmp
            \\    ldy zag64_console_y
            \\    lda consoleScreenRowLo,y
            \\    sta zag64_console_ptr
            \\    lda consoleScreenRowHi,y
            \\    sta zag64_console_ptr+1
            \\    ldy zag64_console_x
            \\    lda zag64_console_char_tmp
            \\    sta (zag64_console_ptr),y
            \\    ldy zag64_console_y
            \\    lda consoleColorRowLo,y
            \\    sta zag64_console_ptr
            \\    lda consoleColorRowHi,y
            \\    sta zag64_console_ptr+1
            \\    ldy zag64_console_x
            \\    lda #1
            \\    sta (zag64_console_ptr),y
            \\    inc zag64_console_x
            \\    lda zag64_console_x
            \\    cmp #40
            \\    bcc consolePutCharDone
            \\    jsr consoleNewline
            \\consolePutCharDone:
            \\    rts
            \\
            \\consoleNewline:
            \\    lda #0
            \\    sta zag64_console_x
            \\    inc zag64_console_y
            \\    lda zag64_console_y
            \\    cmp #25
            \\    bcc consoleNewlineDone
            \\    lda #24
            \\    sta zag64_console_y
            \\    jsr consoleScroll
            \\consoleNewlineDone:
            \\    rts
            \\
            \\consolePutString:
            \\    sta zag64_console_string_len
            \\    lda #0
            \\    sta zag64_console_string_index
            \\consolePutStringLoop:
            \\    lda zag64_console_string_index
            \\    cmp zag64_console_string_len
            \\    beq consolePutStringDone
            \\    tay
            \\    lda (zag64_string_ptr),y
            \\    cmp #10
            \\    beq consolePutStringNewline
            \\    cmp #13
            \\    beq consolePutStringNewline
            \\    jsr petsciiToScreen
            \\    jsr consolePutChar
            \\    jmp consolePutStringNext
            \\consolePutStringNewline:
            \\    jsr consoleNewline
            \\consolePutStringNext:
            \\    inc zag64_console_string_index
            \\    jmp consolePutStringLoop
            \\consolePutStringDone:
            \\    rts
            \\
            \\petsciiToScreen:
            \\    cmp #65
            \\    bcc petsciiToScreenMaybeLower
            \\    cmp #91
            \\    bcs petsciiToScreenMaybeLower
            \\    sec
            \\    sbc #64
            \\    rts
            \\petsciiToScreenMaybeLower:
            \\    cmp #97
            \\    bcc petsciiToScreenDone
            \\    cmp #123
            \\    bcs petsciiToScreenDone
            \\    sec
            \\    sbc #96
            \\petsciiToScreenDone:
            \\    rts
            \\
            \\consoleScroll:
            \\    ldx #0
            \\consoleScrollPage:
            \\    lda $0428,x
            \\    sta $0400,x
            \\    lda $0528,x
            \\    sta $0500,x
            \\    lda $0628,x
            \\    sta $0600,x
            \\    lda $d828,x
            \\    sta $d800,x
            \\    lda $d928,x
            \\    sta $d900,x
            \\    lda $da28,x
            \\    sta $da00,x
            \\    inx
            \\    bne consoleScrollPage
            \\    ldx #0
            \\consoleScrollTail:
            \\    lda $0728,x
            \\    sta $0700,x
            \\    lda $db28,x
            \\    sta $db00,x
            \\    inx
            \\    cpx #192
            \\    bne consoleScrollTail
            \\    ldx #0
            \\    lda #32
            \\consoleClearLastLine:
            \\    sta $07c0,x
            \\    inx
            \\    cpx #40
            \\    bne consoleClearLastLine
            \\    ldx #0
            \\    lda #1
            \\consoleColorLastLine:
            \\    sta $dbc0,x
            \\    inx
            \\    cpx #40
            \\    bne consoleColorLastLine
            \\    rts
            \\
            \\consolePutHexByte:
            \\    sta zag64_hex_tmp
            \\    lsr
            \\    lsr
            \\    lsr
            \\    lsr
            \\    jsr hexNibbleToScreen
            \\    jsr consolePutChar
            \\    lda zag64_hex_tmp
            \\    jsr hexNibbleToScreen
            \\    jsr consolePutChar
            \\    rts
            \\
            \\consoleScreenRowLo:
            \\    .byte <$0400,<$0428,<$0450,<$0478,<$04a0,<$04c8,<$04f0,<$0518,<$0540,<$0568,<$0590,<$05b8,<$05e0,<$0608,<$0630,<$0658,<$0680,<$06a8,<$06d0,<$06f8,<$0720,<$0748,<$0770,<$0798,<$07c0
            \\consoleScreenRowHi:
            \\    .byte >$0400,>$0428,>$0450,>$0478,>$04a0,>$04c8,>$04f0,>$0518,>$0540,>$0568,>$0590,>$05b8,>$05e0,>$0608,>$0630,>$0658,>$0680,>$06a8,>$06d0,>$06f8,>$0720,>$0748,>$0770,>$0798,>$07c0
            \\consoleColorRowLo:
            \\    .byte <$d800,<$d828,<$d850,<$d878,<$d8a0,<$d8c8,<$d8f0,<$d918,<$d940,<$d968,<$d990,<$d9b8,<$d9e0,<$da08,<$da30,<$da58,<$da80,<$daa8,<$dad0,<$daf8,<$db20,<$db48,<$db70,<$db98,<$dbc0
            \\consoleColorRowHi:
            \\    .byte >$d800,>$d828,>$d850,>$d878,>$d8a0,>$d8c8,>$d8f0,>$d918,>$d940,>$d968,>$d990,>$d9b8,>$d9e0,>$da08,>$da30,>$da58,>$da80,>$daa8,>$dad0,>$daf8,>$db20,>$db48,>$db70,>$db98,>$dbc0
            \\
        );
    }

    fn emitKernalStringRoutine(self: *Emitter) !void {
        try self.out.writer.writeAll(
            \\kernalPutString:
            \\    sta zag64_kernal_string_len
            \\    lda #0
            \\    sta zag64_kernal_string_index
            \\kernalPutStringLoop:
            \\    lda zag64_kernal_string_index
            \\    cmp zag64_kernal_string_len
            \\    beq kernalPutStringDone
            \\    tay
            \\    lda (zag64_kernal_ptr),y
            \\    jsr $ffd2
            \\    inc zag64_kernal_string_index
            \\    jmp kernalPutStringLoop
            \\kernalPutStringDone:
            \\    rts
            \\
        );
    }

    fn emitKeyboardWaitRoutine(self: *Emitter) !void {
        try self.out.writer.writeAll(
            \\keyboardWaitPetscii:
            \\keyboardWaitPetsciiDown:
            \\    jsr $ffe4
            \\    cmp #0
            \\    beq keyboardWaitPetsciiDown
            \\    sta zag64_keyboard_key
            \\keyboardWaitPetsciiUp:
            \\    jsr $ffe4
            \\    cmp #0
            \\    bne keyboardWaitPetsciiUp
            \\    lda zag64_keyboard_key
            \\    rts
            \\
        );
    }

    fn emitStringRuntimeRoutine(self: *Emitter) !void {
        try self.out.writer.writeAll(
            \\stringAppend:
            \\    lda #0
            \\    sta zag64_string_index
            \\stringAppendLoop:
            \\    lda zag64_string_index
            \\    cmp zag64_string_src_len
            \\    beq stringAppendDone
            \\    lda zag64_string_dst_len
            \\    cmp zag64_string_dst_cap
            \\    beq stringAppendDone
            \\    ldy zag64_string_index
            \\    lda (zag64_string_src_ptr),y
            \\    ldy zag64_string_dst_len
            \\    sta (zag64_string_dst_ptr),y
            \\    inc zag64_string_index
            \\    inc zag64_string_dst_len
            \\    jmp stringAppendLoop
            \\stringAppendDone:
            \\    rts
            \\
        );
    }

    fn emitHexNibbleRoutine(self: *Emitter) !void {
        try self.out.writer.writeAll(
            \\hexNibbleToScreen:
            \\    and #$0f
            \\    cmp #10
            \\    bcc hexNibbleDigit
            \\    sec
            \\    sbc #9
            \\    rts
            \\hexNibbleDigit:
            \\    clc
            \\    adc #48
            \\    rts
            \\
        );
    }

    fn emitMultiplyRoutine(self: *Emitter) !void {
        try self.out.writer.writeAll(
            \\zag64_mul16:
            \\    lda #0
            \\    sta zag64_mul_result
            \\    sta zag64_mul_result+1
            \\    ldx #16
            \\zag64_mul16_loop:
            \\    lda zag64_mul_rhs
            \\    and #1
            \\    beq zag64_mul16_skip_add
            \\    lda zag64_mul_result
            \\    clc
            \\    adc zag64_mul_lhs
            \\    sta zag64_mul_result
            \\    lda zag64_mul_result+1
            \\    adc zag64_mul_lhs+1
            \\    sta zag64_mul_result+1
            \\zag64_mul16_skip_add:
            \\    asl zag64_mul_lhs
            \\    rol zag64_mul_lhs+1
            \\    lsr zag64_mul_rhs+1
            \\    ror zag64_mul_rhs
            \\    dex
            \\    bne zag64_mul16_loop
            \\    lda zag64_mul_result
            \\    ldx zag64_mul_result+1
            \\    rts
            \\
        );
    }

    fn emitShiftRoutines(self: *Emitter) !void {
        try self.out.writer.writeAll(
            \\zag64_shl16:
            \\    sta zag64_shift_value
            \\    stx zag64_shift_value+1
            \\    lda zag64_shift_count
            \\    beq zag64_shl16_done
            \\zag64_shl16_loop:
            \\    asl zag64_shift_value
            \\    rol zag64_shift_value+1
            \\    dec zag64_shift_count
            \\    bne zag64_shl16_loop
            \\zag64_shl16_done:
            \\    lda zag64_shift_value
            \\    ldx zag64_shift_value+1
            \\    rts
            \\
            \\zag64_shr16:
            \\    sta zag64_shift_value
            \\    stx zag64_shift_value+1
            \\    lda zag64_shift_count
            \\    beq zag64_shr16_done
            \\zag64_shr16_loop:
            \\    lsr zag64_shift_value+1
            \\    ror zag64_shift_value
            \\    dec zag64_shift_count
            \\    bne zag64_shr16_loop
            \\zag64_shr16_done:
            \\    lda zag64_shift_value
            \\    ldx zag64_shift_value+1
            \\    rts
            \\
        );
    }

    fn emitSleepRoutine(self: *Emitter) !void {
        try self.out.writer.writeAll(
            \\sleepTicks:
            \\    sta zag64_sleep_count
            \\    beq sleepTicksDone
            \\sleepTicksOuter:
            \\    lda $dc04
            \\sleepTicksWait:
            \\    cmp $dc04
            \\    beq sleepTicksWait
            \\    dec zag64_sleep_count
            \\    bne sleepTicksOuter
            \\sleepTicksDone:
            \\    rts
            \\
        );
    }

    fn emitSleepFramesRoutine(self: *Emitter) !void {
        try self.out.writer.writeAll(
            \\sleepFrames:
            \\    sta zag64_sleep_count
            \\    beq sleepFramesDone
            \\sleepFramesOuter:
            \\    lda #0
            \\sleepFramesWaitNotZero:
            \\    cmp $d012
            \\    beq sleepFramesWaitNotZero
            \\sleepFramesWaitZero:
            \\    lda $d012
            \\    bne sleepFramesWaitZero
            \\    dec zag64_sleep_count
            \\    bne sleepFramesOuter
            \\sleepFramesDone:
            \\    rts
            \\
        );
    }

    fn emitVarSlots(self: *Emitter) !void {
        try self.out.writer.writeAll("\n; static locals and params\n");
        if (self.uses_math_tmp) try self.out.writer.writeAll("zag64_math_tmp:\n    .word 0\n");
        if (self.uses_multiply) try self.out.writer.writeAll("zag64_mul_lhs:\n    .word 0\nzag64_mul_rhs:\n    .word 0\nzag64_mul_result:\n    .word 0\n");
        if (self.uses_shift) try self.out.writer.writeAll("zag64_shift_value:\n    .word 0\nzag64_shift_count:\n    .byte 0\n");
        if (self.uses_hex) try self.out.writer.writeAll("zag64_hex_tmp:\n    .byte 0\n");
        if (self.uses_console) try self.out.writer.writeAll("zag64_console_x:\n    .byte 0\nzag64_console_y:\n    .byte 0\nzag64_console_char_tmp:\n    .byte 0\nzag64_console_string_len:\n    .byte 0\nzag64_console_string_index:\n    .byte 0\n");
        if (self.uses_kernal_string) try self.out.writer.writeAll("zag64_kernal_string_len:\n    .byte 0\nzag64_kernal_string_index:\n    .byte 0\n");
        if (self.uses_keyboard_wait) try self.out.writer.writeAll("zag64_keyboard_key:\n    .byte 0\n");
        if (self.uses_string_runtime) try self.out.writer.writeAll("zag64_string_src_len:\n    .byte 0\nzag64_string_dst_len:\n    .byte 0\nzag64_string_dst_cap:\n    .byte 0\nzag64_string_index:\n    .byte 0\n");
        if (self.uses_sleep or self.uses_sleep_frames) try self.out.writer.writeAll("zag64_sleep_count:\n    .byte 0\n");
        if (self.uses_screen_tmp) try self.out.writer.writeAll("zag64_screen_tmp:\n    .byte 0\n");
        if (self.uses_switch) try self.out.writer.writeAll("zag64_switch_value:\n    .word 0\n");
        if (self.uses_pointer) try self.out.writer.writeAll("zag64_ptr_value:\n    .word 0\n");
        for (0..self.max_call_arg_temps) |index| {
            try self.out.writer.print("zag64_call_arg_{d}:\n    .word 0\n", .{index});
        }
        for (self.program.functions) |function| {
            for (function.params) |param| {
                if (self.isStructType(param.ty)) {
                    try self.emitStructSlots(function.name, param.name, param.ty.custom);
                } else {
                    try self.emitSlot(function.name, param.name, param.ty);
                }
            }
            if (self.isStructType(function.return_type)) try self.emitStructSlots(function.name, "return", function.return_type.custom);
            try self.emitVarSlotsFor(function.name, function.body);
        }
    }

    fn emitStringConstants(self: *Emitter) !void {
        if (self.program.string_constants.len == 0) return;
        try self.out.writer.writeAll("\n; PETSCII string constants\n");
        for (self.program.string_constants) |constant| {
            try self.out.writer.print("zag64_str_{s}:\n", .{constant.name});
            if (constant.bytes.len == 0) continue;
            try self.out.writer.writeAll("    .byte ");
            for (constant.bytes, 0..) |byte, i| {
                if (i != 0) try self.out.writer.writeAll(",");
                try self.out.writer.print("${x:0>2}", .{byte});
            }
            try self.out.writer.writeAll("\n");
        }
    }

    fn emitArrayConstants(self: *Emitter) !void {
        if (self.program.array_constants.len == 0) return;
        try self.out.writer.writeAll("\n; fixed array constants\n");
        for (self.program.array_constants) |constant| {
            try self.validateArrayLiteral("main", constant.ty, .{ .ty = constant.ty, .values = constant.values });
            try self.out.writer.print("zag64_arr_{s}:\n", .{constant.name});
            try self.emitArrayData(constant.ty, constant.values);
        }
    }

    fn emitArrayData(self: *Emitter, ty: ast.ArrayType, values: []const ast.Expr) !void {
        var column: usize = 0;
        for (values) |value| {
            const literal = try self.arrayConstValue(ty, value);
            if (column == 0) {
                try self.out.writer.writeAll("    .byte ");
            } else {
                try self.out.writer.writeAll(",");
            }
            if (arrayElemIsWord(ty.elem)) {
                try self.out.writer.print("<{d},>{d}", .{ literal, literal });
                column += 2;
            } else {
                try self.out.writer.print("{d}", .{@as(u8, @truncate(literal))});
                column += 1;
            }
            if (column >= 16) {
                try self.out.writer.writeAll("\n");
                column = 0;
            }
        }
        if (column != 0 or values.len == 0) try self.out.writer.writeAll("\n");
    }

    fn arrayConstValue(self: *Emitter, ty: ast.ArrayType, expr: ast.Expr) !u16 {
        return switch (expr) {
            .value => |value| switch (value) {
                .int => |n| n,
                .bool => |b| @as(u16, @intFromBool(b)),
                .char => |ch| screenCode(ch),
                .field => |field| blk: {
                    const elem_ty = arrayElemToType(ty.elem);
                    if (!self.isEnumType(elem_ty)) break :blk error.UnsupportedArrayLiteral;
                    if (self.program.findEnum(field.base)) |_| {
                        if (!typesEqual(elem_ty, .{ .custom = field.base })) break :blk error.UnsupportedArrayLiteral;
                        break :blk try self.enumTagValue(field.base, field.field);
                    }
                    break :blk error.UnsupportedArrayLiteral;
                },
                .enum_literal => |literal| try self.enumLiteralValue(arrayElemToType(ty.elem), literal),
                else => error.UnsupportedArrayLiteral,
            },
            else => error.UnsupportedArrayLiteral,
        };
    }

    fn emitVarSlotsFor(self: *Emitter, function_name: []const u8, statements: []const ast.Stmt) !void {
        for (statements) |stmt| {
            switch (stmt) {
                .var_decl => |decl| {
                    const decl_ty = try self.localDeclType(function_name, decl);
                    if (self.isStructType(decl_ty)) {
                        try self.emitStructSlots(function_name, decl.name, decl_ty.custom);
                    } else {
                        try self.emitSlot(function_name, decl.name, decl_ty);
                    }
                    try self.emitVarSlotsForExpr(function_name, decl.init);
                },
                .string_var => |decl| try self.emitStringSlot(function_name, decl),
                .assign => |assign| try self.emitVarSlotsForExpr(function_name, assign.value),
                .add_assign => |assign| try self.emitVarSlotsForExpr(function_name, assign.value),
                .sub_assign => |assign| try self.emitVarSlotsForExpr(function_name, assign.value),
                .mul_assign => |assign| try self.emitVarSlotsForExpr(function_name, assign.value),
                .bit_and_assign => |assign| try self.emitVarSlotsForExpr(function_name, assign.value),
                .bit_or_assign => |assign| try self.emitVarSlotsForExpr(function_name, assign.value),
                .bit_xor_assign => |assign| try self.emitVarSlotsForExpr(function_name, assign.value),
                .shl_assign => |assign| try self.emitVarSlotsForExpr(function_name, assign.value),
                .shr_assign => |assign| try self.emitVarSlotsForExpr(function_name, assign.value),
                .deref_assign => |assign| {
                    try self.emitVarSlotsForExpr(function_name, assign.target);
                    try self.emitVarSlotsForExpr(function_name, assign.value);
                },
                .array_assign => |assign| try self.emitVarSlotsForArrayAssign(function_name, assign),
                .array_add_assign => |assign| try self.emitVarSlotsForArrayAssign(function_name, assign),
                .array_sub_assign => |assign| try self.emitVarSlotsForArrayAssign(function_name, assign),
                .array_mul_assign => |assign| try self.emitVarSlotsForArrayAssign(function_name, assign),
                .array_bit_and_assign => |assign| try self.emitVarSlotsForArrayAssign(function_name, assign),
                .array_bit_or_assign => |assign| try self.emitVarSlotsForArrayAssign(function_name, assign),
                .array_bit_xor_assign => |assign| try self.emitVarSlotsForArrayAssign(function_name, assign),
                .array_shl_assign => |assign| try self.emitVarSlotsForArrayAssign(function_name, assign),
                .array_shr_assign => |assign| try self.emitVarSlotsForArrayAssign(function_name, assign),
                .discard => |expr| try self.emitVarSlotsForExpr(function_name, expr),
                .struct_var => |struct_var| {
                    try self.emitStructSlots(function_name, struct_var.name, struct_var.type_name);
                    for (struct_var.fields) |field| try self.emitVarSlotsForExpr(function_name, field.value);
                },
                .while_stmt => |while_stmt| {
                    try self.emitVarSlotsForExpr(function_name, while_stmt.condition);
                    try self.emitVarSlotsFor(function_name, while_stmt.body);
                },
                .for_stmt => |for_stmt| {
                    try self.emitForSlots(function_name, for_stmt);
                    try self.emitVarSlotsFor(function_name, for_stmt.body);
                },
                .switch_stmt => |switch_stmt| {
                    try self.emitVarSlotsForExpr(function_name, switch_stmt.operand);
                    for (switch_stmt.prongs) |prong| try self.emitVarSlotsFor(function_name, prong.body);
                },
                .if_stmt => |if_stmt| {
                    try self.emitVarSlotsForExpr(function_name, if_stmt.condition);
                    try self.emitVarSlotsFor(function_name, if_stmt.then_body);
                    try self.emitVarSlotsFor(function_name, if_stmt.else_body);
                },
                .call => |call| for (call.args) |arg| try self.emitVarSlotsForExpr(function_name, arg),
                .return_expr => |expr| try self.emitVarSlotsForExpr(function_name, expr),
                .break_expr => |break_expr| try self.emitVarSlotsForExpr(function_name, break_expr.value),
                .test6502 => |call| try self.emitVarSlotsForTest6502Call(function_name, call),
                .builtin => |builtin| try self.emitVarSlotsForBuiltin(function_name, builtin),
                .field_assign => |field| try self.emitVarSlotsForExpr(function_name, field.value),
                else => {},
            }
        }
    }

    fn emitVarSlotsForExpr(self: *Emitter, function_name: []const u8, expr: ast.Expr) anyerror!void {
        switch (expr) {
            .add, .sub, .mul, .bit_and, .bit_or, .bit_xor, .shl, .shr, .eq, .ne, .lt, .lte, .gt, .gte, .bool_and, .bool_or => |binary| {
                try self.emitVarSlotsForExpr(function_name, binary.lhs.*);
                try self.emitVarSlotsForExpr(function_name, binary.rhs.*);
            },
            .not, .bit_not, .deref, .ptr_from_int, .int_from_ptr => |child| try self.emitVarSlotsForExpr(function_name, child.*),
            .as_cast => |as_cast| try self.emitVarSlotsForExpr(function_name, as_cast.expr.*),
            .address_of => {},
            .if_expr => |if_expr| {
                try self.emitVarSlotsForExpr(function_name, if_expr.condition.*);
                try self.emitVarSlotsForExpr(function_name, if_expr.then_expr.*);
                try self.emitVarSlotsForExpr(function_name, if_expr.else_expr.*);
            },
            .switch_expr => |switch_expr| {
                try self.emitVarSlotsForExpr(function_name, switch_expr.operand.*);
                for (switch_expr.prongs) |prong| try self.emitVarSlotsForExpr(function_name, prong.value);
            },
            .block_expr => |block_expr| try self.emitVarSlotsFor(function_name, block_expr.body),
            .call => |call| for (call.args) |arg| try self.emitVarSlotsForExpr(function_name, arg),
            .array_literal => |literal| for (literal.values) |value| try self.emitVarSlotsForExpr(function_name, value),
            .array_index => |index| try self.emitVarSlotsForExpr(function_name, index.index.*),
            .struct_literal => |literal| for (literal.fields) |field| try self.emitVarSlotsForExpr(function_name, field.value),
            .value, .c64_read_petscii, .c64_wait_petscii => {},
        }
    }

    fn emitStructSlots(self: *Emitter, function_name: []const u8, prefix: []const u8, type_name: []const u8) !void {
        const decl = self.program.findStruct(type_name) orelse return error.UnsupportedStruct;
        for (decl.fields) |field| {
            const name = try std.fmt.allocPrint(self.allocator, "{s}_{s}", .{ prefix, field.name });
            defer self.allocator.free(name);
            switch (field.ty) {
                .custom => |custom| {
                    if (self.program.findStruct(custom) != null) {
                        try self.emitStructSlots(function_name, name, custom);
                    } else {
                        try self.emitSlot(function_name, name, field.ty);
                    }
                },
                else => try self.emitSlot(function_name, name, field.ty),
            }
        }
    }

    fn emitVarSlotsForArrayAssign(self: *Emitter, function_name: []const u8, assign: ast.ArrayAssign) anyerror!void {
        try self.emitVarSlotsForExpr(function_name, assign.index);
        try self.emitVarSlotsForExpr(function_name, assign.value);
    }

    fn emitVarSlotsForTest6502Call(self: *Emitter, function_name: []const u8, call: ast.Test6502Call) anyerror!void {
        switch (call) {
            .expect_equal_u8 => |expect| try self.emitVarSlotsForExpr(function_name, expect.actual),
            .expect_equal_i8 => |expect| try self.emitVarSlotsForExpr(function_name, expect.actual),
            .expect_equal_bool => |expect| try self.emitVarSlotsForExpr(function_name, expect.actual),
            .expect_equal_u16 => |expect| try self.emitVarSlotsForExpr(function_name, expect.actual),
            else => {},
        }
    }

    fn emitVarSlotsForBuiltin(self: *Emitter, function_name: []const u8, builtin: ast.BuiltinCall) anyerror!void {
        switch (builtin) {
            .put_at => |put| try self.emitVarSlotsForExpr(function_name, put.ch),
            .hex_at => |hex| try self.emitVarSlotsForExpr(function_name, hex.value),
            .hex16_at => |hex| try self.emitVarSlotsForExpr(function_name, hex.value),
            .console_print => |print| for (print.args) |arg| switch (arg) {
                .value => |expr| try self.emitVarSlotsForExpr(function_name, expr),
                .string => {},
            },
            .sleep_ticks => |sleep| try self.emitVarSlotsForExpr(function_name, sleep.ticks),
            .sleep_frames => |sleep| try self.emitVarSlotsForExpr(function_name, sleep.ticks),
            else => {},
        }
    }

    fn emitSlot(self: *Emitter, function_name: []const u8, name: []const u8, ty: ast.Type) !void {
        switch (ty) {
            .array => |array_ty| {
                try self.out.writer.print("{s}_{s}:\n", .{ function_name, name });
                try self.emitZeroBytes(arrayStorageBytes(array_ty));
            },
            .custom => |custom| {
                if (self.program.findStruct(custom) != null) return error.UnsupportedStruct;
                try self.out.writer.print("{s}_{s}:\n    .byte 0\n", .{ function_name, name });
            },
            .pointer => |ptr| {
                _ = try self.validatePointerChildType(ptr.child);
                try self.out.writer.print("{s}_{s}:\n    .word 0\n", .{ function_name, name });
            },
            .u16, .i16, .usize => try self.out.writer.print("{s}_{s}:\n    .word 0\n", .{ function_name, name }),
            else => try self.out.writer.print("{s}_{s}:\n    .byte 0\n", .{ function_name, name }),
        }
    }

    fn emitForSlots(self: *Emitter, function_name: []const u8, for_stmt: ast.ForStmt) !void {
        try self.out.writer.print("{s}_for_{d}_index:\n    .word 0\n", .{ function_name, for_stmt.id });
        if (for_stmt.item_name) |item_name| {
            try self.emitSlot(function_name, item_name, try self.forItemType(function_name, for_stmt));
        }
        if (for_stmt.index_name) |index_name| {
            try self.emitSlot(function_name, index_name, .usize);
        }
    }

    fn emitZeroBytes(self: *Emitter, count: u16) !void {
        var i: u16 = 0;
        while (i < count) : (i += 1) {
            if (i % 16 == 0) {
                if (i != 0) try self.out.writer.writeAll("\n");
                try self.out.writer.writeAll("    .byte ");
            } else {
                try self.out.writer.writeAll(",");
            }
            try self.out.writer.writeAll("0");
        }
        if (count != 0) try self.out.writer.writeAll("\n");
    }

    fn emitStringSlot(self: *Emitter, function_name: []const u8, decl: ast.StringVar) !void {
        try self.out.writer.print("{s}_{s}_len:\n    .byte 0\n{s}_{s}_data:\n", .{ function_name, decl.name, function_name, decl.name });
        var i: u8 = 0;
        while (i < decl.capacity) : (i += 1) {
            if (i % 16 == 0) {
                if (i != 0) try self.out.writer.writeAll("\n");
                try self.out.writer.writeAll("    .byte ");
            } else {
                try self.out.writer.writeAll(",");
            }
            try self.out.writer.writeAll("0");
        }
        if (decl.capacity != 0) try self.out.writer.writeAll("\n");
    }

    fn findFunction(self: *Emitter, label: []const u8) ?ast.Function {
        for (self.program.functions) |function| {
            if (std.mem.eql(u8, function.name, label)) return function;
        }
        return null;
    }

    fn findStringBuffer(self: *Emitter, function_name: []const u8, name: []const u8) ?StringBufferRef {
        const function = self.findFunction(function_name) orelse return null;
        return findStringBufferInStmts(function.name, function.body, name);
    }

    fn findStringBufferInStmts(function_name: []const u8, statements: []const ast.Stmt, name: []const u8) ?StringBufferRef {
        for (statements) |stmt| {
            switch (stmt) {
                .string_var => |decl| if (std.mem.eql(u8, decl.name, name)) {
                    return .{ .function_name = function_name, .name = decl.name, .capacity = decl.capacity };
                },
                .while_stmt => |while_stmt| if (findStringBufferInStmts(function_name, while_stmt.body, name)) |buffer| return buffer,
                .for_stmt => |for_stmt| if (findStringBufferInStmts(function_name, for_stmt.body, name)) |buffer| return buffer,
                .switch_stmt => |switch_stmt| for (switch_stmt.prongs) |prong| {
                    if (findStringBufferInStmts(function_name, prong.body, name)) |buffer| return buffer;
                },
                .if_stmt => |if_stmt| {
                    if (findStringBufferInStmts(function_name, if_stmt.then_body, name)) |buffer| return buffer;
                    if (findStringBufferInStmts(function_name, if_stmt.else_body, name)) |buffer| return buffer;
                },
                else => {},
            }
        }
        return null;
    }

    fn labelForTarget(self: *Emitter, target: []const u8) ![]u8 {
        const label = try self.allocator.dupe(u8, target);
        for (label) |*ch| {
            if (ch.* == '.') ch.* = '_';
        }
        return label;
    }

    fn nextLabel(self: *Emitter) usize {
        const id = self.label_id;
        self.label_id += 1;
        return id;
    }

    fn nextControlLabel(self: *Emitter) usize {
        const id = self.control_label_id;
        self.control_label_id += 1;
        return id;
    }

    fn currentLoop(self: *Emitter) ?LoopLabels {
        if (self.loop_stack.items.len == 0) return null;
        return self.loop_stack.items[self.loop_stack.items.len - 1];
    }

    fn emitLoopBreak(self: *Emitter, loop: LoopLabels) !void {
        switch (loop.kind) {
            .while_loop => try self.out.writer.print("    jmp while_{d}_done\n", .{loop.id}),
            .for_loop => try self.out.writer.print("    jmp for_{d}_done\n", .{loop.id}),
        }
    }

    fn emitLoopContinue(self: *Emitter, loop: LoopLabels) !void {
        switch (loop.kind) {
            .while_loop => try self.out.writer.print("    jmp while_{d}_top\n", .{loop.id}),
            .for_loop => try self.out.writer.print("    jmp for_{d}_next\n", .{loop.id}),
        }
    }

    fn currentBlockExpr(self: *Emitter, label: []const u8) ?BlockExprLabels {
        var index = self.block_stack.items.len;
        while (index > 0) {
            index -= 1;
            const block = self.block_stack.items[index];
            if (std.mem.eql(u8, block.label, label)) return block;
        }
        return null;
    }
};

fn emitBasicStub(writer: anytype) !void {
    try writer.writeAll(
        \\; generated by zag64c
        \\* = $0801
        \\    .word basic_next
        \\    .word 10
        \\    .byte $9e
        \\    .text "2061"
        \\    .byte 0
        \\basic_next:
        \\    .word 0
        \\
    );
}

fn constU8(value: ast.Value) !u8 {
    return switch (value) {
        .int => |n| std.math.cast(u8, n) orelse error.Overflow,
        else => error.ExpectedConstant,
    };
}

fn scalarTypeToType(ty: ast.ScalarType) ast.Type {
    return switch (ty) {
        .bool => .bool,
        .u8 => .u8,
        .i8 => .i8,
        .u16 => .u16,
        .i16 => .i16,
        .usize => .usize,
    };
}

fn arrayElemToType(elem: ast.ArrayElemType) ast.Type {
    return switch (elem) {
        .scalar => |scalar| scalarTypeToType(scalar),
        .custom => |name| .{ .custom = name },
    };
}

fn arrayElemToPointerChild(elem: ast.ArrayElemType) ast.PointerChildType {
    return switch (elem) {
        .scalar => |scalar| .{ .scalar = scalar },
        .custom => |name| .{ .custom = name },
    };
}

fn arrayTypesEqual(a: ast.ArrayType, b: ast.ArrayType) bool {
    if (a.len != b.len) return false;
    return switch (a.elem) {
        .scalar => |a_scalar| switch (b.elem) {
            .scalar => |b_scalar| a_scalar == b_scalar,
            else => false,
        },
        .custom => |a_name| switch (b.elem) {
            .custom => |b_name| std.mem.eql(u8, a_name, b_name),
            else => false,
        },
    };
}

fn arrayElemIsWord(elem: ast.ArrayElemType) bool {
    return switch (elem) {
        .scalar => |scalar| switch (scalar) {
            .u16, .i16, .usize => true,
            else => false,
        },
        else => false,
    };
}

fn arrayElemSize(elem: ast.ArrayElemType) u16 {
    return if (arrayElemIsWord(elem)) 2 else 1;
}

fn arrayStorageBytes(ty: ast.ArrayType) u16 {
    return ty.len * arrayElemSize(ty.elem);
}

fn arrayOffsetLiteral(ty: ast.ArrayType, index: ast.Expr) ?u16 {
    const literal = exprIntLiteral(index) orelse return null;
    return literal * arrayElemSize(ty.elem);
}

fn isScalarSwitchType(ty: ast.Type) bool {
    return switch (ty) {
        .bool, .u8, .i8, .u16, .i16, .usize, .custom => true,
        else => false,
    };
}

fn switchSelectorLiteral(value: ast.Value) !u16 {
    return switch (value) {
        .int => |n| n,
        .bool => |b| @as(u16, @intFromBool(b)),
        .char => |ch| screenCode(ch),
        else => error.UnsupportedSwitchSelector,
    };
}

fn switchSelectorIsBool(value: ast.Value) bool {
    return switch (value) {
        .bool => true,
        else => false,
    };
}

fn rangesOverlap(a: SwitchCoveredRange, b: SwitchCoveredRange) bool {
    return a.first <= b.last and b.first <= a.last;
}

fn coversBoolBoth(ranges: []const SwitchCoveredRange) bool {
    var covers_false = false;
    var covers_true = false;
    for (ranges) |range| {
        if (range.first <= 0 and range.last >= 0) covers_false = true;
        if (range.first <= 1 and range.last >= 1) covers_true = true;
    }
    return covers_false and covers_true;
}

fn findStructFieldInit(fields: []const ast.StructFieldInit, name: []const u8) ?ast.StructFieldInit {
    for (fields) |field| {
        if (std.mem.eql(u8, field.name, name)) return field;
    }
    return null;
}

fn findStructFieldDecl(decl: ast.StructDecl, name: []const u8) ?ast.StructFieldDecl {
    for (decl.fields) |field| {
        if (std.mem.eql(u8, field.name, name)) return field;
    }
    return null;
}

fn prongHasElse(selectors: []const ast.SwitchSelector) bool {
    for (selectors) |selector| {
        if (selector == .else_prong) return true;
    }
    return false;
}

fn switchStmtElseIndex(prongs: []const ast.SwitchStmtProng) ?usize {
    for (prongs, 0..) |prong, index| {
        if (prongHasElse(prong.selectors)) return index;
    }
    return null;
}

fn switchExprElseIndex(prongs: []const ast.SwitchExprProng) ?usize {
    for (prongs, 0..) |prong, index| {
        if (prongHasElse(prong.selectors)) return index;
    }
    return null;
}

fn exprAsValue(expr: ast.Expr) !ast.Value {
    return switch (expr) {
        .value => |value| value,
        else => error.UnsupportedExpression,
    };
}

fn exprIntLiteral(expr: ast.Expr) ?u16 {
    return switch (expr) {
        .value => |value| switch (value) {
            .int => |n| n,
            else => null,
        },
        else => null,
    };
}

fn shiftRoutineName(op: anytype) []const u8 {
    return switch (op) {
        .shl => "zag64_shl16",
        .shr => "zag64_shr16",
    };
}

fn nextPrintArg(print: ast.ConsolePrint, arg_index: *usize) !ast.PrintArg {
    if (arg_index.* >= print.args.len) return error.MissingFormatArgument;
    const arg = print.args[arg_index.*];
    arg_index.* += 1;
    return arg;
}

fn screenAddress(x: u8, y: u8) u16 {
    return 0x0400 + (@as(u16, y) * 40) + x;
}

fn colorAddress(x: u8, y: u8) u16 {
    return 0xd800 + (@as(u16, y) * 40) + x;
}

fn colorAddressFromScreen(screen_address: u16) u16 {
    return 0xd800 + (screen_address - 0x0400);
}

fn screenCode(ch: u8) u8 {
    return petscii.petsciiToScreenCode(ch);
}

test "emits parsed border program" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void { c64.vic.border = 6; }
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta $d020") != null);
}

test "emits parsed text program with calls branch and loop" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\fn drawFrame() void {
        \\    var x: u8 = 0;
        \\    while (x < 22) {
        \\        x += 1;
        \\        if (x == 3) { continue; }
        \\        c64.screen.putAt(3 + x, 4, '*');
        \\        if (x == 10) { break; }
        \\    }
        \\}
        \\fn drawStatus() void {
        \\    var row: u8 = 7;
        \\    if (row == 7) { c64.screen.putsAt(5, 11, "IF BRANCH OK"); } else { c64.screen.putsAt(5, 11, "BAD"); }
        \\}
        \\export fn main() void {
        \\    c64.screen.clear();
        \\    c64.screen.putsAt(3, 2, "ZAG64 TEXT DEMO");
        \\    drawFrame();
        \\    drawStatus();
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "while_0_top") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "if_1_else") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr drawFrame") != null);
}

test "emits fixed array for loops with stable labels" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const test6502 = @import("test6502");
        \\const values = [_]u8{ 1, 2, 3 };
        \\export fn main() void {
        \\    var sum: u8 = 0;
        \\    for (values) |item| {
        \\        sum += item;
        \\    }
        \\    for (values, 0..) |value, index| {
        \\        sum += value + index;
        \\        continue;
        \\    }
        \\    for (0..values.len) |i| {
        \\        if (i == 2) { break; }
        \\        sum += values[i];
        \\    }
        \\    test6502.expectEqualU8(1, 18, sum);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "for_0_top") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "for_1_next") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "for_2_done") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_for_0_index") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_index:\n    .word 0") != null);
}

test "emits scalar pointer address-of and dereference stores" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const test6502 = @import("test6502");
        \\export fn main() void {
        \\    var byte: u8 = 1;
        \\    var word: u16 = 0;
        \\    const byte_ptr: *u8 = &byte;
        \\    const word_ptr: *u16 = &word;
        \\    byte_ptr.* = 7;
        \\    word_ptr.* = 0x1234;
        \\    test6502.expectEqualU8(1, 7, byte);
        \\    test6502.expectEqualU16(2, 0x1234, word);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "#<main_byte") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta (zag64_ptr_tmp),y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_ptr_value") != null);
}

test "emits volatile pointer from integer for MMIO stores" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\export fn main() void {
        \\    const border: *volatile u8 = @ptrFromInt(0xd020);
        \\    border.* = 6;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_border") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta (zag64_ptr_tmp),y") != null);
}

test "emits many-item pointer indexing loads and stores" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\export fn main() void {
        \\    const bytes: [*]volatile u8 = @ptrFromInt(0x0400);
        \\    const words: [*]u16 = @ptrFromInt(0x0800);
        \\    bytes[2] = 7;
        \\    words[1] = 0x1234;
        \\    const b: u8 = bytes[2];
        \\    const w: u16 = words[1];
        \\    _ = b;
        \\    _ = w;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_bytes") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_words") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta (zag64_ptr_tmp),y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda (zag64_ptr_tmp),y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta zag64_ptr_value") != null);
}

test "emits limited scalar as casts" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const test6502 = @import("test6502");
        \\export fn main() void {
        \\    const byte: u8 = @as(u8, 3);
        \\    const word: u16 = @as(u16, byte);
        \\    const screen: [*]volatile u8 = @as([*]volatile u8, @ptrFromInt(0x0400));
        \\    screen[@as(u8, 1)] = byte;
        \\    test6502.expectEqualU16(1, 3, word);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_screen") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "ldx #4") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta (zag64_ptr_tmp),y") != null);
}

test "emits functions with params returns bools and struct fields" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\const Marker = struct { x: u8, ch: u8 };
        \\fn add8(a: u8, b: u8) u8 { return a + b; }
        \\fn isFive(v: u8) bool { return v == 5; }
        \\export fn main() void {
        \\    var total: u8 = add8(2, 3);
        \\    var ok: bool = isFive(total);
        \\    var base: u16 = 1024;
        \\    var delta: i8 = 1;
        \\    var signed_base: i16 = 2048;
        \\    var screen_ptr: usize = 1024;
        \\    var marker = Marker{ .x = 12, .ch = '*' };
        \\    c64.screen.hexAt(2, 2, total);
        \\    c64.screen.hex16At(5, 2, base);
        \\    if (ok == true) { c64.screen.putAt(marker.x, 10, marker.ch); }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr add8") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_marker_x") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "hexNibbleToScreen") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, ".word 0") != null);
}

test "emits enum tags and flattened nested composite storage" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const test6502 = @import("test6502");
        \\const Cell = enum(u8) { empty = 0, x = 1, o };
        \\const Board = struct { cells: [9]Cell };
        \\const Game = struct { board: Board, history: [9]u8, move_count: u8 };
        \\fn winner(cell: Cell) Cell { return cell; }
        \\export fn main() void {
        \\    var game = Game{
        \\        .board = Board{ .cells = [_]Cell{ .empty, .empty, .empty, .empty, .empty, .empty, .empty, .empty, .empty } },
        \\        .history = [_]u8{ 0, 0, 0, 0, 0, 0, 0, 0, 0 },
        \\        .move_count = 0,
        \\    };
        \\    game.board.cells[0] = Cell.x;
        \\    game.history[0] = 4;
        \\    const chosen: Cell = if (game.board.cells[0] == .x) .o else .empty;
        \\    const from_switch: Cell = switch (winner(chosen)) {
        \\        Cell.o => .x,
        \\        else => .empty,
        \\    };
        \\    test6502.expectEqualU8(1, 1, game.board.cells[0]);
        \\    test6502.expectEqualU8(2, 4, game.history[0]);
        \\    test6502.expectEqualU8(3, 1, from_switch);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_game_board_cells:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_game_history:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_game_move_count:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_chosen:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "switch_expr_") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda #1") != null);
}

test "emits limited struct value copies params and returns" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const test6502 = @import("test6502");
        \\const Cell = enum(u8) { empty, x, o };
        \\const Board = struct { cells: [3]Cell, count: u8 };
        \\fn makeBoard(mark: Cell) Board {
        \\    return Board{ .cells = [_]Cell{ mark, .empty, .o }, .count = 2 };
        \\}
        \\fn score(board: Board) u8 {
        \\    return board.count + board.cells[0] + board.cells[2];
        \\}
        \\export fn main() void {
        \\    var board = makeBoard(.x);
        \\    const snap = board;
        \\    var other: Board = Board{ .cells = [_]Cell{ .empty, .empty, .empty }, .count = 0 };
        \\    other = board;
        \\    test6502.expectEqualU8(1, 5, score(other));
        \\    test6502.expectEqualU8(2, 1, snap.cells[0]);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "makeBoard_return_cells:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "score_board_cells:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_snap_cells:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda main_board_cells+0\n    sta main_other_cells+0") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda main_other_cells+0\n    sta score_board_cells+0") != null);
}

test "emits console print newline scroll runtime and CIA sleep" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    c64.console.clear();
        \\    var i: u8 = 30;
        \\    c64.console.print("HELLO {s} {x}\n", .{ "WORLD", i });
        \\    c64.time.sleepTicks(add(0, 1));
        \\    c64.time.sleepFrames(add(0, 1));
        \\}
        \\fn add(a: u8, b: u8) u8 { return a + b; }
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "consolePutChar") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "consoleScroll") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sleepTicks") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "$dc04") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sleepFrames") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "$d012") != null);
}

test "emits PETSCII string constants and length-counted console and KERNAL calls" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\const greeting = "hello";
        \\const kernal_line = "kernal\n";
        \\const file_name = "demo,s,w";
        \\export fn main() void {
        \\    c64.console.clear();
        \\    c64.console.print("{s}\n", .{greeting});
        \\    c64.console.puts(greeting);
        \\    c64.kernal.puts(kernal_line);
        \\    c64.kernal.setName(file_name);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_str_greeting:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, ".byte $48,$45,$4c,$4c,$4f") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "$00") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr consolePutString") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "petsciiToScreen") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr $ffd2") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr $ffbd") != null);
}

test "rejects scalar for string formatter and string for hex formatter" {
    const parser = @import("../parser.zig");
    const bad_string_arg = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    c64.console.print("{s}", .{1});
        \\}
    );
    defer bad_string_arg.deinit(std.testing.allocator);
    try std.testing.expectError(error.UnsupportedFormatArgument, emitProgram(std.testing.allocator, bad_string_arg.program));

    const bad_hex_arg = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\const msg = "nope";
        \\export fn main() void {
        \\    c64.console.print("{x}", .{msg});
        \\}
    );
    defer bad_hex_arg.deinit(std.testing.allocator);
    try std.testing.expectError(error.UnsupportedFormatArgument, emitProgram(std.testing.allocator, bad_hex_arg.program));
}

test "emits mutable string buffer assignment append and output" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\const prefix = "hello, ";
        \\const subject = "mutable";
        \\export fn main() void {
        \\    var msg = c64.string.buffer(32);
        \\    msg = prefix ++ subject;
        \\    c64.string.append(msg, " ok\n");
        \\    c64.console.puts(msg);
        \\    c64.kernal.setName(msg);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_msg_len") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "main_msg_data") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "stringAppend") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_string_dst_cap") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "ldx #<main_msg_data") != null);
}

test "emits PETSCII controls as inline bytes without extra labels" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\const title = c64.petscii.clear ++ c64.petscii.home ++ "go";
        \\export fn main() void {
        \\    c64.console.puts(title);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, ".byte $93,$13,$47,$4f") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_str_clear") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_str_home") == null);
}

test "emits C64 PETSCII keyboard reads and key constants as scalar bytes" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    var key = c64.keyboard.readPetscii();
        \\    var waited = c64.keyboard.waitPetscii();
        \\    if (key == c64.key.return_ or waited == c64.key.cursor_down) {
        \\        c64.vic.border = c64.key.yellow;
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr $ffe4") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr keyboardWaitPetscii") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "keyboardWaitPetscii:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_keyboard_key") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda #13") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda #17") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda #158") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_str_return") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_str_yellow") == null);
}

test "emits scalar switch dispatch and expression results" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    var key: u8 = c64.key.return_;
        \\    const value = switch (key) {
        \\        c64.key.return_ => 1,
        \\        c64.key.cursor_down, c64.key.cursor_up => 2,
        \\        else => 3,
        \\    };
        \\    switch (value) {
        \\        1 => { c64.vic.border = 5; },
        \\        else => { c64.vic.border = 2; },
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_switch_value:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "switch_expr_") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "switch_") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "cmp #13") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "cmp #17") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta $d020") != null);
}

test "does not emit keyboard wait helper for nonblocking keyboard read" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    var key = c64.keyboard.readPetscii();
        \\    c64.vic.border = key;
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr $ffe4") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "keyboardWaitPetscii:") == null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_keyboard_key") == null);
}

test "emits inline asm with block-local labels and preservation" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    asm {
        \\loop:
        \\        lda #$00
        \\        sta $d020
        \\        bne loop
        \\    }
        \\    asm {
        \\loop:
        \\        inc $d021
        \\        bne loop
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_asm_0_loop") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_asm_1_loop") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "bne zag64_asm_0_loop") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "    php\n    pha\n") != null);
}

test "external inline asm jsr forces full preservation" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    asm {
        \\        lda #65
        \\        jsr $ffd2
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "    php\n    pha\n    txa\n    pha\n    tya\n    pha\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "    jsr $ffd2\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "    pla\n    tay\n    pla\n    tax\n    pla\n    plp\n") != null);
}

test "inline asm can read params and write byte locals" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\fn copy(input: u8, signed: i8, ok: bool) void {
        \\    var out: u8 = 0;
        \\    var signed_out: i8 = 0;
        \\    var ok_out: bool = false;
        \\    asm {
        \\        lda @input
        \\        sta @out
        \\        lda @signed
        \\        sta @signed_out
        \\        lda @ok
        \\        sta @ok_out
        \\    }
        \\}
        \\export fn main() void {
        \\    copy(7, 255, true);
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda copy_input") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta copy_out") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda copy_signed") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta copy_ok_out") != null);
}

test "inline asm rejects non-byte Zag64 variables" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    var word: u16 = 1024;
        \\    asm {
        \\        lda @word
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    try std.testing.expectError(error.UnsupportedInlineAsmVariableType, emitProgram(std.testing.allocator, parsed.program));
}

test "inline asm rewrites string data and length operands" {
    const parser = @import("../parser.zig");
    const parsed = try parser.parseSource(std.testing.allocator,
        \\const c64 = @import("c64");
        \\const source = "abc";
        \\export fn main() void {
        \\    var msg = c64.string.buffer(8);
        \\    asm {
        \\        ldx #<@source.data
        \\        ldy #>@source.data
        \\        lda #@source.len
        \\        sta @msg.len
        \\        ldy #0
        \\        lda @source.data,y
        \\        sta @msg.data,y
        \\    }
        \\}
    );
    defer parsed.deinit(std.testing.allocator);

    const asm_text = try emitProgram(std.testing.allocator, parsed.program);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "ldx #<zag64_str_source") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "ldy #>zag64_str_source") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda #3") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta main_msg_len") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "lda zag64_str_source,y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta main_msg_data,y") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "stringAppend:") == null);
}

test "inline asm rejects unsafe string operand forms" {
    const parser = @import("../parser.zig");

    {
        const parsed = try parser.parseSource(std.testing.allocator,
            \\const c64 = @import("c64");
            \\const source = "abc";
            \\export fn main() void {
            \\    asm {
            \\        sta @source.data
            \\    }
            \\}
        );
        defer parsed.deinit(std.testing.allocator);
        try std.testing.expectError(error.UnsupportedInlineAsmConstStringWrite, emitProgram(std.testing.allocator, parsed.program));
    }

    {
        const parsed = try parser.parseSource(std.testing.allocator,
            \\const c64 = @import("c64");
            \\const source = "abc";
            \\export fn main() void {
            \\    asm {
            \\        lda @source
            \\    }
            \\}
        );
        defer parsed.deinit(std.testing.allocator);
        try std.testing.expectError(error.UnsupportedInlineAsmStringOperand, emitProgram(std.testing.allocator, parsed.program));
    }

    {
        const parsed = try parser.parseSource(std.testing.allocator,
            \\const c64 = @import("c64");
            \\export fn main() void {
            \\    var msg = c64.string.buffer(8);
            \\    asm {
            \\        lda #@msg.len
            \\    }
            \\}
        );
        defer parsed.deinit(std.testing.allocator);
        try std.testing.expectError(error.UnsupportedInlineAsmRuntimeStringLenImmediate, emitProgram(std.testing.allocator, parsed.program));
    }

    {
        const parsed = try parser.parseSource(std.testing.allocator,
            \\const c64 = @import("c64");
            \\export fn main() void {
            \\    var msg = c64.string.buffer(8);
            \\    asm {
            \\        lda @msg.ptr
            \\    }
            \\}
        );
        defer parsed.deinit(std.testing.allocator);
        try std.testing.expectError(error.UnsupportedInlineAsmStringOperand, emitProgram(std.testing.allocator, parsed.program));
    }

    {
        const parsed = try parser.parseSource(std.testing.allocator,
            \\const c64 = @import("c64");
            \\export fn main() void {
            \\    asm {
            \\        lda @missing.data
            \\    }
            \\}
        );
        defer parsed.deinit(std.testing.allocator);
        try std.testing.expectError(error.UnknownInlineAsmStringOperand, emitProgram(std.testing.allocator, parsed.program));
    }
}

test "screen code conversion handles uppercase text" {
    try std.testing.expectEqual(@as(u8, 26), screenCode('Z'));
    try std.testing.expectEqual(@as(u8, 9), screenCode('I'));
    try std.testing.expectEqual(@as(u8, 32), screenCode(' '));
}
