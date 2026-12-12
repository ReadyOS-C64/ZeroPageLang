from pathlib import Path
p=Path('src/codegen/tass64/.r211_local_probe.zig')
p.write_text(p.read_text()+r'''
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
    for ([_][]const u8{"i16", "usize"}) |ty| {
        const src = try std.mem.replaceOwned(u8, test_a, scalar_source, "u16", ty);
        defer test_a.free(src);
        try scalarCheck(src, scalar_head ++ scalar_packet ++ scalar_tail, true);
    }
}
test "late scalar locals reject partial assignments reads escapes and foreign entry" {
    for ([_][2][]const u8{
        .{"    clc\n", "    sta leaf_adjusted\n    clc\n"},
        .{"    asl\n", "    stx leaf_adjusted+1\n    asl\n"},
        .{"    asl\n", "    lda leaf_adjusted+1\n    asl\n"},
        .{"    asl\n", "    inc leaf_adjusted\n    asl\n"},
        .{"    stx leaf_adjusted+1\n", "    nop\n    stx leaf_adjusted+1\n"},
        .{"    stx leaf_adjusted+1\n", "    sty leaf_adjusted+1\n"},
        .{"    sta leaf_adjusted\n", "    stx leaf_adjusted\n"},
        .{"main:\n", "main:\n    jmp interior\n"},
        .{"    asl\n", "interior:\n    asl\n"},
        .{"    rts\n; zeropage_section_end owner=function:main", "    nop\n; zeropage_section_end owner=function:main"},
        .{"    rts\n; zeropage_section_end owner=function:leaf", "    nop\n; zeropage_section_end owner=function:leaf"},
        .{"    asl\n", "; zeropage_private_parameter_store caller=leaf owner=other binding=x label=other_x byte=0 memory=leaf_adjusted\n    asl\n"},
        .{"    asl\n", "address = leaf_adjusted\n    asl\n"},
        .{"leaf_adjusted:\n", "alias:\nleaf_adjusted:\n"},
    }) |r| {
        // An unreferenced interior label itself is harmless; make it an external address escape.
        var text = try std.mem.replaceOwned(u8, test_a, scalar_head ++ scalar_packet ++ scalar_tail, r[0], r[1]);
        defer test_a.free(text);
        if (std.mem.eql(u8, r[1], "interior:\n    asl\n")) {
            const changed = try std.mem.concat(test_a, u8, &.{text, "escaped = interior\n"});
            test_a.free(text);
            text = changed;
        }
        try scalarCheck(scalar_source, text, false);
    }
    for ([_][2][]const u8{
        .{"fn leaf", "export fn leaf"},
        .{"fn leaf(value:u16)u16", "fn leaf(value:u16)callconv(.static)u16"},
        .{"var adjusted:u16=value;", "var adjusted:u16=value;const p:*u16=&adjusted;_=p.*;"},
        .{"var adjusted:u16=value;", "var adjusted:u16=leaf(value);"},
    }) |r| {
        const src = try std.mem.replaceOwned(u8, test_a, scalar_source, r[0], r[1]);
        defer test_a.free(src);
        try scalarCheck(src, scalar_head ++ scalar_packet ++ scalar_tail, false);
    }
}
''')
