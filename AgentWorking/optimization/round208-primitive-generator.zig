const std=@import("std");
const parser=@import("parser.zig");
const pass=@import("codegen/tass64/inline_word_transfers.zig");
pub fn main(init:std.process.Init)!void{
 const a=init.gpa;
 for([_][]const u8{"adc","sbc"},0..)|op,oi|for([_]u32{0,1,129,255},0..)|k,ki|{
  const src=try std.fmt.allocPrint(a,"fn f(x:u16)u16{{return x {s} {d};}}fn run()void{{_=f(3);}}export fn main()void{{run();}}",.{if(oi==0) @as([]const u8,"+") else "-",k*256});defer a.free(src);const parsed=try parser.parseSource(a,src);defer parsed.deinit(a);
  const input=try std.fmt.allocPrint(a,"* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr run\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:run kind=code\nrun:\n    tax\n    tya\n    ; zeropage_private_parameter_store caller=run owner=f binding=x label=f_x byte=0 register=a\n    ; zeropage_private_parameter_store caller=run owner=f binding=x label=f_x byte=1 register=x\n; zeropage_inline_begin function=f\n; zeropage_word_low_zero immediate={d} op={s}\n    {s}\n    txa\n    {s} #{d}\n    tax\n    tya\n; zeropage_inline_end function=f\n    rts\n; zeropage_section_end owner=function:run kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\n    ; zeropage_elided_static_parameter owner=f binding=x label=f_x width=2\n    ; zeropage_elided_static_allocation\n; zeropage_section_end owner=function:f kind=static_frame\n",.{k*256,if(oi==0) @as([]const u8,"add") else "sub",if(oi==0) @as([]const u8,"clc") else "sec",op,k});defer a.free(input);
  const output=(try pass.rewrite(a,parsed.program,input)) orelse return error.MissingTransferRewrite;defer a.free(output);
  for([_][]const u8{input,output},0..)|text,ph|{const path=try std.fmt.allocPrint(a,"build/opt-after/round208/primitive/packet-{d}-{d}-{d}.asm",.{oi,ki,ph});defer a.free(path);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path=path,.data=text});}
 };
}
