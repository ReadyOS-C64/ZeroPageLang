"""Bind actual CLI AST, every original native origin, table and fixed image extent."""
import json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round233');rows=[];files={Path(__file__),w/'inventory.py',w/'application-builds.json'}
for app in json.load(open(w/'application-builds.json'))['rows']:
 if not app['changed']:continue
 name=app['name'].removeprefix('tictactoe_');old,new=map(Path,(app['before'],app['after']));lab,cur=[labels(Path(str(p)+'.labels'))for p in(old,new)];maps=[json.load(open(str(p)+'.zpmap.json'))for p in(old,new)];inv=json.load(open(w/('source-inventory-'+name+'.json')));assert inv['index_bytes']==1248
 archived=json.load(open('build/opt-after/round228/source-inventory'+('-original'if name=='original'else'')+'.json'));assert inv['functions']==archived['functions']and inv['type_declarations']==archived['type_declarations']and inv['arrays']==archived['arrays']and inv['options']==archived['options']and inv['module']==archived['module']
 code=next(s for s in maps[0]['sections']if s['owner']=='function:pixelOffset'and s['kind']=='code');region=next(r['span']for r in inv['code_intervals']if r['owner']=='pixelOffset');assert region['first']<=code['start']and code['end']<=region['end']
 retained={k:v for k,v in lab.items()if not(k.startswith('if_28_')or k.startswith('if_29_')or k.startswith('zeropage_cond_4_')or k.startswith('zeropage_cond_5_')or k.startswith('zeropage_cond_6_')or k.startswith('zeropage_cond_7_'))}
 # All original labels outside the changed body, all function entries and all
 # complete source frame objects stay exact. Interior debug anchors may merge.
 for k,v in lab.items():
  assert k in cur,k
  if not code['start']<v<code['end']:assert cur[k]==v,(k,v,cur[k])
 for f in inv['functions']:assert lab[f['name']]==cur[f['name']]
 for record in inv['labels']:
  n=record['name'];assert lab[n]==cur[n]
  span=inv['frame_intervals'][record['frame']];actual=lab[n];assert span['first']+record['offset']<=actual<span['end']
 before_sections={(s['owner'],s['kind']):s for s in maps[0]['sections']};after_sections={(s['owner'],s['kind']):s for s in maps[1]['sections']}
 for k,s in before_sections.items():
  if k!=('function:pixelOffset','code'):assert s==after_sections[k],k
 origins=[];defs={r['name']:r for r in inv['labels']}
 for line in Path(str(old)+'.asm').read_text().splitlines():
  m=re.match(r'\s*(?:\w+)\s+(?:@w\s+)?(?:[<>#]*)([a-zA-Z_]\w*)(?:([+-]\d+))?,[xy]$',line)or re.match(r'\s*\w+\s+#(?:<|>)([a-zA-Z_]\w*)([+-]\d+)?$',line)
  if not m:continue
  n=m[1];r=defs[n];frame=inv['frame_intervals'][r['frame']];assert frame is not None;first=max(0,frame['first']-255);end=frame['end']+inv['index_bytes'];assert end<=65536 and(first>=region['end']or end<=region['first']);origins.append(dict(line=line,whole_frame=frame,enclosed=[first,end]))
 assert origins
 text=Path(str(new)+'.asm').read_text();match=re.search(r'zeropage_selector_add_(\d+)_table:\n    .byte ([0-9,]+)\n',text);assert match;id_=match[1];entries=list(map(int,match[2].split(',')));assert entries==[0,1,2,0,1,2,0,1,2];table=cur['zeropage_selector_add_'+id_+'_table'];assert code['start']<table<table+9<code['end']<0x8000
 assert re.search(r'lda pixelOffset_pixel\n    cmp #9\n    bcs zeropage_selector_add_'+id_+r'_done\n    tax\n    lda @w zeropage_selector_add_'+id_+r'_table,x',text)
 assert old.stat().st_size==new.stat().st_size
 oldbytes,newbytes=old.read_bytes(),new.read_bytes();changes=[0x801+i-2 for i,(a,b)in enumerate(zip(oldbytes,newbytes,strict=True))if a!=b];assert changes and all(code['start']<=a<code['end']for a in changes)
 assert newbytes[table-0x801+2:table-0x801+2+9]==bytes(entries)
 fill=re.search(r'; fixed-extent selector word addition\n    .fill (\d+),0\n; fixed-extent leaf RAM reloads\n    .fill (\d+),0',text);assert fill and list(map(int,fill.groups()))==[42,30]
 rows.append(dict(name=name,source=app['source'],source_sha256=sha(app['source']),original_parameters=next(f for f in inv['functions']if f['name']=='pixelOffset')['params'],original_index_enclosure=1248,native_origins=origins,changed_code_section=[code['start'],code['end']],encoded_interval=region,table_address=table,table_bytes=9,live_instruction_bytes_removed=51,new_padding_bytes=42,prior_padding_bytes=30,changed_addresses=changes,all_function_entries_and_source_frame_labels_exact=True,all_other_original_sections_exact=True,following_bytes_exact=True))
 files.update(Path(str(p)+s)for p in(old,new)for s in('','.asm','.labels','.zpmap.json'));files.update(w/('source-inventory-'+name+'.'+s)for s in('json','zig','log'));files.add(Path(app['source']))
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Both actual original complete source ASTs exactly match archived R228 functions/full types/options/arrays. Ordinary current CLI rewrite(original normal R232 assembly)==current normal CLI output, checked by transient inventory loader. All original complete native object origins plus global624×2 byte enclosure and preceding255 dummy page independently resolve outside entire changed original leaf interval. Same source parameter/local slots, full word/byte formals and all call targets/following sections. Only certified pixelOffset old code extent changes:51 live instruction bytes become9 readonly table bytes and42 unreachable padding; prior30 padding retained. Newly introduced table is separately guard-bounded0..8 inside ordinary old code extent; it is intentionally not misclassified as an original source address origin. Section metadata changes to represent the readonly table/padding. No full bus read journal equality, RAM reduction or image shrinking claim.',sha256={str(p):sha(p)for p in sorted(files)}),indent=2)+'\n');print('Both complete apps: full AST/native owned origins/fixed extent/readonly table binding green',flush=True)
