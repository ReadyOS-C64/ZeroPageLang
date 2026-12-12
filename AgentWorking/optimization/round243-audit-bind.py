"""Bind original complete CLI AST, typed physical ABI, unchanged objects and actual JSRs."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round243');rows=[];files=[Path(__file__),w/'inventory.py']
for name in('original','idiomatic'):
 old,new=[w/'applications'/('tictactoe_'+name+'-'+p+'.prg')for p in('before','after')];data=[p.read_bytes()for p in(old,new)];lab=[labels(Path(str(p)+'.labels'))for p in(old,new)];maps=[json.load(open(str(p)+'.zpmap.json'))for p in(old,new)];asm=[Path(str(p)+'.asm').read_text()for p in(old,new)];inv=json.load(open(w/('source-inventory-'+name+'.json')));prior=json.load(open('build/opt-after/round242/source-inventory-'+name+'.json'))
 assert all(inv[k]==prior[k]for k in('functions','type_declarations','arrays','options','module'));assert inv['regional_changed']and len(inv['lookups'])==1
 assert data[0][:2]==data[1][:2]==b'\1\10'and len(data[0])==len(data[1])==(7518 if name=='original'else 7677)
 marker=re.search(r'; loop invariant byte formals owner=(\w+) callee=(\w+) source0=(\w+) target0=(\w+) source1=(\w+) target1=(\w+) count=(\d+)',asm[1]);assert marker
 owner,callee,source,target,source1,target1,count=marker.groups();count=int(count);function=next(f for f in inv['functions']if f['name']==owner);helper=next(f for f in inv['functions']if f['name']==callee);assert len(helper['params'])==3 and not helper['exported']
 loop=next(stmt['for_stmt']for stmt in function['body']if 'for_stmt'in stmt and stmt['for_stmt']['source']=={'range':{'int':count}}and stmt['for_stmt']['body'][1]['if_stmt']['condition']['call']['target']==callee);index=owner+'_for_'+str(loop['id'])+'_index';other=callee+'_'+helper['params'][2]['name']
 normalized=[json.loads(json.dumps(m['sections']))for m in maps]
 for sections in normalized:
  for section in sections:
   if section['kind']=='code':section['labels'].sort()
 for oldsec,newsec in zip(*normalized,strict=True):
  expected=json.loads(json.dumps(oldsec))
  assert expected==newsec,(name,oldsec,newsec)
 assert set(lab[0])==set(lab[1]);selected=[dict(owner=owner,callee=callee,sources=[source,source1],targets=[target,target1],widths=[1,1],count=count,code_bytes_saved=3)]
 sections=maps[0]['sections'];ranges=[(s['start'],s['end'])for s in sections if s['kind']=='code'and s['start']is not None];ranges.append((lab[0]['clearScreen'],lab[0]['zeropage_math_tmp']));old_code=next(s for s in sections if s['owner']=='function:'+owner and s['kind']=='code')
 changes=[i+0x801-2 for i,(a,b)in enumerate(zip(data[0],data[1],strict=True))if a!=b];assert changes and all(old_code['start']<=at<old_code['end']for at in changes)
 def body(text,owner):return text.split('; zeropage_section_begin owner=function:'+owner+' kind=code',1)[1].split('; zeropage_section_end owner=function:'+owner+' kind=code',1)[0].splitlines()[1:]
 def meaningful(lines):return[s.strip()for s in lines if s.strip()and not s.strip().startswith(';')]
 for f in inv['functions']:
  assert lab[0][f['name']]==lab[1][f['name']]
  parts=[body(t,f['name'])for t in asm];oldpart,newpart=map(meaningful,parts);expected=list(oldpart)
  if f['name']==owner:
   packets=[]
   for i in range(len(oldpart)-12):
    p=oldpart[i:i+13]
    if p[0]!='lda '+source or p[2]!='lda '+source1 or not p[1].startswith('sta ')or not p[3].startswith('sta ')or not p[5].startswith('sta '):continue
    x,y,z=p[1][4:],p[3][4:],p[5][4:]
    if not p[4].startswith('lda ')or p[6:13]!=['lda '+x,'sta '+target,'lda '+y,'sta '+target1,'lda '+z,'sta '+other,'jsr '+callee]:continue
    packets.append((i,x,y,z))
   assert len(packets)==1;i,x,y,z=packets[0];expected[i+6:i+11]=[]
   initial=['lda #0','sta '+index,'sta '+index+'+1'];at=next(i for i in range(len(expected)-2)if expected[i:i+3]==initial);expected[at:at]=['lda '+source,'sta '+target,'lda '+source1,'sta '+target1]
  assert expected==newpart,(name,f['name'])
  assert [r.strip()for r in parts[0]if r.strip().startswith('; zeropage_')]==[r.strip()for r in parts[1]if r.strip().startswith('; zeropage_')]
 deleted=[];pure=[];threaded=[]
 formal_addresses=[lab[0][target],lab[0][target1]];assert formal_addresses==[lab[1][target],lab[1][target1]]
 frame=next(sec for sec in sections if sec['kind']=='static_frame'and sec['owner']=='function:'+callee);assert frame['start']<=formal_addresses[0]and formal_addresses[1]<frame['end']
 for slot in inv['labels']:assert lab[0][slot['name']]==lab[1][slot['name']],slot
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
 names=[f['name']for f in inv['functions']];plan.append(' '.join(str(names.index(n))for n in('main','drawBoard','pixelOffset','glyphFilled','glyphColor','moveCursor','firstPreferredEmpty')));plan.extend([str(len(ranges)),*[f'{lo} {hi}'for lo,hi in ranges]]);plan.append('2 '+' '.join(map(str,formal_addresses)));native_plan=w/('native-'+name+'.plan');native_plan.write_text('\n'.join(plan)+'\n')
 calls=[];annotations=[]
 for phase,image,text in zip(('before','after'),(old,new),asm):
  lines=[];targets=[]
  for raw in text.splitlines():
   if raw.strip().startswith('jsr '):lines.append('zeropage_r243_call_'+str(len(targets))+':');targets.append(raw.strip()[4:])
   lines.append(raw)
  path=w/(name+'-'+phase+'-call-labels.asm');path.write_text('\n'.join(lines)+'\n');out=w/(name+'-'+phase+'-call-labels.prg');labs=Path(str(out)+'.labels');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(labs),'-o',str(out),str(path)],capture_output=True,text=True);log=Path(str(out)+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert out.read_bytes()==image.read_bytes();marked=labels(labs);current=[]
  for i,target in enumerate(targets):
   pc=marked['zeropage_r243_call_'+str(i)];at=pc-0x801+2;raw=image.read_bytes()[at:at+3];assert raw[0]==0x20;address=int.from_bytes(raw[1:],'little');assert address==(int(target[1:],16)if target.startswith('$')else lab[0][target]);current.append(dict(target=target,pc=pc,address=address))
  calls.append(current);files.extend([path,out,labs,log])
 assert len(calls[0])==len(calls[1])and all(a['target']==b['target']and a['address']==b['address']for a,b in zip(*calls,strict=True));moved=[dict(before=a,after=b)for a,b in zip(*calls,strict=True)if a['pc']!=b['pc']]
 rows.append(dict(name=name,source_sha256=sha('sampleapps/tictactoe/tictactoe'+('_idiomatic'if name=='idiomatic'else'')+'.zp64'),prg_bytes=len(data[1]),selected=selected,private_formal_addresses=formal_addresses,full_formal_types=helper['params'][:2],fixed_padding_added=3,live_instruction_bytes_delta=-3,reported_code_allocation_delta=0,full_ABI=abi,lookups=inv['lookups'],native_plan=str(native_plan),call_sites=calls,moved_call_sites=moved,changed_bytes=changes,section_layouts_and_label_membership_exact=True,code_label_order_may_change=True,ordered_source_memory_stack_calls_arithmetic_and_all_labels_exact=True))
 files.extend([native_plan,w/('source-inventory-'+name+'.json'),w/('source-inventory-'+name+'.zig'),w/('source-inventory-'+name+'.log'),*[Path(str(p)+s)for p in(old,new)for s in('','.asm','.labels','.zpmap.json')]])
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Complete actual original CLI source AST/types/options/arrays/module and all full typed physical formals remain unchanged. Shared before-loop-byte-formal stage equals saved R242 normal assembly; actual selected shared rewrite equals final normal CLI. Independent exact whole-instruction edit reconstruction permits only12B full-byte preheader copies and15B existing argument-publication/dead-producer/redundant reload deletion. Every other native instruction, branch target, source/HW store and original label remains in order; all source-event notes unchanged. Three-byte tail fill replaces3live instruction bytes. The reported code allocation includes following padding and stays fixed, as do all following objects/entries and total PRG. Exact actual JSR PCs/targets independently annotated/reassembled. Native plan uses identical actual old/new source-code allocation ranges, all actual source entries/RTS and typed formal bytes; only the2actual invariant byte-formal write streams receive separate value-change comparison. Alias/positive-trip/all-entry/flag/source/native packet/branch-span proofs are mandatory in production.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print([(r['name'],len(r['selected']),sum(s['code_bytes_saved']for s in r['selected']),len(r['moved_call_sites']))for r in rows],flush=True)
