"""Measure bounded cleanup after R200, without changing compiler/pipeline."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round201');out=w/'corpus-probe';out.mkdir(exist_ok=True);rows=[]
before=json.loads(Path('build/opt-after/round200/corpus-after.json').read_text());changes=json.loads(Path('build/opt-after/round200/corpus-changes.json').read_text())
rows=[dict(compiler='corpus',workload=Path(source).stem,source=source,artifact=before[source]['artifact'])for source in changes]
shim=Path('src/.r201_corpus_probe.zig');assert not shim.exists();body=Path('src/cli.zig').read_text()+'''
fn probeOne(init:std.process.Init,path:[]const u8,input:[]const u8,prefix:[]const u8)!void {
 const a=init.gpa;var diagnostics:std.Io.Writer.Allocating=.init(a);defer diagnostics.deinit();
 const src=try source.load(a,path);defer src.deinit(a);
 var loaded=try loadProgram(a,src.path,src.bytes,&diagnostics.writer);defer loaded.deinit();
 var text=try a.dupe(u8,input);defer a.free(text);
 inline for(.{"dead","reload","dead","known","reload","dead"},0..)|pass,i| {
  const result=if(comptime std.mem.eql(u8,pass,"dead")) try @import("codegen/tass64/dead_cpu_results.zig").rewrite(a,loaded.program,text)
   else if(comptime std.mem.eql(u8,pass,"known")) try @import("codegen/tass64/known_byte_values.zig").rewrite(a,loaded.program,text)
   else try @import("codegen/tass64/register_values.zig").rewriteReloads(a,loaded.program,text);
  if(result)|changed|{a.free(text);text=changed;}
  const name=try std.fmt.allocPrint(a,"{s}-{d}.asm",.{prefix,i});defer a.free(name);
  try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path=name,.data=text});
 }
}
pub fn main(init:std.process.Init)!void {
'''
for i,r in enumerate(rows):body+='try probeOne(init,'+json.dumps(r['source'])+','+json.dumps(Path(r['artifact']+'.asm').read_text())+','+json.dumps(str(out/str(i)))+');\n'
body+='}\n';generated=out/'generator.zig';generated.write_text(body);shim.write_text(body)
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(shim),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'),capture_output=True,text=True);(out/'generator.log').write_text(q.stdout+q.stderr);q.check_returncode()
finally:shim.unlink()
results=[]
for i,r in enumerate(rows):
 before=Path(r['artifact']+'.asm').read_text();sizes=[]
 for stage in range(6):
  asm=out/(str(i)+'-'+str(stage)+'.asm');prg=asm.with_suffix('.prg');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(prg)+'.labels','-o',str(prg),str(asm)],capture_output=True,text=True);log=asm.with_suffix('.log');log.write_text(q.stdout+q.stderr);q.check_returncode();sizes.append(prg.stat().st_size)
 results.append(dict(profile=r['compiler'],workload=r['workload'],source=r['source'],before=r['artifact'],before_bytes=Path(r['artifact']).stat().st_size,stage_bytes=sizes,source_sha256=digest(r['source'])));print(r['compiler'],r['workload'],Path(r['artifact']).stat().st_size,sizes,flush=True)
(out/'results.json').write_text(json.dumps(dict(status='diagnostic-only',stages=['dead','reload','dead','known','reload','dead'],rows=results,compiler_unchanged_sha256=digest('zig-out/bin/zp64c'),sha256={str(p):digest(p)for p in[Path(__file__),generated,out/'generator.log']}),indent=2)+'\n')
