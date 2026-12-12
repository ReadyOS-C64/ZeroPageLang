"""Batch original loaded AST/types/layouts with the real frontend; no optimizer eligibility facts."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest
w=Path('build/opt-after/round212');out=w/'proof';tasks=[r for r in json.loads((w/'stage-prototype/profile-builds.json').read_text())if r['changed']];
for family in json.loads((w/'families/proof.json').read_text())['rows']:
 tasks.append(dict(compiler=family['name'],workload='family',source=family['source'],reference_artifact=family['images'][0],artifact=family['images'][1]))
raw=Path('src/cli.zig').read_text()+'''
fn inventory(init:std.process.Init,path:[]const u8,output:[]const u8,lower:u32,upper:u32)!void {
 const a=init.gpa;var diagnostics:std.Io.Writer.Allocating=.init(a);defer diagnostics.deinit();const src=try source.load(a,path);defer src.deinit(a);var loaded=try loadProgram(a,src.path,src.bytes,&diagnostics.writer);defer loaded.deinit();
 const frames=@import("codegen/tass64/frame_layout.zig");const reach=@import("codegen/tass64/reachability.zig");const domains=@import("codegen/tass64/placement_domains.zig");
 const Slot=struct{name:[]const u8,kind:[]const u8,offset:u16,size:u16,declared_type:ast.Type};
 const Function=struct{name:[]const u8,policy:[]const u8,root_reason:?[]const u8,size:u16,slots:[]Slot};
 var records:std.ArrayList(Function)=.empty;defer{for(records.items)|f|{for(f.slots)|slot|a.free(slot.name);a.free(f.slots);}records.deinit(a);}
 for(loaded.program.functions)|f|{const policy=frames.effectivePolicy(loaded.program,f.name);var plan=try frames.planFunction(a,loaded.program,f,policy);defer plan.deinit(a);const slots=try a.alloc(Slot,plan.slots.len);for(plan.slots,0..)|slot,i|slots[i]=.{.name=try a.dupe(u8,slot.name),.kind=@tagName(slot.kind),.offset=slot.offset,.size=slot.size,.declared_type=slot.ty};try records.append(a,.{.name=f.name,.policy=@tagName(policy),.root_reason=reach.rootReason(loaded.program,f),.size=plan.byte_size,.slots=slots});}
 const options=loaded.program.zeropage_options;
 const bytes=try std.json.Stringify.valueAlloc(a,.{.functions=loaded.program.functions,.types=loaded.program.type_decls,.layouts=records.items,.stack=options.stack,.options=options,.closed=loaded.program.zeropage_module==null and options.modules==null and options.memory.placements.len==0,.image_unobserved=!try domains.observesMovableImage(a,loaded.program,.{.start=lower,.end=upper}),.hardware_unobserved=!try domains.observesMovableImage(a,loaded.program,.{.start=0x100,.end=0x200})},.{.whitespace=.indent_2});defer a.free(bytes);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path=output,.data=bytes});
}
pub fn main(init:std.process.Init)!void {
''';rows=[]
for r in tasks:
 name=r['compiler']+'-'+r['workload'];path=out/(name+'-source.json');maps=[json.loads(Path(p+'.zpmap.json').read_text())for p in(r['reference_artifact'],r['artifact'])];lower=min(m['prg']['load']for m in maps);upper=max(m['prg']['load']+m['prg']['bytes']-2 for m in maps);raw+='try inventory(init,'+json.dumps(r['source'])+','+json.dumps(str(path))+','+str(lower)+','+str(upper)+');\n';rows.append(dict(name=name,source=r['source'],input_sha256=input_digest(r['source']),inventory=str(path),bounds=[lower,upper]))
raw+='}\n';generated=out/'inventory.zig';generated.write_text(raw);shim=Path('src/.r212_inventory.zig');assert not shim.exists();shim.write_text(raw)
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(shim),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'),capture_output=True,text=True);log=out/'inventory.log';log.write_text(q.stdout+q.stderr);q.check_returncode()
finally:shim.unlink()
files=[Path(__file__),generated,log,Path('src/cli.zig'),Path('src/ast.zig'),Path('src/parser.zig'),Path('src/codegen/tass64/frame_layout.zig'),Path('src/codegen/tass64/placement_domains.zig'),*[Path(r['inventory'])for r in rows]]
(out/'inventory-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='One actual complete-CLI/loader batch serializes original frontend AST and every static/stack frame slot kind/size/offset/full declared type, source policy and image/hardware observation flags. No pointer-pruning eligibility or alias decision is exported. No parser/API visibility changes.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'full frontend inventories')
