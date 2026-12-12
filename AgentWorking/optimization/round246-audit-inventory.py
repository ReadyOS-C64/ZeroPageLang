"""Normal CLI loader + shared test checkpoints; no copied pipeline/narrowed AST."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round246');shim=Path('src/.r246_inventory.zig')
raw=Path('src/cli.zig').read_text()+r'''
test "R246 actual CLI source and shared regional checkpoints" {
 var arena=std.heap.ArenaAllocator.init(std.heap.page_allocator);defer arena.deinit();const a=arena.allocator();
 var diagnostics:std.Io.Writer.Allocating=.init(a);const src=try source.load(a,"SOURCE");var loaded=try loadProgram(a,src.path,src.bytes,&diagnostics.writer);defer loaded.deinit();const p=loaded.program;
 const pipe=@import("codegen/tass64/pipeline.zig");const before=try pipe.emitBeforePrivateHighForTest(a,p);const final=try pipe.emitProgram(a,p);const middle=final;
 const old=try source.load(a,"build/opt-after/round246/applications/tictactoe_NAME-before.prg.asm");const actual=try source.load(a,"build/opt-after/round246/applications/tictactoe_NAME-after.prg.asm");
 if(!std.mem.eql(u8,before,old.bytes))return error.OldNormalBinding;
 const original=try std.json.Stringify.valueAlloc(a,p.functions,.{});
 const regional=try @import("codegen/tass64/private_high_stores.zig").rewrite(a,p,before);
 if(!std.mem.eql(u8,regional orelse before,middle))return error.SharedFormalBinding;
 if(!std.mem.eql(u8,final,actual.bytes))return error.FinalNormalBinding;
 if(!std.mem.eql(u8,original,try std.json.Stringify.valueAlloc(a,p.functions,.{})))return error.SourceMutation;
 try std.Io.Dir.cwd().writeFile(std.testing.io,.{.sub_path="build/opt-after/round246/stage-NAME-before.asm",.data=before});
 try std.Io.Dir.cwd().writeFile(std.testing.io,.{.sub_path="build/opt-after/round246/stage-NAME-after.asm",.data=middle});
 var model=@import("codegen/tass64/storage_model.zig").Model.init(a);try model.collect(before);var lines:std.ArrayList([]const u8)=.empty;var split=std.mem.splitScalar(u8,before,'\n');while(split.next())|line|try lines.append(a,line);
 var intervals=try @import("codegen/tass64/leaf_region_layout.zig").collect(a,lines.items,model) orelse return error.ExpectedIntervals;defer intervals.deinit(a);
 const Label=struct{name:[]const u8,frame:usize,offset:u32};var slots:std.ArrayList(Label)=.empty;var it=model.labels.iterator();while(it.next())|item|try slots.append(a,.{.name=item.key_ptr.*,.frame=item.value_ptr.frame,.offset=item.value_ptr.offset});
 const index_bytes=try @import("codegen/tass64/placement_domains.zig").boundedLeafIndexBytes(a,p,.{.start=0x801,.end=0x8000}) orelse return error.SourceObservers;
 const lookups=try @import("codegen/tass64/selector_word_add.zig").guardedLookups(a,p,lines.items,model,intervals,index_bytes) orelse return error.ExpectedLookupProof;
 const local_layout=try @import("codegen/tass64/frame_layout.zig").planFunction(a,p,p.findFunction("pixelOffset") orelse return error.ExpectedOwner,.static);
 const local_slot=local_layout.findSlot("offset") orelse return error.ExpectedCapture;
 if(local_slot.ty!=.u16 or local_slot.size!=2)return error.ExpectedFullCapture;
 const json=try std.json.Stringify.valueAlloc(a,.{.local_slot=local_slot,.functions=p.functions,.type_declarations=p.type_decls,.arrays=p.array_constants,.options=p.zeropage_options,.module=p.zeropage_module,.model_frames=model.frames.items,.labels=slots.items,.frame_intervals=intervals.frames,.code_intervals=intervals.code.items,.index_bytes=index_bytes,.regional_changed=regional!=null,.lookups=lookups},.{.whitespace=.indent_2});
 try std.Io.Dir.cwd().writeFile(std.testing.io,.{.sub_path="build/opt-after/round246/source-inventory-NAME.json",.data=json});
}
'''
for name,src in [('idiomatic','sampleapps/tictactoe/tictactoe_idiomatic.zp64'),('original','sampleapps/tictactoe/tictactoe.zp64')]:
 version=raw.replace('SOURCE',src).replace('NAME',name);(w/('source-inventory-'+name+'.zig')).write_text(version);assert not shim.exists();shim.write_text(version)
 try:
  cmd=['../zeropage-tooling/bin/zig','test',str(shim),'-O','ReleaseSafe','--test-filter','R246 actual CLI','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())];q=subprocess.run(cmd,capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(w/('source-inventory-'+name+'.log')).write_text(q.stdout+q.stderr);q.check_returncode()
 finally:shim.unlink()
 print(name,'actual unchanged CLI AST, shared late stage, old/current normal outputs green',flush=True)
