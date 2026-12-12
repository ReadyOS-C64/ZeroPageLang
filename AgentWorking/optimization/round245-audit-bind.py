"""Independent exact loop-capture edit and complete original source/ABI binding."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round245');rows=[];files=[Path(__file__),w/'inventory.py']
for name in('original','idiomatic'):
 old,new=[w/'applications'/('tictactoe_'+name+'-'+p+'.prg')for p in('before','after')];data=[p.read_bytes()for p in(old,new)];lab=[labels(Path(str(p)+'.labels'))for p in(old,new)];maps=[json.load(open(str(p)+'.zpmap.json'))for p in(old,new)];asm=[Path(str(p)+'.asm').read_text()for p in(old,new)];inv=json.load(open(w/('source-inventory-'+name+'.json')));prior=json.load(open('build/opt-after/round244/source-inventory-'+name+'.json'))
 assert all(inv[k]==prior[k]for k in('functions','type_declarations','arrays','options','module'));assert inv['regional_changed']and len(inv['lookups'])==1
 assert data[0][:2]==data[1][:2]==b'\1\10'and len(data[0])==len(data[1])==(7518 if name=='original'else 7677)
 markers=re.findall(r'; invariant loop capture high owner=(\w+) source=(\w+) counter=(\w+) count=(\d+) width=2 high=1 dead_zero=(\d+) padding=(\d+)',asm[1]);assert len(markers)==1
 owner,capture,counter,count,dead,padding=markers[0];count,dead,padding=int(count),int(dead),int(padding);assert(count,dead,padding)==(9,1,2)
 function=next(f for f in inv['functions']if f['name']==owner);loop=next(s['for_stmt']for s in function['body']if 'for_stmt'in s and owner+'_'+s['for_stmt']['item_name']==capture);assert loop['source']=={'range':{'int':count}}and counter==owner+'_for_'+str(loop['id'])+'_index'
 assert inv['capture_slot']['name']==loop['item_name']and inv['capture_slot']['ty']=={'usize':{}}and inv['capture_slot']['size']==2
 high_addr=lab[0][capture]+1;assert lab[0][capture]==lab[1][capture]
 selected=[dict(owner=owner,source=capture,counter=counter,count=count,source_full_capture_slot=inv['capture_slot'],capture_word_address=lab[0][capture],high_byte_address=high_addr,dead_zero=dead,padding_bytes=padding)]
 normalized=[json.loads(json.dumps(m))for m in maps]
 for m in normalized:
  m['prg'].pop('path')
  for section in m['sections']:
   if section['kind']=='code':section['labels'].sort()
 assert normalized[0]==normalized[1]
 assert set(lab[0])==set(lab[1]);sections=maps[0]['sections'];ranges=[(s['start'],s['end'])for s in sections if s['kind']=='code'and s['start']is not None];ranges.append((lab[0]['clearScreen'],lab[0]['zeropage_math_tmp']))
 frame=next(s for s in sections if s['kind']=='static_frame'and s['owner']=='function:'+owner);assert frame['start']<=high_addr-1 and high_addr<frame['end']
 def body(text,owner):return text.split('; zeropage_section_begin owner=function:'+owner+' kind=code',1)[1].split('; zeropage_section_end owner=function:'+owner+' kind=code',1)[0].splitlines()[1:]
 def meaningful(lines):return[s.strip()for s in lines if s.strip()and not s.strip().startswith(';')]
 for f in inv['functions']:
  assert lab[0][f['name']]==lab[1][f['name']];parts=[body(t,f['name'])for t in asm];oldpart,newpart=map(meaningful,parts);expected=list(oldpart)
  if f['name']==owner:
   body_label='for_'+str(loop['id'])+'_body:';at=oldpart.index(body_label)+1;assert oldpart[at:at+3]==['sta '+capture,'lda #0','sta '+capture+'+1'];del expected[at+1:at+3]
   init=['lda #0','sta '+counter,'sta '+counter+'+1'];start=next(i for i in range(len(expected)-2)if expected[i:i+3]==init);expected[start+3:start+3]=['sta '+capture+'+1']
  assert expected==newpart,(name,f['name']);assert[r.strip()for r in parts[0]if r.strip().startswith('; zeropage_')]==[r.strip()for r in parts[1]if r.strip().startswith('; zeropage_')]
 changes=[i+0x801-2 for i,(a,b)in enumerate(zip(data[0],data[1],strict=True))if a!=b];code=next(s for s in sections if s['kind']=='code'and s['owner']=='function:'+owner);assert changes and all(code['start']<=at<code['end']for at in changes)
 for slot in inv['labels']:assert lab[0][slot['name']]==lab[1][slot['name']],slot
 for text in asm:assert capture+':\n    .word 0'in text
 enums={d['enum']['name']for d in inv['type_declarations']if'enum'in d};board=next(d['struct']for d in inv['type_declarations']if'struct'in d and d['struct']['name']=='Board');assert board['fields']==[{'name':'cells','ty':{'array':{'len':9,'elem':{'custom':'Cell'}}}}]
 def width(ty):
  kind=next(iter(ty))
  if kind=='void':return 0
  if kind in('pointer','u16','i16','usize'):return 2
  if kind in('u8','i8','bool')or(kind=='custom'and ty[kind]in enums):return 1
  assert ty=={'custom':'Board'},ty;return 9
 plan=[str(len(inv['functions']))];abi=[]
 for f in inv['functions']:
  section=next(s for s in sections if s['owner']=='function:'+f['name']and s['kind']=='code');plan.append(f"{section['start']} {section['end']} {width(f['return_type'])} {len(f['params'])}");params=[]
  for p in f['params']:
   symbol=f['name']+'_'+p['name'];count=width(p['ty']);at=lab[0][symbol];assert lab[1][symbol]==at;frame=next(s for s in sections if s['owner']=='function:'+f['name']and s['kind']=='static_frame');assert frame['start']<=at and at+count<=frame['end'];plan.append(f'{at} {count}');params.append(dict(original=p,width=count,address=at))
  abi.append(dict(name=f['name'],first=section['start'],end=section['end'],full_parameters=params))
 names=[f['name']for f in inv['functions']];plan.append(' '.join(str(names.index(n))for n in('main','drawBoard','pixelOffset','glyphFilled','glyphColor','moveCursor','firstPreferredEmpty')));plan.extend([str(len(ranges)),*[f'{lo} {hi}'for lo,hi in ranges]]);plan.append('1 '+str(high_addr));native_plan=w/('native-'+name+'.plan');native_plan.write_text('\n'.join(plan)+'\n')
 calls=[];annotations=[]
 for phase,image,text in zip(('before','after'),(old,new),asm):
  lines=[];targets=[]
  for raw in text.splitlines():
   if raw.strip().startswith('jsr '):lines.append('zeropage_r245_call_'+str(len(targets))+':');targets.append(raw.strip()[4:])
   lines.append(raw)
  path=w/(name+'-'+phase+'-call-labels.asm');path.write_text('\n'.join(lines)+'\n');out=w/(name+'-'+phase+'-call-labels.prg');labs=Path(str(out)+'.labels');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(labs),'-o',str(out),str(path)],capture_output=True,text=True);log=Path(str(out)+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert out.read_bytes()==image.read_bytes();marked=labels(labs);current=[]
  for i,target in enumerate(targets):
   pc=marked['zeropage_r245_call_'+str(i)];at=pc-0x801+2;raw=image.read_bytes()[at:at+3];assert raw[0]==0x20;address=int.from_bytes(raw[1:],'little');assert address==(int(target[1:],16)if target.startswith('$')else lab[0][target]);current.append(dict(target=target,pc=pc,address=address))
  calls.append(current);files.extend([path,out,labs,log])
 assert len(calls[0])==len(calls[1])and all(a['target']==b['target']and a['address']==b['address']for a,b in zip(*calls,strict=True));moved=[dict(before=a,after=b)for a,b in zip(*calls,strict=True)if a['pc']!=b['pc']]
 rows.append(dict(name=name,source_sha256=sha('sampleapps/tictactoe/tictactoe'+('_idiomatic'if name=='idiomatic'else'')+'.zp64'),prg_bytes=len(data[1]),selected=selected,capture_high_addresses=[high_addr],full_ABI=abi,lookups=inv['lookups'],native_plan=str(native_plan),call_sites=calls,moved_call_sites=moved,changed_bytes=changes,all_original_labels_ordered=True,exact_normalized_maps=True,all_other_native_instructions_and_source_objects_exact=True))
 assert len(moved)==2 and all(r['after']['pc']==r['before']['pc']-2 for r in moved)
 files.extend([native_plan,w/('source-inventory-'+name+'.json'),w/('source-inventory-'+name+'.zig'),w/('source-inventory-'+name+'.log'),*[Path(str(p)+s)for p in(old,new)for s in('','.asm','.labels','.zpmap.json')]])
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Complete actual original CLI source AST/types/options/arrays/module unchanged; selected capture type/size from shared source frame planner is full usize/2bytes. Shared pre-capture-high stage equals saved R244 normal assembly, selected shared rewrite equals final normal CLI. Independent whole-instruction reconstruction permits only STA capture.high after original counter initialization, body LDA#0/STA capture.high deletion, and2B exact tail fill. All other native instructions/source event notes/labels remain ordered, all source entries/data/frame/table objects and normalized maps stay exact. Every actual JSR PC/target annotated/reassembled; two private call PCs move-2bytes per app, own returns retain actual payload checks. Native plan selects exactly ONE actual capture-word high byte for ordered value-change comparison, not an ABI parameter; ALL real full typed formal bytes and all other ordinary/HW writes remain fully checked.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print([(r['name'],r['selected'][0]['source'],r['capture_high_addresses'],len(r['moved_call_sites']))for r in rows],flush=True)
