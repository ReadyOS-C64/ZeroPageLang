"""Original full AST, source/native origin enclosure and exact actual recipes."""
import json,re,sys,subprocess
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round236');old,new=[w/'applications'/('tictactoe_original-'+p+'.prg')for p in('before','after')];labs=[labels(Path(str(p)+'.labels'))for p in(old,new)];maps=[json.load(open(str(p)+'.zpmap.json'))for p in(old,new)];inv=json.load(open(w/'source-inventory-original.json'));assert inv['regional_changed']and inv['index_bytes']==1248
for n in('idiomatic','original'):
 d=json.load(open(w/('source-inventory-'+n+'.json')));saved=json.load(open('build/opt-after/round233/source-inventory-'+n+'.json'));assert all(d[k]==saved[k]for k in('functions','type_declarations','arrays','options','module'));assert d['regional_changed']
assert maps[0]['sections']==maps[1]['sections'];own=next(s for s in maps[0]['sections']if s['owner']=='function:drawCell'and s['kind']=='code');region=next(r['span']for r in inv['code_intervals']if r['owner']=='drawCell');assert region['first']<=own['start']<own['end']<=region['end']
for name,at in labs[0].items():
 assert name in labs[1]
 if not own['start']<at<own['end']:assert labs[1][name]==at,name
for f in inv['functions']:assert labs[0][f['name']]==labs[1][f['name']]
for r in inv['labels']:assert labs[0][r['name']]==labs[1][r['name']]
oldbytes,newbytes=old.read_bytes(),new.read_bytes();assert len(oldbytes)==len(newbytes)==7518;changed=[i-2+0x801 for i,(a,b)in enumerate(zip(oldbytes,newbytes,strict=True))if a!=b];assert changed and all(own['start']<=p<own['end']for p in changed)
# The R233-introduced readonly table is not an original source origin. Prove
# that unchanged guarded table separately, rather than weakening the shared
# whole-frame source-origin/dummy-page admission rule.
pixel_start=labs[0]['pixelOffset'];pixel_end=labs[0]['pixelOffset_base'];assert pixel_start==labs[1]['pixelOffset']and pixel_end==labs[1]['pixelOffset_base'];assert oldbytes[pixel_start-0x801+2:pixel_end-0x801+2]==newbytes[pixel_start-0x801+2:pixel_end-0x801+2]
table=next(v for n,v in labs[0].items()if n.startswith('zeropage_selector_add_')and n.endswith('_table'));assert table+9<=own['start']and table>=255;assert oldbytes[table-0x801+2:table-0x801+11]==bytes([0,1,2,0,1,2,0,1,2]);assert not(table-255<own['end']and own['start']<table+9)
origins=[];refinements=[];defs={r['name']:r for r in inv['labels']};stage=(w/'stage-original-before.asm').read_text()
for line in stage.splitlines():
 m=re.match(r'\s*\w+\s+(?:@w\s+)?([a-zA-Z_]\w*)(?:[+-]\d+)?,[xy]$',line)or re.match(r'\s*\w+\s+#(?:<|>)([a-zA-Z_]\w*)(?:[+-]\d+)?$',line)
 if not m:continue
 r=defs[m[1]];frame=inv['frame_intervals'][r['frame']];assert frame is not None;lo=max(0,frame['first']-255);hi=frame['end']+1248;assert hi<=65536
 if not(hi<=region['first']or lo>=region['end']):
  assert m[1]in('drawBoard_board_cells','drawBoard_board')and line.strip().endswith((',x',',y'))
  label=m[1];frame_defs=[d for d in inv['labels']if d['frame']==r['frame']];anchors=[d for d in frame_defs if d['offset']==0];assert anchors
  code_end=stage.index('; zeropage_section_end owner=function:drawCell kind=code')
  assert all(stage.index('\n'+d['name']+':')>code_end for d in anchors)
  base={labs[0][d['name']]-d['offset']for d in frame_defs};assert len(base)==1;actual_base=base.pop();actual_end=actual_base+inv['model_frames'][r['frame']]['bytes'];assert actual_base>=own['end']and actual_end+255<=0x8000
  refinements.append(dict(line=line,reference=label,complete_frame=[actual_base,actual_end],all_real_indexed_addresses=[labs[0][label],labs[0][label]+255],ignored_dummy_addresses_ordinary_ram=[labs[0][label]&0xff00,(labs[0][label]&0xff00)+255],source_order_after_complete_code=True,full_unsigned_native_index=True,original_global_enclosure=[lo,hi]))
 else:origins.append(dict(line=line,frame=frame,enclosed=[lo,hi]))
assert origins and len(refinements)==2
board_type=next(d['struct']for d in inv['type_declarations']if 'struct'in d and d['struct']['name']=='Board');assert board_type['fields']==[{'name':'cells','ty':{'array':{'len':9,'elem':{'custom':'Cell'}}}}]
origin_labels=[]
for phase,image in [('before',old),('after',new)]:
 normal=Path(str(image)+'.asm').read_text();annotated=normal
 for i,row in enumerate(refinements):
  needle=row['line'];assert annotated.count(needle)==1;annotated=annotated.replace(needle,'zeropage_r236_origin_'+str(i)+':\n'+needle)
 asm_path=w/('indexed-'+phase+'.asm');asm_path.write_text(annotated);prg=w/('indexed-'+phase+'.prg');lab=w/('indexed-'+phase+'.labels')
 q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(lab),'-o',str(prg),str(asm_path)],capture_output=True,text=True);(w/('indexed-'+phase+'-assemble.log')).write_text(q.stdout+q.stderr);q.check_returncode();assert prg.read_bytes()==image.read_bytes();origin_labels.append(labels(lab))
parts=[str(own['start'])+' '+str(own['end'])+' 2']
for i,row in enumerate(refinements):
 pc=origin_labels[0]['zeropage_r236_origin_'+str(i)];assert pc==origin_labels[1]['zeropage_r236_origin_'+str(i)];row['actual_opcode_pc']=pc;store=row['line'].strip().startswith('sta ');row['store']=store;row['actual_base']=labs[0][row['reference']];expected=bytes([0x9d if store else 0xb9,row['actual_base']&255,row['actual_base']>>8]);assert all(image.read_bytes()[pc-0x801+2:pc-0x801+5]==expected for image in(old,new));parts.append(f"{pc} {row['actual_base']} {int(store)}")
(w/'indexed.plan').write_text('\n'.join(parts)+'\n')
asm=[Path(str(p)+'.asm').read_text()for p in(old,new)];eq=re.findall(r'^zeropage_ptr_tmp = (.+)$',asm[0],re.M);assert eq==['$fb'];P=0xfb;V=labs[0]['zeropage_ptr_value'];index=labs[0]['drawCell_offset'];word=lambda n:bytes([n&255,n>>8]);at=lambda n:n-0x801+2
packets=[[],[]]
for phase,data in enumerate((oldbytes,newbytes)):
 all_=[]
 for base_name in('drawCell_screen','drawCell_color'):
  base=labs[phase][base_name];assert labs[0][base_name]==labs[1][base_name];assert labs[phase]['drawCell_offset']==index and labs[phase]['zeropage_ptr_value']==V
  old_recipe=bytes([0xae])+word(base+1)+bytes([0xad])+word(base)+bytes([0x85,P,0x86,P+1,0xae])+word(index+1)+bytes([0xad])+word(index)+bytes([0x8d])+word(V)+bytes([0x8e])+word(V+1)+bytes([0x18,0xa5,P,0x6d])+word(V)+bytes([0x85,P,0xa5,P+1,0x6d])+word(V+1)+bytes([0x85,P+1])
  new_recipe=bytes([0xae])+word(index+1)+bytes([0xad])+word(index)+bytes([0x8d])+word(V)+bytes([0x8e])+word(V+1)+bytes([0x18,0x6d])+word(base)+bytes([0x85,P,0x8a,0x6d])+word(base+1)+bytes([0x85,P+1]);assert(len(old_recipe),len(new_recipe))==(37,24)
  recipe=old_recipe if phase==0 else new_recipe;locations=[];start=at(own['start'])
  while True:
   pos=data.find(recipe,start,at(own['end']))
   if pos<0:break
   first=pos-2+0x801;locations.append(first);start=pos+1;assert data[pos+len(recipe):pos+len(recipe)+5]==bytes([0xa0,0,0x68,0x91,P]);all_.append(dict(first=first,end=first+len(recipe),base=base,index=index,base_name=base_name,native_hex=recipe.hex()))
  assert len(locations)==2,(phase,base_name,locations)
 packets[phase]=sorted(all_,key=lambda r:r['first']);assert [x['base_name']for x in packets[phase]]==['drawCell_screen','drawCell_color','drawCell_screen','drawCell_color']
first=packets[0][0]['first'];assert first==packets[1][0]['first'];call_sites=[]
for target in ('cellOffset','glyphColor','pixelOffset','glyphFilled'):
 needle=bytes([0x20])+word(labs[0][target]);positions=[]
 for data in(oldbytes,newbytes):
  pos=data.find(needle,at(own['start']),at(first));assert pos>=0 and data.find(needle,pos+1,at(first))<0;positions.append(pos-2+0x801)
 assert positions[0]==positions[1];call_sites.append(dict(target=target,address=positions[0],native_hex=needle.hex()))
for phase,text in enumerate(asm):
 body=text[text.index('drawCell:\n'):text.index('; zeropage_section_end owner=function:drawCell kind=code')];first_setup=body.index('    ldx drawCell_screen+1\n')if phase==0 else body.index('    ldx drawCell_offset+1\n');assert len(re.findall(r'^    jsr ',body,re.M))==4;assert '    jsr 'not in body[first_setup:]
assert asm[0][asm[0].index('drawCell:\n'):asm[0].index('    ldx drawCell_screen+1\n')]==asm[1][asm[1].index('drawCell:\n'):asm[1].index('    ldx drawCell_offset+1\n')]
assert '; fixed-extent regional pointer forwarding owner=drawCell bytes=52\n    .fill 52,0\n'in asm[1]
# Both actual native plans use the same full source entry/parameter objects.
code=[(s['start'],s['end'])for s in maps[0]['sections']if s['kind']=='code'and s['start']is not None];code.append((labs[0]['clearScreen'],labs[0]['zeropage_math_tmp']));parts=[f'{P} {V} {len(code)}',*[f'{a} {b}'for a,b in code]]
for group in packets:parts.extend([str(len(group)),*[f'{r["first"]} {r["end"]} {r["base"]} {r["index"]}'for r in group]])
fields=[];fs={f['name']:f for f in inv['functions']}
for name in('main','drawBoard'):
 f=fs[name];parts.append(f'{labs[0][name]} {len(f["params"])}');record=[]
 for param in f['params']:
  width=9 if param['ty']=={'custom':'Board'}else 2 if next(iter(param['ty']))in('pointer','u16','usize')else 1;label=name+'_'+param['name'];assert labs[0][label]==labs[1][label];parts.append(f'{labs[0][label]} {width}');record.append(dict(parameter=param,bytes=width,address=labs[0][label]))
 fields.append(dict(function=name,formals=record))
def source_width(ty):
 kind=next(iter(ty))
 if kind in('pointer','u16','i16','usize'):return 2
 if kind in('u8','i8','bool'):return 1
 if kind=='custom':
  if any('enum'in d and d['enum']['name']==ty[kind]for d in inv['type_declarations']):return 1
  assert ty[kind]=='Board'and board_type['fields']==[{'name':'cells','ty':{'array':{'len':9,'elem':{'custom':'Cell'}}}}];return 9
 raise AssertionError(('unknown actual source parameter width',ty))
parts.append(str(len(inv['functions'])))
abi=[]
for f in inv['functions']:
 sec=next(s for s in maps[0]['sections']if s['owner']=='function:'+f['name']and s['kind']=='code');params=f['params'];parts.append(f"{sec['start']} {sec['end']} {len(params)}");decls=[]
 for param in params:
  label=f['name']+'_'+param['name'];width=source_width(param['ty']);assert label in labs[0]and labs[0][label]==labs[1][label];frame=next(s for s in maps[0]['sections']if s['owner']=='function:'+f['name']and s['kind']=='static_frame');assert frame['start']<=labs[0][label]and labs[0][label]+width<=frame['end'];parts.append(f"{labs[0][label]} {width}");decls.append(dict(original_param=param,width=width,address=labs[0][label]))
 abi.append(dict(name=f['name'],full_original_params=decls))
plan=w/'native.plan';plan.write_text('\n'.join(parts)+'\n')
files=[Path(__file__),w/'inventory.py',plan,w/'indexed.plan',*[w/('indexed-'+p+s)for p in('before','after')for s in('.asm','.prg','.labels','-assemble.log')],*[w/('source-inventory-'+n+'.'+s)for n in('idiomatic','original')for s in('json','zig','log')],*[w/('stage-'+n+'-'+p+'.asm')for n in('idiomatic','original')for p in('before','after')],*[Path(str(p)+s)for p in(old,new)for s in('','.asm','.labels','.zpmap.json')]]
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',packet_sites=packets,full_source_parameters=fields,all_source_ABI=abi,original_AST_exact=True,native_origins=origins,source_index_enclosure_bytes=1248,changed_region=[own['start'],own['end']],encoded_interval=region,changed_addresses=changed,all_source_frame_and_function_entries_exact=True,section_maps_exact=True,all_actual_JSR_addresses_and_bytes_exact=True,actual_call_sites=call_sites,readonly_selector_guarded_span=[table-255,table+9],live_instruction_bytes_to_unreachable_padding=52,original_by_value_admitted=True,indexed_refinements=refinements,method='Original normal CLI loader and complete original AST/types/options/arrays. Shared test-only pre-regional/post-regional/final stages match existing shared recipe and both old/current normal CLI outputs; no copied pipeline or fabricated narrowed source. Original whole-frame source/immediate origins retain624×2index+preceding255dummy enclosure. Exactly two native indexed data accesses instead prove whole backing frame after edited code, full unsigned X/Y0..255/no wrap/all real addresses and ignored dummy reads in ordinary RAM; unchanged R233 guarded9byte compiler table separately checked apart. All original source labels outside changed body/function entries/static frames/section maps/callerJSR addresses/bytes exact; symbolic prefix instructions retain widths while internal branch operands relocate. Four actual15→10instruction pointer packets independently bind exact64tassPRG bytes and complete source base/index/scratch words,canonicalFB/FCpair and followingLDY0/PLA/STA(P),Y.52removed bytes become unreachable padding. Original by-value Board9 full AST/physical frame/copy remains. New data-versus-ignored-dummy classification applies only to these native accesses; no array9 bound or full bus-journal equality claim.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('Four exact native packets/full original source/owned origins/all source frames/actual calls/fixed extent green',flush=True)
