import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round176');p=w/'raw';temp=Path('src/.r176_raw.zig');assert not temp.exists()
head='* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n    ldx $c101\n    lda $c100\n    ldy #241\n';tail='    rts\n; zeropage_section_end owner=function:main kind=code\n; zeropage_section_begin owner=compiler kind=scratch\ntmp:\n    .word 0\n; zeropage_section_end owner=compiler kind=scratch\n'
cases=[(name,'    st'+register+' tmp\n    ld'+register+' tmp\n'+suffix,selected) for name,register,suffix,selected in [('a','a','    ora #0\n',True),('x','x','    ora #0\n',True),('y','y','    ora #0\n',True),('live-nz','x','',False)]]
code='const std=@import("std");const parser=@import("parser.zig");const pass=@import("codegen/tass64/scratch_reloads.zig");pub fn main(init:std.process.Init)!void{const a=init.gpa;const parsed=try parser.parseSource(a,"export fn main() void {}");defer parsed.deinit(a);\n'
for name,body,selected in cases:
 text=head+body+tail;code+='{const before='+json.dumps(text)+';const after=try pass.rewrite(a,parsed.program,before);defer if(after)|v|a.free(v);if((after!=null)!='+str(selected).lower()+')return error.Selection;try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+json.dumps(str(p/(name+'-before.asm')))+',.data=before});try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+json.dumps(str(p/(name+'-after.asm')))+',.data=after orelse before});}\n'
code+='}';generator=p/'generator.zig';generator.write_text(code);temp.write_text(code)
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(temp),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'),capture_output=True,text=True);log=p/'generator.log';log.write_text(q.stdout+q.stderr);q.check_returncode()
finally:temp.unlink()
files=[Path(__file__),generator,log,p/'compare.cpp',p/'compare',p/'build.log',Path('src/codegen/tass64/scratch_reloads.zig')];rows=[]
for name,body,selected in cases:
 images=[];labels=[]
 for phase in('before','after'):
  asm=p/(name+'-'+phase+'.asm');image=p/(name+'-'+phase+'.prg');lab=Path(str(image)+'.labels');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(lab),'-o',str(image),str(asm)],capture_output=True,text=True);log=p/(name+'-'+phase+'-assemble.log');log.write_text(q.stdout+q.stderr);q.check_returncode();images.append(image);files.extend((asm,image,lab,log));labels.append({m[2]:int(m[1],16)for line in lab.read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))})
 plan=p/(name+'.txt');plan.write_text(' '.join(map(str,[* [l['main'] for l in labels],0xc100,0xc100,10,0,0,0,0,0,0,0,0,1,0]))+'\n'+' '.join(map(str,[* [l['tmp'] for l in labels],2]))+'\n0 0 0 0\n0\n')
 q=subprocess.run([str(p/'compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=p/(name+'-compare.log');log.write_text(q.stdout+q.stderr);q.check_returncode();observed=json.loads(q.stdout);assert observed['cases']==524288 and observed['gain_range']==([4,4]if selected else[0,0])
 assert images[0].stat().st_size-images[1].stat().st_size==(3 if selected else 0)
 files.extend((plan,log));rows.append(dict(name=name,selected=selected,observed=observed));print(name,observed,flush=True)
(p/'proof.json').write_text(json.dumps(dict(status='green',paired_cases=sum(r['observed']['cases']for r in rows),decimal_cases=1048576,rows=rows,method='Actual production-function output assembled in both phases for A/X/Y store/reload pairs and live-NZ fallback. Each of65536 input words runs under eight explicit status contexts (four D-set), with four hardware SP contexts. Independent seed-word oracle, exact AXYP/SP, all ordinary memory outside image plus mapped scratch, every hardware byte and ordered hardware bus access. No internal JSR so no return-byte identity is used. All stores remain. Three-byte/four-cycle saving only for dead-NZ packets; live-NZ images remain byte-identical.',sha256={str(f):digest(f)for f in files}),indent=2)+'\n')
