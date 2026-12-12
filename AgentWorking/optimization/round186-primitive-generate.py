"""Generate exact transfer-only instruction probes through the production API."""
import json,os,subprocess
from pathlib import Path
w=Path('build/opt-after/round186');p=w/'primitives';p.mkdir(exist_ok=True)
cases=[('tax-txa','    tax\n    clc\n    txa\n'),('txa-tax','    txa\n    sec\n    tax\n'),('tay-tya','    tay\n    sec\n    tya\n'),('tya-tay','    tya\n    clc\n    tay\n'),('dead-NZ','    tax\n    cmp #1\n    txa\n    ldy #7\n'),('live-NZ','    tax\n    cmp #1\n    txa\n'),('simultaneous','    tya\n    tax\n    cmp #1\n    txa\n    tay\n    tya\n'),('memory','    tya\n    sta f_a\n    sec\n    tay\n'),('compare-control','    tya\n    bit f_a\n    tay\n')]
header='* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n';tail='    rts\n; zeropage_section_end owner=function:f kind=code\n; zeropage_section_begin owner=function:f kind=static_frame\nf_a:\n    .byte 0\n; zeropage_section_end owner=function:f kind=static_frame\n'
source='fn f() callconv(.static)void{} export fn main()void{f();}'
body='const std=@import("std");const parser=@import("parser.zig");const pass=@import("codegen/tass64/register_values.zig");pub fn main(init:std.process.Init)!void{const a=init.gpa;const parsed=try parser.parseSource(a,'+json.dumps(source)+');defer parsed.deinit(a);'
for name,text in cases:
 old=header+text+tail;(p/(name+'-before.asm')).write_text(old)
 body+='{const input='+json.dumps(old)+';const output=try pass.rewriteTransfers(a,parsed.program,input);defer if(output)|v|a.free(v);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+json.dumps(str(p/(name+'-after.asm')))+',.data=output orelse input});}'
generated=p/'generate.zig';generated.write_text(body+'}');temp=Path('src/.r186_primitive.zig');assert not temp.exists();temp.write_bytes(generated.read_bytes())
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(temp),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'),capture_output=True,text=True);(p/'generate.log').write_text(q.stdout+q.stderr);q.check_returncode()
finally:temp.unlink()
for name,text in cases:
 for phase in ('before','after'):
  asm=p/(name+'-'+phase+'.asm');image=asm.with_suffix('.prg');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(image)+'.labels','-o',str(image),str(asm)],capture_output=True,text=True);asm.with_suffix('.log').write_text(q.stdout+q.stderr);q.check_returncode()
(p/'cases.json').write_text(json.dumps([name for name,text in cases],indent=2)+'\n')
