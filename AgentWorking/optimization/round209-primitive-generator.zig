const std=@import("std");const parser=@import("parser.zig");const pass=@import("codegen/tass64/readonly_argument_loads.zig");
const source_text = "fn f(x:u16,y:u16)u16{return x+y;}fn run()u16{var state:u16=3;var i:u16=4;state=f(state,i);return state;}export fn main()void{_=run();}";
const head = "* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr run\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:run kind=code\nrun:\n";
const packet = "    ldx run_state+1\n    lda run_state\n    ; zeropage_private_parameter_store caller=run owner=f binding=x label=f_x byte=0 register=a\n    ; zeropage_private_parameter_store caller=run owner=f binding=x label=f_x byte=1 register=x\n    ldx #0\n    lda run_i\n";
const tail = "; zeropage_inline_begin function=f\n    clc\n    adc run_state\n    tay\n    txa\n    adc run_state+1\n    tax\n    tya\n; zeropage_inline_end function=f\n    rts\n; zeropage_section_end owner=function:run kind=code\n; zeropage_section_begin owner=function:run kind=static_frame\nrun_state:\n    .word 0\nrun_i:\n    .word 0\n; zeropage_section_end owner=function:run kind=static_frame\n; zeropage_section_begin owner=function:f kind=static_frame\n    ; zeropage_readonly_parameter_alias caller=run owner=f binding=x label=f_x actual=run_state width=2\n    ; zeropage_elided_static_parameter owner=f binding=x label=f_x width=2\n    ; zeropage_elided_static_allocation\n; zeropage_section_end owner=function:f kind=static_frame\n";
pub fn main(init:std.process.Init)!void{
 const a=init.gpa;
 for([_][]const u8{"u16","u8"},0..)|ty,ti|for([_][]const u8{"0","255"},0..)|k,ki|{
  const source_key=try std.fmt.allocPrint(a,"var i:{s}",.{ty});defer a.free(source_key);const src=try std.mem.replaceOwned(u8,a,source_text,"var i:u16",source_key);defer a.free(src);const parsed=try parser.parseSource(a,src);defer parsed.deinit(a);
  const flag=try std.fmt.allocPrint(a,"    ldx #{s}\n",.{k});defer a.free(flag);const first=try std.mem.replaceOwned(u8,a,head++packet++tail,"    ldx #0\n",flag);defer a.free(first);
  const nextcell=try std.fmt.allocPrint(a,"run_i:\n    .{s} 0\n",.{if(ti==0) @as([]const u8,"word") else "byte"});defer a.free(nextcell);const before=try std.mem.replaceOwned(u8,a,first,"run_i:\n    .word 0\n",nextcell);defer a.free(before);
  const after=(try pass.rewrite(a,parsed.program,before)) orelse return error.MissingReadonlyLoadRewrite;defer a.free(after);
  for([_][]const u8{before,after},0..)|text,ph|{const path=try std.fmt.allocPrint(a,"build/opt-after/round209/primitive/packet-{d}-{d}-{d}.asm",.{ti,ki,ph});defer a.free(path);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path=path,.data=text});}
 };
}
