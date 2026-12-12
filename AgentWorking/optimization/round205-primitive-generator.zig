const std=@import("std");
const parser=@import("parser.zig");
const pass=@import("codegen/tass64/.r205_commute_probe.zig");
pub fn main(init:std.process.Init)!void{
 const a=init.gpa;
 const program=try parser.parseSource(a,"fn f()callconv(.static)void{}export fn main()void{f();}");defer program.deinit(a);
 for([_][]const u8{"adc","and","ora","eor"})|op|for(1..3)|width|for([_][]const u8{"carry","clc","sec","literal"})|style|{
  const literal=std.mem.eql(u8,style,"literal");
  const prefix=if(literal)if(width==1)"    lda #7\n"else"    ldx #129\n    lda #7\n" else if(width==1)"    sta f_b\n"else"    sta f_b\n    stx f_b+1\n";
  const high=if(width==1)""else"    ldx f_a+1\n";
  const flag=if(std.mem.eql(u8,style,"clc"))"    clc\n"else if(std.mem.eql(u8,style,"sec"))"    sec\n"else"";
  const lo=if(literal)"#7"else"f_b";const hi=if(literal)"#129"else"f_b+1";
  const second=if(width==1)try a.dupe(u8,"")else try std.fmt.allocPrint(a,"    tay\n    txa\n    {s} {s}\n    tax\n    tya\n",.{op,hi});defer a.free(second);
  const data=if(width==1)".byte 0"else".word 0";
  const before=try std.fmt.allocPrint(a,"* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n{s}{s}    lda f_a\n{s}    {s} {s}\n{s}    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_a:\n    {s}\nf_b:\n    {s}\n; zeropage_section_end owner=function:f kind=static_frame\n",.{prefix,high,flag,op,lo,second,data,data});defer a.free(before);
  const after=(try pass.rewrite(a,program.program,before)) orelse return error.MissingCommute;defer a.free(after);
  for([_][]const u8{before,after},0..)|text,ph|{const path=try std.fmt.allocPrint(a,"build/opt-after/round205/primitive/{s}-{d}-{s}-{d}.asm",.{op,width,style,ph});defer a.free(path);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path=path,.data=text});}
 };
}
