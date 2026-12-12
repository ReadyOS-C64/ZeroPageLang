"""Generate exact transfer-only instruction probes through the production API."""
import json,os,subprocess
from pathlib import Path
w=Path('build/opt-after/round187');p=w/'primitives';p.mkdir(exist_ok=True)
mark='    ; zeropage_private_local_store owner=f binding=v label=f_a byte=0 register=a\n'
cases=[
 ('tax-txa','    tax\n    clc\n    txa\n'),('txa-tax','    txa\n    sec\n    tax\n'),('tay-tya','    tay\n    sec\n    tya\n'),('tya-tay','    tya\n    clc\n    tay\n'),
 ('dead-NZ','    tax\n    cmp #1\n    txa\n    ldy #7\n'),('live-NZ','    tax\n    cmp #1\n    txa\n'),('simultaneous','    tya\n    tax\n    cmp #1\n    txa\n    tay\n    tya\n'),('memory','    tya\n    sta f_a\n    sec\n    tay\n'),('compare-control','    tya\n    bit f_a\n    tay\n'),
 ('dead-tax','    tax\n    ldx #4\n'),('dead-tay','    tay\n    ldy #4\n'),('dead-txa','    txa\n    lda #4\n'),('dead-tya','    tya\n    lda #4\n'),
 ('source-round-trip','    tya\n'+mark+'    txa\n; zeropage_inline_begin function=f\n; zeropage_word_low_zero immediate=33024 op=add\n    tya\n    clc\n'),
 ('virtual-source-control','    txa\n'+mark+'    tya\n'),
 ('restored-reader-control','    tax\n    txa\n    sta f_a\n    ldx #0\n'),
 ('dead-chain','    tax\n    txa\n    lda #0\n    ldx #0\n'),
 ('stack-kill','    tax\n    pha\n    ldx #4\n    pla\n'),
 ('unknown-source-control','    txa\n    ; zeropage_future_source_event register=a\n    tya\n'),
 ('unknown-NZ-control','    tax\n    cmp #1\n    txa\n    ; zeropage_future_flags_event\n    lda #4\n'),
 ('explicit-accumulator-control','    txa\n    ror a\n    lda #4\n'),
]

header='* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n';tail='    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_a:\n    .byte 0\n; zeropage_section_end owner=function:f kind=static_frame\n'
source='fn f() callconv(.static)void{} export fn main()void{f();}'
body='const std=@import("std");const parser=@import("parser.zig");const pass=@import("codegen/tass64/register_values.zig");pub fn main(init:std.process.Init)!void{const a=init.gpa;const parsed=try parser.parseSource(a,'+json.dumps(source)+');defer parsed.deinit(a);'
for name,text in cases:
 old=header+text+tail;(p/(name+'-before.asm')).write_text(old)
 body+='{const input='+json.dumps(old)+';const output=try pass.rewriteDeadTransfers(a,parsed.program,input);defer if(output)|v|a.free(v);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+json.dumps(str(p/(name+'-after.asm')))+',.data=output orelse input});}'
generated=p/'generate.zig';generated.write_text(body+'}');temp=Path('src/.r187_primitive.zig');assert not temp.exists();temp.write_bytes(generated.read_bytes())
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(temp),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'),capture_output=True,text=True);(p/'generate.log').write_text(q.stdout+q.stderr);q.check_returncode()
finally:temp.unlink()
for name,text in cases:
 points=[]
 for phase in ('before','after'):
  asm=p/(name+'-'+phase+'.asm');raw=p/(name+'-'+phase+'-raw.asm');raw.write_bytes(asm.read_bytes());image=asm.with_suffix('.prg');annotated=[];markers=[]
  for line in raw.read_text().splitlines():
   if line.lstrip().startswith('; zeropage_private_local_store '):
    label='zeropage_probe_source_'+str(len(markers));annotated.append(label+':');markers.append(label)
   annotated.append(line)
  asm.write_text('\n'.join(annotated)+'\n')
  for source_asm,target in ((raw,raw.with_suffix('.prg')),(asm,image)):
   q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(target)+'.labels','-o',str(target),str(source_asm)],capture_output=True,text=True);source_asm.with_suffix('.log').write_text(q.stdout+q.stderr);q.check_returncode()
  assert image.read_bytes()==raw.with_suffix('.prg').read_bytes()
  import re
  labels={m[2]:int(m[1],16)for line in Path(str(image)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))};points.append([labels[label]for label in markers])
 assert len(points[0])==len(points[1]);(p/(name+'-events.txt')).write_text(str(len(points[0]))+'\n'+''.join(str(a)+' '+str(b)+' 0\n'for a,b in zip(*points,strict=True)))
(p/'cases.json').write_text(json.dumps([name for name,text in cases],indent=2)+'\n')
