const std = @import("std");
const ast = @import("../../ast.zig");
const reachability = @import("reachability.zig");
const ranges = @import("source_integer_ranges.zig");
const inline_asm = @import("../../inline_asm.zig");
const machine = @import("instruction.zig");

/// Rejection-only bounded audit. No absent evidence is a disjointness proof.
/// Site ordinals are deterministic AST traversal diagnostics, NOT machine or
/// source-offset anchors. All returned evidence is owned numeric data.
pub const Kind = enum {
    external_pointer_input,
    external_pointee_observation,
    unproved_reu_endpoint,
    unproved_heap_free,
    literal_pointer_wrap,
    literal_index_wrap,
    screen_wrap,
};
pub const Evidence = struct {
    function_index: usize,
    site: usize,
    kind: Kind,
    parameter_index: ?usize = null,
};
pub const Summary = struct {
    unproven: bool,
    evidence: []Evidence,
    pub fn deinit(self: *Summary, allocator: std.mem.Allocator) void {
        allocator.free(self.evidence);
        self.* = .{ .unproven = false, .evidence = &.{} };
    }
};
const Literal = struct { base: u16, width: u32, evidence: Evidence };

pub const ImageRange = struct {
    start: u32,
    end: u32,

    fn couldObserve(self: ImageRange, base: u16, width: u64) bool {
        const end = @as(u64, base) + width;
        return end > 65536 or (base < self.end and self.start < end);
    }
};

fn scanProgram(allocator: std.mem.Allocator, program: ast.Program, image: ?ImageRange, record_arguments: bool, private_stack: bool) !Scan {
    return scanProgramWithBounds(allocator, program, image, record_arguments, private_stack, null);
}

fn scanProgramWithBounds(allocator: std.mem.Allocator, program: ast.Program, image: ?ImageRange, record_arguments: bool, private_stack: bool, escaped: ?[]const []const u8) !Scan {
    var retained = try reachability.collectProgram(allocator, program);
    defer retained.deinit();
    var scan: Scan = .{ .allocator = allocator, .program = program, .image = image, .record_arguments = record_arguments, .private_stack = private_stack, .escaped = escaped };
    errdefer scan.deinit();
    for (program.functions, 0..) |function, index| {
        if (!retained.contains(function.name)) continue;
        if (reachability.rootReason(program, function) != null) for (function.params, 0..) |parameter, parameter_index| {
            if (pointerBearing(program, parameter.ty, 0)) {
                scan.external_input = true;
                try scan.evidence.append(allocator, .{ .function_index = index, .site = 0, .kind = .external_pointer_input, .parameter_index = parameter_index });
            }
        };
    }
    for (program.functions, 0..) |function, index| {
        if (!retained.contains(function.name)) continue;
        scan.function_index = index;
        scan.site = 0;
        scan.bindings.clearRetainingCapacity();
        scan.numeric.clearRetainingCapacity();
        scan.numeric_valid = true;
        for (function.params) |param| {
            try scan.bindings.put(allocator, param.name, param.ty);
            try scan.bindNumber(param.name, param.ty, null);
        }
        try scan.statements(function.body);
    }
    return scan;
}

pub fn analyze(allocator: std.mem.Allocator, program: ast.Program) !Summary {
    var scan = try scanProgram(allocator, program, null, false, false);
    defer scan.deinit();
    if (scan.external_input) if (scan.first_pointee) |site| try scan.block(site, .external_pointee_observation);
    if (scan.first_pointee != null) for (scan.literals.items) |literal| {
        if (@as(u64, literal.base) + literal.width > 0x10000) try scan.block(literal.evidence, .literal_pointer_wrap);
        // Deliberately do not infer a loop/type bound for a runtime index. A
        // literal pointer in this retained image plus an unbounded syntactic
        // index is enough to reject; this is not an origin certificate.
        if (scan.first_dynamic_index) |site| {
            try scan.block(site, .literal_index_wrap);
        } else if (scan.max_literal_index) |index| {
            if (@as(u64, literal.base) + @as(u64, index) * literal.width + literal.width > 0x10000)
                try scan.block(literal.evidence, .literal_index_wrap);
        }
    };
    return .{ .unproven = scan.unproven, .evidence = try scan.evidence.toOwnedSlice(allocator) };
}

/// Integer-to-pointer conversions can lower to ordinary immediate bytes. Audit
/// their retained source origins before moving bytes that they might access.
pub fn observesMovableImage(allocator: std.mem.Allocator, program: ast.Program, image: ImageRange) !bool {
    return observesRange(allocator, program, image, false);
}

// During initial instruction selection, exclude explicit observations of
// resident addresses. The record is still unpublished at this point.
pub fn observesRecordLayout(a: std.mem.Allocator, p: ast.Program) !bool {
    return observesRecordRange(a, p, .{ .start = 0x0801, .end = 0xd000 });
}

pub fn observesRecordRange(a: std.mem.Allocator, p: ast.Program, image: ImageRange) !bool {
    var scan = try scanProgram(a, p, image, false, false);
    defer scan.deinit();
    if (scan.observes_image or scan.external_input or scan.unproven or scan.dynamic_pointer_read) return true;
    for (scan.literals.items) |literal| {
        const count = @as(u64, scan.max_literal_index orelse 0) + 1;
        if (scan.observesAddress(literal.base, count * literal.width)) return true;
    }
    return false;
}

pub fn observesPrivateStack(allocator: std.mem.Allocator, program: ast.Program, stack: ImageRange) !bool {
    return observesRange(allocator, program, stack, true);
}

fn observesRange(allocator: std.mem.Allocator, program: ast.Program, image: ImageRange, private_stack: bool) !bool {
    var scan = try scanProgram(allocator, program, image, false, private_stack);
    defer scan.deinit();
    if (scan.observes_image or (scan.escaped != null and scan.unproven) or (scan.external_input and scan.first_pointee != null)) return true;
    for (scan.literals.items) |literal| {
        if (scan.first_dynamic_index != null) return true;
        const count = @as(u64, scan.max_literal_index orelse 0) + 1;
        if (scan.observesAddress(literal.base, count * literal.width)) return true;
    }
    return false;
}

/// Rejection-only source audit for a fixed-extent leaf rewrite. Unlike the
/// legacy global-index scan this bounds every dynamic index, then conservatively
/// applies their maximum to EVERY literal origin (never joins selected edges).
/// Escaped scalar names lose inferred facts. Assembly is restricted to own-byte
/// loads and border/color stores; it cannot read code/HW, branch or change banks.
/// Native ownership, entries, layout and source ABI remain the consumer's duty.
pub fn observesBoundedLeafRegion(a: std.mem.Allocator, program: ast.Program, region: ImageRange) !bool {
    return try boundedLeafIndexBytes(a, program, region) == null;
}

pub fn boundedLeafIndexBytes(a: std.mem.Allocator, program: ast.Program, region: ImageRange) !?u32 {
    var preliminary = try scanProgram(a, program, region, false, true);
    defer preliminary.deinit();
    var scan = try scanProgramWithBounds(a, program, region, false, true, preliminary.address_names.items);
    defer scan.deinit();
    if (scan.observes_image or (scan.escaped != null and scan.unproven) or (scan.external_input and scan.first_pointee != null)) return null;
    for (scan.literals.items) |literal| {
        if (scan.first_dynamic_index != null or literal.base < 0x0400) return null;
        if (literal.base >= 0xd000 and literal.base < 0xe000 and literal.base != 0xd020 and !(literal.base >= 0xd800 and literal.base < 0xdc00)) return null;
        const count = @as(u64, scan.max_literal_index orelse 0) + 1;
        // Include a full preceding page for NMOS indexed dummy reads.
        if (literal.base < 255 or scan.observesAddress(literal.base - 255, count * literal.width + 255)) return null;
    }
    return @as(u32, scan.max_literal_index orelse 0) * 2;
}

pub const RecordArgument = struct {
    caller: usize,
    callee: usize,
    parameter: usize,
    alias: ?[]const u8 = null,
    source: union(enum) {
        unknown,
        local: []const u8,
        forwarded: struct { parameter: usize, path: []const u8 },
    },
};

/// Candidate origins in retained source, including an explicit unknown at
/// each unmatched edge. This does not certify the backing machine storage.
/// Names and paths borrow the Program. The caller owns the returned slice.
pub fn recordArguments(allocator: std.mem.Allocator, program: ast.Program) ![]RecordArgument {
    var scan = try scanProgram(allocator, program, null, true, false);
    defer scan.deinit();
    return scan.arguments.toOwnedSlice(allocator);
}

fn pointerBearing(program: ast.Program, ty: ast.Type, depth: usize) bool {
    if (depth >= 64) return true;
    return switch (ty) {
        .pointer, .near_view => true,
        .optional => |optional| switch (optional.child) {
            .pointer, .near_view => true,
            .custom => |name| pointerBearing(program, .{ .custom = name }, depth + 1),
            .scalar, .far_bytes => false,
        },
        .array => |array| switch (array.elem) {
            .custom => |name| pointerBearing(program, .{ .custom = name }, depth + 1),
            .scalar => false,
        },
        .custom => |name| blk: {
            if (program.findStruct(name)) |record| {
                for (record.fields) |field| if (pointerBearing(program, field.ty, depth + 1)) break :blk true;
                break :blk false;
            }
            if (program.findUnion(name)) |choice| {
                for (choice.fields) |field| if (field.ty) |payload| {
                    if (pointerBearing(program, payload, depth + 1)) break :blk true;
                };
                break :blk false;
            }
            break :blk program.findEnum(name) == null;
        },
        .void, .bool, .u8, .i8, .u16, .i16, .usize, .far_bytes, .far_view => false,
    };
}
fn int(expr: ast.Expr) ?u16 {
    return if (expr == .value and expr.value == .int) expr.value.int else null;
}
fn valueInt(value: ast.Value) ?u16 {
    return if (value == .int) value.int else null;
}
fn pointerWidth(program: ast.Program, context: ?ast.Type) u32 {
    const ty = context orelse return 2;
    const ptr = switch (ty) {
        .pointer => |p| p,
        .optional => |optional| if (optional.child == .pointer) optional.child.pointer else return 2,
        else => return 2,
    };
    return switch (ptr.child) {
        .scalar => |scalar| switch (scalar) {
            .u16, .i16, .usize => 2,
            .bool, .u8, .i8 => 1,
        },
        .custom => |name| if (program.findEnum(name) != null) 1 else 0x10000,
    };
}
const Scan = struct {
    allocator: std.mem.Allocator,
    program: ast.Program,
    image: ?ImageRange,
    bindings: std.StringHashMapUnmanaged(?ast.Type) = .empty,
    evidence: std.ArrayList(Evidence) = .empty,
    literals: std.ArrayList(Literal) = .empty,
    function_index: usize = 0,
    site: usize = 0,
    external_input: bool = false,
    observes_image: bool = false,
    dynamic_pointer_read: bool = false,
    unproven: bool = false,
    first_pointee: ?Evidence = null,
    first_dynamic_index: ?Evidence = null,
    max_literal_index: ?u16 = null,
    record_arguments: bool = false,
    private_stack: bool = false,
    arguments: std.ArrayList(RecordArgument) = .empty,
    escaped: ?[]const []const u8 = null,
    address_names: std.ArrayList([]const u8) = .empty,
    numeric: std.ArrayList(ranges.NamedRange) = .empty,
    numeric_valid: bool = true,

    fn bindNumber(self: *Scan, name: []const u8, ty: ?ast.Type, inferred_range: ?ranges.Range) !void {
        if (self.escaped == null) return;
        for (self.numeric.items) |old| if (std.mem.eql(u8, old.name, name)) {
            self.numeric_valid = false; // no lexical/reaching-def guess
            return;
        };
        const actual = ty orelse return;
        const maximum: u16 = switch (actual) {
            .bool => 1,
            .u8 => 255,
            .u16, .usize => 65535,
            else => return,
        };
        var value = inferred_range orelse ranges.Range{ .minimum = 0, .maximum = maximum };
        for (self.escaped.?) |escaped| if (std.mem.eql(u8, escaped, name)) {
            value = .{ .minimum = 0, .maximum = maximum };
        };
        if (value.maximum > maximum) value = .{ .minimum = 0, .maximum = maximum };
        try self.numeric.append(self.allocator, .{ .name = name, .ty = actual, .range = value });
    }
    fn numericRange(self: *Scan, expr: ast.Expr) !?ranges.Range {
        if (self.escaped == null or !self.numeric_valid) return null;
        if (try ranges.analyzeExpression(self.allocator, self.program, expr, self.numeric.items)) |summary| return summary.result;
        const ty = self.inferred(expr) orelse return null;
        const maximum: u16 = switch (ty) {
            .bool => 1,
            .u8 => 255,
            .u16, .usize => 65535,
            else => return null,
        };
        return .{ .minimum = 0, .maximum = maximum };
    }
    fn scalarType(ty: ast.ScalarType) ast.Type {
        return switch (ty) {
            .bool => .bool,
            .u8 => .u8,
            .i8 => .i8,
            .u16 => .u16,
            .i16 => .i16,
            .usize => .usize,
        };
    }
    fn recordFieldType(self: Scan, ty: ast.Type, path: []const u8, depth: usize) ?ast.Type {
        if (depth >= 64) return null;
        const actual = if (ty == .pointer and ty.pointer.child == .custom) ast.Type{ .custom = ty.pointer.child.custom } else ty;
        if (actual != .custom) return null;
        const record = self.program.findStruct(actual.custom) orelse return null;
        var found: ?ast.Type = null;
        for (record.fields) |field| {
            const candidate = if (std.mem.eql(u8, field.name, path)) field.ty else if (std.mem.startsWith(u8, path, field.name) and path.len > field.name.len and path[field.name.len] == '_')
                self.recordFieldType(field.ty, path[field.name.len + 1 ..], depth + 1) orelse continue
            else
                continue;
            if (found != null) return null;
            found = candidate;
        }
        return found;
    }
    fn bindingType(self: Scan, name: []const u8) ?ast.Type {
        var found: ?ast.Type = null;
        var it = self.bindings.iterator();
        while (it.next()) |binding| {
            const base = binding.key_ptr.*;
            const actual = binding.value_ptr.* orelse continue;
            const candidate = if (std.mem.eql(u8, name, base)) actual else if (std.mem.startsWith(u8, name, base) and name.len > base.len and name[base.len] == '_')
                self.recordFieldType(actual, name[base.len + 1 ..], 0) orelse continue
            else
                continue;
            if (found != null) return null;
            found = candidate;
        }
        return found;
    }
    fn arrayType(self: Scan, name: []const u8) ?ast.ArrayType {
        if (self.bindingType(name)) |ty| return if (ty == .array) ty.array else null;
        return if (self.program.findArray(name)) |array| array.ty else null;
    }
    fn boundedAssembly(self: *Scan, assembly_block: ast.InlineAsm) !bool {
        const analyzed = inline_asm.analyze(self.allocator, assembly_block) catch |err| switch (err) {
            error.OutOfMemory => return err,
            else => return false,
        };
        defer analyzed.deinit(self.allocator);
        for (analyzed.lines) |line| {
            if (line != .instruction) return false;
            const inst = line.instruction;
            if (std.ascii.eqlIgnoreCase(inst.mnemonic, "lda")) {
                const operand = inst.operand;
                if (operand.len < 2 or operand[0] != '@') return false;
                const ty = (self.bindings.get(operand[1..]) orelse return false) orelse return false;
                switch (ty) {
                    .u8, .i8, .bool => {},
                    else => return false,
                }
            } else if (std.ascii.eqlIgnoreCase(inst.mnemonic, "sta")) {
                const addr = machine.integer(inst.operand) orelse return false;
                if (addr != 0xd020 and !(addr >= 0xd800 and addr < 0xdc00)) return false;
            } else return false;
        }
        return true;
    }

    fn observesAddress(self: Scan, base: u16, width: u64) bool {
        const image = self.image orelse return false;
        return image.couldObserve(base, width) or (self.private_stack and base < 0x100);
    }

    fn deinit(self: *Scan) void {
        self.bindings.deinit(self.allocator);
        self.evidence.deinit(self.allocator);
        self.literals.deinit(self.allocator);
        self.arguments.deinit(self.allocator);
        self.address_names.deinit(self.allocator);
        self.numeric.deinit(self.allocator);
    }
    fn next(self: *Scan) Evidence {
        self.site += 1;
        return .{ .function_index = self.function_index, .site = self.site, .kind = .external_pointee_observation };
    }
    fn block(self: *Scan, site: Evidence, kind: Kind) !void {
        var actual = site;
        actual.kind = kind;
        self.unproven = true;
        if (self.private_stack and kind == .screen_wrap) self.observes_image = true;
        try self.evidence.append(self.allocator, actual);
    }
    fn pointee(self: *Scan, site: Evidence) void {
        if (self.first_pointee == null) self.first_pointee = site;
    }
    fn indexedType(self: *Scan, name: []const u8) void {
        if (self.escaped == null) return;
        const ty = self.bindingType(name) orelse if (self.program.findArray(name)) |array| ast.Type{ .array = array.ty } else {
            self.observes_image = true;
            return;
        };
        const child: ast.ArrayElemType = switch (ty) {
            .array => |array| array.elem,
            .pointer => |pointer| switch (pointer.child) {
                .scalar => |scalar| .{ .scalar = scalar },
                .custom => |custom| .{ .custom = custom },
            },
            else => {
                self.observes_image = true;
                return;
            },
        };
        if (child == .custom and self.program.findEnum(child.custom) == null) self.observes_image = true;
    }
    // An indexed read through a raw pointer may inspect an instruction
    // even when its base is outside the image. Treat read-modify-write
    // expressions the same way. Typed array objects remain symbolic.
    fn observeIndexedRead(self: *Scan, name: []const u8, expr: ast.Expr) void {
        if (self.image == null or self.dynamic_pointer_read or int(expr) != null) return;
        if (self.arrayType(name) != null) return;
        // Inferred local array literals own their elements even without
        // an explicit declaration type. Do not treat them as raw pointers.
        for (self.program.functions[self.function_index].body) |stmt| {
            if (stmt == .var_decl and std.mem.eql(u8, name, stmt.var_decl.name) and
                stmt.var_decl.init == .array_literal and stmt.var_decl.init.array_literal.ty != null) return;
        }
        self.dynamic_pointer_read = true;
    }
    fn index(self: *Scan, site: Evidence, expr: ast.Expr) !void {
        self.pointee(site);
        if (int(expr)) |number| {
            self.max_literal_index = @max(self.max_literal_index orelse 0, number);
        } else if (try self.numericRange(expr)) |bounded| {
            self.max_literal_index = @max(self.max_literal_index orelse 0, bounded.maximum);
        } else if (self.first_dynamic_index == null) {
            self.first_dynamic_index = site;
        }
    }
    // Only distinguishes plain source binding VALUE writes from possible
    // auto-deref paths. Unresolved binding/path forms conservatively observe.
    fn fieldPointee(self: Scan, ty: ?ast.Type, suffix: []const u8, depth: usize) bool {
        if (depth >= 64) return true;
        const actual = ty orelse return true;
        if (actual == .pointer) return true;
        if (actual != .custom) return true;
        const record = self.program.findStruct(actual.custom) orelse return true;
        for (record.fields) |field| {
            if (std.mem.eql(u8, suffix, field.name)) return false;
            if (std.mem.startsWith(u8, suffix, field.name) and suffix.len > field.name.len and suffix[field.name.len] == '_')
                return self.fieldPointee(field.ty, suffix[field.name.len + 1 ..], depth + 1);
        }
        return true;
    }
    fn namedWrite(self: *Scan, site: Evidence, name: []const u8) void {
        // Lowering resolves pointer-struct prefixes BEFORE a plain binding,
        // including names which also contain underscores. Inspect every prefix
        // rather than relying on hash iteration or a same-name shortcut.
        var matched = self.bindings.contains(name);
        var bindings = self.bindings.iterator();
        while (bindings.next()) |binding| {
            const base = binding.key_ptr.*;
            if (std.mem.startsWith(u8, name, base) and name.len > base.len and name[base.len] == '_') {
                matched = true;
                if (self.fieldPointee(binding.value_ptr.*, name[base.len + 1 ..], 0)) {
                    self.pointee(site);
                    return;
                }
            }
        }
        if (!matched) self.pointee(site);
    }
    fn observeValue(self: *Scan, site: Evidence, value: ast.Value) void {
        switch (value) {
            .field => |field| {
                const ty = if (self.bindings.get(field.base)) |known| known else null;
                if (self.fieldPointee(ty, field.field, 0)) self.pointee(site);
            },
            .int, .bool, .char, .null, .ident, .enum_literal => {},
        }
    }
    fn inferred(self: Scan, value: ast.Expr) ?ast.Type {
        return switch (value) {
            .value => |v| switch (v) {
                .ident => if (self.escaped != null) self.bindingType(v.ident) else self.bindings.get(v.ident) orelse null,
                .field => |field| if (self.escaped != null) (if (self.bindings.get(field.base)) |ty| (if (ty) |actual| self.recordFieldType(actual, field.field, 0) else null) else null) else null,
                else => null,
            },
            .array_index => |index_expr| if (self.escaped != null) (if (self.arrayType(index_expr.name)) |array| switch (array.elem) {
                .scalar => |scalar| scalarType(scalar),
                .custom => |name| ast.Type{ .custom = name },
            } else null) else null,
            .as_cast => |cast| cast.ty,
            .struct_literal => |record| .{ .custom = record.type_name },
            .call => |target| if (reachability.findFunctionForCall(self.program, target.target)) |function| function.return_type else null,
            else => null,
        };
    }
    fn call(self: *Scan, site: Evidence, value: ast.CallExpr) anyerror!void {
        const function = reachability.findFunctionForCall(self.program, value.target);
        if (function == null) {
            self.pointee(site);
            if (self.escaped != null) self.observes_image = true;
        } // typed view/foreign effect, not a pure call guess
        if (self.record_arguments) if (function) |target| {
            for (self.program.functions, 0..) |candidate, callee_index| {
                if (!std.mem.eql(u8, target.name, candidate.name)) continue;
                for (target.params, 0..) |param, parameter| {
                    const ty = param.ty;
                    if (ty != .pointer or ty.pointer.child != .custom or self.program.findStruct(ty.pointer.child.custom) == null) continue;
                    var edge: RecordArgument = .{ .caller = self.function_index, .callee = callee_index, .parameter = parameter, .source = .unknown };
                    if (parameter < value.args.len) edge.source = self.recordSource(value.args[parameter], ty.pointer.child.custom);
                    if (edge.source == .unknown and parameter < value.args.len) {
                        const arg = value.args[parameter];
                        if (arg == .value and arg.value == .ident) {
                            // Candidate only. Preserve unknown for consumers without
                            // a native reaching definition and disjointness check.
                            edge.alias = arg.value.ident;
                        }
                    }
                    try self.arguments.append(self.allocator, edge);
                }
                break;
            }
        };
        for (value.args, 0..) |arg, i| try self.expression(arg, if (function) |f| if (i < f.params.len) f.params[i].ty else null else null);
    }
    fn recordSource(self: Scan, arg: ast.Expr, record: []const u8) @FieldType(RecordArgument, "source") {
        const params = self.program.functions[self.function_index].params;
        if (arg == .value and arg.value == .ident) {
            for (params, 0..) |param, param_index| {
                if (param.ty == .pointer and param.ty.pointer.child == .custom and
                    std.mem.eql(u8, param.name, arg.value.ident) and std.mem.eql(u8, param.ty.pointer.child.custom, record))
                    return .{ .forwarded = .{ .parameter = param_index, .path = "" } };
            }
        }
        if (arg != .address_of or arg.address_of.index != null) return .unknown;
        const name = arg.address_of.name;
        if (self.bindings.get(name)) |binding| {
            const ty = binding orelse return .unknown;
            if (ty != .custom or !std.mem.eql(u8, ty.custom, record)) return .unknown;
            for (params) |param| if (std.mem.eql(u8, param.name, name)) return .unknown;
            return .{ .local = name };
        }
        var candidate: @FieldType(RecordArgument, "source") = .unknown;
        for (params, 0..) |param, param_index| {
            if (param.ty != .pointer or param.ty.pointer.child != .custom or name.len <= param.name.len + 1 or
                !std.mem.startsWith(u8, name, param.name) or name[param.name.len] != '_') continue;
            const path = name[param.name.len + 1 ..];
            if (!recordPathMatches(self.program, param.ty.pointer.child.custom, path, record)) continue;
            if (candidate != .unknown) return .unknown;
            candidate = .{ .forwarded = .{ .parameter = param_index, .path = path } };
        }
        return candidate;
    }
    fn fieldContext(self: Scan, type_name: []const u8, field_name: []const u8) ?ast.Type {
        if (self.program.findStruct(type_name)) |record| for (record.fields) |field| {
            if (std.mem.eql(u8, field.name, field_name)) return field.ty;
        };
        if (self.program.findUnion(type_name)) |choice| for (choice.fields) |field| {
            if (std.mem.eql(u8, field.name, field_name)) return field.ty;
        };
        return null;
    }
    fn statements(self: *Scan, body: []const ast.Stmt) anyerror!void {
        for (body) |stmt| {
            const site = self.next();
            switch (stmt) {
                .var_decl => |decl| {
                    try self.expression(decl.init, decl.ty);
                    const ty = decl.ty orelse self.inferred(decl.init);
                    const fact = if (!decl.mutable) try self.numericRange(decl.init) else null;
                    try self.bindNumber(decl.name, ty, fact);
                    try self.bindings.put(self.allocator, decl.name, ty);
                },
                .struct_var => |record| {
                    for (record.fields) |field| try self.expression(field.value, self.fieldContext(record.type_name, field.name));
                    try self.bindings.put(self.allocator, record.name, .{ .custom = record.type_name });
                },
                .string_var => |decl| try self.bindings.put(self.allocator, decl.name, null),
                .string_assign => {},
                .assign => |assign| {
                    self.namedWrite(site, assign.name);
                    try self.expression(assign.value, self.bindings.get(assign.name) orelse null);
                },
                inline .add_assign, .sub_assign, .mul_assign, .bit_and_assign, .bit_or_assign, .bit_xor_assign, .shl_assign, .shr_assign => |assign| {
                    self.namedWrite(site, assign.name);
                    try self.expression(assign.value, null);
                },
                .deref_assign => |assign| {
                    self.pointee(site);
                    try self.expression(assign.target, null);
                    try self.expression(assign.value, null);
                },
                inline .array_assign, .array_add_assign, .array_sub_assign, .array_mul_assign, .array_bit_and_assign, .array_bit_or_assign, .array_bit_xor_assign, .array_shl_assign, .array_shr_assign, .array_field_assign => |assign| {
                    if (stmt != .array_assign and stmt != .array_field_assign) self.observeIndexedRead(assign.name, assign.index);
                    self.indexedType(assign.name);
                    try self.index(site, assign.index);
                    try self.expression(assign.index, null);
                    try self.expression(assign.value, null);
                },
                .while_stmt => |loop| {
                    try self.expression(loop.condition, null);
                    try self.statements(loop.body);
                },
                .for_stmt => |loop| {
                    switch (loop.source) {
                        .array, .array_indexed => |name| {
                            self.pointee(site);
                            self.indexedType(name);
                            if (self.escaped != null) {
                                if (self.arrayType(name)) |array| {
                                    self.max_literal_index = @max(self.max_literal_index orelse 0, array.len -| 1);
                                } else self.observes_image = true;
                            }
                        },
                        .range => {},
                    }
                    if (loop.item_name) |name| {
                        try self.bindings.put(self.allocator, name, null);
                        try self.bindNumber(name, null, null);
                        const count: ?u16 = if (loop.source == .range) switch (loop.source.range) {
                            .int => |n| n,
                            .array_len => |array| if (self.arrayType(array)) |ty| ty.len else null,
                        } else null;
                        if (count) |n| if (n > 0 and n <= 255)
                            try self.bindNumber(name, .u8, .{ .minimum = 0, .maximum = n - 1 });
                    }
                    if (loop.index_name) |name| {
                        try self.bindings.put(self.allocator, name, .usize);
                        try self.bindNumber(name, .usize, null);
                    }
                    try self.statements(loop.body);
                },
                .switch_stmt => |selection| {
                    try self.expression(selection.operand, null);
                    for (selection.prongs) |prong| {
                        if (prong.payload_name) |name| {
                            try self.bindings.put(self.allocator, name, null);
                            try self.bindNumber(name, null, null);
                        }
                        try self.statements(prong.body);
                    }
                },
                .if_stmt => |branch| {
                    try self.expression(branch.condition, null);
                    if (branch.payload_name) |name| {
                        try self.bindings.put(self.allocator, name, null);
                        try self.bindNumber(name, null, null);
                    }
                    try self.statements(branch.then_body);
                    try self.statements(branch.else_body);
                },
                .call => |v| try self.call(site, v),
                .discard => |v| try self.expression(v, null),
                .return_expr => |v| try self.expression(v, self.program.functions[self.function_index].return_type),
                .break_expr => |v| try self.expression(v.value, null),
                .inline_asm => |assembly_block| if (self.private_stack) {
                    if (self.escaped == null or !try self.boundedAssembly(assembly_block)) self.observes_image = true;
                },
                .test6502 => |v| try self.testCall(v),
                .builtin => |v| try self.builtin(site, v),
                .reu => |v| try self.reu(site, v),
                .heap_free => |free| {
                    self.pointee(site);
                    try self.block(site, .unproved_heap_free);
                    try self.expression(free.ptr.*, null);
                },
                .field_assign => |assign| try self.expression(assign.value, null),
                .reu_heap_reset, .heap_reset, .module_unload, .module_unload_dependency, .module_release_dependency, .module_release_dependency_graph, .break_stmt, .continue_stmt => {},
            }
        }
    }
    fn expression(self: *Scan, expr: ast.Expr, context: ?ast.Type) anyerror!void {
        const site = self.next();
        switch (expr) {
            .value => |v| self.observeValue(site, v),
            inline .add, .sub, .mul, .bit_and, .bit_or, .bit_xor, .shl, .shr, .eq, .ne, .lt, .lte, .gt, .gte, .bool_and, .bool_or => |binary| {
                try self.expression(binary.lhs.*, null);
                try self.expression(binary.rhs.*, null);
            },
            .bit_not, .not => |child| try self.expression(child.*, null),
            .int_from_ptr => |child| {
                if (self.image != null) self.observes_image = true;
                try self.expression(child.*, null);
            },
            .deref => |child| {
                self.pointee(site);
                try self.expression(child.*, null);
            },
            .ptr_from_int => |child| {
                if (int(child.*)) |base| {
                    const width = if (self.escaped != null and context == null) @as(u32, 65536) else pointerWidth(self.program, context);
                    try self.literals.append(self.allocator, .{ .base = base, .width = width, .evidence = site });
                } else if (self.image != null) {
                    self.observes_image = true;
                }
                try self.expression(child.*, null);
            },
            .as_cast => |cast| {
                if (self.escaped != null and cast.ty == .pointer) self.observes_image = true;
                try self.expression(cast.expr.*, cast.ty);
            },
            .address_of => |address| {
                try self.address_names.append(self.allocator, address.name);
                if (self.escaped != null) if (address.index) |index_value| {
                    self.indexedType(address.name);
                    self.max_literal_index = @max(self.max_literal_index orelse 0, index_value);
                };
            },
            .size_of, .align_of, .offset_of, .c64_read_petscii, .c64_wait_petscii, .reu_present => {},
            .reu_compare => |v| try self.transfer(site, v.c64_addr.*, v.len.*),
            inline .reu_heap_alloc, .heap_alloc => |v| {
                if (self.escaped != null) self.observes_image = true;
                try self.expression(v.len.*, null);
            },
            .reu_view => |v| try self.expression(v.far.*, null),
            .far_view_materialize => {
                self.pointee(site);
                if (self.escaped != null) self.observes_image = true;
            },
            .far_view_materialize_range => |v| {
                self.pointee(site);
                if (self.escaped != null) self.observes_image = true;
                try self.expression(v.start.*, null);
            },
            .module_call => |v| {
                self.pointee(site);
                for (v.args) |arg| try self.expression(arg, null);
            },
            .module_load, .module_disk_load, .module_load_dependency, .module_acquire_dependency, .module_load_dependency_graph, .module_acquire_dependency_graph, .module_is_loaded => {},
            .if_expr => |v| {
                try self.expression(v.condition.*, null);
                if (v.payload_name) |name| {
                    try self.bindings.put(self.allocator, name, null);
                    try self.bindNumber(name, null, null);
                }
                try self.expression(v.then_expr.*, context);
                try self.expression(v.else_expr.*, context);
            },
            .switch_expr => |v| {
                try self.expression(v.operand.*, null);
                for (v.prongs) |prong| {
                    if (prong.payload_name) |name| {
                        try self.bindings.put(self.allocator, name, null);
                        try self.bindNumber(name, null, null);
                    }
                    try self.expression(prong.value, context);
                }
            },
            .block_expr => |v| try self.statements(v.body),
            .call => |v| try self.call(site, v),
            .array_literal => |v| for (v.values) |element| try self.expression(element, null),
            inline .array_index, .array_field_index => |v| {
                self.observeIndexedRead(v.name, v.index.*);
                self.indexedType(v.name);
                try self.index(site, v.index.*);
                try self.expression(v.index.*, null);
            },
            .struct_literal => |v| {
                const name = if (v.type_name.len != 0) v.type_name else if (context) |ty| if (ty == .custom) ty.custom else "" else "";
                for (v.fields) |field| try self.expression(field.value, self.fieldContext(name, field.name));
            },
        }
    }
    fn transfer(self: *Scan, site: Evidence, address: ast.Expr, length: ast.Expr) !void {
        const base = int(address);
        const size = int(length);
        if (base == null or size == null or size.? == 0 or @as(u64, base.?) + size.? > 0x10000)
            try self.block(site, .unproved_reu_endpoint);
        if (self.image != null) {
            if (base == null or size == null or size.? == 0 or self.observesAddress(base.?, size.?)) self.observes_image = true;
        }
        try self.expression(address, .u16);
        try self.expression(length, .u16);
    }
    fn reu(self: *Scan, site: Evidence, value: ast.ReuStmt) !void {
        switch (value) {
            .copy_c64_to_reu, .copy_reu_to_c64, .swap => |v| try self.transfer(site, v.c64_addr.*, v.len.*),
            .copy_from_c64, .copy_to_c64 => |v| {
                try self.transfer(site, v.c64_addr.*, v.len.*);
                try self.expression(v.far.*, null);
            },
            .fill => |v| {
                try self.expression(v.value.*, .u8);
                try self.expression(v.len.*, .u16);
            },
        }
    }
    fn screen(self: *Scan, site: Evidence, x: ast.Value, y: ast.Value, count: u64) !void {
        const xx = valueInt(x);
        const yy = valueInt(y);
        if (xx == null or yy == null or @as(u64, 0xd800) + @as(u64, yy.?) * 40 + xx.? + count > 0x10000)
            try self.block(site, .screen_wrap);
        if (self.private_stack) {
            if (xx == null or yy == null or xx.? > 255 or yy.? > 255) {
                self.observes_image = true;
            } else {
                self.screenAddresses(@as(u16, yy.?) * 40 + xx.?, count);
            }
        }
        self.observeValue(site, x);
        self.observeValue(site, y);
    }

    fn screenAddresses(self: *Scan, offset: u16, count: u64) void {
        const screen_addr = 0x0400 + offset;
        const color_addr = @as(u32, 0xd800) + offset;
        if (color_addr > 0xffff or self.observesAddress(screen_addr, count) or
            self.observesAddress(@intCast(color_addr), count)) self.observes_image = true;
    }
    fn builtin(self: *Scan, site: Evidence, value: ast.BuiltinCall) !void {
        switch (value) {
            .puts_at => |v| try self.screen(site, v.x, v.y, v.text.len),
            .put_at => |v| {
                const y = valueInt(v.y);
                const base: u64 = switch (v.x) {
                    .value => |x| valueInt(x) orelse 0,
                    .base_plus => |x| x.base,
                };
                const max: u64 = switch (v.x) {
                    .value => |x| if (valueInt(x) == null) 255 else 0,
                    .base_plus => 255,
                };
                if (y == null or @as(u64, 0xd800) + @as(u64, y.?) * 40 + base + max + 1 > 0x10000) try self.block(site, .screen_wrap);
                if (self.private_stack) {
                    if (y == null or y.? > 255 or @as(u64, 0xd800) + @as(u64, y.?) * 40 + base > 0xffff) {
                        self.observes_image = true;
                    } else {
                        self.screenAddresses(y.? * 40 + @as(u16, @intCast(base)), max + 1);
                    }
                }
                switch (v.x) {
                    .value => |x| self.observeValue(site, x),
                    .base_plus => |x| self.observeValue(site, x.offset),
                }
                self.observeValue(site, v.y);
                try self.expression(v.ch, .u8);
            },
            .hex_at, .hex16_at => |v| {
                try self.screen(site, v.x, v.y, if (value == .hex_at) 2 else 4);
                try self.expression(v.value, null);
            },
            .console_print => |v| for (v.args) |arg| switch (arg) {
                .value => |e| try self.expression(e, null),
                .string => {},
            },
            .console_puts, .string_clear, .kernal_puts, .kernal_set_name => |v| self.observeValue(site, v),
            .string_append => |v| self.observeValue(site, v.target),
            .sleep_ticks, .sleep_frames => |v| try self.expression(v.ticks, .u16),
            .screen_clear, .console_clear => {},
        }
    }
    fn testCall(self: *Scan, value: ast.Test6502Call) !void {
        switch (value) {
            inline .expect_null, .expect_some_u8, .expect_some_u16, .expect_some_bool, .expect_some_ptr, .expect_equal_u8, .expect_equal_i8, .expect_equal_bool, .expect_equal_u16 => |v| try self.expression(v.actual, null),
            .expect_string => |v| self.observeValue(self.next(), v.actual),
            .expect_mem_u8, .expect_mem_u16 => |v| {
                if (self.observesAddress(v.addr, if (value == .expect_mem_u8) 1 else 2)) self.observes_image = true;
            },
            .prime_regs, .snapshot, .expect_a, .expect_x, .expect_y, .expect_sp, .expect_p, .expect_stack_u8 => {
                if (self.private_stack) self.observes_image = true;
            },
            .mark, .hit, .expect_hit_count, .pass, .fail => {},
        }
    }
};

fn recordPathMatches(program: ast.Program, root: []const u8, path: []const u8, target: []const u8) bool {
    const decl = program.findStruct(root) orelse return false;
    for (decl.fields) |field| {
        if (std.mem.eql(u8, field.name, path)) return field.ty == .custom and std.mem.eql(u8, field.ty.custom, target);
        if (field.ty == .custom and path.len > field.name.len + 1 and
            std.mem.startsWith(u8, path, field.name) and path[field.name.len] == '_' and
            recordPathMatches(program, field.ty.custom, path[field.name.len + 1 ..], target)) return true;
    }
    return false;
}

test "bounded leaf observer encloses independent literal origins with pure call results" {
    const a = std.testing.allocator;
    const parsed = try @import("../../parser.zig").parseSource(a, "fn base(i:u8)u16{return switch(i){0=>214,else=>542};}" ++
        "fn offset(b:u16,p:u8)u16{var n=b;if(p>=3){n=n+40;}if(p>=6){n=n+40;}return n+2;}" ++
        "fn draw(p:[*]volatile u8,i:u8)void{const b=base(i);const off=offset(b,i);p[off]=1;}" ++
        "export fn main()void{const p:[*]volatile u8=@ptrFromInt(0x0400);draw(p,0);}");
    defer parsed.deinit(a);
    try std.testing.expect(try observesMovableImage(a, parsed.program, .{ .start = 0x2000, .end = 0x3000 }));
    try std.testing.expect(!try observesBoundedLeafRegion(a, parsed.program, .{ .start = 0x2000, .end = 0x3000 }));
    try std.testing.expect(try observesBoundedLeafRegion(a, parsed.program, .{ .start = 0x0600, .end = 0x0700 }));
}

test "bounded leaf observer keeps full word access, mutable ranges, escapes and unknown assembly" {
    const a = std.testing.allocator;
    const observer = ImageRange{ .start = 0x2000, .end = 0x3000 };
    for ([_][]const u8{
        "export fn main()void{const p:[*]u16=@ptrFromInt(0x1fff);p[0]=1;}",
        "export fn main()void{const p:[*]u8=@ptrFromInt(0x0400);var i:u16=0;p[i]=1;}",
        "fn modify(p:*u16)void{p.* = 0x2000;}export fn main()void{const p:[*]u8=@ptrFromInt(0);var i:u16=0;modify(&i);p[i]=1;}",
        "export fn main()void{asm {\nlda $2000\n}\n}",
        "export fn main()void{asm {\nsta $0001\n}\n}",
        "export fn main()void{asm {\nsta $d030\n}\n}",
        "export fn main()void{asm {\njmp $2000\n}\n}",
        "export fn main()void{const p:*u8=@ptrFromInt(0xff);p.* = 1;}",
        "export fn main()void{const p:*u16=@ptrFromInt(0x0314);p.* = 0x9000;}",
        "export fn main(p:[*]u8)void{p[0]=1;}",
    }) |source| {
        const parsed = try @import("../../parser.zig").parseSource(a, source);
        defer parsed.deinit(a);
        try std.testing.expect(try observesBoundedLeafRegion(a, parsed.program, observer));
    }
    const parsed = try @import("../../parser.zig").parseSource(a, "fn badge(color:u8)void{asm {\nlda @color\n sta $d020\n sta $d847\n}\n}export fn main()void{badge(2);}");
    defer parsed.deinit(a);
    try std.testing.expect(!try observesBoundedLeafRegion(a, parsed.program, observer));
}
