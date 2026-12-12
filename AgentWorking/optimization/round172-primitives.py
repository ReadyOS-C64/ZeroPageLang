import json,os,re,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import digest
w=Path('build/opt-after/round172');p=w/'primitives';temp=Path('src/.r172_word_packet_primitives.zig');assert not temp.exists()
commute='    sta $c820\n    stx $c821\n    ldx $c811\n    lda $c810\n    clc\n    adc $c820\n    tay\n    txa\n    adc $c821\n    tax\n    tya\n'
double='    sta $c820\n    stx $c821\n    clc\n    adc $c820\n    tay\n    txa\n    adc $c821\n    tax\n    tya\n'
cases=[('commute',0,commute,True),('double-dead',1,double+'    clv\n',True),('double-live',2,double,False),('chain-live-last',3,double+double,True),('commute-literal',4,commute.replace('ldx $c811','ldx #$80').replace('lda $c810','lda #$ff'),True)]
cases += [('mixed-high-zero',5,commute.replace('ldx $c811','ldx #0'),True),('mixed-low-ff',6,commute.replace('lda $c810','lda #$ff'),True),('mixed-high-80',7,commute.replace('ldx $c811','ldx #$80'),True)]
source='memory {region frames:c64 at 0xc800 size 256;stack in frames;image prg {address_limit=0xc000;}} fn f() callconv(.stack) void{} export fn main() void{f();}'
head='zeropage_stack_sp = $f7\nzeropage_stack_fp = $f9\n* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    jsr f\n    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=function:f kind=code\nf:\n'
tail='    rts\n; zeropage_section_end owner=function:f kind=code\n'
def z(s):return json.dumps(str(s))
code='const std=@import("std");const parser=@import("parser.zig");const pass=@import("codegen/tass64/word_add_packets.zig");pub fn main(init:std.process.Init)!void{const a=init.gpa;const parsed=try parser.parseSource(a,'+z(source)+');defer parsed.deinit(a);\n'
for name,mode,body,changed in cases:
 code+='{const before='+z(head+body+tail)+';const result=try pass.rewrite(a,parsed.program,before);defer if(result)|v|a.free(v);if((result!=null)!='+str(changed).lower()+')return error.UnexpectedSelection;try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+z(p/(name+'-before.asm'))+',.data=before});try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+z(p/(name+'-after.asm'))+',.data=result orelse before});}\n'
code+='}\n';(p/'generator.zig').write_text(code);temp.write_text(code)
env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools');zig=os.environ.get('ZEROPAGE_ZIG','../zeropage-tooling/bin/zig');tass=os.environ.get('ZEROPAGE_64TASS','../zeropage-tooling/bin/64tass');files=[Path(__file__),p/'generator.zig',p/'compare.cpp',p/'compare',Path('src/codegen/tass64/word_add_packets.zig')];rows=[]
try:
 r=subprocess.run([zig,'run',str(temp),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=env,capture_output=True,text=True);(p/'generator.log').write_text(r.stdout+r.stderr);assert r.returncode==0,r.stderr
finally:temp.unlink()
for name,mode,body,changed in cases:
 images=[];entries=[]
 for phase in ('before','after'):
  asm=p/(name+'-'+phase+'.asm');prg=p/(name+'-'+phase+'.prg');labels=p/(name+'-'+phase+'.labels');r=subprocess.run([tass,'--cbm-prg','--vice-labels','--labels='+str(labels),'-o',str(prg),str(asm)],capture_output=True,text=True);(p/(name+'-'+phase+'-tass.log')).write_text(r.stdout+r.stderr);assert r.returncode==0,r.stderr;entries.append(next(int(m[1],16)for line in labels.read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.f',line))));images.append(prg);files.extend((asm,prg,labels))
 r=subprocess.run([str(p/'compare'),*map(str,images),*map(str,entries),str(mode)],capture_output=True,text=True);(p/(name+'-compare.log')).write_text(r.stdout+r.stderr);assert r.returncode==0,r.stderr;result=json.loads(r.stdout);assert result['cases']==(2097152 if mode==0 else 1052672 if mode>=5 else 65536);assert result['gain_range']==([0,0]if mode==2 else[6,6]if mode in(1,3)else[8,8]);rows.append(dict(name=name,mode=mode,changed=changed,observed=result));print(name,result,flush=True)
(p/'proof.json').write_text(json.dumps(dict(status='green',paired_cases=sum(r['observed']['cases']for r in rows),rows=rows,method='Assemble actual before/after output from the production word packet pass. Exhaust every AX word against sixteen independent source-word edges in both roles, plus every word for dead/live-V doubling, adjacent doubling with demanded final V, a signed-edge literal word, and all AX words against sixteen source edges plus every dynamic source byte against sixteen AX edges for mixed high-zero/high-80/low-FF source words. Independent modular-result and C/V/low-NZ oracle, exact full A/X/Y/P/SP, ordered writes and all 256 arena bytes. D-clear, varied initial flags/Y. These are raw instruction semantic/performance tests; source-frame ownership and real calling contexts are separately covered by the whole-compiler native suite.',sha256={str(q):digest(q)for q in files}),indent=2)+'\n')
