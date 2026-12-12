"""Extract scalar parameter declarations from the complete pinned frontend AST."""
import hashlib,json,os,subprocess
from pathlib import Path
from optimization_report import digest,input_digest

def record_parameters(source,output,compiler=None,bounds=None):
 source,output=Path(source),Path(output);output.parent.mkdir(parents=True,exist_ok=True);evidence=output.with_suffix('.evidence.json');compiler=Path(compiler)if compiler is not None else Path(__file__).parent.parent/'zp64c-after'
 cli=Path('src/cli.zig');raw=cli.read_text()
 if output.exists()and evidence.exists():
  prior=json.loads(evidence.read_text())
  if prior.get('bounds')==list(bounds) and prior.get('inventory_driver_sha256')==digest(Path(__file__)) and prior.get('compiler_sha256')==digest(compiler) and prior['input_sha256']==input_digest(source) and prior['cli_sha256']==digest(cli):
   for filename,sha in prior['sha256'].items():assert digest(Path(filename))==sha,filename
   return json.loads(output.read_text()),[evidence,Path(__file__),compiler,*map(Path,prior['sha256'])]
 ident=hashlib.sha256(str(output).encode()).hexdigest()[:16];temp=Path('src/.r184_parameters_'+ident+'.zig');assert not temp.exists()
 suffix='''
pub fn main(init:std.process.Init)!void {
 const a=init.gpa;var diagnostics:std.Io.Writer.Allocating=.init(a);defer diagnostics.deinit();
 const src=try source.load(a,'''+json.dumps(str(source))+''');defer src.deinit(a);
 var loaded=try loadProgram(a,src.path,src.bytes,&diagnostics.writer);defer loaded.deinit();
 const frames=@import("codegen/tass64/frame_layout.zig");const reach=@import("codegen/tass64/reachability.zig");const domains=@import("codegen/tass64/placement_domains.zig");
 const Function=struct{name:[]const u8,root_reason:?[]const u8,policy:[]const u8};
 const Parameter=struct{owner:[]const u8,binding:[]const u8,label:[]const u8,width:u16,type_kind:[]const u8,enum_scalar:bool};
 var functions:std.ArrayList(Function)=.empty;defer functions.deinit(a);
 var cells:std.ArrayList(Parameter)=.empty;defer {for(cells.items)|p|a.free(p.label);cells.deinit(a);}
 var parameters:std.ArrayList(Parameter)=.empty;defer {for(parameters.items)|p|a.free(p.label);parameters.deinit(a);}
 var closed=loaded.program.zeropage_module==null and loaded.program.zeropage_options.modules==null and loaded.program.zeropage_options.memory.placements.len==0;
 for(loaded.program.functions)|f|{
  if(f.exported and !std.mem.eql(u8,f.name,"main"))closed=false;
  const policy=frames.effectivePolicy(loaded.program,f.name);try functions.append(a,.{.name=f.name,.root_reason=reach.rootReason(loaded.program,f),.policy=@tagName(policy)});
  if(policy!=.static)continue;
  var plan=frames.planFunction(a,loaded.program,f,.static) catch |err| switch(err){error.OutOfMemory=>return err,else=>continue};defer plan.deinit(a);
  for(plan.slots)|slot|{
   if(slot.kind==.param or slot.kind==.local){
    const cell_label=try std.fmt.allocPrint(a,"{s}_{s}",.{f.name,slot.name});errdefer a.free(cell_label);
    try cells.append(a,.{.owner=f.name,.binding=slot.name,.label=cell_label,.width=slot.size,.type_kind=@tagName(std.meta.activeTag(slot.ty)),.enum_scalar=slot.ty==.custom and loaded.program.findEnum(slot.ty.custom)!=null});
   }
   if(slot.kind!=.param)continue;
   const label=try std.fmt.allocPrint(a,"{s}_{s}",.{f.name,slot.name});errdefer a.free(label);
   try parameters.append(a,.{.owner=f.name,.binding=slot.name,.label=label,.width=slot.size,.type_kind=@tagName(std.meta.activeTag(slot.ty)),.enum_scalar=slot.ty==.custom and loaded.program.findEnum(slot.ty.custom)!=null});
  }
 }
 const image=loaded.program.zeropage_options.image;
 const unobserved=!try domains.observesMovableImage(a,loaded.program,.{.start='''+str(bounds[0])+''',.end='''+str(bounds[1])+'''});
 _=image;
 const stack_unobserved=!try domains.observesMovableImage(a,loaded.program,.{.start=0x100,.end=0x200});
 const stack=loaded.program.zeropage_options.stack;
 const stack_private=try frames.canElideLiteralMathScratch(a,loaded.program);
 const bytes=try std.json.Stringify.valueAlloc(a,.{.stack_private=stack_private,.stack=if(stack)|v|.{.base=v.base,.capacity=v.size,.zp_sp=v.zp.sp,.zp_fp=v.zp.fp}else null,.functions=functions.items,.parameters=parameters.items,.cells=cells.items,.closed_program=closed,.image_unobserved=unobserved,.stack_unobserved=stack_unobserved},.{.whitespace=.indent_2});defer a.free(bytes);
 try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='''+json.dumps(str(output))+''',.data=bytes});
}
'''
 generated=output.with_suffix('.generator.zig');generated.write_text(raw+suffix);temp.write_text(raw+suffix)
 try:
  r=subprocess.run(['../zeropage-tooling/bin/zig','run',str(temp),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'),capture_output=True,text=True);log=output.with_suffix('.generator.log');log.write_text(r.stdout+r.stderr);r.check_returncode()
 finally:temp.unlink()
 evidence=output.with_suffix('.evidence.json');evidence.write_text(json.dumps(dict(bounds=list(bounds),method='Unmodified complete CLI source plus test-only entry function; execute its actual private loader without changing visibility/API. Parse pinned Zig/ZeroPage and resolve all imports; independently extract every static source parameter and root policy from AST/frame planning, not optimizer markers.',inventory_driver_sha256=digest(Path(__file__)),compiler_sha256=digest(compiler),source=str(source),source_sha256=digest(source),input_sha256=input_digest(source),cli_sha256=digest(cli),sha256={str(p):digest(p)for p in[generated,log,cli,output,Path('src/codegen/tass64/frame_layout.zig'),Path('src/codegen/tass64/reachability.zig'),Path('src/codegen/tass64/placement_domains.zig'),Path('src/ast.zig'),Path('src/parser.zig')]}),indent=2)+'\n')
 return json.loads(output.read_text()),[evidence,Path(__file__),compiler,*map(Path,json.loads(evidence.read_text())['sha256'])]
