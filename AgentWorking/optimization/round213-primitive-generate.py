import json,os,subprocess,sys
from pathlib import Path
w=Path('build/opt-after/round213');out=w/'primitive';prefix='* = $2000\nzeropage_stack_sp = $f7\nzeropage_stack_fp = $f9\n; zeropage_section_begin owner=function:main kind=code\nmain:\n';suffix='    rts\n; zeropage_section_end owner=function:main kind=code\n';source='memory {region frames:c64 at 0xc800 size 256;stack in frames;image prg {address_limit=0xc000;}} fn f(p:u8)callconv(.stack)u8{return p;} export fn main()void{_=f(7);}';records=[]
def add(name,kind,body):records.append(dict(name=name,kind=kind,before=prefix+body+suffix))
save='    pha\n    lda #11\n    sta zeropage_stack_sp\n    lda #0\n    sta zeropage_stack_fp\n    pla\n'
add('return-y','packets',save+'    sta $c810\n    stx $c811\n    tay\n')
add('return-x','packets',save+'    sty $c810\n    ldx #9\n')
add('return-flags','packets',save+'    beq zero\n    sta $c810\nzero:\n    ldy #0\n')
add('return-eight','packets','    pha\n'+''.join(f'    lda #{i*31}\n    sta ${0xc810+i:04x}\n'for i in range(8))+'    pla\n    tay\n')
for address in(0xc805,0xc8ff):add(f'high-{address:x}','packets',f'    txa\n    iny\n    sta ${address:04x}\n    lda $c802\n')
for h in(0,3,8):
 for lo in(3,255):add(f'bias-h{h}-l{lo}','bias',f'    ldx #0\n    lda $c802\n    clc\n    adc #{lo}\n    pha\n    txa\n    adc #{h}\n    tax\n    pla\n')
for h,tail in [(3,'    ldy #3\n'),(8,'')]:add(f'bias-y-h{h}','bias',f'    ldx #0\n    lda $c802\n    clc\n    adc #5\n    tay\n    txa\n    adc #{h}\n    tax\n    tya\n    sta $c810\n    stx $c811\n    clc\n    clv\n    ora #0\n'+tail)
raw='''const std=@import("std");const parser=@import("parser.zig");const packets=@import("codegen/tass64/stack_register_packets.zig");const bias=@import("codegen/tass64/stack_byte_bias.zig");
fn emit(init:std.process.Init,name:[]const u8,input:[]const u8,kind:bool)!void{const a=init.gpa;const p=try parser.parseSource(a,SOURCE);defer p.deinit(a);const result=(try(if(kind)bias.rewrite(a,p.program,input)else packets.rewrite(a,p.program,input))) orelse return error.ExpectedPrimitive;defer a.free(result);const before=try std.fmt.allocPrint(a,"build/opt-after/round213/primitive/{s}-before.asm",.{name});defer a.free(before);const after=try std.fmt.allocPrint(a,"build/opt-after/round213/primitive/{s}-after.asm",.{name});defer a.free(after);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path=before,.data=input});try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path=after,.data=result});}
pub fn main(init:std.process.Init)!void{\n'''.replace('SOURCE',json.dumps(source))
for r in records:raw+='try emit(init,'+json.dumps(r['name'])+','+json.dumps(r['before'])+','+('true'if r['kind']=='bias'else'false')+');\n'
raw+='}\n';shim=Path('src/.r213_primitive.zig');shim.write_text(raw);(out/'generator.zig').write_text(raw);(out/'cases.json').write_text(json.dumps(records,indent=2)+'\n');q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(shim),'--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(out/'generator.log').write_text(q.stdout+q.stderr);q.check_returncode();print(len(records),'actual backend packet selections generated')
