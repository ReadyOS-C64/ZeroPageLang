"""Load complete unchanged sources through the real CLI; bind the shared final pass."""
import json, os, subprocess, sys
from pathlib import Path
sys.path.insert(0,'scripts')
from run_call_calibration import sha
w=Path('build/opt-after/round248'); out=w/'inventory'; out.mkdir(exist_ok=True)
rows=json.load(open(w/'after/measurements.json'))['rows']
old_rows=json.load(open(w/'before/measurements.json'))['rows']
tasks=[]
for r,b in zip(rows,old_rows,strict=True):
 assert (r['compiler'],r['workload'],r['source_sha256'])==(b['compiler'],b['workload'],b['source_sha256'])
 tasks.append(dict(name=r['compiler']+'-'+r['workload'],source=r['source'],artifact=r['artifact'],before_artifact=b['artifact'],workload=r['workload']))
for r in json.load(open(w/'benchmark-builds.json'))['rows']:
 tasks.append(dict(name='paired-'+r['workload']+'-'+r['abi'],source=r['source'],artifact=r['phases']['after']['artifact'],before_artifact=r['phases']['before']['artifact'],workload=r['workload']))
assert len(tasks)==34
tasks=[r for r in tasks if sha(r['artifact'])!=sha(r['before_artifact'])]
assert len(tasks)==2
body=r'''
fn r248Inventory(a:std.mem.Allocator,path:[]const u8,actual_path:[]const u8,name:[]const u8)!void{
 var d:std.Io.Writer.Allocating=.init(a);const src=try source.load(a,path);var loaded=try loadProgram(a,src.path,src.bytes,&d.writer);defer loaded.deinit();const p=loaded.program;
 const original=try std.json.Stringify.valueAlloc(a,p.functions,.{});
 const pipe=@import("codegen/tass64/pipeline.zig");const before=try pipe.emitBeforeStaticPrefixForTest(a,p);const final=try pipe.emitProgram(a,p);
 const rewrite=try @import("codegen/tass64/static_recurrence_prefix.zig").rewrite(a,p,before);
 if(!std.mem.eql(u8,rewrite orelse before,final))return error.SharedPassBinding;
 const actual=try source.load(a,actual_path);if(!std.mem.eql(u8,actual.bytes,final))return error.NormalCLIBinding;
 if(!std.mem.eql(u8,original,try std.json.Stringify.valueAlloc(a,p.functions,.{})))return error.SourceMutation;
 const frames=@import("codegen/tass64/frame_layout.zig");var plans:std.ArrayList(frames.FrameLayout)=.empty;
 for(p.functions)|f|try plans.append(a,try frames.planFunction(a,p,f,frames.effectivePolicy(p,f.name)));
 const offsets=try @import("codegen/tass64/stack_states.zig").knownFrameOffsets(a,p);const bases=try @import("codegen/tass64/stack_states.zig").knownBaseFunctions(a,p);
 const json=try std.json.Stringify.valueAlloc(a,.{.functions=p.functions,.type_declarations=p.type_decls,.options=p.zeropage_options,.plans=plans.items,.offsets=offsets,.bases=bases,.changed=rewrite!=null},.{.whitespace=.indent_2});
 const dir="build/opt-after/round248/inventory/";try std.Io.Dir.cwd().writeFile(std.testing.io,.{.sub_path=try std.fmt.allocPrint(a,"{s}{s}.json",.{dir,name}),.data=json});
 try std.Io.Dir.cwd().writeFile(std.testing.io,.{.sub_path=try std.fmt.allocPrint(a,"{s}{s}-before.asm",.{dir,name}),.data=before});
}
test "R248 actual complete CLI inputs and shared stack prefix stage"{
 var arena=std.heap.ArenaAllocator.init(std.heap.page_allocator);defer arena.deinit();const a=arena.allocator();
CALLS
}
'''
calls='\n'.join(' try r248Inventory(a,'+json.dumps(r['source'])+','+json.dumps(r['artifact']+'.asm')+','+json.dumps(r['name'])+');' for r in tasks)
shim=Path('src/.r248_inventory.zig'); assert not shim.exists(); data=Path('src/cli.zig').read_text()+body.replace('CALLS',calls);(out/'entry.zig').write_text(data);shim.write_text(data)
try:
 cmd=['../zeropage-tooling/bin/zig','test',str(shim),'-O','ReleaseSafe','--test-filter','R248 actual complete','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())]
 q=subprocess.run(cmd,capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(out/'run.log').write_text(q.stdout+q.stderr);q.check_returncode()
finally: shim.unlink()
for r in tasks:
 j=json.load(open(out/(r['name']+'.json')));r['changed']=j['changed'];r['source_sha256']=sha(r['source']);r['pre_pass_equals_saved_compiler']=None
 if True:
  old=Path(r['before_artifact']);r['pre_pass_equals_saved_compiler']=(out/(r['name']+'-before.asm')).read_bytes()==Path(str(old)+'.asm').read_bytes()
 assert r['pre_pass_equals_saved_compiler'];assert (Path(r['artifact']).read_bytes()!=Path(r['before_artifact']).read_bytes())==r['changed']
 print(r['name'],'changed',r['changed'],'stage equals saved R247',r['pre_pass_equals_saved_compiler'],flush=True)
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=tasks,method='Complete actual CLI load, full unmodified function AST before/after shared normal pipeline. Original formal types/full frame plans/source contexts. Actual shared final pass must equal actual final CLI assembly; no copied emitter or modified AST. Pre-prefix stage independently compared to saved R247 normal compiler.'),indent=2)+'\n')
