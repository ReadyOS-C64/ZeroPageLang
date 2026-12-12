const std = @import("std");
const parser = @import("parser.zig");
const pass = @import("codegen/tass64/private_local_stores.zig");
pub fn main(init: std.process.Init) !void {
    const a = init.gpa;
    for ([_][]const u8{ "byte", "word" }, 0..) |name, index| {
        const source_text = if (index == 0) "fn leaf(value:u8)u8{return value;}export fn main()void{_=leaf(7);}" else "fn leaf(value:u16)u16{return value;}export fn main()void{_=leaf(7);}";
        const parsed = try parser.parseSource(a, source_text);
        defer parsed.deinit(a);
        const head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    sta leaf_value\n";
        const high = if (index == 0) "" else "    stx leaf_value+1\n";
        // Backend fixtures deliberately consume incoming carry/decimal/status.
        // They test transform equivalence, not frontend integer semantics.
        const body = if (index == 0) "    ror\n    adc #7\n    eor #129\n" else "    adc #7\n    tay\n    txa\n    adc #129\n    tax\n    tya\n";
        const data = if (index == 0) ".byte 0" else ".word 0";
        const before = try std.fmt.allocPrint(a, "{s}{s}; zeropage_inline_begin function=leaf\n{s}; zeropage_inline_end function=leaf\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:leaf kind=static_frame\nleaf_value:\n    {s}\n; zeropage_section_end owner=function:leaf kind=static_frame\n", .{head,high,body,data});
        defer a.free(before);
        const after = (try pass.rewriteLateParametersWithStorage(a, parsed.program, before)) orelse return error.MissingRewrite;
        defer a.free(after);
        for ([_][]const u8{before,after},0..) |text,phase| {
            const path = try std.fmt.allocPrint(a,"build/opt-after/round206/primitive/{s}-{s}.asm",.{name,if(phase==0) "before" else "after"});
            defer a.free(path);
            try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path=path,.data=text});
        }
    }
}
