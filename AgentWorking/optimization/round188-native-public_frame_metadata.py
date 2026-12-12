"""Bind native scratch exceptions to independently planned source frame slots."""
import hashlib,json,os,subprocess
from pathlib import Path

def record_layout(source, output, phase):
    source,output=Path(source),Path(output)
    ident=hashlib.sha256((str(Path(__file__).name)+':'+str(output)+':'+phase).encode()).hexdigest()[:16]
    before_name='.r184_frame_layout_'+ident+'.zig'
    generator='''const std=@import("std");
const parser=@import("parser.zig");
const frames=@import("codegen/tass64/'''+(before_name if phase=='before' else 'frame_layout.zig')+'''");
const domains=@import("codegen/tass64/placement_domains.zig");
const Slot=struct{name:[]const u8,kind:[]const u8,offset:u16,size:u16,type_kind:[]const u8,enum_scalar:bool};
const Frame=struct{name:[]const u8,size:u16,reserved:bool,return_width:u8,slots:[]Slot};
pub fn main(init:std.process.Init)!void {
 const a=init.gpa;const parsed=try parser.parseSource(a,'''+json.dumps(source.read_text())+''');defer parsed.deinit(a);
 var records:std.ArrayList(Frame)=.empty;
 defer {for(records.items)|f|{for(f.slots)|s|a.free(s.name);a.free(f.slots);}records.deinit(a);}
 for(parsed.program.functions)|f|{
  if(frames.effectivePolicy(parsed.program,f.name)!=.stack)continue;
  var layout=try frames.planFunction(a,parsed.program,f,.stack);defer layout.deinit(a);
  const slots=try a.alloc(Slot,layout.slots.len);
  for(layout.slots,0..)|s,i|slots[i]=.{.name=try a.dupe(u8,s.name),.kind=@tagName(s.kind),.offset=s.offset,.size=s.size,.type_kind=@tagName(std.meta.activeTag(s.ty)),.enum_scalar=s.ty==.custom and parsed.program.findEnum(s.ty.custom)!=null};
  try records.append(a,.{.name=f.name,.size=layout.byte_size,.reserved=layout.had_reservation,.return_width=switch(f.return_type){.void=>0,.u8,.i8,.bool=>1,.u16,.i16,.usize=>2,else=>return error.UnsupportedProofReturn},.slots=slots});
 }
 var source_emission=try @import("codegen/tass64/emitter.zig").emitProgramWithFacts(a,parsed.program,.{});defer source_emission.deinit(a);
 const StaticCell=struct{owner:[]const u8,binding:[]const u8,label:[]const u8,width:u16};
 var static_cells:std.ArrayList(StaticCell)=.empty;defer static_cells.deinit(a);
 for(source_emission.inventory.cells.items)|cell|{
  if(cell.origin!=.local or frames.effectivePolicy(parsed.program,cell.owner)!=.static)continue;
  try static_cells.append(a,.{.owner=cell.owner,.binding=cell.binding,.label=cell.label,.width=cell.width});
 }
 const StaticFunction=struct{name:[]const u8,return_width:u8};
 var static_functions:std.ArrayList(StaticFunction)=.empty;defer static_functions.deinit(a);
 for(parsed.program.functions)|f|{if(frames.effectivePolicy(parsed.program,f.name)!=.static)continue;
 try static_functions.append(a,.{.name=f.name,.return_width=switch(f.return_type){.void=>0,.u8,.i8,.bool=>1,.u16,.i16,.usize,.pointer=>2,else=>return error.UnsupportedProofReturn}});}
 const stack=parsed.program.zeropage_options.stack;
 const private=try frames.canRewritePrivateStack(a,parsed.program);
 const physical=!try domains.observesMovableImage(a,parsed.program,.{.start=0x100,.end=0x200});
 const text=try std.json.Stringify.valueAlloc(a,.{.private_frames_and_image=private,.physical_stack_unobserved=physical,.stack_base=if(stack)|s|s.base else @as(u16,0),.stack_capacity=if(stack)|s|s.size else @as(u16,0),.zp_sp=if(stack)|s|s.zp.sp else @as(u8,0),.zp_fp=if(stack)|s|s.zp.fp else @as(u8,0),.frames=records.items,.static_cells=static_cells.items,.static_functions=static_functions.items},.{.whitespace=.indent_2});defer a.free(text);
 try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path='''+json.dumps(str(output))+''',.data=text});
}
'''
    temp=Path('src/.r184_frame_metadata_'+ident+'.zig')
    old=Path('src/codegen/tass64')/before_name
    assert not old.exists()
    if phase=='before':old.write_text(Path('build/opt-after/round188/frame_layout-before.zig').read_text())
    assert not temp.exists()
    saved=output.with_suffix('.generator.zig');saved.write_text(generator);temp.write_text(generator)
    try:
        env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools',SDKROOT='/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk')
        r=subprocess.run(['../zeropage-tooling/bin/zig','run',str(temp),'-lc','--sysroot',env['SDKROOT'],'--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],env=env,capture_output=True,text=True)
        output.with_suffix('.generator.log').write_text(r.stdout+r.stderr)
        assert r.returncode==0,r.stderr
    finally:
        temp.unlink()
        if old.exists():old.unlink()
    return json.loads(output.read_text())
