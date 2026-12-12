const std=@import("std");
const parser=@import("parser.zig");
const pass=@import("codegen/tass64/private_local_stores.zig");
pub fn main(init:std.process.Init)!void{
 const a=init.gpa;
 for([_][]const u8{"*u8","*volatile u16","[*]volatile u8"},0..)|ty,index|{
  const use=if(index==2)"p[0]"else"p.*";
  const source_text=try std.fmt.allocPrint(a,"fn f()void{{const p:{s}=@ptrFromInt(0xc100);_={s};}}export fn main()void{{f();}}",.{ty,use});defer a.free(source_text);
  const parsed=try parser.parseSource(a,source_text);defer parsed.deinit(a);
  // Typed backend fragments, not frontend pointer-literal executions: incoming
  // AX/status are arbitrary and published as actual bytes before ALU use.
  const before="* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n    sta f_p\n    stx f_p+1\n    adc #7\n    tay\n    txa\n    adc #129\n    tax\n    tya\n    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_p:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n";
  const after=(try pass.rewriteFixedPointerLocalsWithStorage(a,parsed.program,before)) orelse return error.MissingPointerRewrite;defer a.free(after);
  for([_][]const u8{before,after},0..)|text,phase|{const path=try std.fmt.allocPrint(a,"build/opt-after/round207/primitive/pointer-{d}-{d}.asm",.{index,phase});defer a.free(path);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path=path,.data=text});}
 }
}
