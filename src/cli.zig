const std = @import("std");
const diag = @import("diag.zig");
const source = @import("source.zig");
const tooling = @import("tooling.zig");
const prg = @import("prg.zig");
const tass64 = @import("codegen/tass64.zig");
const vice_plan = @import("vice/plan.zig");
const parser = @import("parser.zig");
const ast = @import("ast.zig");

pub fn run(allocator: std.mem.Allocator, io: std.Io, env_map: *const std.process.Environ.Map, args: []const []const u8, stdout: anytype, stderr: anytype) !void {
    if (args.len <= 1 or std.mem.eql(u8, args[1], "--help") or std.mem.eql(u8, args[1], "-h")) {
        try printHelp(stdout);
        return;
    }

    const command = args[1];
    if (std.mem.eql(u8, command, "asm")) {
        try commandAsm(allocator, args[2..], stdout, stderr);
    } else if (std.mem.eql(u8, command, "compile")) {
        try commandCompile(allocator, io, env_map, args[2..], stdout, stderr);
    } else if (std.mem.eql(u8, command, "test")) {
        try stdout.print("zag64c test is planned after M0; use `zig build test` for host tests.\n", .{});
    } else if (std.mem.eql(u8, command, "run-vice")) {
        try commandRunVicePlan(allocator, args[2..], stdout);
    } else if (std.mem.eql(u8, command, "size")) {
        try stdout.print("zag64c size is planned with size budgets in M5.\n", .{});
    } else if (std.mem.eql(u8, command, "explain")) {
        try commandExplain(args[2..], stdout);
    } else if (std.mem.eql(u8, command, "tools")) {
        try commandTools(allocator, io, env_map, stdout);
    } else {
        try stderr.print("unknown command: {s}\n\n", .{command});
        try printHelp(stderr);
        return error.UnknownCommand;
    }
}

fn printHelp(writer: anytype) !void {
    try writer.writeAll(
        \\zag64c - Zag64 microcompiler
        \\
        \\Usage:
        \\  zag64c compile input.zag64 -o out.prg
        \\  zag64c compile input.z64 -o out.prg
        \\  zag64c asm input.zag64 -o out.asm
        \\  zag64c test tests/fixtures/foo.zag64
        \\  zag64c run-vice input.zag64
        \\  zag64c size input.zag64
        \\  zag64c explain feature-name
        \\  zag64c tools
        \\
        \\Environment:
        \\  ZAG64C_ZIG=/path/to/zig
        \\  ZAG64C_64TASS=/path/to/64tass
        \\  ZAG64C_VICE_X64SC=/path/to/x64sc
        \\
    );
}

fn commandAsm(allocator: std.mem.Allocator, args: []const []const u8, stdout: anytype, stderr: anytype) !void {
    const parsed = try parseInputOutput(args, "build/out.asm");
    const src = try source.load(allocator, parsed.input);
    defer src.deinit(allocator);
    var dependency_sidecars = try loadDependencySidecarsFromArgs(allocator, args);
    defer dependency_sidecars.deinit(allocator);

    const asm_text = try lowerSourceToAsmWithOptions(allocator, src.path, src.bytes, stderr, .{ .dependency_modules = dependency_sidecars.modules });
    defer allocator.free(asm_text);
    try writeFile(parsed.output, asm_text);
    try stdout.print("wrote {s}\n", .{parsed.output});
}

const LoadedProgram = struct {
    allocator: std.mem.Allocator,
    loaded_imports: std.ArrayList(source.SourceFile),
    parsed_sources: std.ArrayList(parser.ParseResult),
    program: ast.Program,

    fn deinit(self: *LoadedProgram) void {
        self.program.deinit(self.allocator);
        for (self.parsed_sources.items) |parsed| parsed.deinit(self.allocator);
        self.parsed_sources.deinit(self.allocator);
        for (self.loaded_imports.items) |src| src.deinit(self.allocator);
        self.loaded_imports.deinit(self.allocator);
    }
};

fn lowerSourceToAsm(allocator: std.mem.Allocator, path: []const u8, bytes: []const u8, stderr: anytype) ![]u8 {
    return lowerSourceToAsmWithOptions(allocator, path, bytes, stderr, .{});
}

fn lowerSourceToAsmWithOptions(allocator: std.mem.Allocator, path: []const u8, bytes: []const u8, stderr: anytype, options: tass64.EmitOptions) ![]u8 {
    var loaded = try loadProgram(allocator, path, bytes, stderr);
    defer loaded.deinit();

    try validateProgramMetadata(allocator, loaded.program, path, stderr);
    return tass64.emitProgramWithOptions(allocator, loaded.program, options) catch |err| {
        try renderLowerError(path, err, stderr);
        return err;
    };
}

fn loadProgram(allocator: std.mem.Allocator, path: []const u8, bytes: []const u8, stderr: anytype) !LoadedProgram {
    var loaded_imports: std.ArrayList(source.SourceFile) = .empty;
    errdefer {
        for (loaded_imports.items) |src| src.deinit(allocator);
        loaded_imports.deinit(allocator);
    }
    var parsed_sources: std.ArrayList(parser.ParseResult) = .empty;
    errdefer {
        for (parsed_sources.items) |parsed| parsed.deinit(allocator);
        parsed_sources.deinit(allocator);
    }

    const imports = try collectLocalImports(allocator, path, bytes);
    defer {
        for (imports) |item| allocator.free(item.path);
        allocator.free(imports);
    }

    var functions: std.ArrayList(ast.Function) = .empty;
    var module_bindings: std.ArrayList(ast.ModuleBinding) = .empty;
    var string_constants: std.ArrayList(ast.StringConstant) = .empty;
    var array_constants: std.ArrayList(ast.ArrayConstant) = .empty;
    var type_decls: std.ArrayList(ast.TypeDecl) = .empty;
    errdefer {
        for (module_bindings.items) |binding| binding.deinit(allocator);
        module_bindings.deinit(allocator);
        for (string_constants.items) |constant| constant.deinit(allocator);
        string_constants.deinit(allocator);
        for (array_constants.items) |constant| constant.deinit(allocator);
        array_constants.deinit(allocator);
        for (type_decls.items) |decl| decl.deinit(allocator);
        type_decls.deinit(allocator);
        for (functions.items) |function| function.deinit(allocator);
        functions.deinit(allocator);
    }

    for (imports) |item| {
        const imported = try source.load(allocator, item.path);
        try loaded_imports.append(allocator, imported);
        var parsed_import = parser.parseSourceWithPrefix(allocator, imported.bytes, item.alias) catch |err| {
            try renderParseError(imported.path, err, stderr);
            return err;
        };
        try moveTypeDecls(allocator, &type_decls, &parsed_import);
        try moveStringConstants(allocator, &string_constants, &parsed_import);
        try moveArrayConstants(allocator, &array_constants, &parsed_import);
        try moveFunctions(allocator, &functions, &parsed_import);
        try parsed_sources.append(allocator, parsed_import);
    }

    var parsed_main = parser.parseSource(allocator, bytes) catch |err| {
        try renderParseError(path, err, stderr);
        return err;
    };
    try moveTypeDecls(allocator, &type_decls, &parsed_main);
    try moveStringConstants(allocator, &string_constants, &parsed_main);
    try moveArrayConstants(allocator, &array_constants, &parsed_main);
    try moveFunctions(allocator, &functions, &parsed_main);
    const zag64_options = parsed_main.program.zag64_options;
    parsed_main.program.zag64_options = .{};
    const zag64_module = parsed_main.program.zag64_module;
    parsed_main.program.zag64_module = null;
    for (parsed_main.program.module_bindings) |binding| {
        try module_bindings.append(allocator, binding);
    }
    allocator.free(parsed_main.program.module_bindings);
    parsed_main.program.module_bindings = &.{};
    try parsed_sources.append(allocator, parsed_main);

    const program = ast.Program{
        .zag64_options = zag64_options,
        .zag64_module = zag64_module,
        .module_bindings = try module_bindings.toOwnedSlice(allocator),
        .type_decls = try type_decls.toOwnedSlice(allocator),
        .string_constants = try string_constants.toOwnedSlice(allocator),
        .array_constants = try array_constants.toOwnedSlice(allocator),
        .functions = try functions.toOwnedSlice(allocator),
    };
    errdefer program.deinit(allocator);

    return .{
        .allocator = allocator,
        .loaded_imports = loaded_imports,
        .parsed_sources = parsed_sources,
        .program = program,
    };
}

fn validateProgramMetadata(allocator: std.mem.Allocator, program: ast.Program, path: []const u8, stderr: anytype) !void {
    validateZag64Options(allocator, program) catch |err| {
        try renderLowerError(path, err, stderr);
        return err;
    };
    validateZag64Module(allocator, program) catch |err| {
        try renderLowerError(path, err, stderr);
        return err;
    };
}

fn validateZag64Options(allocator: std.mem.Allocator, program: ast.Program) !void {
    if (!program.zag64_options.declared) return;
    try validateHeapOptions(program);
    try validateReuOptions(program);
    try validateModuleLoaderOptions(program);
    for (program.zag64_options.abi.functions) |policy| {
        if (program.findFunction(policy.name) == null) return error.UnknownZag64OptionsFunction;
    }
    var needs_stack = false;
    for (program.functions) |function| {
        switch (tass64.effectiveFramePolicy(program, function.name)) {
            .static => {},
            .auto => return error.UnsupportedZag64StackAbi,
            .stack => needs_stack = true,
        }
    }
    if (!needs_stack) return;
    if (program.zag64_options.stack == null) return error.MissingZag64StackRegion;

    const layouts = try tass64.planStackFrames(allocator, program);
    defer {
        for (layouts) |layout| layout.deinit(allocator);
        if (layouts.len != 0) allocator.free(layouts);
    }
    for (layouts) |layout| {
        if (layout.byte_size > 255) return error.UnsupportedStackFrameTooLarge;
    }
    for (program.functions) |function| {
        if (tass64.effectiveFramePolicy(program, function.name) == .stack) {
            if (function.exported and !std.mem.eql(u8, function.name, "main")) return error.UnsupportedStackFrameBridge;
            try validateLeafStackFunction(program, function);
        } else {
            try validateStaticToStackBridgeCalls(program, function);
        }
    }
}

fn validateZag64Module(allocator: std.mem.Allocator, program: ast.Program) !void {
    const module = program.zag64_module orelse return;
    var visited = std.StringHashMap(void).init(allocator);
    defer visited.deinit();
    for (module.deps) |dep| {
        if (!isValidModuleId(dep)) return error.InvalidZag64ModuleId;
    }
    if (program.zag64_options.modules) |modules| {
        if (modules.dependency_graph) |graph| try validateZag64ModuleDependencyGraph(module, graph);
        if (modules.registry) |registry| try validateZag64ModuleRegistry(module, registry, modules.dependency_graph);
    }
    for (module.exports) |export_decl| {
        if (!isValidModuleId(export_decl.name)) return error.InvalidZag64ModuleId;
        const function = program.findFunction(export_decl.function_name) orelse return error.UnknownZag64ModuleExport;
        if (tass64.effectiveFramePolicy(program, function.name) != .stack) return error.UnsupportedZag64ModuleExport;
        for (function.params) |param| {
            if (!isModuleExportType(program, param.ty)) return error.UnsupportedZag64ModuleExport;
        }
        if (!isModuleExportType(program, function.return_type)) return error.UnsupportedZag64ModuleExport;
        try validateZag64ModuleReachableFunction(program, function, &visited);
    }
}

fn validateZag64ModuleRegistry(module: ast.Zag64Module, registry: ast.ModuleRegistryOptions, graph: ?ast.ModuleDependencyGraphOptions) !void {
    const required: usize = 1 + moduleGraphNodeCount(module, graph);
    if (registry.capacity < required) return error.InvalidZag64ModuleRegistry;
    for (module.deps) |dep| {
        if (std.mem.eql(u8, dep, module.id)) return error.InvalidZag64ModuleRegistry;
    }
}

fn validateZag64ModuleDependencyGraph(module: ast.Zag64Module, graph: ast.ModuleDependencyGraphOptions) !void {
    for (module.deps) |dep| {
        if (std.mem.eql(u8, dep, module.id)) return error.InvalidZag64ModuleRegistry;
        _ = findModuleGraphNode(graph, dep) orelse return error.InvalidZag64ModuleRegistry;
    }
    for (graph.nodes, 0..) |node, index| {
        if (!isValidModuleId(node.id)) return error.InvalidZag64ModuleRegistry;
        if (std.mem.eql(u8, node.id, module.id)) return error.InvalidZag64ModuleRegistry;
        for (graph.nodes[0..index]) |previous| {
            if (std.mem.eql(u8, previous.id, node.id)) return error.InvalidZag64ModuleRegistry;
        }
        for (node.deps) |dep| {
            if (!isValidModuleId(dep)) return error.InvalidZag64ModuleRegistry;
            if (std.mem.eql(u8, dep, node.id)) return error.InvalidZag64ModuleRegistry;
            _ = findModuleGraphNode(graph, dep) orelse return error.InvalidZag64ModuleRegistry;
        }
    }
    const states = try std.heap.page_allocator.alloc(u8, graph.nodes.len);
    defer std.heap.page_allocator.free(states);
    @memset(states, 0);
    for (graph.nodes, 0..) |_, index| try validateModuleGraphAcyclic(graph, index, states);
}

fn validateModuleGraphAcyclic(graph: ast.ModuleDependencyGraphOptions, index: usize, states: []u8) !void {
    if (states[index] == 1) return error.InvalidZag64ModuleRegistry;
    if (states[index] == 2) return;
    states[index] = 1;
    for (graph.nodes[index].deps) |dep| {
        const dep_index = findModuleGraphNodeIndex(graph, dep) orelse return error.InvalidZag64ModuleRegistry;
        try validateModuleGraphAcyclic(graph, dep_index, states);
    }
    states[index] = 2;
}

fn validateZag64ModuleReachableFunction(program: ast.Program, function: ast.Function, visited: *std.StringHashMap(void)) anyerror!void {
    if (visited.contains(function.name)) return;
    try visited.put(function.name, {});
    if (tass64.effectiveFramePolicy(program, function.name) != .stack) return error.UnsupportedZag64ModuleExport;
    for (function.params) |param| {
        if (!isModuleExportType(program, param.ty)) return error.UnsupportedZag64ModuleExport;
    }
    if (!isModuleExportType(program, function.return_type)) return error.UnsupportedZag64ModuleExport;
    for (function.body) |stmt| try validateZag64ModuleStmt(program, stmt, visited);
}

fn validateZag64ModuleStmt(program: ast.Program, stmt: ast.Stmt, visited: *std.StringHashMap(void)) anyerror!void {
    switch (stmt) {
        .var_decl => |decl| try validateZag64ModuleExpr(program, decl.init, visited),
        .assign => |assign| try validateZag64ModuleExpr(program, assign.value, visited),
        inline .add_assign, .sub_assign, .mul_assign, .bit_and_assign, .bit_or_assign, .bit_xor_assign, .shl_assign, .shr_assign => |assign| try validateZag64ModuleExpr(program, assign.value, visited),
        .deref_assign => |assign| {
            try validateZag64ModuleExpr(program, assign.target, visited);
            try validateZag64ModuleExpr(program, assign.value, visited);
        },
        .array_assign, .array_add_assign, .array_sub_assign, .array_mul_assign, .array_bit_and_assign, .array_bit_or_assign, .array_bit_xor_assign, .array_shl_assign, .array_shr_assign => |assign| {
            try validateZag64ModuleExpr(program, assign.index, visited);
            try validateZag64ModuleExpr(program, assign.value, visited);
        },
        .array_field_assign => |assign| {
            try validateZag64ModuleExpr(program, assign.index, visited);
            try validateZag64ModuleExpr(program, assign.value, visited);
        },
        .while_stmt => |while_stmt| {
            try validateZag64ModuleExpr(program, while_stmt.condition, visited);
            for (while_stmt.body) |child| try validateZag64ModuleStmt(program, child, visited);
        },
        .for_stmt => |for_stmt| for (for_stmt.body) |child| try validateZag64ModuleStmt(program, child, visited),
        .switch_stmt => |switch_stmt| {
            try validateZag64ModuleExpr(program, switch_stmt.operand, visited);
            for (switch_stmt.prongs) |prong| for (prong.body) |child| try validateZag64ModuleStmt(program, child, visited);
        },
        .if_stmt => |if_stmt| {
            try validateZag64ModuleExpr(program, if_stmt.condition, visited);
            for (if_stmt.then_body) |child| try validateZag64ModuleStmt(program, child, visited);
            for (if_stmt.else_body) |child| try validateZag64ModuleStmt(program, child, visited);
        },
        .call => |call| try validateZag64ModuleCall(program, call, visited),
        .discard, .return_expr => |expr| try validateZag64ModuleExpr(program, expr, visited),
        .break_expr => |break_expr| try validateZag64ModuleExpr(program, break_expr.value, visited),
        .break_stmt, .continue_stmt => {},
        .inline_asm, .builtin, .test6502, .reu, .reu_heap_reset, .heap_reset, .heap_free, .module_unload, .module_unload_dependency, .module_release_dependency, .module_release_dependency_graph, .field_assign, .string_var, .string_assign, .struct_var => return error.UnsupportedZag64ModuleExport,
    }
}

fn validateZag64ModuleExpr(program: ast.Program, expr: ast.Expr, visited: *std.StringHashMap(void)) anyerror!void {
    switch (expr) {
        .value, .size_of, .align_of, .offset_of => {},
        .address_of => |address| try validateZag64ModuleAddressOf(program, address),
        inline .add, .sub, .mul, .bit_and, .bit_or, .bit_xor, .shl, .shr, .eq, .ne, .lt, .lte, .gt, .gte, .bool_and, .bool_or => |binary| {
            try validateZag64ModuleExpr(program, binary.lhs.*, visited);
            try validateZag64ModuleExpr(program, binary.rhs.*, visited);
        },
        .bit_not, .not, .deref, .ptr_from_int, .int_from_ptr => |child| try validateZag64ModuleExpr(program, child.*, visited),
        .as_cast => |as_cast| try validateZag64ModuleExpr(program, as_cast.expr.*, visited),
        .if_expr => |if_expr| {
            try validateZag64ModuleExpr(program, if_expr.condition.*, visited);
            try validateZag64ModuleExpr(program, if_expr.then_expr.*, visited);
            try validateZag64ModuleExpr(program, if_expr.else_expr.*, visited);
        },
        .switch_expr => |switch_expr| {
            try validateZag64ModuleExpr(program, switch_expr.operand.*, visited);
            for (switch_expr.prongs) |prong| try validateZag64ModuleExpr(program, prong.value, visited);
        },
        .block_expr => |block_expr| for (block_expr.body) |stmt| try validateZag64ModuleStmt(program, stmt, visited),
        .call => |call| try validateZag64ModuleCall(program, call, visited),
        .array_literal, .array_index, .array_field_index, .struct_literal, .c64_read_petscii, .c64_wait_petscii, .reu_present, .reu_compare, .reu_heap_alloc, .reu_view, .far_view_materialize, .far_view_materialize_range, .module_load, .module_disk_load, .module_load_dependency, .module_acquire_dependency, .module_load_dependency_graph, .module_acquire_dependency_graph, .module_is_loaded, .module_call, .heap_alloc => return error.UnsupportedZag64ModuleExport,
    }
}

fn validateZag64ModuleAddressOf(program: ast.Program, address: ast.AddressOf) !void {
    const literal_index = address.index orelse return error.UnsupportedZag64ModuleRelocation;
    const constant = program.findArray(address.name) orelse return error.UnsupportedZag64ModuleRelocation;
    if (literal_index >= constant.ty.len) return error.UnsupportedArrayIndex;
    switch (constant.ty.elem) {
        .scalar => {},
        .custom => |name| if (program.findEnum(name) == null) return error.UnsupportedZag64ModuleRelocation,
    }
}

fn validateZag64ModuleCall(program: ast.Program, call: ast.CallExpr, visited: *std.StringHashMap(void)) anyerror!void {
    const target = findFunctionForCall(program, call.target) orelse return error.UnsupportedZag64ModuleExport;
    if (target.params.len != call.args.len) return error.ArgumentCountMismatch;
    for (call.args) |arg| {
        if (tass64.exprContainsCall(arg)) return error.UnsupportedStackFrameBridgeArgument;
        try validateZag64ModuleExpr(program, arg, visited);
    }
    try validateZag64ModuleReachableFunction(program, target, visited);
}

fn isModuleExportType(program: ast.Program, ty: ast.Type) bool {
    return switch (ty) {
        .void, .bool, .u8, .i8, .u16, .i16, .usize, .pointer => true,
        .custom => |name| program.findEnum(name) != null,
        .far_bytes, .far_view, .near_view, .array, .optional => false,
    };
}

fn isValidModuleId(text: []const u8) bool {
    if (text.len == 0) return false;
    if (text[0] < 'a' or text[0] > 'z') return false;
    for (text[1..]) |ch| {
        if (ch >= 'a' and ch <= 'z') continue;
        if (ch >= '0' and ch <= '9') continue;
        if (ch == '_' or ch == '-') continue;
        return false;
    }
    return true;
}

fn validateHeapOptions(program: ast.Program) !void {
    const heaps = program.zag64_options.heaps;
    for (heaps, 0..) |heap, index| {
        try validateHeapRegion(heap.addr, heap.size);
        try validateHeapBlock(heap);
        const heap_end = @as(u32, heap.addr) + @as(u32, heap.size);
        if (program.zag64_options.stack) |stack| {
            const stack_end = @as(u32, stack.base) + @as(u32, stack.size);
            if (rangesOverlap(heap.addr, heap_end, stack.base, stack_end)) return error.InvalidZag64HeapRegion;
        }
        for (heaps[index + 1 ..]) |other| {
            const other_end = @as(u32, other.addr) + @as(u32, other.size);
            if (rangesOverlap(heap.addr, heap_end, other.addr, other_end)) return error.InvalidZag64HeapRegion;
        }
    }
}

fn validateHeapBlock(heap: ast.HeapOptions) !void {
    switch (heap.kind) {
        .arena => if (heap.block != null) return error.InvalidZag64HeapBlock,
        .fixed => {
            const block = heap.block orelse return error.InvalidZag64HeapBlock;
            if (block < 2) return error.InvalidZag64HeapBlock;
            if (block > heap.size) return error.InvalidZag64HeapBlock;
            if (@mod(heap.size, block) != 0) return error.InvalidZag64HeapBlock;
        },
    }
}

fn validateHeapRegion(addr: u16, size: u16) !void {
    if (size == 0) return error.InvalidZag64HeapRegion;
    const end = @as(u32, addr) + @as(u32, size);
    if (end > 0xffff) return error.InvalidZag64HeapRegion;
    if (rangesOverlap(addr, end, 0x0000, 0x0800)) return error.InvalidZag64HeapRegion;
    if (rangesOverlap(addr, end, 0xd000, 0xe000)) return error.InvalidZag64HeapRegion;
}

fn rangesOverlap(a_start: u16, a_end: u32, b_start: u16, b_end: u32) bool {
    return @as(u32, a_start) < b_end and @as(u32, b_start) < a_end;
}

fn validateReuOptions(program: ast.Program) !void {
    const heaps = program.zag64_options.reu.heaps;
    for (heaps, 0..) |heap, index| {
        try validateReuHeapRegion(heap.addr, heap.size);
        if (heap.kind != .arena) return error.UnsupportedZag64Options;
        const heap_end = @as(u64, heap.addr) + @as(u64, heap.size);
        for (heaps[index + 1 ..]) |other| {
            const other_end = @as(u64, other.addr) + @as(u64, other.size);
            if (rangesOverlap64(heap.addr, heap_end, other.addr, other_end)) return error.InvalidZag64ReuHeapRegion;
        }
    }
}

fn validateReuHeapRegion(addr: u32, size: u32) !void {
    if (size == 0) return error.InvalidZag64ReuHeapRegion;
    if (addr > 0x00ff_ffff) return error.InvalidZag64ReuHeapRegion;
    const end = @as(u64, addr) + @as(u64, size);
    if (end > 0x0100_0000) return error.InvalidZag64ReuHeapRegion;
}

fn rangesOverlap64(a_start: u32, a_end: u64, b_start: u32, b_end: u64) bool {
    return @as(u64, a_start) < b_end and @as(u64, b_start) < a_end;
}

fn validateModuleLoaderOptions(program: ast.Program) !void {
    const modules = program.zag64_options.modules orelse return;
    try validateModuleLoadWindow(program, modules.load_window);
    try validateModuleReuCache(program, modules.reu_cache);
    if (modules.disk_staging) |staging| try validateModuleDiskStaging(program, modules.load_window, staging);
    try validateModuleExtraLoadWindows(program, modules);
    try validateModuleWindowAssignments(program, modules);
    if (modules.policy) |policy| try validateModuleLoadPolicy(program, modules, policy);
    if (modules.disk_manifest) |manifest| try validateModuleDiskManifest(program, manifest);
    if (modules.state) |state| try validateModuleState(program, modules, state);
    try validateModuleRegistryRuntimePlan(program, modules);
}

fn validateModuleExtraLoadWindows(program: ast.Program, modules: ast.ModuleLoaderOptions) !void {
    const main_end = @as(u32, modules.load_window.addr) + @as(u32, modules.load_window.size);
    for (modules.extra_load_windows, 0..) |entry, index| {
        if (!isValidModuleId(entry.name)) return error.InvalidZag64ModuleLoadWindow;
        if (std.mem.eql(u8, entry.name, "main")) return error.InvalidZag64ModuleLoadWindow;
        try validateModuleLoadWindow(program, entry.window);
        const window_end = @as(u32, entry.window.addr) + @as(u32, entry.window.size);
        switch (entry.window.bank) {
            .visible => {
                if (rangesOverlap(entry.window.addr, window_end, 0xa000, 0xc000)) return error.InvalidZag64ModuleLoadWindow;
                if (rangesOverlap(entry.window.addr, window_end, 0xe000, 0x10000)) return error.InvalidZag64ModuleLoadWindow;
            },
            .ram_under_basic => {
                if (entry.window.addr < 0xa000 or window_end > 0xc000) return error.InvalidZag64ModuleLoadWindow;
            },
            .ram_under_kernal => {
                if (entry.window.addr < 0xe000 or window_end > 0x10000) return error.InvalidZag64ModuleLoadWindow;
            },
        }
        if (rangesOverlap(entry.window.addr, window_end, modules.load_window.addr, main_end)) return error.InvalidZag64ModuleLoadWindow;
        if (modules.disk_staging) |staging| {
            const staging_end = @as(u32, staging.addr) + @as(u32, staging.size);
            if (rangesOverlap(entry.window.addr, window_end, staging.addr, staging_end)) return error.InvalidZag64ModuleLoadWindow;
        }
        for (modules.extra_load_windows[index + 1 ..]) |other| {
            if (std.mem.eql(u8, entry.name, other.name)) return error.InvalidZag64ModuleLoadWindow;
            const other_end = @as(u32, other.window.addr) + @as(u32, other.window.size);
            if (rangesOverlap(entry.window.addr, window_end, other.window.addr, other_end)) return error.InvalidZag64ModuleLoadWindow;
        }
    }
}

fn validateModuleWindowAssignments(program: ast.Program, modules: ast.ModuleLoaderOptions) !void {
    const module = program.zag64_module orelse {
        if (modules.window_assignments.len != 0) return error.UnknownZag64Module;
        return;
    };
    for (modules.window_assignments, 0..) |assignment, index| {
        if (!isValidModuleId(assignment.id)) return error.InvalidZag64ModuleLoadWindow;
        if (std.mem.eql(u8, assignment.id, module.id)) {
            if (!std.mem.eql(u8, assignment.window_name, "main")) return error.InvalidZag64ModuleLoadWindow;
        } else if (!moduleRowIdExists(module, modules.dependency_graph, assignment.id)) {
            return error.UnknownZag64Module;
        }
        if (!moduleWindowNameExists(modules, assignment.window_name)) return error.InvalidZag64ModuleLoadWindow;
        for (modules.window_assignments[0..index]) |previous| {
            if (std.mem.eql(u8, previous.id, assignment.id)) return error.InvalidZag64ModuleLoadWindow;
        }
    }
}

fn moduleRowIdExists(module: ast.Zag64Module, graph: ?ast.ModuleDependencyGraphOptions, id: []const u8) bool {
    if (findModuleDependencyOrdinal(module, id) != null) return true;
    if (graph) |resolved| return findModuleGraphNode(resolved, id) != null;
    return false;
}

fn moduleWindowNameExists(modules: ast.ModuleLoaderOptions, name: []const u8) bool {
    if (std.mem.eql(u8, name, "main")) return true;
    for (modules.extra_load_windows) |entry| {
        if (std.mem.eql(u8, entry.name, name)) return true;
    }
    return false;
}

fn validateModuleRegistryRuntimePlan(program: ast.Program, modules: ast.ModuleLoaderOptions) !void {
    const module = program.zag64_module orelse return;
    const registry = modules.registry orelse return;
    _ = modules.disk_manifest orelse return;
    const required_cache = @as(u64, registry.capacity) * @as(u64, modules.load_window.size);
    if (required_cache > modules.reu_cache.size) return error.InvalidZag64ModuleRegistry;
    const planned_end = @as(u64, modules.reu_cache.addr) + required_cache;
    if (planned_end > 0x0100_0000) return error.InvalidZag64ModuleRegistry;
    if (registry.capacity < 1 + moduleGraphNodeCount(module, modules.dependency_graph)) return error.InvalidZag64ModuleRegistry;
}

fn validateModuleState(program: ast.Program, modules: ast.ModuleLoaderOptions, state: ast.ModuleStateOptions) !void {
    const module = program.zag64_module orelse return error.InvalidZag64ModuleState;
    try validateModuleStateRanges(modules.load_window, state.current);
    for (state.deps, 0..) |dep_state, index| {
        if (findModuleDependencyOrdinal(module, dep_state.id) == null) return error.InvalidZag64ModuleState;
        for (state.deps[0..index]) |previous| {
            if (std.mem.eql(u8, previous.id, dep_state.id)) return error.InvalidZag64ModuleState;
        }
        try validateModuleStateRanges(modules.load_window, dep_state.state);
    }
    if (moduleStateAnyPersistent(state)) {
        const rows = moduleRegistryRows(program, modules);
        const required_slots: u64 = @as(u64, rows) + 1 + @as(u64, module.deps.len);
        const required_cache = required_slots * @as(u64, modules.load_window.size);
        if (required_cache > modules.reu_cache.size) return error.InvalidZag64ModuleState;
        const planned_end = @as(u64, modules.reu_cache.addr) + required_cache;
        if (planned_end > 0x0100_0000) return error.InvalidZag64ModuleState;
    }
}

fn moduleStateAnyPersistent(state: ast.ModuleStateOptions) bool {
    if (state.current.mode == .persist_in_reu) return true;
    for (state.deps) |dep_state| {
        if (dep_state.state.mode == .persist_in_reu) return true;
    }
    return false;
}

fn findModuleDependencyOrdinal(module: ast.Zag64Module, id: []const u8) ?usize {
    for (module.deps, 0..) |dep, index| {
        if (std.mem.eql(u8, dep, id)) return index;
    }
    return null;
}

fn moduleGraphNodeCount(module: ast.Zag64Module, graph: ?ast.ModuleDependencyGraphOptions) usize {
    if (graph) |resolved| return resolved.nodes.len;
    return module.deps.len;
}

fn findModuleGraphNode(graph: ast.ModuleDependencyGraphOptions, id: []const u8) ?ast.ModuleDependencyGraphNode {
    for (graph.nodes) |node| {
        if (std.mem.eql(u8, node.id, id)) return node;
    }
    return null;
}

fn findModuleGraphNodeIndex(graph: ast.ModuleDependencyGraphOptions, id: []const u8) ?usize {
    for (graph.nodes, 0..) |node, index| {
        if (std.mem.eql(u8, node.id, id)) return index;
    }
    return null;
}

fn findManifestDependency(manifest: ast.ModuleDiskManifestOptions, id: []const u8) ?ast.ModuleDiskManifestDependency {
    for (manifest.deps) |entry| {
        if (std.mem.eql(u8, entry.id, id)) return entry;
    }
    return null;
}

fn validateModuleStateRanges(load_window: ast.ModuleLoadWindowOptions, state: ast.CurrentModuleState) !void {
    for (state.ranges, 0..) |range, index| {
        if (range.size == 0) return error.InvalidZag64ModuleState;
        const end = @as(u32, range.offset) + @as(u32, range.size);
        if (end > load_window.size) return error.InvalidZag64ModuleState;
        for (state.ranges[index + 1 ..]) |other| {
            const other_end = @as(u32, other.offset) + @as(u32, other.size);
            if (rangesOverlap(range.offset, end, other.offset, other_end)) return error.InvalidZag64ModuleState;
        }
    }
}

fn moduleRegistryRows(program: ast.Program, modules: ast.ModuleLoaderOptions) u16 {
    if (modules.registry) |registry| {
        if (modules.disk_manifest != null and program.zag64_module != null) return registry.capacity;
    }
    return 1;
}

fn validateModuleDiskManifest(program: ast.Program, manifest: ast.ModuleDiskManifestOptions) !void {
    const module = program.zag64_module orelse return error.InvalidZag64ModuleDiskManifest;
    if (!isValidModuleDiskFilename(manifest.current)) return error.InvalidZag64ModuleDiskManifest;
    const graph = if (program.zag64_options.modules) |modules| modules.dependency_graph else null;
    const required_count = moduleGraphNodeCount(module, graph);
    if (manifest.deps.len != required_count) return error.InvalidZag64ModuleDiskManifest;
    for (manifest.deps) |entry| {
        if (!isValidModuleId(entry.id)) return error.InvalidZag64ModuleDiskManifest;
        if (!isValidModuleDiskFilename(entry.filename)) return error.InvalidZag64ModuleDiskManifest;
        if (graph) |resolved_graph| {
            if (findModuleGraphNode(resolved_graph, entry.id) == null) return error.InvalidZag64ModuleDiskManifest;
        } else if (findModuleDependencyOrdinal(module, entry.id) == null) return error.InvalidZag64ModuleDiskManifest;
    }
    if (graph) |resolved_graph| {
        for (resolved_graph.nodes) |node| {
            if (findManifestDependency(manifest, node.id) == null) return error.InvalidZag64ModuleDiskManifest;
        }
    } else {
        for (module.deps) |dep| {
            if (findManifestDependency(manifest, dep) == null) return error.InvalidZag64ModuleDiskManifest;
        }
    }
    for (manifest.deps, 0..) |entry, index| {
        if (std.mem.eql(u8, manifest.current, entry.filename)) return error.InvalidZag64ModuleDiskManifest;
        for (manifest.deps[index + 1 ..]) |other| {
            if (std.mem.eql(u8, entry.filename, other.filename)) return error.InvalidZag64ModuleDiskManifest;
        }
    }
}

fn isValidModuleDiskFilename(filename: []const u8) bool {
    if (filename.len == 0 or filename.len > 16) return false;
    for (filename) |ch| {
        if (ch >= 'a' and ch <= 'z') continue;
        if (ch >= 'A' and ch <= 'Z') continue;
        if (ch >= '0' and ch <= '9') continue;
        if (ch == '_' or ch == '-') continue;
        return false;
    }
    return true;
}

fn validateModuleLoadPolicy(program: ast.Program, modules: ast.ModuleLoaderOptions, policy: ast.ModulePolicyOptions) !void {
    switch (policy.current.mode) {
        .manual => {},
        .preload, .on_demand => {
            _ = policy.current.filename orelse return error.UnsupportedZag64Options;
            if (program.zag64_module == null) return error.UnknownZag64Module;
            if (program.zag64_module.?.deps.len != 0) return error.UnsupportedZag64ModuleDependencyLoad;
            if (modules.disk_staging == null) return error.MissingZag64ModuleLoader;
        },
    }
    if (policy.deps.len != 0) {
        const module = program.zag64_module orelse return error.UnknownZag64Module;
        _ = modules.registry orelse return error.MissingZag64ModuleLoader;
        _ = modules.disk_manifest orelse return error.MissingZag64ModuleLoader;
        _ = modules.disk_staging orelse return error.MissingZag64ModuleLoader;
        for (policy.deps, 0..) |dep_policy, index| {
            if (dep_policy.policy.filename != null) return error.UnsupportedZag64Options;
            switch (dep_policy.policy.mode) {
                .manual, .preload, .on_demand => {},
            }
            if (dep_policy.policy.graph) {
                if (dep_policy.policy.mode != .on_demand and dep_policy.policy.mode != .preload) return error.UnsupportedZag64Options;
                _ = modules.dependency_graph orelse return error.MissingZag64ModuleLoader;
            }
            var found = false;
            for (module.deps) |dep| {
                if (std.mem.eql(u8, dep, dep_policy.id)) {
                    found = true;
                    break;
                }
            }
            if (!found) return error.UnknownZag64Module;
            for (policy.deps[0..index]) |prev| {
                if (std.mem.eql(u8, prev.id, dep_policy.id)) return error.UnsupportedZag64Options;
            }
        }
    }
}

fn validateModuleLoadWindow(program: ast.Program, window: ast.ModuleLoadWindowOptions) !void {
    if (!isPageAligned16(window.addr) or !isPageAligned16(window.size) or window.size == 0) return error.InvalidZag64ModuleLoadWindow;
    const window_end = @as(u32, window.addr) + @as(u32, window.size);
    if (window_end > 0x10000) return error.InvalidZag64ModuleLoadWindow;
    switch (window.bank) {
        .visible => {},
        .ram_under_basic => if (window.addr < 0xa000 or window_end > 0xc000) return error.InvalidZag64ModuleLoadWindow,
        .ram_under_kernal => if (window.addr < 0xe000 or window_end > 0x10000) return error.InvalidZag64ModuleLoadWindow,
    }
    if (rangesOverlap(window.addr, window_end, 0x0000, 0x0800)) return error.InvalidZag64ModuleLoadWindow;
    if (rangesOverlap(window.addr, window_end, 0xd000, 0xe000)) return error.InvalidZag64ModuleLoadWindow;
    if (program.zag64_options.stack) |stack| {
        const stack_end = @as(u32, stack.base) + @as(u32, stack.size);
        if (rangesOverlap(window.addr, window_end, stack.base, stack_end)) return error.InvalidZag64ModuleLoadWindow;
    }
    for (program.zag64_options.heaps) |heap| {
        const heap_end = @as(u32, heap.addr) + @as(u32, heap.size);
        if (rangesOverlap(window.addr, window_end, heap.addr, heap_end)) return error.InvalidZag64ModuleLoadWindow;
    }
}

fn validateModuleDiskStaging(program: ast.Program, load_window: ast.ModuleLoadWindowOptions, staging: ast.ModuleLoadWindowOptions) !void {
    if (!isPageAligned16(staging.addr) or !isPageAligned16(staging.size) or staging.size == 0) return error.InvalidZag64ModuleLoadWindow;
    const staging_end = @as(u32, staging.addr) + @as(u32, staging.size);
    if (staging_end > 0x10000) return error.InvalidZag64ModuleLoadWindow;
    if (rangesOverlap(staging.addr, staging_end, 0x0000, 0x0800)) return error.InvalidZag64ModuleLoadWindow;
    if (rangesOverlap(staging.addr, staging_end, 0xd000, 0xe000)) return error.InvalidZag64ModuleLoadWindow;
    const load_end = @as(u32, load_window.addr) + @as(u32, load_window.size);
    if (rangesOverlap(staging.addr, staging_end, load_window.addr, load_end)) return error.InvalidZag64ModuleLoadWindow;
    if (program.zag64_options.stack) |stack| {
        const stack_end = @as(u32, stack.base) + @as(u32, stack.size);
        if (rangesOverlap(staging.addr, staging_end, stack.base, stack_end)) return error.InvalidZag64ModuleLoadWindow;
    }
    for (program.zag64_options.heaps) |heap| {
        const heap_end = @as(u32, heap.addr) + @as(u32, heap.size);
        if (rangesOverlap(staging.addr, staging_end, heap.addr, heap_end)) return error.InvalidZag64ModuleLoadWindow;
    }
}

fn validateModuleReuCache(program: ast.Program, cache: ast.ModuleReuCacheOptions) !void {
    if (!isPageAligned32(cache.addr) or !isPageAligned32(cache.size) or cache.size == 0) return error.InvalidZag64ModuleReuCache;
    if (cache.addr > 0x00ff_ffff) return error.InvalidZag64ModuleReuCache;
    const cache_end = @as(u64, cache.addr) + @as(u64, cache.size);
    if (cache_end > 0x0100_0000) return error.InvalidZag64ModuleReuCache;
    for (program.zag64_options.reu.heaps) |heap| {
        const heap_end = @as(u64, heap.addr) + @as(u64, heap.size);
        if (rangesOverlap64(cache.addr, cache_end, heap.addr, heap_end)) return error.InvalidZag64ModuleReuCache;
    }
}

fn isPageAligned16(value: u16) bool {
    return (value & 0x00ff) == 0;
}

fn isPageAligned32(value: u32) bool {
    return (value & 0x000000ff) == 0;
}

fn validateLeafStackFunction(program: ast.Program, function: ast.Function) !void {
    for (function.body) |stmt| try validateLeafStackStmt(program, stmt);
}

fn validateStaticToStackBridgeCalls(program: ast.Program, function: ast.Function) !void {
    for (function.body) |stmt| try validateStaticToStackBridgeStmt(program, stmt);
}

fn validateStaticToStackBridgeStmt(program: ast.Program, stmt: ast.Stmt) anyerror!void {
    switch (stmt) {
        .var_decl => |decl| try validateStaticToStackBridgeExpr(program, decl.init),
        inline .assign, .add_assign, .sub_assign, .mul_assign, .bit_and_assign, .bit_or_assign, .bit_xor_assign, .shl_assign, .shr_assign => |assign| try validateStaticToStackBridgeExpr(program, assign.value),
        .deref_assign => |assign| {
            try validateStaticToStackBridgeExpr(program, assign.target);
            try validateStaticToStackBridgeExpr(program, assign.value);
        },
        .array_assign, .array_add_assign, .array_sub_assign, .array_mul_assign, .array_bit_and_assign, .array_bit_or_assign, .array_bit_xor_assign, .array_shl_assign, .array_shr_assign => |assign| {
            try validateStaticToStackBridgeExpr(program, assign.index);
            try validateStaticToStackBridgeExpr(program, assign.value);
        },
        .array_field_assign => |assign| {
            try validateStaticToStackBridgeExpr(program, assign.index);
            try validateStaticToStackBridgeExpr(program, assign.value);
        },
        .while_stmt => |while_stmt| {
            try validateStaticToStackBridgeExpr(program, while_stmt.condition);
            for (while_stmt.body) |child| try validateStaticToStackBridgeStmt(program, child);
        },
        .for_stmt => |for_stmt| for (for_stmt.body) |child| try validateStaticToStackBridgeStmt(program, child),
        .switch_stmt => |switch_stmt| {
            try validateStaticToStackBridgeExpr(program, switch_stmt.operand);
            for (switch_stmt.prongs) |prong| for (prong.body) |child| try validateStaticToStackBridgeStmt(program, child);
        },
        .if_stmt => |if_stmt| {
            try validateStaticToStackBridgeExpr(program, if_stmt.condition);
            for (if_stmt.then_body) |child| try validateStaticToStackBridgeStmt(program, child);
            for (if_stmt.else_body) |child| try validateStaticToStackBridgeStmt(program, child);
        },
        .call => |call| try validateStaticToStackBridgeCall(program, call),
        .discard, .return_expr => |expr| try validateStaticToStackBridgeExpr(program, expr),
        .break_expr => |break_expr| try validateStaticToStackBridgeExpr(program, break_expr.value),
        .test6502 => |call| try validateStaticToStackBridgeTest6502(program, call),
        .builtin => |builtin| try validateStaticToStackBridgeBuiltin(program, builtin),
        .reu => |call| try validateStaticToStackBridgeReu(program, call),
        .reu_heap_reset => {},
        .heap_reset => {},
        .module_unload, .module_unload_dependency, .module_release_dependency, .module_release_dependency_graph => {},
        .heap_free => |free| try validateStaticToStackBridgeExpr(program, free.ptr.*),
        .field_assign => |field| try validateStaticToStackBridgeExpr(program, field.value),
        .string_assign => |assign| try validateStaticToStackBridgeStringExpr(program, assign.expr),
        .string_var, .struct_var, .break_stmt, .continue_stmt, .inline_asm => {},
    }
}

fn validateStaticToStackBridgeExpr(program: ast.Program, expr: ast.Expr) anyerror!void {
    switch (expr) {
        .value, .size_of, .align_of, .offset_of => {},
        inline .add, .sub, .mul, .bit_and, .bit_or, .bit_xor, .shl, .shr, .eq, .ne, .lt, .lte, .gt, .gte, .bool_and, .bool_or => |binary| {
            try validateStaticToStackBridgeExpr(program, binary.lhs.*);
            try validateStaticToStackBridgeExpr(program, binary.rhs.*);
        },
        .bit_not, .not, .deref, .ptr_from_int, .int_from_ptr => |child| try validateStaticToStackBridgeExpr(program, child.*),
        .as_cast => |as_cast| try validateStaticToStackBridgeExpr(program, as_cast.expr.*),
        .if_expr => |if_expr| {
            try validateStaticToStackBridgeExpr(program, if_expr.condition.*);
            try validateStaticToStackBridgeExpr(program, if_expr.then_expr.*);
            try validateStaticToStackBridgeExpr(program, if_expr.else_expr.*);
        },
        .switch_expr => |switch_expr| {
            try validateStaticToStackBridgeExpr(program, switch_expr.operand.*);
            for (switch_expr.prongs) |prong| try validateStaticToStackBridgeExpr(program, prong.value);
        },
        .block_expr => |block_expr| for (block_expr.body) |stmt| try validateStaticToStackBridgeStmt(program, stmt),
        .call => |call| try validateStaticToStackBridgeCall(program, call),
        .reu_compare => |transfer| try validateStaticToStackBridgeReuTransfer(program, transfer),
        .reu_heap_alloc => |alloc| try validateStaticToStackBridgeExpr(program, alloc.len.*),
        .reu_view => |view| try validateStaticToStackBridgeExpr(program, view.far.*),
        .far_view_materialize => {},
        .far_view_materialize_range => |range| try validateStaticToStackBridgeExpr(program, range.start.*),
        .module_load, .module_disk_load, .module_load_dependency, .module_acquire_dependency, .module_load_dependency_graph, .module_acquire_dependency_graph, .module_is_loaded => {},
        .module_call => |call| for (call.args) |arg| try validateStaticToStackBridgeExpr(program, arg),
        .heap_alloc => |alloc| try validateStaticToStackBridgeExpr(program, alloc.len.*),
        .array_literal => |array| for (array.values) |value| try validateStaticToStackBridgeExpr(program, value),
        .array_index => |index| try validateStaticToStackBridgeExpr(program, index.index.*),
        .array_field_index => |index| try validateStaticToStackBridgeExpr(program, index.index.*),
        .struct_literal => |literal| for (literal.fields) |field| try validateStaticToStackBridgeExpr(program, field.value),
        .c64_read_petscii, .c64_wait_petscii, .reu_present, .address_of => {},
    }
}

fn validateStaticToStackBridgeCall(program: ast.Program, call: ast.CallExpr) !void {
    const target = findFunctionForCall(program, call.target) orelse return;
    if (tass64.effectiveFramePolicy(program, target.name) != .stack) {
        for (call.args) |arg| try validateStaticToStackBridgeExpr(program, arg);
        return;
    }
    for (call.args) |arg| {
        if (tass64.exprContainsCall(arg)) return error.UnsupportedStackFrameBridgeArgument;
        try validateStaticToStackBridgeExpr(program, arg);
    }
}

fn validateStaticToStackBridgeTest6502(program: ast.Program, call: ast.Test6502Call) !void {
    switch (call) {
        .expect_null => |expect| try validateStaticToStackBridgeExpr(program, expect.actual),
        .expect_some_u8, .expect_some_u16, .expect_some_bool, .expect_some_ptr, .expect_equal_u8, .expect_equal_i8, .expect_equal_bool, .expect_equal_u16 => |expect| try validateStaticToStackBridgeExpr(program, expect.actual),
        else => {},
    }
}

fn validateStaticToStackBridgeBuiltin(program: ast.Program, builtin: ast.BuiltinCall) !void {
    switch (builtin) {
        .put_at => |put| try validateStaticToStackBridgeExpr(program, put.ch),
        .hex_at, .hex16_at => |hex| try validateStaticToStackBridgeExpr(program, hex.value),
        .console_print => |print| for (print.args) |arg| if (arg == .value) try validateStaticToStackBridgeExpr(program, arg.value),
        .string_append => |append| try validateStaticToStackBridgeStringExpr(program, append.expr),
        .sleep_ticks, .sleep_frames => |sleep| try validateStaticToStackBridgeExpr(program, sleep.ticks),
        else => {},
    }
}

fn validateStaticToStackBridgeReu(program: ast.Program, call: ast.ReuStmt) !void {
    switch (call) {
        .copy_c64_to_reu, .copy_reu_to_c64, .swap => |transfer| try validateStaticToStackBridgeReuTransfer(program, transfer),
        .fill => |fill| {
            try validateStaticToStackBridgeExpr(program, fill.value.*);
            try validateStaticToStackBridgeExpr(program, fill.len.*);
        },
        .copy_from_c64, .copy_to_c64 => |copy| {
            try validateStaticToStackBridgeExpr(program, copy.far.*);
            try validateStaticToStackBridgeExpr(program, copy.c64_addr.*);
            try validateStaticToStackBridgeExpr(program, copy.len.*);
        },
    }
}

fn validateStaticToStackBridgeReuTransfer(program: ast.Program, transfer: ast.ReuTransfer) !void {
    try validateStaticToStackBridgeExpr(program, transfer.c64_addr.*);
    try validateStaticToStackBridgeExpr(program, transfer.len.*);
}

fn validateStaticToStackBridgeStringExpr(program: ast.Program, expr: ast.StringExpr) !void {
    _ = program;
    _ = expr;
}

fn validateLeafStackStmt(program: ast.Program, stmt: ast.Stmt) anyerror!void {
    switch (stmt) {
        .var_decl => |decl| try validateLeafStackExpr(program, decl.init),
        .assign => |assign| try validateLeafStackExpr(program, assign.value),
        inline .add_assign, .sub_assign, .mul_assign, .bit_and_assign, .bit_or_assign, .bit_xor_assign, .shl_assign, .shr_assign => |assign| try validateLeafStackExpr(program, assign.value),
        .while_stmt => |while_stmt| {
            try validateLeafStackExpr(program, while_stmt.condition);
            for (while_stmt.body) |child| try validateLeafStackStmt(program, child);
        },
        .for_stmt => |for_stmt| {
            switch (for_stmt.source) {
                .range => {},
                .array, .array_indexed => return error.UnsupportedStackFrameAggregate,
            }
            for (for_stmt.body) |child| try validateLeafStackStmt(program, child);
        },
        .switch_stmt => |switch_stmt| {
            try validateLeafStackExpr(program, switch_stmt.operand);
            for (switch_stmt.prongs) |prong| {
                for (prong.body) |child| try validateLeafStackStmt(program, child);
            }
        },
        .if_stmt => |if_stmt| {
            try validateLeafStackExpr(program, if_stmt.condition);
            for (if_stmt.then_body) |child| try validateLeafStackStmt(program, child);
            for (if_stmt.else_body) |child| try validateLeafStackStmt(program, child);
        },
        .discard, .return_expr => |expr| try validateLeafStackExpr(program, expr),
        .field_assign => |field| try validateLeafStackExpr(program, field.value),
        .test6502 => |call| try validateLeafStackTest6502(program, call),
        .call => |call| try validateStackToStaticBridgeCall(program, call),
        .builtin, .reu, .reu_heap_reset, .heap_reset, .heap_free, .module_unload, .module_unload_dependency, .module_release_dependency, .module_release_dependency_graph => return error.UnsupportedStackFrameRuntimeCall,
        .string_var, .string_assign => return error.UnsupportedStackFrameString,
        .struct_var, .array_assign, .array_add_assign, .array_sub_assign, .array_mul_assign, .array_bit_and_assign, .array_bit_or_assign, .array_bit_xor_assign, .array_shl_assign, .array_shr_assign, .array_field_assign => return error.UnsupportedStackFrameAggregate,
        .deref_assign, .break_expr, .inline_asm => return error.UnsupportedStackFrameType,
        .break_stmt, .continue_stmt => {},
    }
}

fn validateLeafStackExpr(program: ast.Program, expr: ast.Expr) anyerror!void {
    switch (expr) {
        .value, .size_of, .align_of, .offset_of => {},
        inline .add, .sub, .mul, .bit_and, .bit_or, .bit_xor, .shl, .shr, .eq, .ne, .lt, .lte, .gt, .gte, .bool_and, .bool_or => |binary| {
            try validateLeafStackExpr(program, binary.lhs.*);
            try validateLeafStackExpr(program, binary.rhs.*);
        },
        .bit_not, .not, .deref, .ptr_from_int, .int_from_ptr => |child| try validateLeafStackExpr(program, child.*),
        .as_cast => |as_cast| try validateLeafStackExpr(program, as_cast.expr.*),
        .if_expr => |if_expr| {
            try validateLeafStackExpr(program, if_expr.condition.*);
            try validateLeafStackExpr(program, if_expr.then_expr.*);
            try validateLeafStackExpr(program, if_expr.else_expr.*);
        },
        .switch_expr => |switch_expr| {
            try validateLeafStackExpr(program, switch_expr.operand.*);
            for (switch_expr.prongs) |prong| try validateLeafStackExpr(program, prong.value);
        },
        .block_expr => |block_expr| {
            for (block_expr.body) |stmt| try validateLeafStackStmt(program, stmt);
        },
        .call => |call| try validateStackToStaticBridgeCall(program, call),
        .c64_read_petscii, .c64_wait_petscii, .reu_present, .reu_compare, .reu_heap_alloc, .reu_view, .far_view_materialize, .far_view_materialize_range, .module_load, .module_disk_load, .module_load_dependency, .module_acquire_dependency, .module_load_dependency_graph, .module_acquire_dependency_graph, .module_is_loaded, .module_call, .heap_alloc => return error.UnsupportedStackFrameRuntimeCall,
        .array_literal, .array_index, .array_field_index, .struct_literal => return error.UnsupportedStackFrameAggregate,
        .address_of => {},
    }
}

fn validateLeafStackTest6502(program: ast.Program, call: ast.Test6502Call) !void {
    switch (call) {
        .expect_null => |expect| try validateLeafStackExpr(program, expect.actual),
        .expect_some_u8, .expect_some_u16, .expect_some_bool, .expect_some_ptr, .expect_equal_u8, .expect_equal_i8, .expect_equal_bool, .expect_equal_u16 => |expect| try validateLeafStackExpr(program, expect.actual),
        .expect_string => return error.UnsupportedStackFrameRuntimeCall,
        else => {},
    }
}

fn validateStackToStaticBridgeCall(program: ast.Program, call: ast.CallExpr) !void {
    const target = findFunctionForCall(program, call.target) orelse return error.UnknownFunction;
    if (target.params.len != call.args.len) return error.ArgumentCountMismatch;
    if (tass64.effectiveFramePolicy(program, target.name) == .stack) {
        if (target.exported) return error.UnsupportedStackFrameBridge;
        try validateStackBridgeBoundaryType(program, target.return_type);
        for (target.params, 0..) |param, index| {
            try validateStackBridgeBoundaryType(program, param.ty);
            if (tass64.exprContainsCall(call.args[index])) return error.UnsupportedStackFrameBridgeArgument;
            try validateLeafStackExpr(program, call.args[index]);
        }
        return;
    }
    try validateStackBridgeBoundaryType(program, target.return_type);
    for (target.params, 0..) |param, index| {
        try validateStackBridgeBoundaryType(program, param.ty);
        if (tass64.exprContainsCall(call.args[index])) return error.UnsupportedStackFrameBridgeArgument;
        try validateLeafStackExpr(program, call.args[index]);
    }
}

fn findFunctionForCall(program: ast.Program, target: []const u8) ?ast.Function {
    for (program.functions) |function| {
        if (functionNameMatchesCallTarget(function.name, target)) return function;
    }
    return null;
}

fn functionNameMatchesCallTarget(function_name: []const u8, target: []const u8) bool {
    if (function_name.len != target.len) return false;
    for (target, 0..) |ch, index| {
        const expected = if (ch == '.') '_' else ch;
        if (function_name[index] != expected) return false;
    }
    return true;
}

fn validateStackBridgeBoundaryType(program: ast.Program, ty: ast.Type) !void {
    return switch (ty) {
        .void, .u8, .i8, .bool, .u16, .i16, .usize, .pointer => {},
        .far_bytes, .far_view, .near_view => error.UnsupportedStackFrameAggregate,
        .custom => |name| {
            if (program.findStruct(name) != null) return error.UnsupportedStackFrameAggregate;
            if (program.findUnion(name) != null) return error.UnsupportedStackFrameUnion;
        },
        .array => error.UnsupportedStackFrameAggregate,
        .optional => error.UnsupportedStackFrameOptional,
    };
}

fn moveTypeDecls(allocator: std.mem.Allocator, type_decls: *std.ArrayList(ast.TypeDecl), parsed_program: *parser.ParseResult) !void {
    for (parsed_program.program.type_decls) |decl| try type_decls.append(allocator, decl);
    if (parsed_program.program.type_decls.len != 0) allocator.free(parsed_program.program.type_decls);
    parsed_program.program.type_decls = &.{};
}

fn moveStringConstants(allocator: std.mem.Allocator, string_constants: *std.ArrayList(ast.StringConstant), parsed_program: *parser.ParseResult) !void {
    for (parsed_program.program.string_constants) |constant| try string_constants.append(allocator, constant);
    if (parsed_program.program.string_constants.len != 0) allocator.free(parsed_program.program.string_constants);
    parsed_program.program.string_constants = &.{};
}

fn moveArrayConstants(allocator: std.mem.Allocator, array_constants: *std.ArrayList(ast.ArrayConstant), parsed_program: *parser.ParseResult) !void {
    for (parsed_program.program.array_constants) |constant| try array_constants.append(allocator, constant);
    if (parsed_program.program.array_constants.len != 0) allocator.free(parsed_program.program.array_constants);
    parsed_program.program.array_constants = &.{};
}

fn moveFunctions(allocator: std.mem.Allocator, functions: *std.ArrayList(ast.Function), parsed_program: *parser.ParseResult) !void {
    for (parsed_program.program.functions) |function| try functions.append(allocator, function);
    if (parsed_program.program.functions.len != 0) allocator.free(parsed_program.program.functions);
    parsed_program.program.functions = &.{};
}

const LocalImport = struct {
    alias: []const u8,
    path: []const u8,
};

fn isZag64SourcePath(path: []const u8) bool {
    return std.mem.endsWith(u8, path, ".zag64") or std.mem.endsWith(u8, path, ".z64");
}

fn collectLocalImports(allocator: std.mem.Allocator, owner_path: []const u8, bytes: []const u8) ![]LocalImport {
    var imports: std.ArrayList(LocalImport) = .empty;
    errdefer {
        for (imports.items) |item| allocator.free(item.path);
        imports.deinit(allocator);
    }

    var index: usize = 0;
    while (std.mem.indexOfPos(u8, bytes, index, "@import(\"")) |found| {
        const literal_start = found + "@import(\"".len;
        const maybe_end = std.mem.indexOfScalarPos(u8, bytes, literal_start, '"') orelse return error.UnexpectedEof;
        const import_text = bytes[literal_start..maybe_end];
        index = maybe_end + 1;
        if (!isZag64SourcePath(import_text)) continue;

        const alias = findConstAliasBeforeImport(bytes, found) orelse return error.UnsupportedStatement;
        const dir = std.fs.path.dirname(owner_path) orelse ".";
        const import_path = try std.fs.path.join(allocator, &.{ dir, import_text });
        try imports.append(allocator, .{ .alias = alias, .path = import_path });
    }

    return try imports.toOwnedSlice(allocator);
}

fn findConstAliasBeforeImport(bytes: []const u8, import_offset: usize) ?[]const u8 {
    const line_start = if (std.mem.lastIndexOfScalar(u8, bytes[0..import_offset], '\n')) |pos| pos + 1 else 0;
    var cursor = line_start;
    while (cursor < import_offset and std.ascii.isWhitespace(bytes[cursor])) cursor += 1;
    if (!std.mem.startsWith(u8, bytes[cursor..import_offset], "const")) return null;
    cursor += "const".len;
    while (cursor < import_offset and std.ascii.isWhitespace(bytes[cursor])) cursor += 1;
    const alias_start = cursor;
    while (cursor < import_offset and (std.ascii.isAlphanumeric(bytes[cursor]) or bytes[cursor] == '_')) cursor += 1;
    if (cursor == alias_start) return null;
    return bytes[alias_start..cursor];
}

fn renderParseError(path: []const u8, err: anyerror, stderr: anytype) !void {
    if (err == error.UnsupportedStdImport) {
        try diag.unsupportedStdImport(path).render(stderr);
    } else if (parser.unsupportedFeatureMessage(err)) |message| {
        try diag.unsupportedFeature(path, message[0], message[1]).render(stderr);
    } else if (err == error.ZigSyntaxError) {
        try stderr.print("{s}: error: Zig parser rejected source syntax\n", .{path});
    } else {
        try stderr.print("{s}: error: valid Zig syntax, but unsupported Zag64 subset construct\n", .{path});
    }
}

fn renderLowerError(path: []const u8, err: anyerror, stderr: anytype) !void {
    switch (err) {
        error.UnknownStringConstant => try stderr.print(
            "{s}: error: unknown string value; use a known string constant, fixed-capacity buffer, or PETSCII control constant\n",
            .{path},
        ),
        error.UnsupportedFormatArgument => try stderr.print(
            "{s}: error: unsupported format argument; use strings/buffers for {{s}} and scalar values for {{x}}/{{x16}}\n",
            .{path},
        ),
        error.UnsupportedSignedOrderedComparison => try stderr.print(
            "{s}: error: unsupported signed ordered comparison; i8/i16 ordering is deferred until signed semantics are explicit\n",
            .{path},
        ),
        error.UnsupportedBoolOrderedComparison => try stderr.print(
            "{s}: error: unsupported bool ordered comparison; use ==, !=, if (flag), or !flag\n",
            .{path},
        ),
        error.UnsupportedSignedMultiplication => try stderr.print(
            "{s}: error: unsupported signed multiplication; i8/i16 multiplication is deferred until signed arithmetic semantics are explicit\n",
            .{path},
        ),
        error.UnsupportedBoolMultiplication => try stderr.print(
            "{s}: error: unsupported bool multiplication; use boolean operators for bool expressions\n",
            .{path},
        ),
        error.UnsupportedMultiplicationType => try stderr.print(
            "{s}: error: unsupported multiplication operands; * currently supports unsigned scalar values only\n",
            .{path},
        ),
        error.UnsupportedSignedBitwise => try stderr.print(
            "{s}: error: unsupported signed bitwise operation; i8/i16 bitwise operators are deferred until signed integer semantics are explicit\n",
            .{path},
        ),
        error.UnsupportedBoolBitwise => try stderr.print(
            "{s}: error: unsupported bool bitwise operation; use boolean operators for bool expressions\n",
            .{path},
        ),
        error.UnsupportedBitwiseType => try stderr.print(
            "{s}: error: unsupported bitwise operands; bitwise operators currently support unsigned scalar values only\n",
            .{path},
        ),
        error.UnsupportedSignedShift => try stderr.print(
            "{s}: error: unsupported signed shift; i8/i16 shifts are deferred until signed integer semantics are explicit\n",
            .{path},
        ),
        error.UnsupportedBoolShift => try stderr.print(
            "{s}: error: unsupported bool shift; shift operators require unsigned scalar values\n",
            .{path},
        ),
        error.UnsupportedShiftType => try stderr.print(
            "{s}: error: unsupported shift operands; shift operators currently support unsigned scalar values only\n",
            .{path},
        ),
        error.UnsupportedOversizedShift => try stderr.print(
            "{s}: error: unsupported oversized literal shift; literal shift counts must be smaller than the left operand width\n",
            .{path},
        ),
        error.UnsupportedNonBoolCondition => try stderr.print(
            "{s}: error: unsupported non-bool condition; if/while, !, and/or require bool expressions\n",
            .{path},
        ),
        error.UnsupportedForRange => try stderr.print(
            "{s}: error: unsupported for range; Zag64 range loops currently support 0..N with a byte-sized literal or fixed array .len\n",
            .{path},
        ),
        error.UnsupportedSwitchType => try stderr.print(
            "{s}: error: unsupported switch operand; scalar switch currently supports bool, u8, i8, u16, i16, and usize\n",
            .{path},
        ),
        error.UnsupportedSwitchSelector => try stderr.print(
            "{s}: error: unsupported switch selector; switch prongs require compatible scalar constants\n",
            .{path},
        ),
        error.UnsupportedSwitchPayload => try stderr.print(
            "{s}: error: unsupported switch payload; payload captures require scalar switch operands or union prongs with payloads\n",
            .{path},
        ),
        error.UnsupportedSwitchRange => try stderr.print(
            "{s}: error: unsupported switch range; ranges are unsigned scalar constant ranges only\n",
            .{path},
        ),
        error.UnsupportedSwitchMissingElse => try stderr.print(
            "{s}: error: unsupported non-exhaustive switch; integer switches require else and bool switches require true/false or else\n",
            .{path},
        ),
        error.UnsupportedSwitchDuplicateSelector => try stderr.print(
            "{s}: error: unsupported duplicate switch selector; scalar switch prongs must not overlap\n",
            .{path},
        ),
        error.UnsupportedSwitchResult => try stderr.print(
            "{s}: error: unsupported switch expression result types; scalar switch expressions require compatible bool or numeric prong values\n",
            .{path},
        ),
        error.UnsupportedIfExpressionBranches => try stderr.print(
            "{s}: error: unsupported if expression branch types; scalar if expressions require compatible bool or numeric branches\n",
            .{path},
        ),
        error.UnsupportedBlockExpressionMissingBreak => try stderr.print(
            "{s}: error: unsupported block expression; scalar block expressions require a matching break value\n",
            .{path},
        ),
        error.UnsupportedBlockExpressionBreak => try stderr.print(
            "{s}: error: unsupported block expression break; labeled break values must target an active scalar block expression\n",
            .{path},
        ),
        error.UnsupportedBlockExpressionResult => try stderr.print(
            "{s}: error: unsupported block expression result types; scalar block breaks require compatible bool or numeric values\n",
            .{path},
        ),
        error.ImmutableLocalMutation => try stderr.print(
            "{s}: error: immutable local binding cannot be assigned; use var for mutable storage\n",
            .{path},
        ),
        error.UnsupportedInlineAsmConstOperand => try stderr.print(
            "{s}: error: unsupported inline asm const operand; @name operands must refer to mutable byte locals or params\n",
            .{path},
        ),
        error.UnsupportedInlineAsmStringOperand => try stderr.print(
            "{s}: error: unsupported inline asm string operand; use @name.data, #<@name.data, #>@name.data, #@const.len, or @buffer.len\n",
            .{path},
        ),
        error.UnknownInlineAsmStringOperand => try stderr.print(
            "{s}: error: unknown inline asm string operand; use a module string constant or mutable string buffer name\n",
            .{path},
        ),
        error.UnsupportedInlineAsmConstStringWrite => try stderr.print(
            "{s}: error: unsupported inline asm const string write; module string constants are read-only\n",
            .{path},
        ),
        error.UnsupportedInlineAsmRuntimeStringLenImmediate => try stderr.print(
            "{s}: error: unsupported inline asm runtime string length immediate; mutable buffer length lives in runtime storage\n",
            .{path},
        ),
        error.UnsupportedArrayByValue => try stderr.print(
            "{s}: error: unsupported array by-value use; fixed arrays are storage only in v1, not params, returns, or scalar values\n",
            .{path},
        ),
        error.UnsupportedArrayLiteral => try stderr.print(
            "{s}: error: unsupported array literal; fixed arrays require scalar elements and a matching fixed length\n",
            .{path},
        ),
        error.UnsupportedArrayIndex => try stderr.print(
            "{s}: error: unsupported array index; literal indexes must be within the fixed array length\n",
            .{path},
        ),
        error.UnsupportedEnum => try stderr.print(
            "{s}: error: unsupported enum; Zag64 enums currently require explicit enum(u8) byte tags\n",
            .{path},
        ),
        error.UnsupportedEnumLiteral => try stderr.print(
            "{s}: error: unsupported enum literal; enum tags must exist and match the destination enum type\n",
            .{path},
        ),
        error.UnsupportedStruct => try stderr.print(
            "{s}: error: unsupported struct; Zag64 structs currently flatten scalar, enum, fixed array, and nested struct fields\n",
            .{path},
        ),
        error.UnsupportedCompositeField => try stderr.print(
            "{s}: error: unsupported composite field; field paths must resolve to known flattened scalar or fixed-array storage\n",
            .{path},
        ),
        error.UnsupportedPointerType => try stderr.print(
            "{s}: error: unsupported pointer type; Zag64 pointer v1 supports *T and *volatile T for scalar or enum storage only\n",
            .{path},
        ),
        error.UnsupportedPointerTarget => try stderr.print(
            "{s}: error: unsupported pointer target; address-of targets mutable scalar storage or literal-index array elements\n",
            .{path},
        ),
        error.UnsupportedPointerCast => try stderr.print(
            "{s}: error: unsupported pointer builtin; use @ptrFromInt in a typed pointer context or @intFromPtr on a scalar pointer\n",
            .{path},
        ),
        error.UnknownHeap => try stderr.print(
            "{s}: error: unknown heap; z64.heap and z64.reu.heap require names declared in main-source zag64_options\n",
            .{path},
        ),
        error.InvalidZag64HeapRegion => try stderr.print(
            "{s}: error: invalid zag64_options heap region; heap regions must be nonzero, fit in C64 RAM, and avoid reserved/generated memory\n",
            .{path},
        ),
        error.InvalidZag64HeapBlock => try stderr.print(
            "{s}: error: invalid zag64_options heap block; fixed heap blocks must be >= 2, fit the heap region, and divide it evenly\n",
            .{path},
        ),
        error.InvalidZag64ReuHeapRegion => try stderr.print(
            "{s}: error: invalid zag64_options REU heap region; far heap regions must be nonzero, fit the 16 MB REU address space, and not overlap\n",
            .{path},
        ),
        error.UnsupportedHeapFunction => try stderr.print(
            "{s}: error: unsupported heap function; near heaps support allocBytes/reset, plus free on fixed heaps only\n",
            .{path},
        ),
        error.UnsupportedZag64StackAbi => try stderr.print(
            "{s}: error: unsupported stack frame ABI; .stack and .auto are reserved until scalar stack ABI codegen lands\n",
            .{path},
        ),
        error.MissingZag64StackRegion => try stderr.print(
            "{s}: error: missing zag64_options stack region; .stack frame policy requires .stack base and size\n",
            .{path},
        ),
        error.UnsupportedStackFrameBridge => try stderr.print(
            "{s}: error: unsupported stack frame bridge; Zag64 software stack functions are limited to leaf export main or non-exported leaf helpers called from static code in this slice\n",
            .{path},
        ),
        error.UnsupportedStackFrameBridgeArgument => try stderr.print(
            "{s}: error: unsupported stack frame bridge argument; software stack bridge calls cannot contain nested user calls in their arguments yet\n",
            .{path},
        ),
        error.UnsupportedStackFrameCall => try stderr.print(
            "{s}: error: unsupported stack frame call; this Zag64 software stack call shape is not supported by the current scalar bridge ABI\n",
            .{path},
        ),
        error.UnsupportedStackFrameRuntimeCall => try stderr.print(
            "{s}: error: unsupported stack frame runtime helper; Zag64 software stack functions cannot call C64 helper/runtime APIs in this slice\n",
            .{path},
        ),
        error.UnsupportedStackFrameTooLarge => try stderr.print(
            "{s}: error: unsupported stack frame size; first Zag64 software stack codegen requires frames of 255 bytes or less\n",
            .{path},
        ),
        error.UnsupportedStackFrameAggregate => try stderr.print(
            "{s}: error: unsupported stack frame aggregate; stack frames currently support scalar values and near pointers only\n",
            .{path},
        ),
        error.UnsupportedStackFrameOptional => try stderr.print(
            "{s}: error: unsupported stack frame optional; optional stack storage is deferred until scalar stack codegen is proven\n",
            .{path},
        ),
        error.UnsupportedStackFrameString => try stderr.print(
            "{s}: error: unsupported stack frame string buffer; mutable strings remain static until stack ABI supports aggregates\n",
            .{path},
        ),
        error.UnsupportedStackFrameUnion => try stderr.print(
            "{s}: error: unsupported stack frame union; union storage remains static until stack ABI supports aggregates\n",
            .{path},
        ),
        error.UnsupportedStackFrameType => try stderr.print(
            "{s}: error: unsupported stack frame type inference; add an explicit scalar type or keep the function static\n",
            .{path},
        ),
        error.UnknownZag64OptionsFunction => try stderr.print(
            "{s}: error: unknown zag64_options function override; names must match emitted function labels\n",
            .{path},
        ),
        error.UnsupportedZag64Module => try stderr.print(
            "{s}: error: unsupported zag64_module metadata; use .id, .abi = 1, empty .flags, .exports, and .deps only\n",
            .{path},
        ),
        error.UnsupportedImportedZag64Module => try stderr.print(
            "{s}: error: unsupported imported zag64_module metadata; loadable module descriptors are main-source-only until separately compiled modules land\n",
            .{path},
        ),
        error.DuplicateZag64Module => try stderr.print(
            "{s}: error: duplicate zag64_module metadata; declare zag64_module at most once\n",
            .{path},
        ),
        error.InvalidZag64ModuleId => try stderr.print(
            "{s}: error: invalid zag64_module id; ids and deps must be lowercase ASCII with optional '-', '_', and digits after the first character\n",
            .{path},
        ),
        error.InvalidZag64ModuleAbi => try stderr.print(
            "{s}: error: invalid zag64_module ABI; module sidecars support ABI version 1 only\n",
            .{path},
        ),
        error.DuplicateZag64ModuleExport => try stderr.print(
            "{s}: error: duplicate zag64_module export; export names must be unique\n",
            .{path},
        ),
        error.DuplicateZag64ModuleDependency => try stderr.print(
            "{s}: error: duplicate zag64_module dependency; dependency ids must be unique and remain in declaration order\n",
            .{path},
        ),
        error.UnknownZag64ModuleExport => try stderr.print(
            "{s}: error: unknown zag64_module export; exports must name emitted functions in the flattened program\n",
            .{path},
        ),
        error.UnsupportedZag64ModuleExport => try stderr.print(
            "{s}: error: unsupported zag64_module export; module exports must be scalar .stack ABI functions\n",
            .{path},
        ),
        error.UnsupportedZag64ModuleRelocation => try stderr.print(
            "{s}: error: unsupported zag64_module relocation; module export call graphs may only take addresses of immutable module rodata selected into the module payload\n",
            .{path},
        ),
        error.InvalidZag64ModuleRelocation => try stderr.print(
            "{s}: error: invalid zag64_module relocation; relocation anchors and targets must resolve inside the selected module payload\n",
            .{path},
        ),
        error.InvalidZag64ModuleLoadWindow => try stderr.print(
            "{s}: error: invalid zag64_options module load window; load windows must be page-aligned, nonzero, fit C64 RAM, and avoid reserved/generated memory\n",
            .{path},
        ),
        error.InvalidZag64ModuleReuCache => try stderr.print(
            "{s}: error: invalid zag64_options module REU cache; module caches must be page-aligned, nonzero, fit the 16 MB REU address space, and avoid REU heaps\n",
            .{path},
        ),
        error.Zag64ModulePayloadTooLarge => try stderr.print(
            "{s}: error: zag64 module payload too large; selected module payload must fit the configured load window and REU cache\n",
            .{path},
        ),
        error.UnknownZag64Module => try stderr.print(
            "{s}: error: unknown z64.module id; z64.module.load currently supports only the current main-source zag64_module id\n",
            .{path},
        ),
        error.MissingZag64ModuleLoader => try stderr.print(
            "{s}: error: missing zag64_options module loader metadata; z64.module.load requires .modules.load_window and .modules.reu_cache\n",
            .{path},
        ),
        error.UnsupportedZag64ModuleDependencyLoad => try stderr.print(
            "{s}: error: unsupported z64.module.load dependency graph; first runtime loading supports only the current module with an empty .deps set\n",
            .{path},
        ),
        error.InvalidZag64ModuleRegistry => try stderr.print(
            "{s}: error: invalid zag64_options module registry; capacity must fit the current module plus dependency graph rows, dependencies may not name the current module, graph edges must be acyclic, and planned REU cache rows must fit\n",
            .{path},
        ),
        error.InvalidZag64ModuleDiskManifest => try stderr.print(
            "{s}: error: invalid zag64_options module disk manifest; filenames must be unique C64-safe strings and deps must exactly match zag64_module.deps or every .modules.dependency_graph node\n",
            .{path},
        ),
        error.InvalidZag64ModuleState => try stderr.print(
            "{s}: error: invalid zag64_options module state; persistent state ranges must be nonzero, non-overlapping load-window offsets with enough REU cache space\n",
            .{path},
        ),
        error.MissingZag64DependencySidecar, error.MissingDependencySidecar => try stderr.print(
            "{s}: error: missing dependency module sidecar; dependency calls require --dependency-module dep=path and --dependency-relocsim dep=path\n",
            .{path},
        ),
        error.InvalidZag64DependencySidecar, error.InvalidDependencySidecarArg => try stderr.print(
            "{s}: error: invalid dependency module sidecar; sidecars must match dependency ids, ABI 1, scalar stack exports, loader window, payload size, and supported relocations\n",
            .{path},
        ),
        error.UnsupportedCast => try stderr.print(
            "{s}: error: unsupported @as cast; Zag64 @as is a type annotation over existing scalar, enum, and exact pointer storage, not reinterpretation\n",
            .{path},
        ),
        error.Overflow => try stderr.print(
            "{s}: error: integer value out of range for target storage\n",
            .{path},
        ),
        else => try stderr.print("{s}: error: Zag64 lowering/codegen failed: {s}\n", .{ path, @errorName(err) }),
    }
}

fn commandCompile(allocator: std.mem.Allocator, io: std.Io, env_map: *const std.process.Environ.Map, args: []const []const u8, stdout: anytype, stderr: anytype) !void {
    const parsed = try parseInputOutput(args, "build/out.prg");
    const asm_path = try std.fmt.allocPrint(allocator, "{s}.asm", .{parsed.output});
    defer allocator.free(asm_path);
    var dependency_sidecars = try loadDependencySidecarsFromArgs(allocator, args);
    defer dependency_sidecars.deinit(allocator);

    const src_for_asm = try source.load(allocator, parsed.input);
    defer src_for_asm.deinit(allocator);
    const asm_text_for_write = try lowerSourceToAsmWithOptions(allocator, src_for_asm.path, src_for_asm.bytes, stderr, .{ .dependency_modules = dependency_sidecars.modules });
    defer allocator.free(asm_text_for_write);
    try writeFile(asm_path, asm_text_for_write);
    try stdout.print("wrote {s}\n", .{asm_path});

    const maybe_tass = try tooling.resolve(allocator, io, env_map, .tass64);
    if (maybe_tass == null) {
        try stderr.writeAll("error: 64tass not found; set ZAG64C_64TASS or install ../zig64tooling/bin/64tass\n");
        return error.ToolMissing;
    }
    const tass_tool = maybe_tass.?;
    defer tooling.freeResolved(allocator, tass_tool);

    const labels_path = try std.fmt.allocPrint(allocator, "{s}.labels", .{parsed.output});
    defer allocator.free(labels_path);

    const argv = [_][]const u8{
        tass_tool.path,
        "--m65xx",
        "--cbm-prg",
        "--vice-labels",
        "-l",
        labels_path,
        "-o",
        parsed.output,
        asm_path,
    };
    try runChild(allocator, io, &argv);

    const prg_file = try prg.readFile(allocator, parsed.output);
    defer prg_file.deinit(allocator);
    if (prg_file.prg.load_address != 0x0801) return error.UnexpectedLoadAddress;

    const asm_text = try std.Io.Dir.cwd().readFileAlloc(std.Options.debug_io, asm_path, allocator, .limited(16 * 1024 * 1024));
    defer allocator.free(asm_text);
    const src = try source.load(allocator, parsed.input);
    defer src.deinit(allocator);
    var loaded = try loadProgram(allocator, src.path, src.bytes, stderr);
    defer loaded.deinit();
    try validateProgramMetadata(allocator, loaded.program, parsed.input, stderr);
    validateHeapRegionsAgainstPrg(loaded.program, prg_file.prg.load_address, prg_file.prg.payload.len) catch |err| {
        try renderLowerError(parsed.input, err, stderr);
        return err;
    };
    validateModuleLoadWindowAgainstPrg(loaded.program, prg_file.prg.load_address, prg_file.prg.payload.len) catch |err| {
        try renderLowerError(parsed.input, err, stderr);
        return err;
    };
    const labels_text = try std.Io.Dir.cwd().readFileAlloc(std.Options.debug_io, labels_path, allocator, .limited(16 * 1024 * 1024));
    defer allocator.free(labels_text);
    const map_path = try std.fmt.allocPrint(allocator, "{s}.z64map.json", .{parsed.output});
    defer allocator.free(map_path);
    const map_json = try tass64.emitMapJson(allocator, asm_text, labels_text, parsed.output, prg_file.prg.load_address, prg_file.bytes.len);
    defer allocator.free(map_json);
    try writeFile(map_path, map_json);

    if (loaded.program.zag64_module != null) {
        tass64.validateModuleLoaderRequirements(allocator, loaded.program, asm_text, labels_text, prg_file.prg.load_address, prg_file.bytes.len) catch |err| {
            try renderLowerError(parsed.input, err, stderr);
            return err;
        };

        const module_path = try std.fmt.allocPrint(allocator, "{s}.z64mod.json", .{parsed.output});
        defer allocator.free(module_path);
        const module_json = try tass64.emitModuleMetadataJson(allocator, loaded.program, asm_text, labels_text, parsed.output, prg_file.prg.load_address, prg_file.bytes.len);
        defer allocator.free(module_json);
        try writeFile(module_path, module_json);

        const module_binary_path = try std.fmt.allocPrint(allocator, "{s}.z64mod", .{parsed.output});
        defer allocator.free(module_binary_path);
        const module_binary = try tass64.emitModuleBinary(allocator, loaded.program, asm_text, labels_text, prg_file.prg.load_address, prg_file.bytes);
        defer allocator.free(module_binary);
        try writeFile(module_binary_path, module_binary);

        if (loaded.program.zag64_options.modules) |modules| if (modules.disk_manifest != null) {
            const disk_manifest_path = try std.fmt.allocPrint(allocator, "{s}.z64mod.diskmanifest.json", .{parsed.output});
            defer allocator.free(disk_manifest_path);
            const disk_manifest_json = try tass64.emitModuleDiskManifestJson(allocator, loaded.program);
            defer allocator.free(disk_manifest_json);
            try writeFile(disk_manifest_path, disk_manifest_json);
        };

        if (loaded.program.zag64_options.modules) |modules| if (modules.disk_staging) |staging| {
            const disk_payload_path = try std.fmt.allocPrint(allocator, "{s}.z64mod.disk.prg", .{parsed.output});
            defer allocator.free(disk_payload_path);
            const disk_payload = try moduleDiskPayloadPrg(allocator, module_binary, staging.addr);
            defer allocator.free(disk_payload);
            try writeFile(disk_payload_path, disk_payload);
        };

        if (loaded.program.zag64_options.modules != null) {
            const relocation_sim_path = try std.fmt.allocPrint(allocator, "{s}.z64mod.relocsim.json", .{parsed.output});
            defer allocator.free(relocation_sim_path);
            const relocation_sim_json = try tass64.emitModuleRelocationSimulationJson(allocator, loaded.program, asm_text, labels_text, prg_file.prg.load_address, prg_file.bytes);
            defer allocator.free(relocation_sim_json);
            try writeFile(relocation_sim_path, relocation_sim_json);
        }
    }

    try stdout.print("wrote {s} load=${x:0>4} bytes={d}\n", .{ parsed.output, prg_file.prg.load_address, prg_file.bytes.len });
}

fn moduleDiskPayloadPrg(allocator: std.mem.Allocator, module_binary: []const u8, load_addr: u16) ![]u8 {
    if (module_binary.len < 38) return error.InvalidZag64ModuleBinary;
    const payload_offset: usize = @intCast(readLe32(module_binary, 30));
    const payload_len: usize = @intCast(readLe32(module_binary, 34));
    if (payload_offset > module_binary.len or payload_len > module_binary.len - payload_offset) return error.InvalidZag64ModuleBinary;
    var out = try std.ArrayList(u8).initCapacity(allocator, payload_len + 2);
    errdefer out.deinit(allocator);
    try out.append(allocator, @as(u8, @truncate(load_addr)));
    try out.append(allocator, @as(u8, @truncate(load_addr >> 8)));
    try out.appendSlice(allocator, module_binary[payload_offset .. payload_offset + payload_len]);
    return try out.toOwnedSlice(allocator);
}

fn readLe32(bytes: []const u8, offset: usize) u32 {
    return @as(u32, bytes[offset]) |
        (@as(u32, bytes[offset + 1]) << 8) |
        (@as(u32, bytes[offset + 2]) << 16) |
        (@as(u32, bytes[offset + 3]) << 24);
}

fn commandRunVicePlan(allocator: std.mem.Allocator, args: []const []const u8, stdout: anytype) !void {
    const parsed = try parseInputOutput(args, "build/zag64_vice_plan.yaml");
    const yaml = try vice_plan.emitBorderPlan(allocator, parsed.input);
    defer allocator.free(yaml);
    try writeFile(parsed.output, yaml);
    try stdout.print("wrote VICE harness plan {s}\n", .{parsed.output});
}

fn validateHeapRegionsAgainstPrg(program: ast.Program, load_address: u16, payload_len: usize) !void {
    const prg_start = load_address;
    const prg_end = @as(u32, load_address) + @as(u32, @intCast(payload_len));
    for (program.zag64_options.heaps) |heap| {
        const heap_end = @as(u32, heap.addr) + @as(u32, heap.size);
        if (rangesOverlap(heap.addr, heap_end, prg_start, prg_end)) return error.InvalidZag64HeapRegion;
    }
}

fn validateModuleLoadWindowAgainstPrg(program: ast.Program, load_address: u16, payload_len: usize) !void {
    const modules = program.zag64_options.modules orelse return;
    const prg_start = load_address;
    const prg_end = @as(u32, load_address) + @as(u32, @intCast(payload_len));
    const window_end = @as(u32, modules.load_window.addr) + @as(u32, modules.load_window.size);
    if (rangesOverlap(modules.load_window.addr, window_end, prg_start, prg_end)) return error.InvalidZag64ModuleLoadWindow;
    if (modules.disk_staging) |staging| {
        const staging_end = @as(u32, staging.addr) + @as(u32, staging.size);
        if (rangesOverlap(staging.addr, staging_end, prg_start, prg_end)) return error.InvalidZag64ModuleLoadWindow;
    }
}

fn commandExplain(args: []const []const u8, stdout: anytype) !void {
    if (args.len == 0) {
        try stdout.writeAll("feature names: m0, tools, vice, border-slice\n");
        return;
    }
    if (std.mem.eql(u8, args[0], "m0")) {
        try stdout.writeAll("M0 provides scaffold, CLI, diagnostics, tool discovery, PRG helpers, and a border fixture slice.\n");
    } else if (std.mem.eql(u8, args[0], "tools")) {
        try stdout.writeAll("Tools resolve from env vars, ../zig64tooling, then PATH.\n");
    } else if (std.mem.eql(u8, args[0], "vice")) {
        try stdout.writeAll("VICE integration is optional and uses the existing vice_tasks_dotnet YAML plan harness.\n");
    } else {
        try stdout.print("no M0 explanation for feature: {s}\n", .{args[0]});
    }
}

fn commandTools(allocator: std.mem.Allocator, io: std.Io, env_map: *const std.process.Environ.Map, stdout: anytype) !void {
    try printTool(allocator, io, env_map, stdout, .zig);
    try printTool(allocator, io, env_map, stdout, .tass64);
    try printTool(allocator, io, env_map, stdout, .vice_x64sc);
}

fn printTool(allocator: std.mem.Allocator, io: std.Io, env_map: *const std.process.Environ.Map, stdout: anytype, name: tooling.ToolName) !void {
    const resolved = try tooling.resolve(allocator, io, env_map, name);
    defer if (resolved) |tool| tooling.freeResolved(allocator, tool);
    if (resolved) |tool| {
        try stdout.print("{s}: {s} ({s})\n", .{ name.executableName(), tool.path, tooling.describe(tool) });
    } else {
        try stdout.print("{s}: missing\n", .{name.executableName()});
    }
}

const InputOutput = struct {
    input: []const u8,
    output: []const u8,
};

const DependencySidecarSet = struct {
    modules: []tass64.DependencyModule = &.{},

    fn deinit(self: *DependencySidecarSet, allocator: std.mem.Allocator) void {
        for (self.modules) |module| module.deinit(allocator);
        allocator.free(self.modules);
    }
};

const DependencySidecarSpec = struct {
    id: []const u8,
    path: []const u8,
};

fn loadDependencySidecarsFromArgs(allocator: std.mem.Allocator, args: []const []const u8) !DependencySidecarSet {
    var module_specs: std.ArrayList(DependencySidecarSpec) = .empty;
    defer module_specs.deinit(allocator);
    var reloc_specs: std.ArrayList(DependencySidecarSpec) = .empty;
    defer reloc_specs.deinit(allocator);

    var i: usize = 0;
    while (i < args.len) : (i += 1) {
        if (std.mem.eql(u8, args[i], "--dependency-module") or std.mem.eql(u8, args[i], "--dependency-relocsim")) {
            const is_module = std.mem.eql(u8, args[i], "--dependency-module");
            i += 1;
            if (i >= args.len) return error.MissingDependencySidecar;
            const spec = try parseDependencySidecarSpec(args[i]);
            if (is_module) {
                try module_specs.append(allocator, spec);
            } else {
                try reloc_specs.append(allocator, spec);
            }
        }
    }

    if (module_specs.items.len == 0 and reloc_specs.items.len == 0) return .{};
    if (module_specs.items.len != reloc_specs.items.len) return error.MissingDependencySidecar;

    var modules: std.ArrayList(tass64.DependencyModule) = .empty;
    errdefer {
        for (modules.items) |module| module.deinit(allocator);
        modules.deinit(allocator);
    }

    for (module_specs.items) |module_spec| {
        const reloc_spec = findDependencySidecarSpec(reloc_specs.items, module_spec.id) orelse return error.MissingDependencySidecar;
        const metadata_bytes = try std.Io.Dir.cwd().readFileAlloc(std.Options.debug_io, module_spec.path, allocator, .limited(1024 * 1024));
        defer allocator.free(metadata_bytes);
        const reloc_bytes = try std.Io.Dir.cwd().readFileAlloc(std.Options.debug_io, reloc_spec.path, allocator, .limited(1024 * 1024));
        defer allocator.free(reloc_bytes);
        var metadata = try tass64.parseDependencyModuleJson(allocator, metadata_bytes);
        defer metadata.deinit(allocator);
        var relocsim = try tass64.parseDependencyRelocSimJson(allocator, reloc_bytes);
        defer relocsim.deinit(allocator);
        if (!std.mem.eql(u8, module_spec.id, metadata.id) or !std.mem.eql(u8, module_spec.id, relocsim.id)) return error.InvalidZag64DependencySidecar;
        try modules.append(allocator, try tass64.mergeDependencySidecars(allocator, metadata, relocsim));
    }
    return .{ .modules = try modules.toOwnedSlice(allocator) };
}

fn parseDependencySidecarSpec(spec: []const u8) !DependencySidecarSpec {
    const eq = std.mem.indexOfScalar(u8, spec, '=') orelse return error.InvalidDependencySidecarArg;
    if (eq == 0 or eq + 1 >= spec.len) return error.InvalidDependencySidecarArg;
    return .{ .id = spec[0..eq], .path = spec[eq + 1 ..] };
}

fn findDependencySidecarSpec(specs: []const DependencySidecarSpec, id: []const u8) ?DependencySidecarSpec {
    for (specs) |spec| {
        if (std.mem.eql(u8, spec.id, id)) return spec;
    }
    return null;
}

fn parseInputOutput(args: []const []const u8, default_output: []const u8) !InputOutput {
    if (args.len == 0) return error.MissingInput;
    var input: ?[]const u8 = null;
    var output: []const u8 = default_output;

    var i: usize = 0;
    while (i < args.len) : (i += 1) {
        if (std.mem.eql(u8, args[i], "-o")) {
            i += 1;
            if (i >= args.len) return error.MissingOutput;
            output = args[i];
        } else if (std.mem.eql(u8, args[i], "--dependency-module") or std.mem.eql(u8, args[i], "--dependency-relocsim")) {
            i += 1;
            if (i >= args.len) return error.MissingDependencySidecar;
        } else if (input == null) {
            input = args[i];
        } else {
            return error.UnexpectedArgument;
        }
    }

    return .{ .input = input orelse return error.MissingInput, .output = output };
}

fn writeFile(path: []const u8, bytes: []const u8) !void {
    const io = std.Options.debug_io;
    const file = try std.Io.Dir.cwd().createFile(io, path, .{ .truncate = true });
    defer file.close(io);
    try file.writeStreamingAll(io, bytes);
}

fn runChild(allocator: std.mem.Allocator, io: std.Io, argv: []const []const u8) !void {
    const result = try std.process.run(allocator, io, .{ .argv = argv });
    defer allocator.free(result.stdout);
    defer allocator.free(result.stderr);
    if (result.stdout.len > 0) std.debug.print("{s}", .{result.stdout});
    if (result.stderr.len > 0) std.debug.print("{s}", .{result.stderr});
    switch (result.term) {
        .exited => |code| if (code != 0) return error.ChildFailed,
        else => return error.ChildFailed,
    }
}

test "help mentions planned commands" {
    var out: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer out.deinit();
    try printHelp(&out.writer);
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "zag64c compile") != null);
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "input.zag64") != null);
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "input.z64") != null);
    try std.testing.expect(std.mem.indexOf(u8, out.written(), "zag64c run-vice") != null);
}

test "parse input and output" {
    const parsed = try parseInputOutput(&.{ "examples/border.zag64", "-o", "build/border.asm" }, "build/out.asm");
    try std.testing.expectEqualStrings("examples/border.zag64", parsed.input);
    try std.testing.expectEqualStrings("build/border.asm", parsed.output);
}

test "local zag64 imports lower as prefixed module functions" {
    const src = try source.load(std.testing.allocator, "tests/fixtures/pass/module_main.zag64");
    defer src.deinit(std.testing.allocator);

    var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr.deinit();

    const asm_text = try lowerSourceToAsm(std.testing.allocator, src.path, src.bytes, &stderr.writer);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr math_add8") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=function:math_add8 kind=code lifetime=static address=near") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=function:math_add8 kind=static_frame lifetime=static address=near") != null);
    const code_end = std.mem.indexOf(u8, asm_text, "; zag64_section_end owner=function:math_add8 kind=code") orelse return error.TestExpectedEqual;
    const frame_begin = std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=function:math_add8 kind=static_frame lifetime=static address=near") orelse return error.TestExpectedEqual;
    try std.testing.expect(code_end < frame_begin);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "math_isEqual8") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "MODULE OK") == null);
}

test "local z64 imports lower as prefixed module functions" {
    const src = try source.load(std.testing.allocator, "tests/fixtures/pass/module_main_z64.zag64");
    defer src.deinit(std.testing.allocator);

    var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr.deinit();

    const asm_text = try lowerSourceToAsm(std.testing.allocator, src.path, src.bytes, &stderr.writer);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr math_add8") != null);
}

test "local imports preserve source module rodata owners" {
    const src = try source.load(std.testing.allocator, "tests/fixtures/pass/module_rodata_main.zag64");
    defer src.deinit(std.testing.allocator);

    var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr.deinit();

    const asm_text = try lowerSourceToAsm(std.testing.allocator, src.path, src.bytes, &stderr.writer);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=module:assets kind=rodata lifetime=static address=near") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=module:main kind=rodata lifetime=static address=near") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_str_assets_title:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_arr_assets_table:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_str_title:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_arr_table:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "owner=module:flattened") == null);
}

test "static Zag64 options are assembly-neutral" {
    const without_options =
        \\fn helper(value: u8) u8 {
        \\    return value + 1;
        \\}
        \\export fn main() void {
        \\    var x: u8 = helper(6);
        \\    _ = x;
        \\}
    ;
    const with_options =
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .abi = .{
        \\        .default_frame = .static,
        \\        .functions = .{
        \\            .helper = .{ .frame = .static },
        \\            .main = .{ .frame = .static },
        \\        },
        \\    },
        \\};
        \\fn helper(value: u8) u8 {
        \\    return value + 1;
        \\}
        \\export fn main() void {
        \\    var x: u8 = helper(6);
        \\    _ = x;
        \\}
    ;
    var stderr_without: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr_without.deinit();
    var stderr_with: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr_with.deinit();

    const asm_without = try lowerSourceToAsm(std.testing.allocator, "tests/fixtures/pass/no_options.zag64", without_options, &stderr_without.writer);
    defer std.testing.allocator.free(asm_without);
    const asm_with = try lowerSourceToAsm(std.testing.allocator, "tests/fixtures/pass/static_options.zag64", with_options, &stderr_with.writer);
    defer std.testing.allocator.free(asm_with);

    try std.testing.expectEqualStrings(asm_without, asm_with);
}

test "Zag64 options validate emitted function labels and reserved frame policies" {
    var unknown_stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer unknown_stderr.deinit();
    try std.testing.expectError(error.UnknownZag64OptionsFunction, lowerSourceToAsm(std.testing.allocator, "tests/fixtures/fail/options_unknown.zag64",
        \\pub const zag64_options = .{
        \\    .abi = .{ .functions = .{ .missing = .{ .frame = .static } } },
        \\};
        \\export fn main() void {}
    , &unknown_stderr.writer));
    try std.testing.expect(std.mem.indexOf(u8, unknown_stderr.written(), "unknown zag64_options function override") != null);

    var stack_stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stack_stderr.deinit();
    const recursive_asm = try lowerSourceToAsm(std.testing.allocator, "tests/fixtures/fail/options_stack.zag64",
        \\pub const zag64_options = .{
        \\    .stack = .{ .base = 0xc800, .size = 0x0400 },
        \\    .abi = .{ .default_frame = .stack },
        \\};
        \\fn helper(value: u8) u8 {
        \\    if (value == 0) {
        \\        return 5;
        \\    }
        \\    return helper(value - 1);
        \\}
        \\export fn main() void { _ = helper(3); }
    , &stack_stderr.writer);
    defer std.testing.allocator.free(recursive_asm);
    try std.testing.expect(std.mem.indexOf(u8, recursive_asm, "jsr helper") != null);
    try std.testing.expect(std.mem.indexOf(u8, recursive_asm, "zag64_stack_overflow_trap") != null);
    try std.testing.expectEqual(@as(usize, 0), stack_stderr.written().len);
}

test "Zag64 options can target imported prefixed function labels" {
    const src = try source.load(std.testing.allocator, "tests/fixtures/pass/zag64_options_prefixed_import_main.zag64");
    defer src.deinit(std.testing.allocator);

    var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr.deinit();

    const asm_text = try lowerSourceToAsm(std.testing.allocator, src.path, src.bytes, &stderr.writer);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr math_add8") != null);
    try std.testing.expectEqual(@as(usize, 0), stderr.written().len);
}

test "Zag64 options can make imported prefixed helpers stack callees" {
    const src = try source.load(std.testing.allocator, "tests/fixtures/pass/zag64_options_prefixed_import_stack_main.zag64");
    defer src.deinit(std.testing.allocator);

    var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr.deinit();

    const asm_text = try lowerSourceToAsm(std.testing.allocator, src.path, src.bytes, &stderr.writer);
    defer std.testing.allocator.free(asm_text);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_stack_sp = $f7") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr math_add8") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=function:math_add8 kind=code lifetime=static address=near") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "; zag64_section_begin owner=function:math_add8 kind=static_frame") == null);
    try std.testing.expectEqual(@as(usize, 0), stderr.written().len);
}

test "imported Zag64 options are rejected until module descriptors land" {
    const src = try source.load(std.testing.allocator, "tests/fixtures/pass/zag64_options_import_main.zag64");
    defer src.deinit(std.testing.allocator);

    var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr.deinit();

    try std.testing.expectError(error.UnsupportedImportedZag64Options, lowerSourceToAsm(std.testing.allocator, src.path, src.bytes, &stderr.writer));
    try std.testing.expect(std.mem.indexOf(u8, stderr.written(), "unsupported imported zag64_options metadata") != null);
}

test "small demos lower to expected assembly features" {
    const Case = struct {
        path: []const u8,
        expected: []const []const u8,
    };
    const cases = [_]Case{
        .{ .path = "examples/small/01_border.zag64", .expected = &.{"sta $d020"} },
        .{ .path = "examples/small/02_flow.zag64", .expected = &.{ "while_0_top", "if_1_then", "hexNibbleToScreen" } },
        .{ .path = "examples/small/03_functions.zag64", .expected = &.{ "jsr add8", "jsr paintStatus", "hexNibbleToScreen" } },
        .{ .path = "examples/small/04_types.zag64", .expected = &.{ "main_signed_step", "main_signed_base", "main_screen_ptr", "hexNibbleToScreen" } },
        .{ .path = "examples/small/05_struct_fields.zag64", .expected = &.{ "main_marker_x", "main_marker_y", "jsr drawMarker", "hexNibbleToScreen" } },
        .{ .path = "examples/small/06_module_main.zag64", .expected = &.{ "jsr math_add8", "jsr math_isEqual8", "hexNibbleToScreen" } },
        .{ .path = "examples/small/07_loop_control.zag64", .expected = &.{ "jmp while_0_top", "jmp while_0_done", "hexNibbleToScreen" } },
        .{ .path = "examples/small/08_assignment_math.zag64", .expected = &.{ "jsr sub8", "sbc zag64_math_tmp", "hexNibbleToScreen" } },
        .{ .path = "examples/small/09_console_scroll.zag64", .expected = &.{ "consoleScroll", "consolePutHexByte", "sleepTicks", "$dc04" } },
        .{ .path = "examples/small/10_inline_asm.zag64", .expected = &.{ "zag64_asm_0_loop", "jsr $ffd2", "sta $d020" } },
        .{ .path = "examples/small/11_strings_petscii.zag64", .expected = &.{ "zag64_str_greeting", "consolePutString", "kernalPutString", "jsr $ffbd" } },
        .{ .path = "examples/small/12_mutable_strings.zag64", .expected = &.{ "main_msg_len", "main_msg_data", "stringAppend", "ldx #<main_msg_data" } },
        .{ .path = "examples/small/13_string_controls.zag64", .expected = &.{ "zag64_str_title", "$93,$13", "$41", "stringAppend" } },
        .{ .path = "examples/small/14_keyboard_input.zag64", .expected = &.{ "jsr $ffe4", "keyboardWaitPetscii", "zag64_keyboard_key", "sta $d020" } },
        .{ .path = "examples/small/15_array_lookup.zag64", .expected = &.{ "zag64_arr_lookup_table", "main_values", "main_words", "consolePutHexByte" } },
        .{ .path = "examples/small/16_inline_asm_strings.zag64", .expected = &.{ "zag64_str_source", "sta main_msg_data,y", "sta main_msg_len", "cpy #14" } },
        .{ .path = "examples/small/17_for_array_loop.zag64", .expected = &.{ "for_0_top", "for_1_top", "zag64_arr_lookup_table", "consolePutHexByte" } },
        .{ .path = "examples/small/18_switch_dispatch.zag64", .expected = &.{ "switch_0_case", "switch_expr_", "zag64_switch_value", "consolePutHexByte" } },
        .{ .path = "examples/small/19_enum_struct_game.zag64", .expected = &.{ "main_game_board_cells", "main_game_history", "keyboardWaitPetscii", "switch_" } },
        .{ .path = "examples/small/20_struct_value_helpers.zag64", .expected = &.{ "newGame", "boardScore", "main_snapshot_board_cells", "consolePutHexByte" } },
        .{ .path = "examples/small/21_pointer_mmio.zag64", .expected = &.{ "zag64_ptr_tmp", "sta (zag64_ptr_tmp),y", "main_local_ptr", "consolePutHexByte" } },
        .{ .path = "examples/small/22_pointer_indexing.zag64", .expected = &.{ "zag64_arr_message", "sta (zag64_ptr_tmp),y", "main_value_ptr", "for_0_top" } },
        .{ .path = "examples/small/23_as_casts.zag64", .expected = &.{ "zag64_arr_table", "sta (zag64_ptr_tmp),y", "switch_", "main_values" } },
        .{ .path = "examples/small/24_optional_union_event.zag64", .expected = &.{ "switch_", "zag64_optional_tmp", "zag64_union_switch_payload", "consolePutHexByte" } },
        .{ .path = "examples/small/25_struct_array_table.zag64", .expected = &.{ "zag64_arr_table", "main_rows", "tableValue", "consolePutHexByte" } },
        .{ .path = "examples/small/26_static_abi_metadata.zag64", .expected = &.{ "jsr helper", "consolePutString", "sta $d020" } },
        .{ .path = "examples/small/27_stack_main_border.zag64", .expected = &.{ "zag64_stack_sp = $f7", "zag64_stack_fp = $f9", "sta (zag64_stack_fp),y", "sta $d020" } },
        .{ .path = "examples/small/28_static_calls_stack_helper.zag64", .expected = &.{ "zag64_stack_sp = $f7", "zag64_stack_fp = $f9", "jsr borderFrom", "zag64_stack_ret_lo", "sta $d020" } },
        .{ .path = "examples/small/29_module_rodata_assets.zag64", .expected = &.{ "owner=module:assets", "zag64_str_assets_title", "zag64_arr_assets_values", "consolePutString", "sta $d020" } },
        .{ .path = "examples/small/30_stack_main_calls_static_helper.zag64", .expected = &.{ "zag64_stack_sp = $f7", "zag64_stack_fp = $f9", "sta borderFrom_a", "sta (zag64_stack_sp),y", "jsr borderFrom", "sta zag64_stack_ret_lo", "lda (zag64_stack_sp),y", "sta $d020" } },
        .{ .path = "examples/small/31_stack_calls_stack_helper.zag64", .expected = &.{ "zag64_stack_sp = $f7", "zag64_stack_fp = $f9", "sta (zag64_stack_sp),y", "jsr borderFrom", "sta zag64_stack_ret_lo", "lda (zag64_stack_sp),y", "sta $d020" } },
        .{ .path = "examples/small/32_stack_recursive_border.zag64", .expected = &.{ "zag64_stack_sp = $f7", "zag64_stack_fp = $f9", "zag64_stack_guard_", "jsr borderFrom", "zag64_stack_overflow_trap", "sta $d020" } },
        .{ .path = "examples/small/33_reu_copy_smoke.zag64", .expected = &.{ "jsr zag64_reu_present", "jsr zag64_reu_copy_c64_to_reu", "jsr zag64_reu_copy_reu_to_c64", "jsr zag64_reu_compare", "sta $df01", "sta $d020" } },
        .{ .path = "examples/small/34_near_heap_arena.zag64", .expected = &.{ "jsr zag64_heap_main_alloc_bytes", "jsr zag64_heap_main_reset", "zag64_heap_main_cursor", "owner=runtime kind=code", "owner=runtime kind=data", "sta $d020" } },
        .{ .path = "examples/small/35_fixed_heap_blocks.zag64", .expected = &.{ "jsr zag64_heap_sprites_alloc_bytes", "jsr zag64_heap_sprites_free", "jsr zag64_heap_sprites_reset", "zag64_heap_sprites_free_head", "owner=runtime kind=code", "owner=runtime kind=data", "sta $d020" } },
        .{ .path = "examples/small/36_far_reu_arena.zag64", .expected = &.{ "jsr zag64_reu_heap_assets_alloc_bytes", "jsr zag64_reu_copy_c64_to_reu", "jsr zag64_reu_copy_reu_to_c64", "zag64_reu_heap_assets_cursor", "owner=runtime kind=code", "owner=runtime kind=data", "sta $df01", "sta $d020" } },
        .{ .path = "examples/small/37_far_reu_struct_view.zag64", .expected = &.{ "jsr zag64_reu_heap_assets_alloc_bytes", "zag64_reu_view_record", "zag64_reu_view_offset", "jsr zag64_reu_copy_c64_to_reu", "jsr zag64_reu_copy_reu_to_c64", "owner=runtime kind=code", "owner=runtime kind=data", "sta $d020" } },
        .{ .path = "examples/small/38_far_reu_materialize_flush.zag64", .expected = &.{ "jsr zag64_heap_main_alloc_bytes", "jsr zag64_reu_copy_reu_to_c64", "sta (zag64_ptr_tmp),y", "jsr zag64_reu_copy_c64_to_reu", "zag64_heap_main_cursor", "owner=runtime kind=code", "owner=runtime kind=data", "sta $d020" } },
        .{ .path = "examples/small/39_far_reu_materialize_range.zag64", .expected = &.{ "jsr zag64_heap_main_alloc_bytes", "zag64_reu_view_offset", "jsr zag64_mul16", "jsr zag64_reu_copy_reu_to_c64", "sta (zag64_ptr_tmp),y", "jsr zag64_reu_copy_c64_to_reu", "owner=runtime kind=code", "owner=runtime kind=data", "sta $d020" } },
        .{ .path = "examples/small/40_module_metadata.zag64", .expected = &.{ "zag64_stack_sp = $f7", "; zag64_section_begin owner=function:tick kind=code", "consolePutChar", "sta $d020" } },
        .{ .path = "examples/small/41_module_binary.zag64", .expected = &.{ "zag64_stack_sp = $f7", "; zag64_section_begin owner=function:tick kind=code", "consolePutChar", "sta $d020" } },
        .{ .path = "examples/small/42_module_ordinals_relocs.zag64", .expected = &.{ "zag64_stack_sp = $f7", "; zag64_section_begin owner=function:tick kind=code", "; zag64_section_begin owner=function:bump kind=code", "zag64_module_reloc_", "; zag64_relocation kind=abs16", "jsr bump", "sta $d020" } },
        .{ .path = "examples/small/43_module_rodata_relocs.zag64", .expected = &.{ "zag64_stack_sp = $f7", "; zag64_section_begin owner=function:tablePtr kind=code", "; zag64_relocation kind=hi8", "; zag64_relocation kind=lo8", "target=zag64_arr_reloc_table", "ldx #>zag64_arr_reloc_table+1", "lda #<zag64_arr_reloc_table+1", "sta $d020" } },
        .{ .path = "examples/small/44_module_loader_window.zag64", .expected = &.{ "zag64_stack_sp = $f7", "; zag64_section_begin owner=function:tick kind=code", "consolePutChar", "sta $d020" } },
        .{ .path = "examples/small/45_module_relocation_sim.zag64", .expected = &.{ "zag64_stack_sp = $f7", "; zag64_section_begin owner=function:tick kind=code", "; zag64_section_begin owner=function:tablePtr kind=code", "; zag64_section_begin owner=function:bump kind=code", "; zag64_relocation kind=abs16", "; zag64_relocation kind=hi8", "; zag64_relocation kind=lo8", "sta $d020" } },
        .{ .path = "examples/small/46_module_runtime_load_window.zag64", .expected = &.{ "jsr zag64_module_load_current", "zag64_module_payload_range_start", "zag64_module_load_current:", "zag64_module_registry_loaded", "zag64_module_load_current_not_loaded", "jsr zag64_reu_copy_c64_to_reu", "jsr zag64_reu_copy_reu_to_c64", "zag64_module_payload_jump_table", "sta $d020" } },
        .{ .path = "examples/small/47_module_registry_state.zag64", .expected = &.{ "jsr zag64_module_is_loaded_current", "jsr zag64_module_load_current", "zag64_module_registry_loaded", "zag64_module_registry_refcount", "zag64_module_load_current_not_loaded", "zag64_module_payload_jump_table", "sta $d020" } },
        .{ .path = "examples/small/48_module_unload_state.zag64", .expected = &.{ "jsr zag64_module_load_current", "jsr zag64_module_unload_current", "zag64_module_unload_current:", "sta zag64_module_registry_loaded", "sta zag64_module_registry_refcount", "zag64_module_payload_jump_table", "sta $d020" } },
        .{ .path = "examples/small/49_module_dynamic_call.zag64", .expected = &.{ "jsr zag64_module_load_current", "lda zag64_module_registry_loaded", "jsr zag64_module_registry_jump_table+0", "module_call_", "zag64_module_payload_jump_table", "sta $d020" } },
        .{ .path = "examples/small/50_module_disk_load.zag64", .expected = &.{ "jsr zag64_module_load_from_disk_current", "jsr $ffbd", "jsr $ffba", "jsr $ffd5", "zag64_module_disk_filename", "jsr zag64_module_registry_jump_table+0", "sta $d020" } },
        .{ .path = "examples/small/51_module_disk_load_real.zag64", .expected = &.{ "jsr zag64_module_load_from_disk_current", "jsr $ffbd", "jsr $ffba", "jsr $ffd5", "zag64_module_disk_filename", "jsr zag64_module_registry_jump_table+0", "sta $d020" } },
        .{ .path = "examples/small/52_module_preload_policy.zag64", .expected = &.{ "zag64_module_preload_start:", "jsr zag64_module_load_from_disk_current", "main:", "jsr $ffbd", "jsr $ffba", "jsr $ffd5", "zag64_module_disk_filename", "jsr zag64_module_registry_jump_table+0", "sta $d020" } },
        .{ .path = "examples/small/53_module_on_demand_policy.zag64", .expected = &.{ "lda zag64_module_registry_loaded", "jsr zag64_module_load_from_disk_current", "jsr $ffbd", "jsr $ffba", "jsr $ffd5", "zag64_module_disk_filename", "jsr zag64_module_registry_jump_table+0", "sta $d020" } },
        .{ .path = "examples/small/54_module_dependency_metadata.zag64", .expected = &.{ "zag64_stack_sp = $f7", "; zag64_section_begin owner=function:tick kind=code", "consolePutChar", "sta $d020" } },
        .{ .path = "examples/small/55_module_registry_plan.zag64", .expected = &.{ "zag64_stack_sp = $f7", "; zag64_section_begin owner=function:tick kind=code", "consolePutChar", "sta $d020" } },
        .{ .path = "examples/small/56_module_disk_reload_matrix.zag64", .expected = &.{ "jsr zag64_module_load_from_disk_current", "jsr zag64_module_unload_current", "jsr zag64_module_is_loaded_current", "jsr $ffd5", "jsr zag64_module_registry_jump_table+0", "zag64_module_disk_filename", "sta $d020" } },
        .{ .path = "examples/small/57_module_disk_manifest.zag64", .expected = &.{ "zag64_stack_sp = $f7", "; zag64_section_begin owner=function:tick kind=code", "consolePutChar", "sta $d020" } },
        .{ .path = "examples/small/58_module_registry_rows.zag64", .expected = &.{ "zag64_module_registry_capacity = 3", "zag64_module_registry_row1_reu_cache = $030800", "zag64_module_registry_row2_reu_cache = $031000", "lda zag64_module_registry_row1_loaded", "lda zag64_module_registry_row2_loaded", "sta $d020" } },
        .{ .path = "examples/small/59_module_dependency_disk_load.zag64", .expected = &.{ "jsr zag64_module_load_dependency_row1", "jsr zag64_module_load_dependency_row2", "zag64_module_dependency_row1_filename", "zag64_module_dependency_row2_filename", "zag64_module_registry_row1_reu_cache = $030800", "zag64_module_registry_row2_reu_cache = $031000", "jsr zag64_reu_copy_c64_to_reu", "sta zag64_module_registry_row1_loaded", "sta zag64_module_registry_row2_loaded", "sta $d020" } },
        .{ .path = "examples/small/64_module_typed_current_binding.zag64", .expected = &.{ "jsr zag64_module_load_current", "jsr zag64_module_unload_current", "jsr zag64_module_load_from_disk_current", "jsr zag64_module_registry_jump_table+0", "zag64_module_disk_filename", "sta $d020" } },
        .{ .path = "examples/small/65_module_state_metadata.zag64", .expected = &.{ "tick:", "owner=function:tick", "sta $d020" } },
        .{ .path = "examples/small/66_module_state_runtime.zag64", .expected = &.{ "zag64_module_state_current_snapshot_reu = $030800", "zag64_module_state_current_saved", "zag64_module_state_save_current", "zag64_module_state_restore_current", "jsr zag64_module_state_save_current", "jsr zag64_module_state_restore_current", "sta $d020" } },
        .{ .path = "examples/small/67_module_dependency_state_metadata.zag64", .expected = &.{ "tick:", "owner=function:tick", "consolePutChar", "sta $d020" } },
        .{ .path = "examples/small/72_module_dependency_graph_metadata.zag64", .expected = &.{ "tick:", "owner=function:tick", "consolePutChar", "sta $d020" } },
        .{ .path = "examples/small/80_module_graph_node_sidecars.zag64", .expected = &.{ "tick:", "owner=function:tick", "consolePutChar", "sta $d020" } },
        .{ .path = "examples/small/83_module_multi_window_metadata.zag64", .expected = &.{ "tick:", "owner=function:tick", "consolePutChar", "sta $d020" } },
        .{ .path = "examples/small/89_module_kernal_bank_metadata.zag64", .expected = &.{ "tick:", "owner=function:tick", "consolePutChar", "sta $d020" } },
    };

    for (cases) |case| {
        const src = try source.load(std.testing.allocator, case.path);
        defer src.deinit(std.testing.allocator);

        var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
        defer stderr.deinit();

        const asm_text = try lowerSourceToAsm(std.testing.allocator, src.path, src.bytes, &stderr.writer);
        defer std.testing.allocator.free(asm_text);
        const old_prefix = "zig" ++ "64_";
        try std.testing.expect(std.mem.indexOf(u8, asm_text, old_prefix) == null);
        for (case.expected) |needle| {
            try std.testing.expect(std.mem.indexOf(u8, asm_text, needle) != null);
        }
    }
}

test "dependency call small demo lowers with compile-time sidecars" {
    const math_metadata_json =
        \\{
        \\  "format": "zag64-module-metadata",
        \\  "version": 1,
        \\  "module_id": "math_core",
        \\  "abi_version": 1,
        \\  "payload": { "start": 2074, "length": 272, "jump_table_bytes": 12 },
        \\  "exports": [
        \\    { "name": "add", "ordinal": 0, "label": "add", "target_original": 2091, "frame": "stack", "frame_size": 3, "params": [{ "name": "value", "type": "u8", "offset": 0 }], "return": "u8" },
        \\    { "name": "is_five", "ordinal": 1, "label": "isFive", "target_original": 2249, "frame": "stack", "frame_size": 3, "params": [{ "name": "value", "type": "u8", "offset": 0 }], "return": "bool" },
        \\    { "name": "wide", "ordinal": 2, "label": "wide", "target_original": 2274, "frame": "stack", "frame_size": 4, "params": [{ "name": "value", "type": "u16", "offset": 0 }], "return": "u16" }
        \\  ]
        \\}
    ;
    const math_reloc_json =
        \\{
        \\  "format": "zag64-module-relocation-sim",
        \\  "version": 1,
        \\  "module_id": "math_core",
        \\  "load_window": { "addr": 49152, "size": 2048 },
        \\  "payload_length": 272,
        \\  "applied_relocations": [
        \\    { "payload_offset": 145, "kind": "abs16", "after": [12, 192] },
        \\    { "payload_offset": 257, "kind": "hi8", "after": [193] },
        \\    { "payload_offset": 259, "kind": "lo8", "after": [13] }
        \\  ]
        \\}
    ;
    const path_metadata_json =
        \\{
        \\  "format": "zag64-module-metadata",
        \\  "version": 1,
        \\  "module_id": "pathing",
        \\  "abi_version": 1,
        \\  "payload": { "start": 2074, "length": 20, "jump_table_bytes": 3 },
        \\  "exports": [
        \\    { "name": "step", "ordinal": 0, "label": "step", "target_original": 2074, "frame": "stack", "frame_size": 3, "params": [{ "name": "value", "type": "u8", "offset": 0 }], "return": "u8" }
        \\  ]
        \\}
    ;
    const path_reloc_json =
        \\{
        \\  "format": "zag64-module-relocation-sim",
        \\  "version": 1,
        \\  "module_id": "pathing",
        \\  "load_window": { "addr": 49152, "size": 2048 },
        \\  "payload_length": 20,
        \\  "applied_relocations": []
        \\}
    ;
    const fixed_metadata_json =
        \\{
        \\  "format": "zag64-module-metadata",
        \\  "version": 1,
        \\  "module_id": "fixed_math",
        \\  "abi_version": 1,
        \\  "payload": { "start": 2074, "length": 20, "jump_table_bytes": 3 },
        \\  "exports": [
        \\    { "name": "bias", "ordinal": 0, "label": "bias", "target_original": 2074, "frame": "stack", "frame_size": 3, "params": [{ "name": "value", "type": "u8", "offset": 0 }], "return": "u8" }
        \\  ]
        \\}
    ;
    const fixed_reloc_json =
        \\{
        \\  "format": "zag64-module-relocation-sim",
        \\  "version": 1,
        \\  "module_id": "fixed_math",
        \\  "load_window": { "addr": 49152, "size": 2048 },
        \\  "payload_length": 20,
        \\  "applied_relocations": []
        \\}
    ;

    var math_metadata = try tass64.parseDependencyModuleJson(std.testing.allocator, math_metadata_json);
    defer math_metadata.deinit(std.testing.allocator);
    var math_reloc = try tass64.parseDependencyRelocSimJson(std.testing.allocator, math_reloc_json);
    defer math_reloc.deinit(std.testing.allocator);
    var path_metadata = try tass64.parseDependencyModuleJson(std.testing.allocator, path_metadata_json);
    defer path_metadata.deinit(std.testing.allocator);
    var path_reloc = try tass64.parseDependencyRelocSimJson(std.testing.allocator, path_reloc_json);
    defer path_reloc.deinit(std.testing.allocator);
    var fixed_metadata = try tass64.parseDependencyModuleJson(std.testing.allocator, fixed_metadata_json);
    defer fixed_metadata.deinit(std.testing.allocator);
    var fixed_reloc = try tass64.parseDependencyRelocSimJson(std.testing.allocator, fixed_reloc_json);
    defer fixed_reloc.deinit(std.testing.allocator);

    var modules = [_]tass64.DependencyModule{
        try tass64.mergeDependencySidecars(std.testing.allocator, math_metadata, math_reloc),
        try tass64.mergeDependencySidecars(std.testing.allocator, path_metadata, path_reloc),
        try tass64.mergeDependencySidecars(std.testing.allocator, fixed_metadata, fixed_reloc),
    };
    defer for (&modules) |*module| module.deinit(std.testing.allocator);

    const src = try source.load(std.testing.allocator, "examples/small/60_module_dependency_call.zag64");
    defer src.deinit(std.testing.allocator);
    var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr.deinit();

    const asm_text = try lowerSourceToAsmWithOptions(std.testing.allocator, src.path, src.bytes, &stderr.writer, .{ .dependency_modules = &modules });
    defer std.testing.allocator.free(asm_text);
    try std.testing.expectEqual(@as(usize, 0), stderr.written().len);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr zag64_module_load_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr zag64_module_activate_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr zag64_module_activate_dependency_row2") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "jsr zag64_module_registry_jump_table+6") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "zag64_module_registry_active_row:") != null);
    try std.testing.expect(std.mem.indexOf(u8, asm_text, "sta $c091") != null);

    const unload_src = try source.load(std.testing.allocator, "examples/small/61_module_dependency_unload.zag64");
    defer unload_src.deinit(std.testing.allocator);
    var unload_stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer unload_stderr.deinit();

    const unload_asm = try lowerSourceToAsmWithOptions(std.testing.allocator, unload_src.path, unload_src.bytes, &unload_stderr.writer, .{ .dependency_modules = &modules });
    defer std.testing.allocator.free(unload_asm);
    try std.testing.expectEqual(@as(usize, 0), unload_stderr.written().len);
    try std.testing.expect(std.mem.indexOf(u8, unload_asm, "jsr zag64_module_unload_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, unload_asm, "zag64_module_unload_dependency_row1:") != null);
    try std.testing.expect(std.mem.indexOf(u8, unload_asm, "sta zag64_module_registry_row1_loaded") != null);
    try std.testing.expect(std.mem.indexOf(u8, unload_asm, "sta zag64_module_registry_active_row") != null);

    const typed_src = try source.load(std.testing.allocator, "examples/small/62_module_typed_dependency_call.zag64");
    defer typed_src.deinit(std.testing.allocator);
    var typed_stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer typed_stderr.deinit();

    const typed_asm = try lowerSourceToAsmWithOptions(std.testing.allocator, typed_src.path, typed_src.bytes, &typed_stderr.writer, .{ .dependency_modules = &modules });
    defer std.testing.allocator.free(typed_asm);
    try std.testing.expectEqual(@as(usize, 0), typed_stderr.written().len);
    try std.testing.expect(std.mem.indexOf(u8, typed_asm, "jsr zag64_module_load_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, typed_asm, "jsr zag64_module_activate_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, typed_asm, "jsr zag64_module_activate_dependency_row2") != null);
    try std.testing.expect(std.mem.indexOf(u8, typed_asm, "jsr zag64_module_registry_jump_table+6") != null);
    try std.testing.expect(std.mem.indexOf(u8, typed_asm, "MathCore") == null);
    try std.testing.expect(std.mem.indexOf(u8, typed_asm, "Pathing") == null);

    const lifecycle_src = try source.load(std.testing.allocator, "examples/small/63_module_typed_dependency_lifecycle.zag64");
    defer lifecycle_src.deinit(std.testing.allocator);
    var lifecycle_stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer lifecycle_stderr.deinit();

    const lifecycle_asm = try lowerSourceToAsmWithOptions(std.testing.allocator, lifecycle_src.path, lifecycle_src.bytes, &lifecycle_stderr.writer, .{ .dependency_modules = &modules });
    defer std.testing.allocator.free(lifecycle_asm);
    try std.testing.expectEqual(@as(usize, 0), lifecycle_stderr.written().len);
    try std.testing.expect(std.mem.indexOf(u8, lifecycle_asm, "jsr zag64_module_load_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, lifecycle_asm, "jsr zag64_module_unload_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, lifecycle_asm, "lda zag64_module_registry_row1_loaded") != null);
    try std.testing.expect(std.mem.indexOf(u8, lifecycle_asm, "jsr zag64_module_activate_dependency_row2") != null);
    try std.testing.expect(std.mem.indexOf(u8, lifecycle_asm, "MathCore") == null);
    try std.testing.expect(std.mem.indexOf(u8, lifecycle_asm, "Pathing") == null);

    const dep_state_src = try source.load(std.testing.allocator, "examples/small/68_module_dependency_state_runtime.zag64");
    defer dep_state_src.deinit(std.testing.allocator);
    var dep_state_stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer dep_state_stderr.deinit();

    const dep_state_asm = try lowerSourceToAsmWithOptions(std.testing.allocator, dep_state_src.path, dep_state_src.bytes, &dep_state_stderr.writer, .{ .dependency_modules = &modules });
    defer std.testing.allocator.free(dep_state_asm);
    try std.testing.expectEqual(@as(usize, 0), dep_state_stderr.written().len);
    try std.testing.expect(std.mem.indexOf(u8, dep_state_asm, "zag64_module_state_dep1_snapshot_reu = $032000") != null);
    try std.testing.expect(std.mem.indexOf(u8, dep_state_asm, "zag64_module_state_dep2_snapshot_reu = $032800") != null);
    try std.testing.expect(std.mem.indexOf(u8, dep_state_asm, "zag64_module_state_save_active_dependency") != null);
    try std.testing.expect(std.mem.indexOf(u8, dep_state_asm, "zag64_module_state_restore_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, dep_state_asm, "zag64_module_state_restore_dependency_row2") != null);

    const dep_preload_src = try source.load(std.testing.allocator, "examples/small/69_module_dependency_preload_policy.zag64");
    defer dep_preload_src.deinit(std.testing.allocator);
    var dep_preload_stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer dep_preload_stderr.deinit();

    const dep_preload_asm = try lowerSourceToAsmWithOptions(std.testing.allocator, dep_preload_src.path, dep_preload_src.bytes, &dep_preload_stderr.writer, .{ .dependency_modules = &modules });
    defer std.testing.allocator.free(dep_preload_asm);
    try std.testing.expectEqual(@as(usize, 0), dep_preload_stderr.written().len);
    try std.testing.expect(std.mem.indexOf(u8, dep_preload_asm, "zag64_module_dependency_preload_start:") != null);
    try std.testing.expect(std.mem.indexOf(u8, dep_preload_asm, "jsr zag64_module_load_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, dep_preload_asm, "zag64_module_load_dependency_row1:") != null);
    try std.testing.expect(std.mem.indexOf(u8, dep_preload_asm, "zag64_module_load_dependency_row2:") == null);

    const dep_on_demand_src = try source.load(std.testing.allocator, "examples/small/70_module_dependency_on_demand_policy.zag64");
    defer dep_on_demand_src.deinit(std.testing.allocator);
    var dep_on_demand_stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer dep_on_demand_stderr.deinit();

    const dep_on_demand_asm = try lowerSourceToAsmWithOptions(std.testing.allocator, dep_on_demand_src.path, dep_on_demand_src.bytes, &dep_on_demand_stderr.writer, .{ .dependency_modules = &modules });
    defer std.testing.allocator.free(dep_on_demand_asm);
    try std.testing.expectEqual(@as(usize, 0), dep_on_demand_stderr.written().len);
    try std.testing.expect(std.mem.indexOf(u8, dep_on_demand_asm, "jsr zag64_module_load_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, dep_on_demand_asm, "zag64_module_load_dependency_row1:") != null);
    try std.testing.expect(std.mem.indexOf(u8, dep_on_demand_asm, "jsr zag64_module_activate_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, dep_on_demand_asm, "zag64_module_dependency_preload_start:") == null);
    try std.testing.expect(std.mem.indexOf(u8, dep_on_demand_asm, "MathCore") == null);

    const graph_on_demand_src = try source.load(std.testing.allocator, "examples/small/74_module_dependency_graph_on_demand_policy.zag64");
    defer graph_on_demand_src.deinit(std.testing.allocator);
    var graph_on_demand_stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer graph_on_demand_stderr.deinit();

    const graph_on_demand_asm = try lowerSourceToAsmWithOptions(std.testing.allocator, graph_on_demand_src.path, graph_on_demand_src.bytes, &graph_on_demand_stderr.writer, .{ .dependency_modules = &modules });
    defer std.testing.allocator.free(graph_on_demand_asm);
    try std.testing.expectEqual(@as(usize, 0), graph_on_demand_stderr.written().len);
    try std.testing.expect(std.mem.indexOf(u8, graph_on_demand_asm, "lda zag64_module_registry_row1_loaded") != null);
    try std.testing.expect(std.mem.indexOf(u8, graph_on_demand_asm, "jsr zag64_module_load_dependency_row3") != null);
    try std.testing.expect(std.mem.indexOf(u8, graph_on_demand_asm, "jsr zag64_module_load_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, graph_on_demand_asm, "jsr zag64_module_unload_dependency_row3") != null);
    try std.testing.expect(std.mem.indexOf(u8, graph_on_demand_asm, "jsr zag64_module_activate_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, graph_on_demand_asm, "MathCore") == null);

    const graph_preload_src = try source.load(std.testing.allocator, "examples/small/75_module_dependency_graph_preload_policy.zag64");
    defer graph_preload_src.deinit(std.testing.allocator);
    var graph_preload_stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer graph_preload_stderr.deinit();

    const graph_preload_asm = try lowerSourceToAsmWithOptions(std.testing.allocator, graph_preload_src.path, graph_preload_src.bytes, &graph_preload_stderr.writer, .{ .dependency_modules = &modules });
    defer std.testing.allocator.free(graph_preload_asm);
    try std.testing.expectEqual(@as(usize, 0), graph_preload_stderr.written().len);
    try std.testing.expect(std.mem.indexOf(u8, graph_preload_asm, "zag64_module_dependency_preload_start:") != null);
    try std.testing.expect(std.mem.indexOf(u8, graph_preload_asm, "jsr zag64_module_load_dependency_row3") != null);
    try std.testing.expect(std.mem.indexOf(u8, graph_preload_asm, "jsr zag64_module_load_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, graph_preload_asm, "jsr zag64_module_activate_dependency_row1") != null);
    try std.testing.expect(std.mem.indexOf(u8, graph_preload_asm, "MathCore") == null);

    const dep_refcount_src = try source.load(std.testing.allocator, "examples/small/71_module_dependency_refcount.zag64");
    defer dep_refcount_src.deinit(std.testing.allocator);
    var dep_refcount_stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer dep_refcount_stderr.deinit();

    const dep_refcount_asm = try lowerSourceToAsmWithOptions(std.testing.allocator, dep_refcount_src.path, dep_refcount_src.bytes, &dep_refcount_stderr.writer, .{ .dependency_modules = &modules });
    defer std.testing.allocator.free(dep_refcount_asm);
    try std.testing.expectEqual(@as(usize, 0), dep_refcount_stderr.written().len);
    try std.testing.expect(std.mem.indexOf(u8, dep_refcount_asm, "inc zag64_module_registry_row1_refcount") != null);
    try std.testing.expect(std.mem.indexOf(u8, dep_refcount_asm, "dec zag64_module_registry_row1_refcount") != null);
    try std.testing.expect(std.mem.indexOf(u8, dep_refcount_asm, "cmp #$ff") != null);
    try std.testing.expect(std.mem.indexOf(u8, dep_refcount_asm, "zag64_module_unload_dependency_row1_final_release:") != null);
    try std.testing.expect(std.mem.indexOf(u8, dep_refcount_asm, "MathCore") == null);

    const graph_node_call_src = try source.load(std.testing.allocator, "examples/small/81_module_graph_node_call.zag64");
    defer graph_node_call_src.deinit(std.testing.allocator);
    var graph_node_call_stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer graph_node_call_stderr.deinit();

    const graph_node_call_asm = try lowerSourceToAsmWithOptions(std.testing.allocator, graph_node_call_src.path, graph_node_call_src.bytes, &graph_node_call_stderr.writer, .{ .dependency_modules = &modules });
    defer std.testing.allocator.free(graph_node_call_asm);
    try std.testing.expectEqual(@as(usize, 0), graph_node_call_stderr.written().len);
    try std.testing.expect(std.mem.indexOf(u8, graph_node_call_asm, "lda zag64_module_registry_row3_loaded") != null);
    try std.testing.expect(std.mem.indexOf(u8, graph_node_call_asm, "jsr zag64_module_activate_dependency_row3") != null);
    try std.testing.expect(std.mem.indexOf(u8, graph_node_call_asm, "zag64_module_activate_dependency_row3:") != null);
    try std.testing.expect(std.mem.indexOf(u8, graph_node_call_asm, "jsr zag64_module_load_dependency_row3") != null);

    const typed_graph_node_src = try source.load(std.testing.allocator, "examples/small/82_module_typed_graph_node_binding.zag64");
    defer typed_graph_node_src.deinit(std.testing.allocator);
    var typed_graph_node_stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer typed_graph_node_stderr.deinit();

    const typed_graph_node_asm = try lowerSourceToAsmWithOptions(std.testing.allocator, typed_graph_node_src.path, typed_graph_node_src.bytes, &typed_graph_node_stderr.writer, .{ .dependency_modules = &modules });
    defer std.testing.allocator.free(typed_graph_node_asm);
    try std.testing.expectEqual(@as(usize, 0), typed_graph_node_stderr.written().len);
    try std.testing.expect(std.mem.indexOf(u8, typed_graph_node_asm, "jsr zag64_module_acquire_dependency_row3") != null);
    try std.testing.expect(std.mem.indexOf(u8, typed_graph_node_asm, "jsr zag64_module_activate_dependency_row3") != null);
    try std.testing.expect(std.mem.indexOf(u8, typed_graph_node_asm, "jsr zag64_module_registry_jump_table+0") != null);
    try std.testing.expect(std.mem.indexOf(u8, typed_graph_node_asm, "FixedMath") == null);

    const current_src = try source.load(std.testing.allocator, "examples/small/64_module_typed_current_binding.zag64");
    defer current_src.deinit(std.testing.allocator);
    var current_stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer current_stderr.deinit();

    const current_asm = try lowerSourceToAsm(std.testing.allocator, current_src.path, current_src.bytes, &current_stderr.writer);
    defer std.testing.allocator.free(current_asm);
    try std.testing.expectEqual(@as(usize, 0), current_stderr.written().len);
    try std.testing.expect(std.mem.indexOf(u8, current_asm, "jsr zag64_module_load_current") != null);
    try std.testing.expect(std.mem.indexOf(u8, current_asm, "jsr zag64_module_load_from_disk_current") != null);
    try std.testing.expect(std.mem.indexOf(u8, current_asm, "jsr zag64_module_unload_current") != null);
    try std.testing.expect(std.mem.indexOf(u8, current_asm, "jsr zag64_module_registry_jump_table+0") != null);
    try std.testing.expect(std.mem.indexOf(u8, current_asm, "EnemyRuntime") == null);
}

test "negative diagnostic rejects std import after Zig syntax parses" {
    var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr.deinit();

    try std.testing.expectError(error.UnsupportedStdImport, lowerSourceToAsm(std.testing.allocator, "tests/fixtures/fail/std_import.zag64",
        \\const std = @import("std");
        \\export fn main() void {}
    , &stderr.writer));
    try std.testing.expect(std.mem.indexOf(u8, stderr.written(), "full Zig standard library is not available") != null);
    try std.testing.expect(std.mem.indexOf(u8, stderr.written(), "use @import(\"c64\")") != null);
}

test "negative diagnostic rejects valid Zig defer as unsupported Zag64 feature" {
    var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr.deinit();

    try std.testing.expectError(error.UnsupportedDefer, lowerSourceToAsm(std.testing.allocator, "tests/fixtures/fail/defer.zag64",
        \\const c64 = @import("c64");
        \\fn cleanup() void {}
        \\export fn main() void {
        \\    defer cleanup();
        \\}
    , &stderr.writer));
    try std.testing.expect(std.mem.indexOf(u8, stderr.written(), "unsupported feature: defer") != null);
    try std.testing.expect(std.mem.indexOf(u8, stderr.written(), "Zag64 v0 does not support defer/errdefer") != null);
}

test "negative diagnostic rejects inline asm branch outside relative range" {
    var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr.deinit();

    var source_text: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer source_text.deinit();
    try source_text.writer.writeAll(
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    asm {
        \\        beq far
        \\
    );
    for (0..140) |_| try source_text.writer.writeAll("        nop\n");
    try source_text.writer.writeAll(
        \\far:
        \\        nop
        \\    }
        \\}
    );

    try std.testing.expectError(error.InlineAsmBranchOutOfRange, lowerSourceToAsm(std.testing.allocator, "tests/fixtures/fail/inline_asm_far_branch.zag64", source_text.written(), &stderr.writer));
}

test "negative diagnostic rejects unsupported valid Zig integer width" {
    var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr.deinit();

    try std.testing.expectError(error.UnsupportedU32, lowerSourceToAsm(std.testing.allocator, "tests/fixtures/fail/u32.zag64",
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    var wide: u32 = 1;
        \\    _ = wide;
        \\}
    , &stderr.writer));
    try std.testing.expect(std.mem.indexOf(u8, stderr.written(), "unsupported type: u32") != null);
    try std.testing.expect(std.mem.indexOf(u8, stderr.written(), "32-bit math is feature-gated") != null);
}

test "negative diagnostic rejects unsupported non-literal const string concat" {
    var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr.deinit();

    try std.testing.expectError(error.UnsupportedStringConcat, lowerSourceToAsm(std.testing.allocator, "tests/fixtures/fail/string_concat.zag64",
        \\const c64 = @import("c64");
        \\const msg = missing ++ "b";
        \\export fn main() void {}
    , &stderr.writer));
    try std.testing.expect(std.mem.indexOf(u8, stderr.written(), "unsupported string expression: ++") != null);
}

test "negative diagnostic rejects sentinel string type" {
    var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr.deinit();

    try std.testing.expectError(error.UnsupportedStringSentinel, lowerSourceToAsm(std.testing.allocator, "tests/fixtures/fail/string_sentinel.zag64",
        \\const c64 = @import("c64");
        \\const msg: [:0]const u8 = "hello";
        \\export fn main() void {}
    , &stderr.writer));
    try std.testing.expect(std.mem.indexOf(u8, stderr.written(), "unsupported string type: sentinel") != null);
}

test "negative diagnostic rejects bad string format arguments" {
    var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr.deinit();

    try std.testing.expectError(error.UnsupportedFormatArgument, lowerSourceToAsm(std.testing.allocator, "tests/fixtures/fail/bad_string_format.zag64",
        \\const c64 = @import("c64");
        \\export fn main() void {
        \\    c64.console.print("{s}", .{1});
        \\}
    , &stderr.writer));
    try std.testing.expect(std.mem.indexOf(u8, stderr.written(), "unsupported format argument") != null);
}

test "negative diagnostic rejects unicode string escape" {
    var stderr: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer stderr.deinit();

    try std.testing.expectError(error.UnsupportedUnicodeStringEscape, lowerSourceToAsm(std.testing.allocator, "tests/fixtures/fail/unicode_string_escape.zag64",
        \\const c64 = @import("c64");
        \\const msg = "bad \u{41}";
        \\export fn main() void {
        \\    c64.console.puts(msg);
        \\}
    , &stderr.writer));
    try std.testing.expect(std.mem.indexOf(u8, stderr.written(), "8-bit only") != null);
}
