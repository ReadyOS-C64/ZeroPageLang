from pathlib import Path
w=Path('build/opt-after/round211/primitive')
text=r'''const std=@import("std");const parser=@import("parser.zig");const commute=@import("codegen/tass64/.r211_commute_probe.zig");const scalar=@import("codegen/tass64/.r211_local_probe.zig");const carry=@import("codegen/tass64/.r211_carry_probe.zig");
fn emit(init:std.process.Init,name:[]const u8,src:[]const u8,body:[]const u8,mode:u8)!void{
 const a=init.gpa;const p=try parser.parseSource(a,src);defer p.deinit(a);const out=(try switch(mode){0=>commute.rewrite(a,p.program,body),1=>scalar.rewriteLateScalarLocalsWithStorage(a,p.program,body),else=>carry.rewrite(a,p.program,body)}) orelse return error.MissingRewrite;defer a.free(out);
 for([_][]const u8{body,out},0..)|s,ph|{const path=try std.fmt.allocPrint(a,"build/opt-after/round211/primitive/{s}-{d}.asm",.{name,ph});defer a.free(path);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path=path,.data=s});}
}
pub fn main(init:std.process.Init)!void{const a=init.gpa;
 const head="* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr run\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:run kind=code\nrun:\n";
 const tail="    rts\n; zeropage_section_end owner=function:run kind=code\n";
 for([_][]const u8{"adc","and","ora","eor"},0..)|op,oi|for([_][]const u8{"","    clc\n","    sec\n"},0..)|c,ci|{
 const name=try std.fmt.allocPrint(a,"a-{d}-{d}",.{oi,ci});defer a.free(name);const body=try std.fmt.allocPrint(a,"{s}    stx run_right+1\n    lda run_left+1\n{s}    {s} run_right+1\n{s}; zeropage_section_begin owner=function:run kind=static_frame\nrun_left:\n    .word 0\nrun_right:\n    .word 0\n; zeropage_section_end owner=function:run kind=static_frame\n",.{head,c,op,tail});defer a.free(body);try emit(init,name,"fn run(left:u16,right:u16)u16{return left+right;}export fn main()void{_=run(1,2);}",body,0);
 }
 const sb=try std.fmt.allocPrint(a,"{s}    sta run_adjusted\n    stx run_adjusted+1\n    clc\n    adc #1\n    sta run_adjusted\n    stx run_adjusted+1\n    asl\n    sta run_adjusted\n    stx run_adjusted+1\n{s}; zeropage_section_begin owner=function:run kind=static_frame\nrun_adjusted:\n    .word 0\n; zeropage_section_end owner=function:run kind=static_frame\n",.{head,tail});defer a.free(sb);try emit(init,"b","fn run(value:u16)u16{var adjusted:u16=value;adjusted+=1;adjusted*=2;return adjusted;}export fn main()void{_=run(3);}",sb,1);
 for([_]bool{false,true},0..)|via_x,shape|for([_]u32{0,1,9,121,127,128,153,255},0..)|k,ki|{
 const name=try std.fmt.allocPrint(a,"c-{d}-{d}",.{shape,ki});defer a.free(name);const src=try std.fmt.allocPrint(a,"fn f(x:u16)u16{{return x+{d};}}fn run(i:u8,rhs:u8)u16{{return f(@as(u16,i)+rhs);}}export fn main()void{{_=run(3,7);}}",.{k*256});defer a.free(src);
 const body=try std.fmt.allocPrint(a,"{s}{s}    lda run_i\n    clc\n    adc run_rhs\n    tay\n{s}    adc #0\n    ; zeropage_value_cleanup inline_word_transfer\n    ; zeropage_value_cleanup inline_word_transfer\n    ; zeropage_private_parameter_store caller=run owner=f binding=x label=f_x byte=0 register=y\n    ; zeropage_private_parameter_store caller=run owner=f binding=x label=f_x byte=1 register=a\n; zeropage_inline_begin function=f\n; zeropage_word_low_zero immediate={d} op=add\n    clc\n    ; zeropage_value_cleanup inline_word_transfer\n    adc #{d}\n    tax\n    tya\n; zeropage_inline_end function=f\n{s}; zeropage_section_begin owner=function:run kind=static_frame\nrun_i:\n    .byte 0\nrun_rhs:\n    .byte 0\n; zeropage_section_end owner=function:run kind=static_frame\n; zeropage_section_begin owner=function:f kind=static_frame\n    ; zeropage_elided_static_parameter owner=f binding=x label=f_x width=2\n    ; zeropage_elided_static_allocation\n; zeropage_section_end owner=function:f kind=static_frame\n",.{head,if(via_x) @as([]const u8,"    ldx #0\n")else "",if(via_x) @as([]const u8,"    txa\n")else "    lda #0\n",k*256,k,tail});defer a.free(body);try emit(init,name,src,body,2);
 }
}
'''
p=Path('src/.r211_generator.zig');assert not p.exists();p.write_text(text);(w/'generator.zig').write_text(text)
