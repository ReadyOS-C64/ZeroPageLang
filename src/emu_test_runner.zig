const std = @import("std");
const prg = @import("prg.zig");

const c = @cImport({
    @cInclude("zig64_peddle.h");
});

const ScreenStart = 0x0400;
const ScreenLen = 1000;
const BorderColor = 0xd020;
const KernalChrout = 0xffd2;
const KernalGetin = 0xffe4;
const KernalSetnam = 0xffbd;

const Case = struct {
    path: []const u8,
    contains: []const []const u8 = &.{},
    kernal_contains: []const []const u8 = &.{},
    border: ?u8 = null,
    expect_failure: bool = false,
};

const cases = [_]Case{
    .{ .path = "examples/small/01_border.zig64", .border = 6 },
    .{ .path = "examples/small/02_flow.zig64", .contains = &.{ "FLOW DEMO", "IF WHILE OK" } },
    .{ .path = "examples/small/03_functions.zig64", .contains = &.{ "FUNCTION DEMO", "FUNCTION OK", "TOTAL=06" } },
    .{ .path = "examples/small/04_types.zig64", .contains = &.{ "TYPES DEMO", "BOOL U8 I8 U16", "U16=0400" } },
    .{ .path = "examples/small/05_struct_fields.zig64", .contains = &.{ "STRUCT DEMO", "FIELDS OK", "X Y CH" } },
    .{ .path = "examples/small/06_module_main.zig64", .contains = &.{ "MODULE DEMO", "IMPORT CALL OK", "TOTAL=07" } },
    .{ .path = "examples/small/07_loop_control.zig64", .contains = &.{ "LOOP CONTROL DEMO", "BREAK CONTINUE OK", "X=05" } },
    .{ .path = "examples/small/08_assignment_math.zig64", .contains = &.{ "ASSIGN MATH DEMO", "SUB ASSIGN OK", "X=05" } },
    .{ .path = "examples/small/09_console_scroll.zig64", .contains = &.{ "LINE 1C", "LINE 1D", "DONE 1E" } },
    .{ .path = "examples/small/10_inline_asm.zig64", .contains = &.{ "INLINE ASM DEMO", "LABEL LOOP OK", "JSR PRESERVE OK", "ASM PARAMS OK" } },
    .{ .path = "examples/small/11_strings_petscii.zig64", .contains = &.{ "STRING DEMO", "HELLO, WORLD", "CONSOLE PUTS OK", "SETNAM OK" }, .kernal_contains = &.{"KERNAL CHROUT OK"} },
    .{ .path = "examples/small/12_mutable_strings.zig64", .contains = &.{ "MUTABLE STRING DEMO", "HELLO, MUTABLE OK", "RUNTIME APPEND", "BUFFER SETNAM OK" }, .kernal_contains = &.{"KERNAL BUFFER OK"} },
    .{ .path = "examples/small/13_string_controls.zig64", .contains = &.{ "CONTROLS DEMO", "REVERSE", "RAW BYTE: A", "BUFFER", "ASCII PROXY: OK" } },
    .{ .path = "tests/fixtures/emu/feature_scalars_assignments.zig64", .contains = &.{ "SCALARS", "05 FF 01", "0400 0401 0402" } },
    .{ .path = "tests/fixtures/emu/feature_control_flow.zig64", .contains = &.{ "CONTROL", "06 05" } },
    .{ .path = "tests/fixtures/emu/feature_functions_calls.zig64", .contains = &.{ "CALLS", "06 01 09" } },
    .{ .path = "tests/fixtures/emu/feature_nested_calls.zig64", .contains = &.{ "NESTED", "06 06 0A 09 06 06" } },
    .{ .path = "tests/fixtures/emu/feature_struct_fields.zig64", .contains = &.{ "STRUCT", "04 02 13" } },
    .{ .path = "tests/fixtures/emu/feature_strings_concat.zig64", .contains = &.{ "STRINGS", "HELLO, WORLD", "PETSCII", "ASCII PROXY: OK" } },
    .{ .path = "tests/fixtures/emu/feature_mutable_strings.zig64", .contains = &.{ "MUT STR", "MUTABLE BUFFER OK", "AFTER CLEAR" } },
    .{ .path = "tests/fixtures/emu/feature_module_main.zig64", .contains = &.{ "MODULE", "07 01" } },
    .{ .path = "tests/fixtures/emu/feature_inline_asm.zig64", .contains = &.{ "ASM", "08" }, .kernal_contains = &.{"*"}, .border = 6 },
    .{ .path = "tests/fixtures/emu/feature_c64_builtins.zig64", .contains = &.{ "CONSOLE 0B 0401", "BUILTINS", "A 0A 0400" }, .kernal_contains = &.{"KERNAL OK"}, .border = 14 },
    .{ .path = "tests/fixtures/emu/test6502_pass.zig64", .expect_failure = false },
    .{ .path = "tests/fixtures/emu/test6502_fail.zig64", .expect_failure = true },
};

pub fn main(init: std.process.Init) u8 {
    var stdout_buffer: [4096]u8 = undefined;
    var stderr_buffer: [4096]u8 = undefined;
    var stdout = std.Io.File.stdout().writer(init.io, &stdout_buffer);
    var stderr = std.Io.File.stderr().writer(init.io, &stderr_buffer);
    defer stdout.interface.flush() catch {};
    defer stderr.interface.flush() catch {};

    run(init.gpa, init.io, &stdout.interface, &stderr.interface) catch |err| {
        stderr.interface.print("emu-test failed: {s}\n", .{@errorName(err)}) catch {};
        return 1;
    };
    return 0;
}

fn run(allocator: std.mem.Allocator, io: std.Io, stdout: anytype, stderr: anytype) !void {
    try std.Io.Dir.cwd().createDirPath(io, "build/emu");

    for (cases) |case| {
        try runCase(allocator, io, case, stdout, stderr);
    }

    try stdout.print("host-emulated {d} compiler-output cases\n", .{cases.len});
}

fn runCase(allocator: std.mem.Allocator, io: std.Io, case: Case, stdout: anytype, stderr: anytype) !void {
    const name = fixtureName(case.path);
    const out_path = try std.fmt.allocPrint(allocator, "build/emu/{s}.prg", .{name});
    defer allocator.free(out_path);

    try compileFixture(allocator, io, case.path, out_path, stderr);

    const prg_file = try prg.readFile(allocator, out_path);
    defer prg_file.deinit(allocator);

    const labels_path = try std.fmt.allocPrint(allocator, "{s}.labels", .{out_path});
    defer allocator.free(labels_path);
    var labels = try Labels.load(allocator, labels_path);
    defer labels.deinit(allocator);

    var result = runPrg(allocator, prg_file.bytes, &labels) catch |err| switch (err) {
        error.Test6502Failure, error.InstructionBudgetExceeded, error.BrkEncountered => {
            if (case.expect_failure) {
                try stdout.print("expected host-emulation failure: {s}\n", .{case.path});
                return;
            }
            return err;
        },
        else => return err,
    };
    defer result.deinit(allocator);

    if (case.expect_failure) {
        try stderr.print("expected host-emulation failure but case passed: {s}\n", .{case.path});
        return error.ExpectedFailureDidNotFail;
    }

    if (case.border) |expected| {
        if (result.border != expected) {
            try stderr.print("{s}: expected border {d}, got {d}\n", .{ case.path, expected, result.border });
            return error.HostAssertionFailed;
        }
    }
    for (case.contains) |needle| {
        if (std.mem.indexOf(u8, result.screen_text, needle) == null) {
            try stderr.print("{s}: screen missing '{s}'\n{s}\n", .{ case.path, needle, result.screen_text });
            return error.HostAssertionFailed;
        }
    }
    for (case.kernal_contains) |needle| {
        if (std.mem.indexOf(u8, result.kernal_output, needle) == null) {
            try stderr.print("{s}: KERNAL output missing '{s}', got '{s}'\n", .{ case.path, needle, result.kernal_output });
            return error.HostAssertionFailed;
        }
    }

    try stdout.print("host-emulated {s}\n", .{case.path});
}

fn compileFixture(allocator: std.mem.Allocator, io: std.Io, input: []const u8, out_path: []const u8, stderr: anytype) !void {
    const argv = [_][]const u8{ "./zig-out/bin/zig64c", "compile", input, "-o", out_path };
    const result = try std.process.run(allocator, io, .{ .argv = &argv });
    defer allocator.free(result.stdout);
    defer allocator.free(result.stderr);
    if (result.term != .exited or result.term.exited != 0) {
        try stderr.print("compile failed for {s}\nstdout:\n{s}\nstderr:\n{s}\n", .{ input, result.stdout, result.stderr });
        return error.CompileFailed;
    }
}

fn fixtureName(path: []const u8) []const u8 {
    const base = std.fs.path.basename(path);
    return if (std.mem.endsWith(u8, base, ".zig64")) base[0 .. base.len - ".zig64".len] else base;
}

const Labels = struct {
    bytes: []u8,
    map: std.StringHashMap(u16),
    hooks: std.AutoHashMap(u16, []const u8),

    fn load(allocator: std.mem.Allocator, path: []const u8) !Labels {
        const bytes = try std.Io.Dir.cwd().readFileAlloc(std.Options.debug_io, path, allocator, .limited(1024 * 1024));
        errdefer allocator.free(bytes);
        var map = std.StringHashMap(u16).init(allocator);
        errdefer map.deinit();
        var hooks = std.AutoHashMap(u16, []const u8).init(allocator);
        errdefer hooks.deinit();

        var lines = std.mem.splitScalar(u8, bytes, '\n');
        while (lines.next()) |line| {
            var parts = std.mem.tokenizeAny(u8, line, " \t\r");
            const kind = parts.next() orelse continue;
            if (!std.mem.eql(u8, kind, "al")) continue;
            const addr_text = parts.next() orelse continue;
            const raw_label = parts.next() orelse continue;
            const label = if (std.mem.startsWith(u8, raw_label, ".")) raw_label[1..] else raw_label;
            const addr = try std.fmt.parseInt(u16, addr_text, 16);
            try map.put(label, addr);
            if (std.mem.startsWith(u8, label, "zig64_test6502_")) {
                try hooks.put(addr, label);
            }
        }

        return .{ .bytes = bytes, .map = map, .hooks = hooks };
    }

    fn deinit(self: *Labels, allocator: std.mem.Allocator) void {
        self.hooks.deinit();
        self.map.deinit();
        allocator.free(self.bytes);
    }

    fn get(self: *const Labels, name: []const u8) ?u16 {
        return self.map.get(name);
    }

    fn hook(self: *const Labels, addr: u16) ?[]const u8 {
        return self.hooks.get(addr);
    }
};

const RunResult = struct {
    screen_text: []u8,
    kernal_output: []u8,
    border: u8,

    fn deinit(self: RunResult, allocator: std.mem.Allocator) void {
        allocator.free(self.screen_text);
        allocator.free(self.kernal_output);
    }
};

const TestState = struct {
    allocator: std.mem.Allocator,
    hit_counts: std.AutoHashMap(u16, u32),
    kernal_output: std.ArrayList(u8) = .empty,
    keyboard: []const u8 = &.{},
    keyboard_index: usize = 0,
    passed: bool = false,
    failed: bool = false,

    fn init(allocator: std.mem.Allocator) TestState {
        return .{ .allocator = allocator, .hit_counts = .init(allocator) };
    }

    fn deinit(self: *TestState) void {
        self.hit_counts.deinit();
        self.kernal_output.deinit(self.allocator);
    }
};

fn runPrg(allocator: std.mem.Allocator, bytes: []const u8, labels: *const Labels) !RunResult {
    const parsed = try prg.read(bytes);
    const machine = c.zig64_peddle_create() orelse return error.EmulatorCreateFailed;
    defer c.zig64_peddle_destroy(machine);

    c.zig64_peddle_clear_memory(machine);
    c.zig64_peddle_load(machine, parsed.load_address, parsed.payload.ptr, parsed.payload.len);
    c.zig64_peddle_reset(machine);
    c.zig64_peddle_set_sp(machine, 0xff);
    c.zig64_peddle_set_pc(machine, labels.get("main") orelse 0x080d);

    var state = TestState.init(allocator);
    defer state.deinit();

    const exit = labels.get("zig64_test_exit");
    var budget: usize = 1_000_000;
    while (budget > 0) : (budget -= 1) {
        const regs = c.zig64_peddle_regs(machine);
        const pc: u16 = @intCast(regs.pc);
        if (exit != null and pc == exit.?) break;
        if (state.passed) break;
        if (state.failed) return error.Test6502Failure;

        const opcode = c.zig64_peddle_read(machine, pc);
        if (opcode == 0x00) return error.BrkEncountered;
        if (opcode == 0x20) {
            const target = read16(machine, pc +% 1);
            if (target == KernalChrout) {
                try state.kernal_output.append(allocator, screenDecode(@intCast(regs.a)));
                c.zig64_peddle_set_pc(machine, pc + 3);
                continue;
            }
            if (target == KernalGetin) {
                const value: u8 = if (state.keyboard_index < state.keyboard.len) blk: {
                    const ch = state.keyboard[state.keyboard_index];
                    state.keyboard_index += 1;
                    break :blk ch;
                } else 0;
                c.zig64_peddle_set_a(machine, value);
                c.zig64_peddle_set_pc(machine, pc + 3);
                continue;
            }
            if (target == KernalSetnam) {
                c.zig64_peddle_set_pc(machine, pc + 3);
                continue;
            }
            if (labels.hook(target)) |label| {
                try handleTest6502Hook(machine, &state, label, regs);
                c.zig64_peddle_set_pc(machine, pc + 3);
                continue;
            }
        }

        c.zig64_peddle_step_instruction(machine);
    } else {
        return error.InstructionBudgetExceeded;
    }

    return .{
        .screen_text = try readScreenText(allocator, machine),
        .kernal_output = try state.kernal_output.toOwnedSlice(allocator),
        .border = c.zig64_peddle_read(machine, BorderColor),
    };
}

fn handleTest6502Hook(machine: *c.Zig64Peddle, state: *TestState, label: []const u8, regs: c.Zig64PeddleRegs) !void {
    const prefix = "zig64_test6502_";
    const body = label[prefix.len..];
    if (std.mem.startsWith(u8, body, "mark_")) {
        return;
    }
    if (std.mem.startsWith(u8, body, "snapshot_")) {
        return;
    }
    if (std.mem.startsWith(u8, body, "hit_")) {
        const id = try parseHookPart(body["hit_".len..]);
        const result = try state.hit_counts.getOrPut(id);
        if (!result.found_existing) result.value_ptr.* = 0;
        result.value_ptr.* += 1;
        return;
    }
    if (std.mem.startsWith(u8, body, "expect_hit_count_")) {
        const parts = try parseHookParts(body["expect_hit_count_".len..], 2);
        const actual = state.hit_counts.get(parts[0]) orelse 0;
        if (actual != parts[1]) return error.Test6502Failure;
        return;
    }
    if (std.mem.startsWith(u8, body, "expect_a_")) return expectReg(body["expect_a_".len..], regs.a);
    if (std.mem.startsWith(u8, body, "expect_x_")) return expectReg(body["expect_x_".len..], regs.x);
    if (std.mem.startsWith(u8, body, "expect_y_")) return expectReg(body["expect_y_".len..], regs.y);
    if (std.mem.startsWith(u8, body, "expect_sp_")) return expectReg(body["expect_sp_".len..], regs.sp);
    if (std.mem.startsWith(u8, body, "expect_p_")) {
        const parts = try parseHookParts(body["expect_p_".len..], 3);
        if ((regs.p & @as(u8, @intCast(parts[1] & 0xff))) != @as(u8, @intCast(parts[2] & 0xff))) return error.Test6502Failure;
        return;
    }
    if (std.mem.startsWith(u8, body, "expect_mem_u8_")) {
        const parts = try parseHookParts(body["expect_mem_u8_".len..], 3);
        if (c.zig64_peddle_read(machine, parts[1]) != @as(u8, @intCast(parts[2] & 0xff))) return error.Test6502Failure;
        return;
    }
    if (std.mem.startsWith(u8, body, "expect_mem_u16_")) {
        const parts = try parseHookParts(body["expect_mem_u16_".len..], 3);
        if (read16(machine, parts[1]) != parts[2]) return error.Test6502Failure;
        return;
    }
    if (std.mem.startsWith(u8, body, "expect_stack_u8_")) {
        const parts = try parseHookParts(body["expect_stack_u8_".len..], 3);
        const addr: u16 = 0x0100 + @as(u16, @intCast((@as(u16, regs.sp) + 1 + parts[1]) & 0xff));
        if (c.zig64_peddle_read(machine, addr) != @as(u8, @intCast(parts[2] & 0xff))) return error.Test6502Failure;
        return;
    }
    if (std.mem.eql(u8, body, "pass")) {
        state.passed = true;
        return;
    }
    if (std.mem.startsWith(u8, body, "fail_")) {
        state.failed = true;
        return;
    }
    return error.UnknownTest6502Hook;
}

fn expectReg(text: []const u8, actual: anytype) !void {
    const parts = try parseHookParts(text, 2);
    _ = parts[0];
    if (@as(u16, @intCast(actual)) != parts[1]) return error.Test6502Failure;
}

fn parseHookPart(text: []const u8) !u16 {
    return std.fmt.parseInt(u16, text, 16);
}

fn parseHookParts(text: []const u8, comptime count: usize) ![count]u16 {
    var out: [count]u16 = undefined;
    var it = std.mem.splitScalar(u8, text, '_');
    for (0..count) |i| {
        out[i] = try parseHookPart(it.next() orelse return error.InvalidTest6502Hook);
    }
    return out;
}

fn read16(machine: *c.Zig64Peddle, addr: u16) u16 {
    return @as(u16, c.zig64_peddle_read(machine, addr)) | (@as(u16, c.zig64_peddle_read(machine, addr +% 1)) << 8);
}

fn readScreenText(allocator: std.mem.Allocator, machine: *c.Zig64Peddle) ![]u8 {
    var out = try allocator.alloc(u8, (40 + 1) * 25);
    var index: usize = 0;
    for (0..25) |row| {
        for (0..40) |col| {
            out[index] = screenDecode(c.zig64_peddle_read(machine, ScreenStart + @as(u16, @intCast(row * 40 + col))));
            index += 1;
        }
        out[index] = '\n';
        index += 1;
    }
    return out;
}

fn screenDecode(code: u8) u8 {
    return switch (code) {
        1...26 => 'A' + code - 1,
        32...95 => code,
        else => '.',
    };
}
