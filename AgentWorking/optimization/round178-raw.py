import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round178');p=w/'raw';temp=Path('src/.r178_raw.zig');alias=Path('src/codegen/tass64/.r178_word_before.zig');assert not temp.exists()and not alias.exists()
head='* = $2000\n; zeropage_section_begin owner=function:main kind=code\nmain:\n';tail='    rts\n; zeropage_section_end owner=function:main kind=code\n';bridge='    pha\n    txa\n    and #0\n    tax\n    pla\n';stack='    asl\n    pha\n    txa\n    rol\n    tax\n    pla\n';y='    asl\n    tay\n    txa\n    rol\n    tax\n    tya\n'
cases=[]
for mode,name in enumerate(('known-mask','unknown-mask','known-mask-shift','unknown-mask-shift','unknown-mask-y','known-mask-twice','unknown-then-mask','nonzero-high-mask')):
 setup=('    ldx $c101\n' if mode in(1,3,4,6) else'    ldx #1\n'if mode==7 else'    ldx #0\n')+'    lda $c100\n'
 body=setup+('    and #127\n'if mode in(2,3,4)else'')+bridge+(stack if mode in(2,3)else y if mode==4 else bridge if mode in(5,6)else'');cases.append((name,mode,head+body+tail,mode not in(1,7)))
code='const std=@import("std");const parser=@import("parser.zig");const old=@import("codegen/tass64/.r178_word_before.zig");const new=@import("codegen/tass64/word_shift_high_zero.zig");pub fn main(init:std.process.Init)!void{const a=init.gpa;const parsed=try parser.parseSource(a,"export fn main() void {}");defer parsed.deinit(a);\n'
for name,mode,text,selected in cases:
 code+='{const original='+json.dumps(text)+';const before=try old.rewrite(a,parsed.program,original);defer if(before)|v|a.free(v);const staged=try new.rewrite(a,parsed.program,original);defer if(staged)|v|a.free(v);const mask=try new.rewriteZeroHighMasks(a,parsed.program,staged orelse original);defer if(mask)|v|a.free(v);const after=mask orelse staged orelse original;const before_text=before orelse original;if(std.mem.eql(u8,before_text,after)=='+str(selected).lower()+')return error.Selection;try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+json.dumps(str(p/(name+'-before.asm')))+',.data=before_text});try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+json.dumps(str(p/(name+'-after.asm')))+',.data=after});}\n'
code+='}';generator=p/'generator.zig';generator.write_text(code);temp.write_text(code);alias.write_bytes((w/'word_shift_high_zero-before.zig').read_bytes())
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(temp),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'),capture_output=True,text=True);log=p/'generator.log';log.write_text(q.stdout+q.stderr);q.check_returncode()
finally:temp.unlink();alias.unlink()
files=[Path(__file__),generator,log,p/'compare.cpp',p/'compare',p/'build.log',w/'word_shift_high_zero-before.zig',Path('src/codegen/tass64/word_shift_high_zero.zig')];rows=[]
for name,mode,text,selected in cases:
 images=[]
 for phase in('before','after'):
  asm=p/(name+'-'+phase+'.asm');image=p/(name+'-'+phase+'.prg');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','-o',str(image),str(asm)],capture_output=True,text=True);log=p/(name+'-'+phase+'-assemble.log');log.write_text(q.stdout+q.stderr);q.check_returncode();images.append(image);files.extend((asm,image,log))
 if not selected:assert images[0].read_bytes()==images[1].read_bytes()
 q=subprocess.run([str(p/'compare'),*map(str,images),str(mode)],capture_output=True,text=True);log=p/(name+'-compare.log');log.write_text(q.stdout+q.stderr);q.check_returncode();observed=json.loads(q.stdout);assert observed['cases']==1048576;files.append(log);rows.append(dict(name=name,selected=selected,observed=observed));print(name,observed,flush=True)
(p/'proof.json').write_text(json.dumps(dict(status='green',paired_cases=sum(r['observed']['cases']for r in rows),decimal_cases=4194304,rows=rows,method='Actual independent R177 and R178 production transformation output, including new late mask cleanup, independently assembled. Every incoming AX word, four status contexts (half D-set), two Y edges, four SP contexts and two code bases. Known-zero mask cleanup, unknown/nonzero high fallback, learned output-zero for a second mask, byte and unknown-word bounded shifts under Y/hardware packets. Exact AXYP/SP, independent result and Y oracle, all hardware bytes and ordered stack/input events, exact retained PHA counts and one input read; all writes remain confined to those stack events. Live flags at RTS; negative images byte-identical.',sha256={str(f):digest(f)for f in files}),indent=2)+'\n')
