import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round233');shim=Path('src/.r228_inventory.zig')
raw=Path('src/cli.zig').read_text()+r'''
pub fn main(init:std.process.Init)!void{
 const a=init.gpa;var diagnostics:std.Io.Writer.Allocating=.init(a);defer diagnostics.deinit();
 const src=try source.load(a,"sampleapps/tictactoe/tictactoe_idiomatic.zp64");defer src.deinit(a);var loaded=try loadProgram(a,src.path,src.bytes,&diagnostics.writer);defer loaded.deinit();const p=loaded.program;
 const asm_src=try source.load(a,"build/opt-after/round233/applications/tictactoe_idiomatic-before.prg.asm");defer asm_src.deinit(a);var model=@import("codegen/tass64/storage_model.zig").Model.init(a);defer model.deinit();try model.collect(asm_src.bytes);
 var lines:std.ArrayList([]const u8)=.empty;defer lines.deinit(a);var split=std.mem.splitScalar(u8,asm_src.bytes,'\n');while(split.next())|line|try lines.append(a,line);
 var intervals=try @import("codegen/tass64/leaf_region_layout.zig").collect(a,lines.items,model) orelse return error.ExpectedIntervals;defer intervals.deinit(a);
 const Label=struct{name:[]const u8,frame:usize,offset:u32};var slots:std.ArrayList(Label)=.empty;defer slots.deinit(a);var it=model.labels.iterator();while(it.next())|item|try slots.append(a,.{.name=item.key_ptr.*,.frame=item.value_ptr.frame,.offset=item.value_ptr.offset});
 const index_bytes=try @import("codegen/tass64/placement_domains.zig").boundedLeafIndexBytes(a,p,.{.start=0x801,.end=0x8000}) orelse return error.SourceObservers;
 const transformed=try @import("codegen/tass64/selector_word_add.zig").rewrite(a,p,asm_src.bytes) orelse return error.ExpectedTransform;defer a.free(transformed);const actual=try source.load(a,"build/opt-after/round233/applications/tictactoe_idiomatic-after.prg.asm");defer actual.deinit(a);if(!std.mem.eql(u8,transformed,actual.bytes))return error.NativeBindingMismatch;
 const json=try std.json.Stringify.valueAlloc(a,.{.functions=p.functions,.type_declarations=p.type_decls,.arrays=p.array_constants,.options=p.zeropage_options,.module=p.zeropage_module,.model_frames=model.frames.items,.labels=slots.items,.frame_intervals=intervals.frames,.code_intervals=intervals.code.items,.index_bytes=index_bytes},.{.whitespace=.indent_2});defer a.free(json);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path="build/opt-after/round233/source-inventory.json",.data=json});
}
'''
for name,path in [('idiomatic','sampleapps/tictactoe/tictactoe_idiomatic.zp64'),('original','sampleapps/tictactoe/tictactoe.zp64')]:
 version=raw.replace('sampleapps/tictactoe/tictactoe_idiomatic.zp64',path).replace('tictactoe_idiomatic-before','tictactoe_'+name+'-before').replace('tictactoe_idiomatic-after','tictactoe_'+name+'-after').replace('source-inventory.json','source-inventory-'+name+'.json')
 (w/('source-inventory-'+name+'.zig')).write_text(version);assert not shim.exists();shim.write_text(version)
 try:
  q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(shim),'--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(w/('source-inventory-'+name+'.log')).write_text(q.stdout+q.stderr);q.check_returncode()
 finally:shim.unlink()
 print(name,'actual CLI AST/query/native binding green',flush=True)
