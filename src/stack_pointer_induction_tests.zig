const std = @import("std");
const parser = @import("parser.zig");
const pipeline = @import("codegen/tass64/pipeline.zig");
const pass = @import("codegen/tass64/byte_bound_induction.zig");
const a = std.testing.allocator;
fn source() ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(std.testing.io, "examples/benchmarks/calls/nested_stack.zp64", a, .limited(65536));
}

fn original(from: ?[]const u8, to: []const u8, accept: bool) !void {
    const text = try source();
    defer a.free(text);
    try check(text, from, to, accept);
}

fn check(text: []const u8, from: ?[]const u8, to: []const u8, accept: bool) !void {
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const raw = try pipeline.emitBeforeSingleCallLeaf(a, parsed.program);
    defer a.free(raw);
    if (from) |needle| try std.testing.expect(std.mem.indexOf(u8, raw, needle) != null);
    const input = if (from) |needle| try std.mem.replaceOwned(u8, a, raw, needle, to) else try a.dupe(u8, raw);
    defer a.free(input);
    const output = try pass.rewrite(a, parsed.program, input);
    defer if (output) |value| a.free(value);
    try std.testing.expectEqual(accept, output != null);
    if (output) |value| {
        try std.testing.expect(std.mem.indexOf(u8, value, "zeropage_byte_bound counter=workload_run_i high=0") != null);
        try std.testing.expect(std.mem.indexOf(u8, value, "    stx workload_run_i+1\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, value, "workload_run_i:\n    .word 0\n") != null);
        try std.testing.expect(std.mem.indexOf(u8, value, "    inc workload_run_i\n    clv\n") != null);
    }
}

test "pointer induction follows emitted nested pointer and saved link packets" {
    try original(null, "", true);
}

test "pointer induction rejects forged initialization and parent link data" {
    try original("    lda #$c8\n    sta zeropage_stack_sp+1\n", "    lda #0\n    sta zeropage_stack_sp+1\n", false);
    try original("    lda zeropage_stack_fp+1\n    sta (zeropage_stack_sp),y\n", "    lda #0\n    sta (zeropage_stack_sp),y\n", false);
}

test "pointer induction rejects unknown Y and pointer equates" {
    try original("    ldy #$06\n    lda (zeropage_stack_fp),y\n", "    ldy workload_run_count\n    lda (zeropage_stack_fp),y\n", false);
    try original("zeropage_stack_sp = $f7", "zeropage_stack_sp = $f8", false);
}

test "pointer induction rejects foreign recursive and malformed trap controls" {
    try original("    jsr workload_mix\n", "    jsr foreign\n", false);
    try original("    jsr workload_mix\n", "    jsr workload_update\n", false);
    try original("    brk\n    jmp zeropage_stack_overflow_trap\n", "    brk\n    nop\n    jmp zeropage_stack_overflow_trap\n", false);
}

test "pointer induction accepts page crossing exact fit and alternate pointer pair" {
    const text = try source();
    defer a.free(text);
    const placed = try std.mem.replaceOwned(u8, a, text, "at 0xc800 size 256", "at 0xc8fd size 20");
    defer a.free(placed);
    const configured = try std.mem.replaceOwned(u8, a, placed, "stack in frames;", "stack in frames zp sp 0xe0 fp 0xe2;");
    defer a.free(configured);
    try check(configured, null, "", true);
}

test "pointer induction requires the exact emitted unsigned split guard" {
    try original("    bcc while_0_body\n", "    bcs while_0_body\n", false);
    try original("    jmp while_0_done\n", "    jmp while_0_body\n", false);
}

test "pointer induction follows both static and active stack caller contexts" {
    const text = try source();
    defer a.free(text);
    const mixed = try std.mem.replaceOwned(u8, a, text, "export fn main() void { benchmark(); }", "fn relay(value:u16) callconv(.stack) void {benchmark();_=value;}\nexport fn main() void {benchmark();relay(1);}");
    defer a.free(mixed);
    try check(mixed, null, "", true);
}
