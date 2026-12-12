"""Assemble actual compiler-pass primitive pairs and run independent NMOS grids."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from run_call_calibration import command_tool
w=Path('build/opt-after/round197');out=w/'primitive';out.mkdir(exist_ok=True);shim=Path('src/.r197_primitive.zig');assert not shim.exists()
profiles=[]
for name,kind,body in [
 ('reload-a',0,'    lda f_v\n    lda f_v\n    ldx #9\n'),
 ('reload-x',1,'    ldx f_v\n    ldx f_v\n    lda #9\n'),
 ('reload-y',2,'    ldy f_v\n    ldy f_v\n    lda #9\n'),
 ('keep-carry',3,'    lda f_v\n    cmp #7\n    lda f_v\n    ldx #9\n'),
 ('store-a',4,'    lda f_v\n    sta f_v+1\n    lda f_v+1\n    ldx #9\n'),
 ('store-x',5,'    ldx f_v\n    stx f_v+1\n    ldx f_v+1\n    lda #9\n'),
 ('store-y',6,'    ldy f_v\n    sty f_v+1\n    ldy f_v+1\n    lda #9\n'),
 ('transfer',7,'    ldx f_v\n    txa\n    lda f_v\n    ldx #9\n'),
 ('word-high',8,'    lda f_v+1\n    lda f_v+1\n    ldx #9\n'),
 ('keep-device',9,'    lda $d020\n    ldx f_v\n    ldx f_v\n    lda #9\n'),
 ('three-loads',10,'    ldx f_v\n    ldx f_v\n    ldx f_v\n    lda #9\n')]:profiles.append((name,kind,body,6 if kind==10 else 3,8 if kind==10 else 4))
head='* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n';tail='    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_v:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n'
source='const std=@import("std");const parser=@import("parser.zig");const pass=@import("codegen/tass64/register_values.zig");pub fn main(init:std.process.Init)!void {const a=init.gpa;const parsed=try parser.parseSource(a,"fn f(v:u16)u16{return v;}export fn main()void{_=f(7);}");defer parsed.deinit(a);\n'
for name,_,body,_,_ in profiles:
 raw=head+body+tail;source+=' {const before='+json.dumps(raw)+';const after=(try pass.rewriteReloads(a,parsed.program,before)) orelse return error.MissingRewrite;defer a.free(after);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+json.dumps(str(out/(name+'-before.asm')))+',.data=before});try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+json.dumps(str(out/(name+'-after.asm')))+',.data=after});}\n'
source+='}\n';generated=out/'generator.zig';generated.write_text(source);shim.write_text(source);env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools',SDKROOT='/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk')
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(shim),'-lc','--sysroot',env['SDKROOT'],'--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],capture_output=True,text=True,env=env);(out/'generator.log').write_text(q.stdout+q.stderr);q.check_returncode()
finally:shim.unlink()
sys.path.insert(0,str(w/'native'));from reload_audit import shape
files=[Path(__file__),w/'primitive-check.cpp',generated,out/'generator.log',Path('src/codegen/tass64/register_values.zig')];rows=[];plan=[str(len(profiles))]
import re
def labels(p):return {m[2]:int(m[1],16)for line in Path(str(p)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))}
for name,kind,_,saved,cycles in profiles:
 images=[];labs=[];edits=shape((out/(name+'-before.asm')).read_text(),(out/(name+'-after.asm')).read_text())
 for phase in('before','after'):
  asm=out/(name+'-'+phase+'.asm');raw=asm.read_text().splitlines(keepends=True);point_lines={r['old_line']if phase=='before'else r['new_line']for r in edits['drops']};annotated=''.join((f'zeropage_r197_point_{i}:\n'if i in point_lines else'')+line for i,line in enumerate(raw));annotated_path=out/(name+'-'+phase+'-annotated.asm');annotated_path.write_text(annotated);prg=asm.with_suffix('.prg');files.append(annotated_path);q=subprocess.run([str(command_tool('ZEROPAGE_64TASS','64tass','64tass')),'--m65xx','--cbm-prg','--vice-labels','-l',str(prg)+'.labels','-o',str(prg),str(annotated_path)],capture_output=True,text=True);log=asm.with_suffix('.log');log.write_text(q.stdout+q.stderr);q.check_returncode();files.extend((asm,prg,Path(str(prg)+'.labels'),log));images.append(prg);labs.append(labels(prg))
 plan.append(' '.join(map(str,[name,kind,*images,*[l['f']for l in labs],*[l['f_v']for l in labs],saved,cycles,len(edits['drops'])])));
 for r in edits['drops']:
  arg=r['arg'];off=1 if arg.endswith('+1')else 0;plan.append(' '.join(map(str,[labs[0][f"zeropage_r197_point_{r['old_line']}"],labs[0]['f_v']+off,labs[1][f"zeropage_r197_point_{r['new_line']}"],labs[1]['f_v']+off,r['register']])))
 rows.append(dict(name=name,kind=kind,bytes_saved=saved,cycles_saved=cycles))
planfile=out/'plan.txt';planfile.write_text('\n'.join(plan)+'\n');files.append(planfile);binary=w/'primitive-check';command=[str(command_tool('CXX','clang++','clang++')),'-std=c++20','-O2','-Ithird_party/peddle',str(w/'primitive-check.cpp'),*map(str,sorted(Path('third_party/peddle/Peddle').glob('*.cpp'))),'-o',str(binary)];q=subprocess.run(command,env=env,capture_output=True,text=True);build=out/'build.log';build.write_text(q.stdout+q.stderr);q.check_returncode();run=subprocess.run([str(binary),str(planfile)],capture_output=True,text=True);log=out/'run.log';log.write_text(run.stdout+run.stderr);run.check_returncode();files.extend((binary,build,log,Path('third_party/peddle/zeropage_peddle.cpp'),*sorted(Path('third_party/peddle/Peddle').glob('*.cpp'))))
(out/'proof.json').write_text(json.dumps(dict(status='green',paired_cases=720896,families=rows,build_command=command,method='Actual production pass generates11 reload pairs. Every byte/status pair executes at four rotating SP contexts, not a full SP Cartesian product. Independently verify endpoint raw CPU/flags/SP,256 hardware bytes and both owned data bytes. Each deleted physical owned read has an exact old instruction PC and equal-value actual new register anchor. Every certificate must execute exactly once (twice for the two-deletion family); remaining physical read/write callbacks and read-to-clear MMIO state/count remain exact. Store forwarding, all three destinations, transfers, source word high bytes, carry preservation and simultaneous NZ demand are covered.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(run.stdout,end='')
