import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from optimization_report import digest
w=Path('build/opt-after/round175');p=w/'raw/y-regression';old=Path('build/opt-after/round174/raw');prior=old/'proof.json';saved=json.loads(prior.read_text());temp=Path('src/.r175_y_regression.zig');assert not temp.exists()
files=[Path(__file__),prior,Path('src/codegen/tass64/word_shift_high_zero.zig')];rows=[]
for f,sha in saved['sha256'].items():
 reference=w/'word_shift_high_zero-before.zig' if f=='src/codegen/tass64/word_shift_high_zero.zig' else Path(f)
 assert digest(reference)==sha,(f,reference)
 files.append(reference)
code='const std=@import("std");const parser=@import("parser.zig");const pass=@import("codegen/tass64/word_shift_high_zero.zig");pub fn main(init:std.process.Init)!void{const a=init.gpa;const parsed=try parser.parseSource(a,"export fn main() void {}");defer parsed.deinit(a);\n'
for row in saved['rows']:
 name=row['name'];before=old/(name+'-before.asm');code+='{const before='+json.dumps(before.read_text())+';const after=try pass.rewrite(a,parsed.program,before);defer if(after)|v|a.free(v);if((after!=null)!='+str(row['selected']).lower()+')return error.Selection;try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+json.dumps(str(p/(name+'-after.asm')))+',.data=after orelse before});}\n'
code+='}';generator=p/'generator.zig';generator.write_text(code);temp.write_text(code)
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(temp),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'),capture_output=True,text=True);log=p/'generator.log';log.write_text(q.stdout+q.stderr);q.check_returncode()
finally:temp.unlink()
files.extend((generator,log))
for row in saved['rows']:
 name=row['name'];asm=p/(name+'-after.asm');image=p/(name+'-after.prg');reference=old/(name+'-after.asm');binary=old/(name+'-after.prg');assert asm.read_bytes()==reference.read_bytes()
 q=subprocess.run(['../zeropage-tooling/bin/64tass','--cbm-prg','-o',str(image),str(asm)],capture_output=True,text=True);log=p/(name+'-assemble.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert image.read_bytes()==binary.read_bytes();files.extend((asm,image,reference,binary,old/(name+'-before.asm'),old/(name+'-compare.log'),log));rows.append(dict(name=name,selected=row['selected'],identity_proved_pairs=row['observed']['cases'],fresh_peddle_pairs=0))
(p/'proof.json').write_text(json.dumps(dict(status='green',identical_image_pairs=sum(r['identity_proved_pairs']for r in rows),fresh_peddle_pairs=0,rows=rows,method='Fresh actual current production Y-packet rewrite and independent assembly exactly equal SHA-checked R174 raw matrix images. Transfer prior oracle domains under byte identity; no fresh Peddle execution is claimed.',sha256={str(f):digest(f) for f in files}),indent=2)+'\n')
print('Y-path identity transfer',sum(r['identity_proved_pairs']for r in rows))
