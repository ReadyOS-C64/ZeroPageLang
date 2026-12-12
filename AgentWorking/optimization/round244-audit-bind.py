"""Independent source/native decision reconstruction and complete original ABI binding."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round244');rows=[];files=[Path(__file__),w/'inventory.py']
for name in('original','idiomatic'):
 old,new=[w/'applications'/('tictactoe_'+name+'-'+p+'.prg')for p in('before','after')];data=[p.read_bytes()for p in(old,new)];lab=[labels(Path(str(p)+'.labels'))for p in(old,new)];maps=[json.load(open(str(p)+'.zpmap.json'))for p in(old,new)];asm=[Path(str(p)+'.asm').read_text()for p in(old,new)];inv=json.load(open(w/('source-inventory-'+name+'.json')));prior=json.load(open('build/opt-after/round243/source-inventory-'+name+'.json'))
 assert all(inv[k]==prior[k]for k in('functions','type_declarations','arrays','options','module'));assert inv['regional_changed']and len(inv['lookups'])==1
 assert data[0][:2]==data[1][:2]==b'\1\10'and len(data[0])==len(data[1])==(7518 if name=='original'else 7677)
 marker=re.search(r'; bounded parity membership owner=(\w+) source=(\w+) last=(\d+) interior_padding=(\d+)',asm[1]);assert marker
 owner,symbol,last,padding=marker.groups();source_symbol=symbol;last,padding=int(last),int(padding);function=next(f for f in inv['functions']if f['name']==owner);assert function['return_type']=={'bool':{}}and not function['exported'];param=next(p for p in function['params']if owner+'_'+p['name']==symbol);assert param['ty']=={'u8':{}}
 def progression(expr):
  if 'bool_or'in expr:return progression(expr['bool_or']['lhs'])+progression(expr['bool_or']['rhs'])
  assert set(expr)=={'eq'};args=expr['eq'];assert args['lhs']=={'value':{'ident':param['name']}};return[args['rhs']['value']['int']]
 def candidates(body):
  out=[]
  for stmt in body:
   if 'if_stmt'in stmt:out+=candidates(stmt['if_stmt']['then_body'])+candidates(stmt['if_stmt']['else_body'])
   if 'return_expr'in stmt:
    try:out.append(progression(stmt['return_expr']))
    except(AssertionError,KeyError):pass
  return out
 assert list(range(0,last+1,2))in candidates(function['body'])
 normalized=[json.loads(json.dumps(m))for m in maps]
 for m in normalized:
  m['prg'].pop('path')
  for section in m['sections']:
   if section['kind']=='code':section['labels'].sort()
 assert normalized[0]==normalized[1]
 assert set(lab[0])==set(lab[1]);sections=maps[0]['sections'];ranges=[(s['start'],s['end'])for s in sections if s['kind']=='code'and s['start']is not None];ranges.append((lab[0]['clearScreen'],lab[0]['zeropage_math_tmp']))
 def body(text,owner):return text.split('; zeropage_section_begin owner=function:'+owner+' kind=code',1)[1].split('; zeropage_section_end owner=function:'+owner+' kind=code',1)[0].splitlines()[1:]
 def meaningful(lines):return[s.strip()for s in lines if s.strip()and not s.strip().startswith(';')]
 for f in inv['functions']:
  assert lab[0][f['name']]==lab[1][f['name']];parts=[body(t,f['name'])for t in asm];oldpart,newpart=map(meaningful,parts);expected=list(oldpart)
  if f['name']==owner:
   first=next(i for i in range(len(oldpart)-2)if oldpart[i:i+2]==['lda '+symbol,'cmp #0']and oldpart[i+2].startswith('beq '));fast_label=oldpart[first+2][4:];fast=oldpart.index(fast_label+':');finish=oldpart.index('rts',fast);assert oldpart[finish-6].endswith(':')and oldpart[finish-3].endswith(':')and oldpart[finish-1].endswith(':');false_label,done_label=oldpart[finish-6][:-1],oldpart[finish-1][:-1]
   middle=oldpart[first+3:fast];assert middle[0].endswith(':');begin=lab[0][middle[0][:-1]];limit=lab[0][fast_label];assert limit-begin==padding+12
   recipe=['cmp #'+str(last+1),'bcs '+false_label,'and #1','eor #1','sec','jmp '+done_label]
   expected[first+3:fast]=recipe+[s for s in middle if s.endswith(':')]+['nop']*padding
   assert lab[0][fast_label]==lab[1][fast_label]and lab[0][false_label]==lab[1][false_label]and lab[0][done_label]==lab[1][done_label]
   def run(lines,value,carry):
    targets={s[:-1]:i for i,s in enumerate(lines)if s.endswith(':')};pc=first;a=0xa7;c=carry;n=z=False
    for step in range(1000):
     s=lines[pc];pc+=1
     if s.endswith(':'):continue
     op,*arg=s.split();arg=' '.join(arg)
     if op=='rts':return(a,c,n,z)
     if op=='lda':a=value if arg==symbol else int(arg[1:]);n,z=bool(a&128),a==0
     elif op=='cmp':v=int(arg[1:]);c=a>=v;v=(a-v)&255;n,z=bool(v&128),v==0
     elif op=='sec':c=True
     elif op in('and','eor'):v=int(arg[1:]);a=(a&v)if op=='and'else(a^v);n,z=bool(a&128),a==0
     elif op in('jmp','beq','bne','bcs'):
      if op=='jmp'or(op=='beq'and z)or(op=='bne'and not z)or(op=='bcs'and c):pc=targets[arg]
     else:raise AssertionError(('unexpected executed opcode',s))
    raise AssertionError('cycle')
   for value in range(256):
    for carry in(False,True):assert run(oldpart,value,carry)==run(newpart,value,carry)==(int(value<=last and value%2==0),True,False,not(value<=last and value%2==0))
  assert expected==newpart,(name,f['name']);assert[r.strip()for r in parts[0]if r.strip().startswith('; zeropage_')]==[r.strip()for r in parts[1]if r.strip().startswith('; zeropage_')]
 changes=[i+0x801-2 for i,(a,b)in enumerate(zip(data[0],data[1],strict=True))if a!=b];assert changes and all(begin<=at<limit for at in changes)
 for label in lab[0]:
  if not begin<=lab[0][label]<limit:assert lab[0][label]==lab[1][label],label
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
 names=[f['name']for f in inv['functions']];plan.append(' '.join(str(names.index(n))for n in('main','drawBoard','pixelOffset','glyphFilled','glyphColor','moveCursor','firstPreferredEmpty')));plan.extend([str(len(ranges)),*[f'{lo} {hi}'for lo,hi in ranges]]);plan.append('0');native_plan=w/('native-'+name+'.plan');native_plan.write_text('\n'.join(plan)+'\n')
 calls=[];annotations=[]
 for phase,image,text in zip(('before','after'),(old,new),asm):
  lines=[];targets=[]
  for raw in text.splitlines():
   if raw.strip().startswith('jsr '):lines.append('zeropage_r244_call_'+str(len(targets))+':');targets.append(raw.strip()[4:])
   lines.append(raw)
  path=w/(name+'-'+phase+'-call-labels.asm');path.write_text('\n'.join(lines)+'\n');out=w/(name+'-'+phase+'-call-labels.prg');labs=Path(str(out)+'.labels');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(labs),'-o',str(out),str(path)],capture_output=True,text=True);log=Path(str(out)+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert out.read_bytes()==image.read_bytes();marked=labels(labs);current=[]
  for i,target in enumerate(targets):
   pc=marked['zeropage_r244_call_'+str(i)];at=pc-0x801+2;raw=image.read_bytes()[at:at+3];assert raw[0]==0x20;address=int.from_bytes(raw[1:],'little');assert address==(int(target[1:],16)if target.startswith('$')else lab[0][target]);current.append(dict(target=target,pc=pc,address=address))
  calls.append(current);files.extend([path,out,labs,log])
 assert len(calls[0])==len(calls[1])and all(a['target']==b['target']and a['address']==b['address']for a,b in zip(*calls,strict=True));moved=[dict(before=a,after=b)for a,b in zip(*calls,strict=True)if a['pc']!=b['pc']]
 rows.append(dict(name=name,source_sha256=sha('sampleapps/tictactoe/tictactoe'+('_idiomatic'if name=='idiomatic'else'')+'.zp64'),prg_bytes=len(data[1]),selected=[dict(owner=owner,source=source_symbol,last=last,source_full_parameter=param,interior_padding_bytes=padding,edited_start=begin,edited_end=limit)],private_formal_addresses=[],production_and_independent_truth_flag_cases=512,full_ABI=abi,lookups=inv['lookups'],native_plan=str(native_plan),call_sites=calls,moved_call_sites=moved,changed_bytes=changes,all_original_labels_ordered=True,exact_normalized_maps=True,all_other_native_bytes_and_source_objects_exact=True,zero_fast_path_and_suffix_addresses_exact=True))
 assert not moved
 files.extend([native_plan,w/('source-inventory-'+name+'.json'),w/('source-inventory-'+name+'.zig'),w/('source-inventory-'+name+'.log'),*[Path(str(p)+s)for p in(old,new)for s in('','.asm','.labels','.zpmap.json')]])
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Complete actual unchanged CLI source AST/types/options/arrays/module. Shared pre-membership stage equals saved R243 normal assembly and selected shared rewrite equals final normal CLI. Independent whole-instruction reconstruction allows only the six range/parity instructions replacing the original pure middle decision plus exactly-sized unreachable NOP padding; all original labels/source notes stay ordered. Every byte outside the actual selected interval, source entry/RTS/zero fast path/suffix, frame/data/table/full typed ABI and normalized map stays exact (code label alias-order normalized; assembly label order is exact). Independent512case byte/carry truth+full affected flag interpretation per app. All actual JSR sites/targets annotated/reassembled and exactly fixed. Native plan has zero projected formal addresses: all source/memory/HW writes remain fully ordered.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print([(r['name'],r['selected'][0]['interior_padding_bytes'],len(r['moved_call_sites']))for r in rows],flush=True)
