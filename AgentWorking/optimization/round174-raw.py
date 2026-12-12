import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round174');p=w/'raw';temp=Path('src/.r174_shift_raw.zig');assert not temp.exists();packet='    asl\n    tay\n    txa\n    rol\n    tax\n    tya\n';prefix='* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n';tail='    rts\n; zeropage_section_end owner=function:main kind=code\n';source='export fn main() void {}'
cases=[('double',0,'    ldx #0\n    lda $c100\n'+packet+'    clc\n    ora #0\n',True),('quadruple',1,'    ldx #0\n    lda $c100\n'+packet+packet+'    clc\n    ora #0\n',True),('live-c',2,'    ldx #0\n    lda $c100\n'+packet+'    ora #0\n',False),('live-nz',3,'    ldx #0\n    lda $c100\n'+packet+'    clc\n',False),('unknown-x',4,'    ldx $c101\n    lda $c100\n'+packet+'    clc\n    ora #0\n',False)]
code='const std=@import("std");const parser=@import("parser.zig");const pass=@import("codegen/tass64/word_shift_high_zero.zig");pub fn main(init:std.process.Init)!void{const a=init.gpa;const parsed=try parser.parseSource(a,'+json.dumps(source)+');defer parsed.deinit(a);\n'
for name,mode,body,selected in cases:
 text=prefix+body+tail;code+='{const before='+json.dumps(text)+';const after=try pass.rewrite(a,parsed.program,before);defer if(after)|v|a.free(v);if((after!=null)!='+str(selected).lower()+')return error.IncorrectSelection;try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+json.dumps(str(p/(name+'-before.asm')))+',.data=before});try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+json.dumps(str(p/(name+'-after.asm')))+',.data=after orelse before});}\n'
code+='}\n';(p/'generator.zig').write_text(code);temp.write_text(code)
try:
 env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools');r=subprocess.run(['../zeropage-tooling/bin/zig','run',str(temp),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=env,capture_output=True,text=True);(p/'generator.log').write_text(r.stdout+r.stderr);r.check_returncode()
finally:temp.unlink()
files=[Path(__file__),p/'generator.zig',p/'generator.log',p/'compare.cpp',p/'compare',Path('src/codegen/tass64/word_shift_high_zero.zig')];rows=[]
for name,mode,body,selected in cases:
 images=[]
 for phase in('before','after'):
  asm=p/(name+'-'+phase+'.asm');image=p/(name+'-'+phase+'.prg');r=subprocess.run(['../zeropage-tooling/bin/64tass','--cbm-prg','-o',str(image),str(asm)],capture_output=True,text=True);log=p/(name+'-'+phase+'-assemble.log');log.write_text(r.stdout+r.stderr);r.check_returncode();images.append(image);files.extend((asm,image,log))
 if not selected:assert images[0].read_bytes()==images[1].read_bytes()
 q=subprocess.run([str(p/'compare'),*map(str,images),str(mode)],capture_output=True,text=True);log=p/(name+'-compare.log');log.write_text(q.stdout+q.stderr);q.check_returncode();data=json.loads(q.stdout);assert data['cases']==8388608;files.append(log);rows.append(dict(name=name,selected=selected,observed=data));print(name,data,flush=True)
(p/'proof.json').write_text(json.dumps(dict(status='green',paired_cases=sum(r['observed']['cases'] for r in rows),rows=rows,method='Actual production rewrite output from independently parsed source, assembled both phases. Every incoming AX word, eight status contexts including D, four Y edges and four relocated code bases including the inserted BCC page boundary. Runtime byte input is independent of either incoming register. Exact AXYP/SP, all hardware-stack bytes, no CPU writes and exactly one unchanged input read, independent word-result/Y oracle. Positive zero-high double and adjacent general shift; live C, live NZ and unknown X retain identical original code. These are raw instruction proofs; source ownership, real callers and typed local values are separately checked.',sha256={str(f):digest(f) for f in files}),indent=2)+'\n')
