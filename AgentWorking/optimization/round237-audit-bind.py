"""Bind original complete CLI AST, typed physical ABI, unchanged objects and actual JSRs."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round237');rows=[];files=[Path(__file__),w/'inventory.py']
for name in('original','idiomatic'):
 old,new=[w/'applications'/('tictactoe_'+name+'-'+p+'.prg')for p in('before','after')];data=[p.read_bytes()for p in(old,new)];lab=[labels(Path(str(p)+'.labels'))for p in(old,new)];maps=[json.load(open(str(p)+'.zpmap.json'))for p in(old,new)];asm=[Path(str(p)+'.asm').read_text()for p in(old,new)];inv=json.load(open(w/('source-inventory-'+name+'.json')));prior=json.load(open('build/opt-after/round236/source-inventory-'+name+'.json'))
 assert all(inv[k]==prior[k]for k in('functions','type_declarations','arrays','options','module'));assert inv['regional_changed']and len(inv['lookups'])==1
 assert data[0][:2]==data[1][:2]==b'\1\10'and len(data[0])==len(data[1])==(7518 if name=='original'else 7677);normalized=[json.loads(json.dumps(m['sections']))for m in maps]
 for sections in normalized:
  for section in sections:
   if section['kind']=='code':section['labels'].sort()
 assert normalized[0]==normalized[1];assert set(lab[0])==set(lab[1])
 selected=[dict(owner=m[1],jumps=int(m[2]),bytes=int(m[3]))for m in re.finditer(r'; fixed-extent regional control owner=(\w+) jumps=(\d+) bytes=(\d+)',asm[1])];assert len(selected)==(13 if name=='original'else 14)and all(r['bytes']==3*r['jumps']for r in selected)
 sections=maps[0]['sections'];ranges=[(s['start'],s['end'])for s in sections if s['kind']=='code'and s['start']is not None];ranges.append((lab[0]['clearScreen'],lab[0]['zeropage_math_tmp']));allowed=[(s['start'],s['end'])for s in sections if s['kind']=='code'and s['owner'].startswith('function:')and s['owner'][9:]in{r['owner']for r in selected}]
 changes=[i+0x801-2 for i,(a,b)in enumerate(zip(data[0],data[1],strict=True))if a!=b];assert changes and all(any(lo<=at<hi for lo,hi in allowed)for at in changes)
 def body(text,owner):return text.split('; zeropage_section_begin owner=function:'+owner+' kind=code',1)[1].split('; zeropage_section_end owner=function:'+owner+' kind=code',1)[0].splitlines()[1:]
 for f in inv['functions']:
  assert lab[0][f['name']]==lab[1][f['name']]
  parts=[body(t,f['name'])for t in asm]
  strip=lambda lines:[s.strip()for s in lines if s.strip()and not s.strip().startswith(';')]
  noncontrol=lambda lines:[s for s in strip(lines)if not re.match(r'(?:jmp|bcc|bcs|beq|bne|bmi|bpl|bvc|bvs)\s',s)]
  assert noncontrol(parts[0])==noncontrol(parts[1]),f['name']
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
 names=[f['name']for f in inv['functions']];plan.append(' '.join(str(names.index(n))for n in('main','drawBoard','pixelOffset','glyphFilled','glyphColor','moveCursor','firstPreferredEmpty')));plan.extend([str(len(ranges)),*[f'{lo} {hi}'for lo,hi in ranges]]);native_plan=w/('native-'+name+'.plan');native_plan.write_text('\n'.join(plan)+'\n')
 calls=[];annotations=[]
 for phase,image,text in zip(('before','after'),(old,new),asm):
  lines=[];targets=[]
  for raw in text.splitlines():
   if raw.strip().startswith('jsr '):lines.append('zeropage_r237_call_'+str(len(targets))+':');targets.append(raw.strip()[4:])
   lines.append(raw)
  path=w/(name+'-'+phase+'-call-labels.asm');path.write_text('\n'.join(lines)+'\n');out=w/(name+'-'+phase+'-call-labels.prg');labs=Path(str(out)+'.labels');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(labs),'-o',str(out),str(path)],capture_output=True,text=True);log=Path(str(out)+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert out.read_bytes()==image.read_bytes();marked=labels(labs);current=[]
  for i,target in enumerate(targets):
   pc=marked['zeropage_r237_call_'+str(i)];at=pc-0x801+2;raw=image.read_bytes()[at:at+3];assert raw[0]==0x20;address=int.from_bytes(raw[1:],'little');assert address==(int(target[1:],16)if target.startswith('$')else lab[0][target]);current.append(dict(target=target,pc=pc,address=address))
  calls.append(current);files.extend([path,out,labs,log])
 assert len(calls[0])==len(calls[1])and all(a['target']==b['target']and a['address']==b['address']for a,b in zip(*calls,strict=True));moved=[dict(before=a,after=b)for a,b in zip(*calls,strict=True)if a['pc']!=b['pc']];assert moved
 rows.append(dict(name=name,source_sha256=sha('sampleapps/tictactoe/tictactoe'+('_idiomatic'if name=='idiomatic'else'')+'.zp64'),prg_bytes=len(data[1]),selected=selected,full_ABI=abi,lookups=inv['lookups'],native_plan=str(native_plan),call_sites=calls,moved_call_sites=moved,changed_bytes=changes,section_layouts_and_label_membership_exact=True,code_label_order_may_change=True,all_noncontrol_instructions_labels_and_source_objects_exact=True))
 files.extend([native_plan,w/('source-inventory-'+name+'.json'),w/('source-inventory-'+name+'.zig'),w/('source-inventory-'+name+'.log'),*[Path(str(p)+s)for p in(old,new)for s in('','.asm','.labels','.zpmap.json')]])
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Complete original normal CLI loader/AST/types/arrays/options/module unchanged. Shared pre-regional-control stage equals saved R236 normal CLI assembly; actual shared rewrite equals final normal assembly. All source function/data/frame/readonly table entries and section maps stay; all internal label names and noncontrol instructions stay, including full arithmetic/intermediate source/HW stores. Only conditional predicates/targets and removed fixed3B JMPs change; exact tail fill. Original source/native origins and exact immutable guarded compiler lookup certificate are separate, with analysis-only load projection independently checked in shared code. Two zero-byte annotated reassemblies per app reproduce normal PRGs exactly and independently bind every real old/new JSR PC/target; moved source-call PCs explicit. Native checker validates each image own actual return bytes, precise hardware return-role relation and every other source/PHA/ordinary write, not arbitrary stack masking.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print([(r['name'],len(r['selected']),sum(s['jumps']for s in r['selected']),len(r['moved_call_sites']))for r in rows],flush=True)
