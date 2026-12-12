import json,os,subprocess
from pathlib import Path
w=Path('build/opt-after/round272');out=w/'source-proof';out.mkdir(exist_ok=True);tasks=[dict(r,name=str(i))for i,r in enumerate(json.load(open(w/'discovery.json'))['rows'])if r['changed']];s=Path('build/opt-after/round222/source-proof/inventory.zig').read_text();helper=s[s.index('\nfn inventory('):s.index('\npub fn main(init:std.process.Init)!void {')];# Archive real finalized output and actual retained facts too; static aliases
# are bound from production emission, not guessed from an old generic plan.
needle=' const options=loaded.program.zeropage_options;'
helper=helper.replace(needle,''' var emission=try @import("codegen/tass64/pipeline.zig").emitProgramWithFacts(a,loaded.program,.{});defer emission.deinit(a);
 const asm_path=try std.fmt.allocPrint(a,"{s}.asm",.{output});defer a.free(asm_path);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path=asm_path,.data=emission.assembly});
 const options=loaded.program.zeropage_options;''').replace('.layouts=records.items,.stack=', '.layouts=records.items,.roots=emission.inventory.roots.items,.cells=emission.inventory.cells.items,.stack=');raw=Path('src/cli.zig').read_text()+helper+'\npub fn main(init:std.process.Init)!void {\n'
for r in tasks:
 lo=0x801;hi=lo+max(Path(r['before']).stat().st_size,Path(r['after']).stat().st_size)-2;r['inventory']=str(out/(r['name']+'.json'));raw+='try inventory(init,'+json.dumps(r['source'])+','+json.dumps(r['inventory'])+','+str(lo)+','+str(hi)+');\n'
raw+='}\n';(out/'inventory.zig').write_text(raw);shim=Path('src/.r272_inventory.zig');assert not shim.exists();shim.write_text(raw)
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(shim),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(out/'inventory.log').write_text(q.stdout+q.stderr);q.check_returncode()
finally:shim.unlink()
for r in tasks:assert Path(r['inventory']+'.asm').read_bytes()==Path(r['after']+'.asm').read_bytes()
(out/'tasks.json').write_text(json.dumps(tasks,indent=2)+'\n');print('All15 changed original complete source/ABI/frame/emitter inventories exact normal CLI',flush=True)
