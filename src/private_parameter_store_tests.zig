const std = @import("std");
const parser = @import("parser.zig");
const pass = @import("codegen/tass64/private_local_stores.zig");
const a = std.testing.allocator;
const source = "fn f(p:u16) u16 {return p+1;} export fn main() void {_=f(7);}";
const head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n";
const arg = "    lda $c100\n    ldx $c101\n    sta f_p\n    stx f_p+1\n";
const inline_body = "; zeropage_inline_begin function=f\n    clc\n    adc #1\n    pha\n    txa\n    adc #0\n    tax\n    pla\n; zeropage_inline_end function=f\n";
const end = "    rts\n; zeropage_section_end owner=function:main kind=code\n";
const data = "; zeropage_section_begin owner=function:f kind=static_frame\nf_p:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
fn check(text: []const u8, body: []const u8, objects: []const u8, reclaim: bool, count: usize) !void {
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ head, body, end, objects });
    defer a.free(input);
    const result = if (reclaim) try pass.rewriteWithStorage(a, parsed.program, input) else try pass.rewrite(a, parsed.program, input);
    defer if (result) |v| a.free(v);
    if (count == 0) {
        try std.testing.expect(result == null);
        return;
    }
    const output = result orelse return error.ExpectedPrivateParameterElision;
    try std.testing.expectEqual(count, std.mem.count(u8, output, "; zeropage_private_parameter_store caller=main owner=f binding=p label=f_p "));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, output, "    sta f_p\n"));
    try std.testing.expectEqual(@as(usize, 0), std.mem.count(u8, output, "    stx f_p+1\n"));
    try std.testing.expectEqual(@as(usize, if (reclaim) 1 else 0), std.mem.count(u8, output, "; zeropage_elided_static_parameter owner=f binding=p label=f_p "));
    if (!reclaim) try std.testing.expect(std.mem.indexOf(u8, output, "f_p:\n    .word 0") != null);
    // A store/allocation marker is the only permitted textual change. Keep
    // every producer, original source label, flag operation and stack event.
    var old = std.mem.splitScalar(u8, input, '\n');
    var new = std.mem.splitScalar(u8, output, '\n');
    while (old.next()) |line| {
        const after = new.next() orelse return error.MissingLine;
        if (std.mem.eql(u8, line, after)) continue;
        try std.testing.expect(std.mem.startsWith(u8, after, "    ; zeropage_private_parameter_store ") or std.mem.startsWith(u8, after, "    ; zeropage_elided_static_parameter ") or std.mem.eql(u8, after, "    ; zeropage_elided_static_allocation"));
    }
    try std.testing.expect(new.next() == null);
}
test "private inlined word parameter retains logical caller publications with optional storage reclaim" {
    try check(source, arg ++ inline_body, data, false, 2);
    try check(source, arg ++ inline_body, data, true, 2);
}
test "private inlined byte parameter is typed and preserved under live flags" {
    const text = "fn f(p:u8) u8 {return p;} export fn main() void {_=f(7);}";
    const body = "    lda $c100\n    sta f_p\n; zeropage_inline_begin function=f\n    php\n    pla\n; zeropage_inline_end function=f\n";
    const objects = "; zeropage_section_begin owner=function:f kind=static_frame\nf_p:\n    .byte 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
    try check(text, body, objects, true, 1);
}
test "private parameter elision requires no actual entry address or explicit ABI root" {
    try check("export fn f(p:u16) u16 {return p;} export fn main() void {_=f(7);}", arg ++ inline_body, data, true, 0);
    try check("fn f(p:u16) callconv(.static) u16 {return p;} export fn main() void {_=f(7);}", arg ++ inline_body, data, true, 0);
    try check(source, arg ++ inline_body, data ++ "; zeropage_section_begin owner=function:f kind=code\nf:\n    rts\n; zeropage_section_end owner=function:f kind=code\n", true, 0);
    try check(source, arg ++ "    jsr f\n" ++ inline_body, data, true, 0);
}
test "private parameter elision requires exactly one genuine inlined site and complete publication" {
    try check(source, arg, data, true, 0);
    try check(source, arg ++ inline_body ++ inline_body, data, true, 0);
    try check(source, "    sta f_p\n" ++ inline_body, data, true, 0);
    try check(source, arg ++ "    sta f_p\n" ++ inline_body, data, true, 0);
    try check(source, inline_body ++ arg, data, true, 0);
    try check(source, arg ++ "; inline asm\n" ++ inline_body ++ "; end inline asm\n", data, true, 0);
}
test "private parameter elision keeps any direct indexed RMW address or alias use" {
    for ([_][]const u8{ "    lda f_p\n", "    adc f_p+1\n", "    inc f_p\n", "    lda f_p,y\n", "    lda #<f_p\n" }) |read| {
        const body = try std.mem.concat(a, u8, &.{ arg, read, inline_body });
        defer a.free(body);
        try check(source, body, data, true, 0);
    }
    try check(source, arg ++ inline_body, data ++ "alias = f_p\n", true, 0);
    try check(source, arg ++ inline_body, "; zeropage_section_begin owner=function:f kind=static_frame\nalias:\nf_p:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n", true, 0);
}
test "private parameter elision retains observers and unknown memory effects" {
    for ([_][]const u8{ "    lda (unknown),y\n", "    tsx\n", "    jsr opaque\n" }) |effect| {
        const body = try std.mem.concat(a, u8, &.{ effect, arg, inline_body });
        defer a.free(body);
        try check(source, body, data, true, 0);
    }
    for ([_][]const u8{ "0x2000", "0x0100" }) |address| {
        const text = try std.fmt.allocPrint(a, "fn f(p:u16) u16 {{return p+1;}} export fn main() void {{const x:*volatile u8=@ptrFromInt({s});_=x.*;_=f(7);}}", .{address});
        defer a.free(text);
        try check(text, arg ++ inline_body, data, true, 0);
    }
}
test "private parameter elision does not reclaim padding or oversized object geometry" {
    const objects = "; zeropage_section_begin owner=function:f kind=static_frame\nf_p:\n    .word 0,0\n; zeropage_section_end owner=function:f kind=static_frame\n";
    const parsed = try parser.parseSource(a, source);
    defer parsed.deinit(a);
    const input = head ++ arg ++ inline_body ++ end ++ objects;
    const result = (try pass.rewriteWithStorage(a, parsed.program, input)) orelse return error.ExpectedStores;
    defer a.free(result);
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, result, "; zeropage_private_parameter_store "));
    try std.testing.expect(std.mem.indexOf(u8, result, "f_p:\n    .word 0,0") != null);
}

const byte_source = "fn f(p:u8) u8 {if(p<64){return p+1;}return p+2;} export fn main() void {_=f(7);}";
const byte_data = "; zeropage_section_begin owner=function:f kind=static_frame\nf_p:\n    .byte 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
const real_body = "; zeropage_section_begin owner=function:f kind=code\nf:\n    cmp #64\n    bcs high\n    clc\n    adc #1\n    rts\nhigh:\n    clc\n    adc #2\n    rts\n; zeropage_section_end owner=function:f kind=code\n";
fn checkReal(text: []const u8, caller: []const u8, callee: []const u8, objects: []const u8, expected: bool) !void {
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const input = try std.mem.concat(a, u8, &.{ head, caller, end, callee, objects });
    defer a.free(input);
    const result = try pass.rewriteRealParametersWithStorage(a, parsed.program, input);
    defer if (result) |v| a.free(v);
    if (!expected) return std.testing.expect(result == null);
    const output = result orelse return error.ExpectedRealParameterElision;
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, output, "; zeropage_private_parameter_store caller=main owner=f binding=p label=f_p byte=0 register="));
    try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, output, "; zeropage_elided_static_parameter owner=f binding=p label=f_p width=1"));
    // Retain the real call/entry, both return paths, arbitrary register and
    // flag producers and every physical stack operation. Only the certified
    // store and exact allocation may become non-emitting source markers.
    var before = std.mem.splitScalar(u8, input, '\n');
    var after = std.mem.splitScalar(u8, output, '\n');
    var changes: usize = 0;
    while (before.next()) |line| {
        const replacement = after.next() orelse return error.MissingLine;
        if (std.mem.eql(u8, line, replacement)) continue;
        try std.testing.expect(std.mem.startsWith(u8, replacement, "    ; zeropage_private_parameter_store ") or
            std.mem.startsWith(u8, replacement, "    ; zeropage_elided_static_parameter ") or
            std.mem.eql(u8, replacement, "    ; zeropage_elided_static_allocation"));
        changes += 1;
    }
    try std.testing.expect(after.next() == null);
    try std.testing.expectEqual(@as(usize, 3), changes);
}
test "private real call unread byte preserves incoming register flags and branched return ABI" {
    for ([_][]const u8{ "    lda $c100\n    sta f_p\n    jsr f\n", "    ldx $c100\n    stx f_p\n    jsr f\n", "    ldy $c100\n    sty f_p\n    jsr f\n", "    lda $c100\n    pha\n    pla\n    sta f_p\n    jsr f\n" }) |caller| {
        try checkReal(byte_source, caller, real_body, byte_data, true);
    }
}
test "private real call byte requires unique closed actual entry and adjacent publication" {
    const caller = "    lda $c100\n    sta f_p\n    jsr f\n";
    for ([_][]const u8{
        "    lda $c100\n    sta f_p\n    nop\n    jsr f\n",
        "    lda $c100\n    sta f_p\nentry:\n    jsr f\n",
        "    lda $c100\n    sta f_p\n    jsr f\n    jsr f\n",
        "    lda $c100\n    sta f_p\n    jmp f\n",
        "    lda $c100\n    sta f_p\n    jsr f\n    lda #<f\n",
        "    lda $c100\n    sta f_p\n    jsr f\n; zeropage_inline_begin function=f\n; zeropage_inline_end function=f\n",
        "    lda $c100\n    sta f_p\n    sta f_p\n    jsr f\n",
        "    jsr f\n    sta f_p\n",
    }) |bad| try checkReal(byte_source, bad, real_body, byte_data, false);
    try checkReal(byte_source, caller, real_body ++ real_body, byte_data, false);
    try checkReal(byte_source, caller, "", byte_data, false);
    try checkReal(byte_source, caller, real_body, byte_data ++ "addr:\n    .word f\n", false);
    try checkReal(byte_source, "; inline asm\n" ++ caller ++ "; end inline asm\n", real_body, byte_data, false);
}
test "private real call unread byte rejects reads aliases mutations roots and observers" {
    const caller = "    lda $c100\n    sta f_p\n    jsr f\n";
    for ([_][]const u8{ "    lda f_p\n", "    cmp f_p\n", "    inc f_p\n", "    lda #<f_p\n", "    ldx #0\n    lda f_p,x\n", "    sta f_p\n" }) |use| {
        const body = try std.mem.replaceOwned(u8, a, real_body, "    cmp #64\n", use);
        defer a.free(body);
        try checkReal(byte_source, caller, body, byte_data, false);
    }
    try checkReal(byte_source, caller, real_body, byte_data ++ "alias = f_p\n", false);
    try checkReal(byte_source, caller, real_body, "; zeropage_section_begin owner=function:f kind=static_frame\nalias:\nf_p:\n    .byte 0\n; zeropage_section_end owner=function:f kind=static_frame\n", false);
    for ([_][]const u8{
        "export fn f(p:u8) u8 {return p;} export fn main() void {_=f(7);}",
        "fn f(p:u8) callconv(.static) u8 {return p;} export fn main() void {_=f(7);}",
        "fn f(p:u8) u8 {return p;} export fn main() void {const p:*volatile u8=@ptrFromInt(0x2000);_=p.*;_=f(7);}",
        "fn f(p:u8) u8 {return p;} export fn main() void {const p:*volatile u8=@ptrFromInt(0x0100);_=p.*;_=f(7);}",
    }) |text| try checkReal(text, caller, real_body, byte_data, false);
    try checkReal(byte_source, "    lda (unknown),y\n" ++ caller, real_body, byte_data, false);
    try checkReal(byte_source, "    tsx\n" ++ caller, real_body, byte_data, false);
}

test "real parameter backend prunes after incoming entry loads have forwarded" {
    const text =
        \\memory { region inputs: c64 at 0xc100 size 3; image prg { address_limit=0xc000; } }
        \\fn f(total:u16,p:u8) u16 {if(p<64){return total+3;}if(p<160){return total+0x100;}return total+0x200;}
        \\export fn main() void {const total:*volatile u16=@ptrFromInt(0xc100);const p:*volatile u8=@ptrFromInt(0xc102);_=f(total.*,p.*);}
    ;
    const parsed = try parser.parseSource(a, text);
    defer parsed.deinit(a);
    const output = try @import("codegen/tass64/pipeline.zig").emitProgram(a, parsed.program);
    defer a.free(output);
    try std.testing.expect(std.mem.indexOf(u8, output, "\nf:\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "    jsr f\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "; zeropage_private_parameter_store caller=main owner=f binding=p label=f_p byte=0 register=a\n    jsr f\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "; zeropage_elided_static_parameter owner=f binding=p label=f_p width=1") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "\nf_p:\n") == null);
}
