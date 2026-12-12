"""Exact pure-deletion binding, complete source/ABI and real native call identities."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import labels
from run_call_calibration import sha
w=Path('build/opt-after/round272');tasks=json.load(open(w/'source-proof/tasks.json'));ops=set('lda ldx ldy sta stx sty adc sbc and ora eor cmp cpx cpy inc dec asl lsr rol ror bit tax txa tay tya tsx txs inx dex iny dey pha pla php plp clc sec cli sei cld sed clv nop jsr jmp rts rti brk bcc bcs beq bne bmi bpl bvc bvs'.split());rows=[]
def source_calls(v):
 if isinstance(v,list):return sum((source_calls(x)for x in v),[])
 if not isinstance(v,dict):return[]
 return ([v['call']['target']]if set(v)=={'call'}and'target'in v['call']else[])+sum((source_calls(x)for x in v.values()),[])
for task in tasks:
 name=task['name'];folder=w/'native'/name;folder.mkdir(parents=True,exist_ok=True);cat=json.load(open(task['inventory']));assert cat['closed']and cat['image_unobserved']and cat['hardware_unobserved'];fs={f['name']:f for f in cat['functions']};layouts={f['name']:f for f in cat['layouts']};stack=cat['stack'];base=stack['base']if stack else 0;contexts={};edges={n:[target.replace('.','_')for target in source_calls(f['body'])]for n,f in fs.items()};assert all(t in fs for es in edges.values()for t in es)
 def visit(n,fp,sp,active=()):
  assert n not in active
  if n in contexts:assert contexts[n]==(fp,sp);return
  contexts[n]=(fp,sp);f=layouts[n];nextsp=fp+f['size']+2 if f['policy']=='stack'else sp
  for c in edges[n]:visit(c,nextsp if layouts[c]['policy']=='stack'else fp,nextsp+layouts[c]['size']if layouts[c]['policy']=='stack'else nextsp,active+(n,))
 visit('main',base,base)
 old,after=[Path(task[k]+'.asm').read_text().splitlines()for k in ['before','after']];a=[(i,l)for i,l in enumerate(old)if l.strip()];b=[l for l in after if l.strip()];dropped=[];padding=[];orders=[a,[]];cursor=0
 for pos,(i,one)in enumerate(a):
  if b[cursor].startswith('; call input loop layout padding bytes='):
   m=re.fullmatch('; call input loop layout padding bytes=(\d+)',b[cursor]);assert m and int(m[1])>0;assert b[cursor+1].strip()==f'.fill {m[1]},0';assert pos>0 and re.fullmatch('; zeropage_section_end owner=function:\w+ kind=code',a[pos-1][1]);padding.append(dict(bytes=int(m[1]),tail_raw=a[pos-1][0]));orders[1].extend([(1000000+cursor,b[cursor]),(1000001+cursor,b[cursor+1])]);cursor+=2
  two=b[cursor];cursor+=1
  if one==two:orders[1].append((i,two));continue
  m=re.fullmatch('; call input dead value owner=(\w+) callee=(\w+) outputs=(\d+)',two);assert m,(name,i,one,two);op,*operand=one.strip().split(None,1);mask=({'lda':97,'ldx':98,'ldy':100}.get(op)if op in('lda','ldx','ldy')else 98 if op in('tax','inx','dex')else 100 if op in('tay','iny','dey')else 97 if op in('txa','tya')else 16 if op in('clc','sec')else 128 if op=='clv'else None);assert mask==int(m[3]);assert (operand and re.fullmatch(r'#(?:\$[0-9a-fA-F]{1,2}|[0-9]{1,3})',operand[0]))if op in('lda','ldx','ldy')else not operand
  if m[2]!='local':assert m[2]in edges[m[1]]
  dropped.append(dict(raw=i,owner=m[1],callee=m[2],mask=mask,text=one.strip()));orders[1].append((100000+i,two))
 assert cursor==len(b)
 assert sum(p['bytes']for p in padding)<=sum(2 if d['text'].split()[0]in('lda','ldx','ldy')else 1 for d in dropped)
 labs=[];images=[]
 for phase,normal,ordered in zip(['before','after'],[task['before'],task['after']],orders):
  annotation=[]
  for i,line in ordered:
   annotation.append(f'r272_line_{i}:');op=line.strip().split()[0]
   if op in ops:annotation.append(f'r272_instruction_{i}:')
   annotation.append(line)
   if op in ops:annotation.append(f'r272_end_{i}:')
  asm=folder/(phase+'.asm');asm.write_text('\n'.join(annotation)+'\n');image=folder/(phase+'.prg');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(image)+'.labels','-o',str(image),str(asm)],capture_output=True,text=True);Path(str(image)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();assert image.read_bytes()==Path(normal).read_bytes();images.append(image);labs.append(labels(Path(str(image)+'.labels')))
 maps=[json.load(open(task[k]+'.zpmap.json'))for k in['before','after']];objects=[];sections=[[s for s in m['sections']if s['kind']!='code'and s['size']]for m in maps];assert len(sections[0])==len(sections[1])
 for x,y in zip(*sections):assert(x['kind'],x['owner'],x['size'],x['labels'])==(y['kind'],y['owner'],y['size'],y['labels']);objects.append((x['start'],y['start'],x['size']))
 names=[n for n in fs if n in labs[0]];assert set(names)=={n for n in fs if n in labs[1]};inlined=[n for n in contexts if n not in names];assert all('; zeropage_inline_begin function='+n in '\n'.join(old) and '; zeropage_inline_end function='+n in '\n'.join(old)for n in inlined);assert set(names)|set(inlined)==set(contexts);functions=[]
 for n in names:
  f=fs[n];frame=layouts[n];params=[];typed=[s for s in frame['slots']if s['kind']=='param'];roots=[r for r in cat['roots']if r['owner']==n and r['origin']=='parameter'];assert len(typed)==len(f['params'])
  for param,slot in zip(f['params'],typed):
   assert param['name']==slot['name']and param['ty']==slot['declared_type']and slot['size']in(1,2)
   if frame['policy']=='stack':locs=[contexts[n][0]+slot['offset']]*2
   else:
    root=next(r for r in roots if r['binding']==param['name']);assert root['width']==slot['size'];locs=[l[root['label']]for l in labs]
   params.append((*locs,slot['size']))
  functions.append(dict(name=n,pc=[l[n]for l in labs],fp=contexts[n][0],sp=contexts[n][1],params=params,original=f,layout=frame))
 instructions=[];blobs=[p.read_bytes()for p in images];codes=[[s for s in m['sections']if s['kind']=='code'and s['start']is not None]for m in maps]
 for i,line in orders[0]:
  key=f'r272_instruction_{i}';pc=[l.get(key,0)for l in labs]
  if not pc[0]:assert not pc[1];continue
  length=labs[0][f'r272_end_{i}']-pc[0];assert length in(1,2,3);encoded=[bs[at-0x801+2:at-0x801+2+length]if at else None for bs,at in zip(blobs,pc)]
  if pc[1]:
   assert labs[1][f'r272_end_{i}']-pc[1]==length and encoded[0][0]==encoded[1][0]
   if encoded[0]!=encoded[1]:
    op,operand=line.strip().split(None,1)
    if op in {'bcc','bcs','beq','bne','bmi','bpl','bvc','bvs'}:
     assert length==2
     for bs,l,at in zip(encoded,labs,pc):assert -128<=l[operand]-at-2<=127 and bs[1]==((l[operand]-at-2)&255)
    else:
     assert length==3;m=re.fullmatch(r'([A-Za-z_]\w*)(?:([+-]\d+))?',operand.removeprefix('@w ').split(',')[0]);assert m,line
     for bs,l in zip(encoded,labs):assert int.from_bytes(bs[1:],'little')==l[m[1]]+int(m[2]or'0')
  else:assert any(d['raw']==i for d in dropped)
  own=next((s['owner'].removeprefix('function:')for s in codes[0]if s['start']<=pc[0]<s['end']),None);instructions.append((i,*pc,length,names.index(own)if own in names else len(names),line.strip()))
 markers=[]
 for i,line in orders[0]:
  m=re.fullmatch(r'\s*; zeropage_private_(arena|local|parameter)_store (.*)',line)
  if not m:continue
  fields=dict(v.split('=',1)for v in m[2].split());frame=layouts[fields['owner']];slot=next(s for s in frame['slots']if s['name']==fields['binding']);byte=int(fields['byte']);assert byte<slot['size'];reg='axyc'.index(fields['register'])
  if m[1]=='arena':assert frame['policy']=='stack'and int(fields['fp'])==contexts[frame['name']][0]and int(fields['offset'])==slot['offset']and int(fields['width'])==slot['size']
  else:assert fields['label']==frame['name']+'_'+slot['name']
  if m[1]=='parameter':assert slot['kind']=='param' and fields['caller']in fs and fields['owner']in edges[fields['caller']]
  markers.append([*[l[f'r272_line_{i}']for l in labs],i,byte,reg])
 for d in dropped:
  d['pc']=labs[0][f'r272_instruction_{d["raw"]}'];d['next_after']=labs[1][f'r272_line_{100000+d["raw"]}'];assert d['owner']==next(s['owner'].removeprefix('function:')for s in codes[0]if s['start']<=d['pc']<s['end'])
 outputs=2 if task['source'].endswith(('divide_stack.zp64','divide_static.zp64'))else 1;plan=[f'{base} {base+stack["size"]if stack else 0} {stack["zp"]["sp"]if stack else 0} {stack["zp"]["fp"]if stack else 0} {names.index("main")} {names.index("benchmark")} {outputs}',str(len(instructions)),*[f'{i} {a} {b} {n} {own}'for i,a,b,n,own,t in instructions],str(len(objects)),*[f'{a} {b} {n}'for a,b,n in objects],str(len(functions))]
 for f in functions:plan +=[f'{f["pc"][0]} {f["pc"][1]} {f["fp"]} {f["sp"]} {len(f["params"])}',*[f'{a} {b} {n}'for a,b,n in f['params']]]
 plan +=[str(len(markers)),*[' '.join(map(str,m))for m in markers],str(len(dropped)),*[f'{d["pc"]} {d["next_after"]} {d["mask"]} {names.index(d["callee"])+1 if d["callee"]!="local" else 0}'for d in dropped]];path=folder/'plan';path.write_text('\n'.join(plan)+'\n');rows.append(dict(**task,images=[str(p)for p in images],plan=str(path),instructions=instructions,objects=objects,functions=functions,markers=markers,removals=dropped,source_contexts=contexts,loop_layout_padding=padding,all_original_source_functions=len(fs),prior_inlined_source_functions=inlined,prior_source_unreachable_functions=[n for n in fs if n not in contexts]));print(name,task['source'],len(dropped),'pure definitions',len(functions),'full functions',flush=True)
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows),indent=2)+'\n')
