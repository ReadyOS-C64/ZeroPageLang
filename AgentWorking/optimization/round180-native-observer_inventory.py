"""Independent source observers over actual immutable before/after PRG extents."""
import hashlib,json,os,subprocess
from pathlib import Path
from optimization_report import digest,input_digest
def record_observers(source,images,output):
 source,output=Path(source),Path(output);output.parent.mkdir(parents=True,exist_ok=True);evidence=output.with_suffix('.evidence.json');cli=Path('src/cli.zig');ranges=[]
 for image in images:
  data=Path(image).read_bytes();start=int.from_bytes(data[:2],'little');end=start+len(data)-2;assert 0x200<=start<end<=0x10000;ranges.append(dict(start=start,end=end))
 dependencies=[Path(__file__),cli,Path('src/ast.zig'),Path('src/parser.zig'),Path('src/codegen/tass64/placement_domains.zig'),*map(Path,images)];inputs={str(p):digest(p)for p in dependencies};source_digest=input_digest(source)
 if evidence.exists()and output.exists():
  old=json.loads(evidence.read_text())
  if old['inputs']==inputs and old['source_input_sha256']==source_digest:
   for f,h in old['sha256'].items():assert digest(Path(f))==h
   return json.loads(output.read_text()),[evidence,*map(Path,old['sha256'])]
 suffix='''
pub fn main(init:std.process.Init)!void {
 const a=init.gpa;var diagnostics:std.Io.Writer.Allocating=.init(a);defer diagnostics.deinit();
 const src=try source.load(a,'''+json.dumps(str(source))+''');defer src.deinit(a);
 var loaded=try loadProgram(a,src.path,src.bytes,&diagnostics.writer);defer loaded.deinit();
 const domains=@import("codegen/tass64/placement_domains.zig");
 const ranges=[_]domains.ImageRange{'''+','.join('.{.start='+str(r['start'])+',.end='+str(r['end'])+'}'for r in ranges)+'''};
 var unobserved=true;for(ranges)|range|if(try domains.observesMovableImage(a,loaded.program,range)){unobserved=false;};
 const stack_unobserved=!try domains.observesMovableImage(a,loaded.program,.{.start=0x100,.end=0x200});
 const bytes=try std.json.Stringify.valueAlloc(a,.{.ranges=ranges,.actual_images_unobserved=unobserved,.stack_unobserved=stack_unobserved},.{.whitespace=.indent_2});defer a.free(bytes);
 try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='''+json.dumps(str(output))+''',.data=bytes});
}
'''
 generated=output.with_suffix('.generator.zig');generated.write_text(cli.read_text()+suffix);temp=Path('src/.r180_observers_'+hashlib.sha256(str(output).encode()).hexdigest()[:16]+'.zig');assert not temp.exists();temp.write_bytes(generated.read_bytes())
 try:
  q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(temp),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'),capture_output=True,text=True);log=output.with_suffix('.generator.log');log.write_text(q.stdout+q.stderr);q.check_returncode()
 finally:temp.unlink()
 files=[*dependencies,source,generated,log,output];evidence.write_text(json.dumps(dict(method='Actual complete frontend and imports, queried independently over both exact PRG payload intervals and all hardware-stack addresses. A declared capacity is not treated as populated image. Production API visibility is unchanged.',inputs=inputs,source_input_sha256=source_digest,sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
 return json.loads(output.read_text()),[evidence,*files]
