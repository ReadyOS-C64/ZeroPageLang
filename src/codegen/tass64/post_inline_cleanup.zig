const std = @import("std");
const ast = @import("../../ast.zig");
const dead = @import("dead_cpu_results.zig");
const registers = @import("register_values.zig");

/// One bounded cleanup after a successful late inline. The moved body can kill
/// an argument transfer and expose an owned reload. Both existing passes keep
/// their source consumers, observer gates and complete physical flag proofs.
/// The caller keeps this out of unchanged images; no fixed-point loop is needed.
pub fn rewrite(a: std.mem.Allocator, program: ast.Program, assembly: []const u8) !?[]u8 {
    var result = try dead.rewrite(a, program, assembly);
    errdefer if (result) |text| a.free(text);
    if (try registers.rewriteReloads(a, program, result orelse assembly)) |text| {
        if (result) |prior| a.free(prior);
        result = text;
    }
    return result;
}

const parser = @import("../../parser.zig");
const ta = std.testing.allocator;
const source = "fn outer(value:u16)u16{return inner(value);}fn inner(input:u16)u16{return input;}export fn main()void{_=outer(7);}";
const head =
    \\* = $2000
    \\; zeropage_section_begin owner=function:outer kind=code
    \\outer:
    \\    lda outer_value
    \\    ldx #0
    \\    sta inner_input
    \\    stx inner_input+1
    \\
;
const tail =
    \\    asl
    \\; zeropage_inline_end function=inner
    \\    rts
    \\; zeropage_section_end owner=function:outer kind=code
    \\; zeropage_section_begin owner=function:outer kind=static_frame
    \\outer_value:
    \\    .word 0
    \\; zeropage_section_end owner=function:outer kind=static_frame
    \\; zeropage_section_begin owner=function:inner kind=static_frame
    \\inner_input:
    \\    .word 0
    \\inner_delta:
    \\    .word 0
    \\; zeropage_section_end owner=function:inner kind=static_frame
    \\
;
const publications =
    \\    ; zeropage_private_local_store owner=inner binding=delta label=inner_delta byte=0 register=a
    \\    ; zeropage_private_local_store owner=inner binding=delta label=inner_delta byte=1 register=x
    \\
;

test "post inline cleanup exposes an owned reload and retains complete source words" {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const input = head ++ "    txa\n; zeropage_inline_begin function=inner\n    lda inner_input\n" ++ publications ++ tail;
    const result = (try rewrite(ta, parsed.program, input)) orelse return error.ExpectedCleanup;
    defer ta.free(result);
    try std.testing.expectEqualStrings(head ++ "; zeropage_inline_begin function=inner\n" ++ publications ++ tail, result);
    // The two-pass sequence is sufficient; a second invocation is inert here.
    try std.testing.expect((try rewrite(ta, parsed.program, result)) == null);
}

test "post inline cleanup retains source and physical consumers of the transfer" {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const observed = head ++ "    txa\n; zeropage_inline_begin function=inner\n" ++ publications ++ "    lda inner_input\n" ++ tail;
    try std.testing.expect((try rewrite(ta, parsed.program, observed)) == null);
    const called = head ++ "    txa\n    jsr callee\n; zeropage_inline_begin function=inner\n    lda inner_input\n" ++ publications ++ tail ++ "; zeropage_section_begin owner=function:callee kind=code\ncallee:\n    rts\n; zeropage_section_end owner=function:callee kind=code\n";
    try std.testing.expect((try rewrite(ta, parsed.program, called)) == null);
}

test "post inline cleanup keeps unknown source boundaries physical flags and alias clobbers" {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const unknown = head ++ "    txa\n; zeropage_future_consumer register=a\n; zeropage_inline_begin function=inner\n    lda inner_input\n" ++ publications ++ tail;
    try std.testing.expect((try rewrite(ta, parsed.program, unknown)) == null);
    const flags = head ++ "; zeropage_inline_begin function=inner\n    lda inner_input\n    beq done\ndone:\n" ++ publications ++ tail;
    try std.testing.expect((try rewrite(ta, parsed.program, flags)) == null);
    const clobber = head ++ "    inc inner_input\n; zeropage_inline_begin function=inner\n    lda inner_input\n" ++ publications ++ tail;
    try std.testing.expect((try rewrite(ta, parsed.program, clobber)) == null);
}

test "post inline cleanup retains public module inline asm and observer barriers" {
    const parsed = try parser.parseSource(ta, source);
    defer parsed.deinit(ta);
    const input = head ++ "    txa\n; zeropage_inline_begin function=inner\n    lda inner_input\n" ++ publications ++ tail;
    var program = parsed.program;
    program.zeropage_module = .{ .id = "external", .abi = 1 };
    try std.testing.expect((try rewrite(ta, program, input)) == null);
    try std.testing.expect((try rewrite(ta, parsed.program, input ++ "; inline asm\n")) == null);
    try std.testing.expect((try rewrite(ta, parsed.program, input ++ "address:\n    .word outer\n")) == null);
    const exported = try parser.parseSource(ta, "export fn outer(value:u16)u16{return inner(value);}fn inner(input:u16)u16{return input;}export fn main()void{_=outer(7);}");
    defer exported.deinit(ta);
    try std.testing.expect((try rewrite(ta, exported.program, input)) == null);
}
