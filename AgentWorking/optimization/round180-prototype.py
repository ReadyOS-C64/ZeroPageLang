"""Apply the unconnected pass to exact R179 source images, then measure."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round180');p=w/'prototype';p.mkdir(exist_ok=True)
qstr=lambda p:json.dumps(str(p))
manifests=[Path('build/opt-after/round179/calls/zeropage-builds.json'),Path('build/opt-after/round179/controls-after-builds.json'),Path('build/opt-after/round179/expressions-after/expression-builds.json')]
rows=[dict(r,profile=profile)for profile,m in zip(('primary','default-entry','expression-chain'),manifests)for r in json.loads(m.read_text())];assert len(rows)==14
for r in rows:
 assert digest(Path(r['source']))==r['source_sha256'] and digest(Path(r['artifact']))==r['files']['workload.prg']
 assert '@import('not in Path(r['source']).read_text(), 'Prototype direct parser restricted to import-free original sources'
base='const std=@import("std");const parser=@import("parser.zig");const source=@import("source.zig");const pass=@import("codegen/tass64/private_entry_loads.zig");const tass=@import("codegen/tass64.zig");const prg=@import("prg.zig");pub fn main(init:std.process.Init)!void{const a=init.gpa;'
def run(name,body):
 generated=p/(name+'.zig');generated.write_text(base+body+'}');temp=Path('src/.r180_'+name+'.zig');assert not temp.exists();temp.write_text(generated.read_text())
 try:
  q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(temp),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'),capture_output=True,text=True);(p/(name+'.log')).write_text(q.stdout+q.stderr);q.check_returncode()
 finally:temp.unlink()
body=''
for i,r in enumerate(rows):
 image=p/(str(i)+'.prg');r['prototype_artifact']=str(image);original=Path(str(r['artifact'])+'.asm')
 body+='{const s=try source.load(a,'+qstr(r['source'])+');defer s.deinit(a);const parsed=try parser.parseSource(a,s.bytes);defer parsed.deinit(a);const before=try std.Io.Dir.cwd().readFileAlloc(init.io,'+qstr(original)+',a,.limited(16777216));defer a.free(before);const rewritten=try pass.rewrite(a,parsed.program,before);defer if(rewritten)|v|a.free(v);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+qstr(str(image)+'.asm')+',.data=rewritten orelse before});}'
run('entry_generate',body)
body='';built=[]
for i,r in enumerate(rows):
 image=Path(r['prototype_artifact']);asm=Path(str(image)+'.asm');lab=Path(str(image)+'.labels')
 q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(lab),'-o',str(image),str(asm)],capture_output=True,text=True);(p/(str(i)+'-assemble.log')).write_text(q.stdout+q.stderr);q.check_returncode()
 body+='{const s=try source.load(a,'+qstr(r['source'])+');defer s.deinit(a);const parsed=try parser.parseSource(a,s.bytes);defer parsed.deinit(a);const image=try prg.readFile(a,'+qstr(image)+');defer image.deinit(a);const asm_text=try std.Io.Dir.cwd().readFileAlloc(init.io,'+qstr(asm)+',a,.limited(16777216));defer a.free(asm_text);const labels=try std.Io.Dir.cwd().readFileAlloc(init.io,'+qstr(lab)+',a,.limited(16777216));defer a.free(labels);const map=try tass.emitProgramMapJson(a,parsed.program,asm_text,labels,'+qstr(image)+',image.prg.load_address,image.bytes.len);defer a.free(map);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='+qstr(str(image)+'.zpmap.json')+',.data=map});}'
 built.append(dict(r,compiler='zeropage-prototype-'+r['compiler'].removeprefix('zeropage-'),artifact=str(image.resolve()),files={'workload.prg':digest(image)},prototype_transformation_sha256=digest(Path('src/codegen/tass64/private_entry_loads.zig'))))
 print(r['profile'],r['compiler'],r['workload'],Path(r['artifact']).stat().st_size,'->',image.stat().st_size,flush=True)
run('entry_maps',body)
manifest=p/'builds.json';manifest.write_text(json.dumps(built,indent=2)+'\n')
env=dict(os.environ,ZEROPAGE_PEDDLE_LIBRARY=str(Path('build/opt-after/round151/calibration-peddle-built.dylib').resolve()))
q=subprocess.run([sys.executable,'scripts/call_calibration_measure.py','--library',env['ZEROPAGE_PEDDLE_LIBRARY'],str(manifest),str(p/'measurements.json')],env=env,capture_output=True,text=True);(p/'measure.log').write_text(q.stdout+q.stderr);q.check_returncode()
result=json.loads((p/'measurements.json').read_text());assert result['status']=='green'
files=[Path(__file__),Path('src/codegen/tass64/private_entry_loads.zig'),w/'unit-prototype.log',w/'zp64c-before',*manifests,*[Path(r['source'])for r in rows],*[Path(str(r['artifact'])+s)for r in rows for s in('','.asm','.labels','.zpmap.json')],Path('src/parser.zig'),Path('src/codegen/tass64/storage_model.zig'),Path('src/codegen/tass64/instruction.zig'),Path('src/codegen/tass64/cfg_dead_values.zig'),Path('src/codegen/tass64/reachability.zig'),Path('src/codegen/tass64/unreachable_code.zig'),*[f for f in p.iterdir()if f.is_file()and f.name!='proof.json']]
(p/'proof.json').write_text(json.dumps(dict(status='green',phase='unconnected prototype, not production',rows=rows,method='Direct parser restricted to fourteen import-free original source profiles. Apply only new entry-load pass to frozen R179 assembly, assemble actual new bytes/labels, and regenerate maps through production map API. Shared Peddle calibration checks independent outputs for all existing cases. This is preliminary size/performance evidence; exact edit, call ABI, source-value and hardware proofs are required before enrollment.',sha256={str(f):digest(f)for f in files}),indent=2)+'\n')
