"""Export complete raw frontend trees; effect proof is independently in Python."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest
w=Path('build/opt-after/round203');out=w/'proof';rows=[]
rows=[r for r in (json.loads((w/'byte-canonical/byte-builds.json').read_text())+json.loads((w/'byte-canonical/comparison-builds.json').read_text()))if r['compiler'].endswith('-static')]
rows.append(dict(source='tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64',workload='corpus_conditions',compiler='zeropage-byte-static'))
raw=Path('src/cli.zig').read_text()+'''
fn exportAst(init:std.process.Init,path:[]const u8,output:[]const u8)!void {
 const a=init.gpa;var diagnostics:std.Io.Writer.Allocating=.init(a);defer diagnostics.deinit();
 const src=try source.load(a,path);defer src.deinit(a);var loaded=try loadProgram(a,src.path,src.bytes,&diagnostics.writer);defer loaded.deinit();
 const text=try std.json.Stringify.valueAlloc(a,.{.functions=loaded.program.functions,.types=loaded.program.type_decls},.{.whitespace=.indent_2});defer a.free(text);
 try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path=output,.data=text});
}
pub fn main(init:std.process.Init)!void {
'''
for r in rows:raw+='try exportAst(init,'+json.dumps(r['source'])+','+json.dumps(str(out/(r['workload']+'-ast.json')))+');\n'
raw+='}\n';generated=out/'source-asts.zig';generated.write_text(raw);shim=Path('src/.r202_source_asts.zig');assert not shim.exists();shim.write_text(raw)
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(shim),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'),capture_output=True,text=True);log=out/'source-asts.log';log.write_text(q.stdout+q.stderr);q.check_returncode()
finally:shim.unlink()
files=[Path(__file__),generated,log,Path('src/cli.zig'),Path('src/ast.zig'),Path('src/parser.zig'),*[out/(r['workload']+'-ast.json')for r in rows]];(out/'ast-evidence.json').write_text(json.dumps(dict(status='green',method='Unmodified complete CLI/loader plus export-only main serializes raw parser/lowered source AST and type declarations, not production purity decisions.',rows=[dict(profile=r['workload'],source=r['source'],input_sha256=input_digest(r['source']),ast=str(out/(r['workload']+'-ast.json')))for r in rows],sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
