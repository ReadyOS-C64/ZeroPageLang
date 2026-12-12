import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round228');shim=Path('src/.r228_inventory_original.zig')
raw=Path('src/cli.zig').read_text()+r'''
pub fn main(init:std.process.Init)!void{
 const a=init.gpa;var diagnostics:std.Io.Writer.Allocating=.init(a);defer diagnostics.deinit();
 const src=try source.load(a,"sampleapps/tictactoe/tictactoe.zp64");defer src.deinit(a);var loaded=try loadProgram(a,src.path,src.bytes,&diagnostics.writer);defer loaded.deinit();const p=loaded.program;
 const asm_src=try source.load(a,"build/opt-after/round228/applications/tictactoe_original-after.prg.asm");defer asm_src.deinit(a);var model=@import("codegen/tass64/storage_model.zig").Model.init(a);defer model.deinit();try model.collect(asm_src.bytes);
 var lines:std.ArrayList([]const u8)=.empty;defer lines.deinit(a);var split=std.mem.splitScalar(u8,asm_src.bytes,'\n');while(split.next())|line|try lines.append(a,line);
 var intervals=try @import("codegen/tass64/leaf_region_layout.zig").collect(a,lines.items,model) orelse return error.ExpectedIntervals;defer intervals.deinit(a);
 const Label=struct{name:[]const u8,frame:usize,offset:u32};var slots:std.ArrayList(Label)=.empty;defer slots.deinit(a);var it=model.labels.iterator();while(it.next())|item|try slots.append(a,.{.name=item.key_ptr.*,.frame=item.value_ptr.frame,.offset=item.value_ptr.offset});
 const index_bytes=try @import("codegen/tass64/placement_domains.zig").boundedLeafIndexBytes(a,p,.{.start=0x801,.end=0x8000}) orelse return error.SourceObservers;
 const json=try std.json.Stringify.valueAlloc(a,.{.functions=p.functions,.type_declarations=p.type_decls,.arrays=p.array_constants,.options=p.zeropage_options,.module=p.zeropage_module,.model_frames=model.frames.items,.labels=slots.items,.frame_intervals=intervals.frames,.code_intervals=intervals.code.items,.index_bytes=index_bytes},.{.whitespace=.indent_2});defer a.free(json);try std.Io.Dir.cwd().writeFile(init.io,.{.sub_path="build/opt-after/round228/source-inventory-original.json",.data=json});
}
'''
(w/'source-inventory-original.zig').write_text(raw);assert not shim.exists();shim.write_text(raw)
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(shim),'--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(w/'source-inventory-original.log').write_text(q.stdout+q.stderr);q.check_returncode()
finally:shim.unlink()
inventory=json.load(open(w/'source-inventory-original.json'));original=json.load(open('build/opt-after/round223/tictactoe-source.json'));oldfunctions={f['name']:f for f in original['functions']}
def common_ast(value):
 if isinstance(value,dict):return {k:common_ast(v)for k,v in value.items()if k not in('source_line','source_column','id')}
 if isinstance(value,list):return [common_ast(v)for v in value]
 return value
assert all(common_ast(f)==common_ast(oldfunctions[f['name']])for f in inventory['functions']if f['name']not in('classifyOutcome','moveCursor','drawBoard','render','main'));assert inventory['index_bytes']==1248
old=Path('build/opt-after/round227/production/corpus-artifacts/tictactoe.prg');new=w/'applications/tictactoe_original-after.prg';lab=labels(Path(str(new)+'.labels'));oldlab=labels(Path(str(old)+'.labels'));maps=json.load(open(str(new)+'.zpmap.json'));oldmaps=json.load(open(str(old)+'.zpmap.json'));assert maps['sections']==oldmaps['sections'];text=Path(str(new)+'.asm').read_text();pads={};owner=None
for line in text.splitlines():
 m=re.match(r'; zeropage_section_end owner=function:(\w+) kind=code',line)
 if m:owner=m[1]
 if line.startswith('; fixed-extent leaf '):assert owner is not None;pads[owner]=None
 if owner in pads and pads[owner]is None:
  if m:=re.match(r'\s*\.fill (\d+),0$',line):pads[owner]=int(m[1]);owner=None
assert pads=={'firstPreferredEmpty':3,'moveCursor':45,'pixelOffset':30,'glyphFilled':3,'glyphColor':3}
rows=[]
for slot in inventory['labels']:
 frame=inventory['model_frames'][slot['frame']];span=inventory['frame_intervals'][slot['frame']];assert span is not None and frame['valid'];assert span['first']<=lab[slot['name']]-slot['offset'] and lab[slot['name']]-slot['offset']+frame['bytes']<=span['end'];assert lab[slot['name']]==oldlab[slot['name']]
for code in inventory['code_intervals']:
 physical=next(s for s in maps['sections']if s['kind']=='code' and s['owner']=='function:'+code['owner']);assert code['span']['first']<=physical['start'] and physical['end']-pads.get(code['owner'],0)<=code['span']['end'];assert lab[code['owner']]==oldlab[code['owner']]
# Independently resolve every compiler-generated address origin/indexed object.
slots={s['name']:s for s in inventory['labels']};origins=[]
for line in text.splitlines():
 m=re.match(r'\s*\w+\s+#(?:<|>)(\w+)([+-]\d+)?$',line)
 if not m:m=re.match(r'\s*\w+\s+(?:@w )?(\w+)([+-]\d+)?,[xy]$',line)
 if not m:continue
 name=m[1];offset=int(m[2]or 0);slot=slots[name];frame=inventory['model_frames'][slot['frame']];span=inventory['frame_intervals'][slot['frame']];first=lab[name]-slot['offset'];end=first+frame['bytes'];assert 0<=slot['offset']+offset<frame['bytes'];origins.append(dict(instruction=line.strip(),name=name,offset=offset,first=first,end=end,frame=slot['frame'],enclosure_first=span['first']-255,enclosure_end=span['end']+inventory['index_bytes']))
assert len(origins)>=10 and set(r['name']for r in origins)>={'main_game','drawBoard_board_cells','zeropage_arr_win_a','zeropage_arr_ai_order'}
for name,padding in pads.items():
 code=next(c for c in inventory['code_intervals']if c['owner']==name);assert all(r['enclosure_end']<=code['span']['first']or code['span']['end']<=r['enclosure_first']for r in origins)
 section=next(s for s in maps['sections']if s['owner']=='function:'+name and s['kind']=='code');rows.append(dict(function=name,padding=padding,interval=code['span'],actual_code=[section['start'],section['end']-padding]))
raw_before,raw_after=old.read_bytes(),new.read_bytes();changed=[0x801+i-2 for i,(a,b)in enumerate(zip(raw_before,raw_after,strict=True))if a!=b];assert all(any(r['actual_code'][0]<=a<r['actual_code'][1]+r['padding']for r in rows)for a in changed)
files=[Path(__file__),w/'source-inventory-original.zig',w/'source-inventory-original.json',w/'source-inventory-original.log',Path('build/opt-after/round223/tictactoe-source.json'),*[Path(str(p)+s)for p in(old,new)for s in('','.asm','.labels','.zpmap.json')]]
(w/'source-proof-original.json').write_text(json.dumps(dict(status='green',rows=rows,padding_bytes=sum(pads.values()),actual_original_AST_loaded=True,common_functions_semantically_exact=True,index_byte_enclosure=1248,all_frame_labels_and_entries_exact=True,native_origin_rows=origins,changed_byte_addresses=changed,method='Actual normal CLI loadProgram original by-value source AST; common functions match archived R223 after excluding traversal IDs/source locations for comparison only. Five documented source idiom/Board/main differences retained; no input or emitted AST normalization. Full original parameter/local types preserved. Native encoded interval enclosures independently bound to64tass real function entries/section ends and every known data label/frame offset; every actual immediate/indexed named storage origin independently resolved to labels/full frame and extended by full source624×2 index enclosure plus preceding255 dummy-read bytes. All such origin spans disjoint from EACH changed function interval, including all-context forwarded own Game/Board addresses; unknown origins decline. Entire source/static data/function entry maps and original scalar labels exact. Only five certified leaf code spans and their unreachable same-extent padding differ;28absolute RAM loads/84encoded bytes become84padding bytes. By-value Board source/physical frame and original copies stay unchanged. Source integer/alias/type facts alone are not admission.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('Actual AST/native parameter/owned origin/image intervals green',pads,len(origins),len(changed),'changed code bytes')
