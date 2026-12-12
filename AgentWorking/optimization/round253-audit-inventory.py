"""Fresh complete CLI AST/frame plans and final normal emission binding."""
from pathlib import Path
import json,subprocess,os,sys
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round253');out=w/'inventory';out.mkdir(exist_ok=True);a=json.loads((w/'before/measurements.json').read_text())['rows'];b=json.loads((w/'after-final/measurements.json').read_text())['rows'];tasks=[]
for old,new in zip(a,b,strict=True):
 assert (old['compiler'],old['workload'],old['source_sha256'])==(new['compiler'],new['workload'],new['source_sha256'])
 if sha(old['artifact'])!=sha(new['artifact']):tasks.append(dict(name=new['compiler']+'-'+new['workload'],source=new['source'],before=old['artifact'],after=new['artifact'],workload=new['workload']))
assert len(tasks)==3
body=r'''
fn r253Inventory(a:std.mem.Allocator,path:[]const u8,actual_path:[]const u8,name:[]const u8)!void{
 var d:std.Io.Writer.Allocating=.init(a);const src=try source.load(a,path);var loaded=try loadProgram(a,src.path,src.bytes,&d.writer);defer loaded.deinit();const p=loaded.program;
 const original=try std.json.Stringify.valueAlloc(a,p.functions,.{});
 const final=try @import("codegen/tass64/pipeline.zig").emitProgram(a,p);
 const actual=try source.load(a,actual_path);if(!std.mem.eql(u8,actual.bytes,final))return error.NormalCLIBinding;
 if(!std.mem.eql(u8,original,try std.json.Stringify.valueAlloc(a,p.functions,.{})))return error.SourceMutation;
 const frames=@import("codegen/tass64/frame_layout.zig");var plans:std.ArrayList(frames.FrameLayout)=.empty;
 for(p.functions)|f|try plans.append(a,try frames.planFunction(a,p,f,frames.effectivePolicy(p,f.name)));
 const offsets=try @import("codegen/tass64/stack_states.zig").knownFrameOffsets(a,p);
 const json=try std.json.Stringify.valueAlloc(a,.{.functions=p.functions,.type_declarations=p.type_decls,.options=p.zeropage_options,.plans=plans.items,.offsets=offsets},.{.whitespace=.indent_2});
 try std.Io.Dir.cwd().writeFile(std.testing.io,.{.sub_path=try std.fmt.allocPrint(a,"build/opt-after/round253/inventory/{s}.json",.{name}),.data=json});
}
test "R253 actual complete CLI AST frame and normal final emission"{
 var arena=std.heap.ArenaAllocator.init(std.heap.page_allocator);defer arena.deinit();const a=arena.allocator();
CALLS
}
''';calls='\n'.join(' try r253Inventory(a,'+json.dumps(t['source'])+','+json.dumps(t['after']+'.asm')+','+json.dumps(t['name'])+');'for t in tasks);data=Path('src/cli.zig').read_text()+body.replace('CALLS',calls);(out/'entry.zig').write_text(data);shim=Path('src/.r253_inventory.zig');assert not shim.exists();shim.write_text(data)
try:
 command=['../zeropage-tooling/bin/zig','test',str(shim),'-O','ReleaseSafe','--test-filter','R253 actual complete','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())];q=subprocess.run(command,capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(out/'run.log').write_text(q.stdout+q.stderr);q.check_returncode()
finally:shim.unlink()
for t in tasks:t['source_sha256']=sha(t['source']);t['inventory']=str(out/(t['name']+'.json'));assert len(json.loads(Path(t['inventory']).read_text())['functions'])==5
(w/'source-inventory.json').write_text(json.dumps(dict(status='green',rows=tasks,method='Fresh real CLI source/dependency loading without AST edits; full original function/type/options/frame/offset inventory, actual shared final pipeline equals fresh normal CLI assembly. All source functions serialize identically before/after emission. No reduced feature AST or copied optimizer.',command=command,sha256={str(p):sha(p)for p in [Path(__file__),out/'entry.zig',out/'run.log',*[Path(t['inventory'])for t in tasks]]}),indent=2)+'\n');print('Fresh original AST/full frame/final normal CLI inventory green',len(tasks),flush=True)
