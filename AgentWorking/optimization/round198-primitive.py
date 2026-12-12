"""Assemble actual compiler-pass primitive pairs and run independent NMOS grids."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from run_call_calibration import command_tool
w=Path('build/opt-after/round198');out=w/'primitive';out.mkdir(exist_ok=True);shim=Path('src/.r198_primitive.zig');assert not shim.exists()
profiles=[]
ops=['lda #7','ldx #7','ldy #7','adc #7','sbc #7','and #7','ora #7','eor #7','cmp #7','cpx #7','cpy #7','tax','tay','txa','tya','inx','dex','iny','dey','asl','lsr','rol','ror','clc','sec','clv']
cleanup='    lda #11\n    ldx #22\n    ldy #33\n    clc\n    clv\n'
for kind,op in enumerate(ops):profiles.append((op.split()[0],kind,'    '+op+'\n'+cleanup,2 if ' #'in op else 1,2))
profiles.extend([('chain',26,'    lda #9\n    tax\n    inx\n    txa\n    and #0\n'+cleanup,7,10),('keep-device',27,'    lda $d020\n    tax\n    inx\n    txa\n    and #0\n'+cleanup,5,8),('keep-store',28,'    lda #165\n    sta f_v\n    tax\n'+cleanup,1,2)])
head='* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n';tail='    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_v:\n    .word 0\n; zeropage_section_end owner=function:f kind=static_frame\n'
source='const std=@import("std");const parser=@import("parser.zig");const pass=@import("codegen/tass64/dead_cpu_results.zig");pub fn main(init:std.process.Init)!void {const a=init.gpa;const parsed=try parser.parseSource(a,"fn f(v:u16)u16{return v;}export fn main()void{_=f(7);}");defer parsed.deinit(a);\n'
for name,_,body,_,_ in profiles:
 raw=head+body+tail;source+=' {const before='+json.dumps(raw)+';const after=(try pass.rewrite(a,parsed.program,before)) orelse return error.MissingRewrite;defer a.free(after);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+json.dumps(str(out/(name+'-before.asm')))+',.data=before});try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+json.dumps(str(out/(name+'-after.asm')))+',.data=after});}\n'
source+='}\n';generated=out/'generator.zig';generated.write_text(source);shim.write_text(source);env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools',SDKROOT='/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk')
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(shim),'-lc','--sysroot',env['SDKROOT'],'--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],capture_output=True,text=True,env=env);(out/'generator.log').write_text(q.stdout+q.stderr);q.check_returncode()
finally:shim.unlink()
files=[Path(__file__),w/'primitive-check.cpp',generated,out/'generator.log',Path('src/codegen/tass64/dead_cpu_results.zig')];rows=[];plan=[str(len(profiles))]
import re
def labels(p):return {m[2]:int(m[1],16)for line in Path(str(p)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))}
for name,kind,_,saved,cycles in profiles:
 images=[];labs=[]
 for phase in('before','after'):
  asm=out/(name+'-'+phase+'.asm');prg=asm.with_suffix('.prg');q=subprocess.run([str(command_tool('ZEROPAGE_64TASS','64tass','64tass')),'--m65xx','--cbm-prg','--vice-labels','-l',str(prg)+'.labels','-o',str(prg),str(asm)],capture_output=True,text=True);log=asm.with_suffix('.log');log.write_text(q.stdout+q.stderr);q.check_returncode();files.extend((asm,prg,Path(str(prg)+'.labels'),log));images.append(prg);labs.append(labels(prg))
 plan.append(' '.join(map(str,[name,kind,*images,*[l['f']for l in labs],*[l['f_v']for l in labs],saved,cycles])));rows.append(dict(name=name,kind=kind,bytes_saved=saved,cycles_saved=cycles))
planfile=out/'plan.txt';planfile.write_text('\n'.join(plan)+'\n');files.append(planfile);binary=w/'primitive-check';command=[str(command_tool('CXX','clang++','clang++')),'-std=c++20','-O2','-Ithird_party/peddle',str(w/'primitive-check.cpp'),*map(str,sorted(Path('third_party/peddle/Peddle').glob('*.cpp'))),'-o',str(binary)];q=subprocess.run(command,env=env,capture_output=True,text=True);build=out/'build.log';build.write_text(q.stdout+q.stderr);q.check_returncode();run=subprocess.run([str(binary),str(planfile)],capture_output=True,text=True);log=out/'run.log';log.write_text(run.stdout+run.stderr);run.check_returncode();files.extend((binary,build,log,Path('third_party/peddle/zeropage_peddle.cpp'),*sorted(Path('third_party/peddle/Peddle').glob('*.cpp'))))
(out/'proof.json').write_text(json.dumps(dict(status='green',paired_cases=1900544,families=rows,build_command=command,method='Actual production pass generates29 pure-result pairs. Every byte/status pair executes with four rotating SP contexts, including wrap, not a full SP Cartesian product.26 opcode families cover immediate loads/logical/arithmetic/comparisons, copies, index updates, accumulator shifts/rotates and flag definitions. Real subsequent definitions kill every removed output. Chained deletions, retained read-to-clear MMIO and retained owned stores are included. Endpoint A/X/Y/P/SP has an independent constant/flag oracle; all256 hardware bytes, owned data and every exposed data read/write event remain exact. Arbitrary decimal status inputs are included; no arithmetic result/flag approximation is used.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(run.stdout,end='')
