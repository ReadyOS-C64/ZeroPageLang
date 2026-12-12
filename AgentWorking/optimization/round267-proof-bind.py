"""Bind exact source/ABI/native edits and actual independently assembled bytes."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round267');tasks=json.load(open(w/'source-proof/tasks.json'));ops=set('lda ldx ldy sta stx sty adc sbc and ora eor cmp cpx cpy inc dec asl lsr rol ror bit tax txa tay tya tsx txs inx dex iny dey pha pla php plp clc sec cli sei cld sed clv nop jsr jmp rts rti brk bcc bcs beq bne bmi bpl bvc bvs'.split());rows=[]
def calls(v):
 if isinstance(v,list):return sum((calls(x)for x in v),[])
 if not isinstance(v,dict):return[]
 return ([v['call']['target']]if set(v)=={'call'}and'target'in v['call']else[])+sum((calls(x)for x in v.values()),[])
for task in tasks:
 name=task['name'];folder=w/'native'/name;folder.mkdir(parents=True,exist_ok=True);catalog=json.load(open(task['inventory']));assert catalog['closed']and catalog['image_unobserved']and catalog['hardware_unobserved'];fs={f['name']:f for f in catalog['functions']};layouts={f['name']:f for f in catalog['layouts']};stack=catalog['stack'];base=stack['base'];contexts={};edges={n:[target.replace('.', '_')for target in calls(f['body'])]for n,f in fs.items()};assert all(target in fs for targets in edges.values()for target in targets)
 def visit(n,fp,sp,active=()):
  assert n in fs and n not in active
  if n in contexts:assert contexts[n]==(fp,sp);return
  contexts[n]=(fp,sp);caller=layouts[n];next_sp=fp+caller['size']+2 if caller['policy']=='stack'else sp
  for c in edges[n]:
   assert c in fs
   if layouts[c]['policy']=='stack':visit(c,next_sp,next_sp+layouts[c]['size'],active+(n,))
   else:visit(c,fp,next_sp,active+(n,))
 visit('main',base,base);assert all(base<=fp<=sp<=base+stack['size']for fp,sp in contexts.values())
 before,after=[Path(task[k]+'.asm').read_text().splitlines()for k in ['before','after']];removed=[];j=0;owner=None
 for i,line in enumerate(before):
  if j<len(after)and line==after[j]:j+=1
  else:removed.append(i)
 assert j==len(after)and len(removed)==2
 source_owners={};current=None
 for i,l in enumerate(before):
  if m:=re.match(r'; zeropage_section_begin owner=function:(\w+) kind=code',l):current=m[1]
  if current:source_owners[i]=current
  if l.startswith('; zeropage_section_end '):current=None
 caller=source_owners[removed[0]];assert source_owners[removed[1]]==caller and layouts[caller]['policy']=='stack';link=contexts[caller][0]+layouts[caller]['size'];saved_fp=contexts[caller][0];assert link+2<=base+stack['size']
 subsequent=next(re.fullmatch(r'\s*jsr (\w+)\s*',l)[1]for l in before[removed[-1]+1:]if re.fullmatch(r'\s*jsr (\w+)\s*',l));assert subsequent in edges[caller]and layouts[subsequent]['policy']=='static'and contexts[subsequent]==(saved_fp,link+2)
 orders=[list(enumerate(before)),[(i,l)for i,l in enumerate(before)if i not in removed]];labs=[];images=[]
 for phase,normal,ordered in zip(['before','after'],[task['before'],task['after']],orders):
  raw=[]
  for i,line in ordered:
   op=line.strip().split(' ',1)[0]
   if op in ops:raw.append(f'r267_instruction_{i}:')
   if (line.startswith('; zeropage_section_begin ')or line.startswith('; zeropage_section_end ')or line.strip().startswith('; zeropage_private_')):raw.append(f'r267_boundary_{i}:')
   raw.append(line)
   if op in ops:raw.append(f'r267_end_{i}:')
  asm=folder/(phase+'.asm');asm.write_text('\n'.join(raw)+'\n');image=folder/(phase+'.prg');p=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(image)+'.labels','-o',str(image),str(asm)],capture_output=True,text=True);Path(str(image)+'.log').write_text(p.stdout+p.stderr);p.check_returncode();assert image.read_bytes()==Path(normal).read_bytes();images.append(image);labs.append(labels(Path(str(image)+'.labels')))
 objects=[];maps=[json.load(open(task[k]+'.zpmap.json'))for k in ['before','after']];sections=[[s for s in m['sections']if s['kind']!='code'and s['size']]for m in maps];assert len(sections[0])==len(sections[1])
 for x,y in zip(*sections):assert (x['kind'],x['owner'],x['size'],x['labels'])==(y['kind'],y['owner'],y['size'],y['labels']);objects.append((x['start'],y['start'],x['size']))
 names=[n for n in fs if n in labs[0]];assert set(names)==set(contexts)=={n for n in fs if n in labs[1]};functions=[]
 for n in names:
  f=fs[n];frame=layouts[n];params=[];typed=[s for s in frame['slots']if s['kind']=='param'];assert len(typed)==len(f['params'])
  for param,slot in zip(f['params'],typed):
   assert param['name']==slot['name']and param['ty']==slot['declared_type']and slot['size']in(1,2)
   locs=[contexts[n][0]+slot['offset']]*2 if frame['policy']=='stack'else[l[n+'_'+param['name']]for l in labs];params.append((*locs,slot['size']))
  functions.append(dict(name=n,pc=[l[n]for l in labs],fp=contexts[n][0],sp=contexts[n][1],params=params,original=f,layout=frame))
 instructions=[];blobs=[p.read_bytes()for p in images];code=[s for s in maps[0]['sections']if s['kind']=='code'and s['start']is not None]
 for i,line in orders[0]:
  if f'r267_instruction_{i}'not in labs[0]:continue
  pc=[l.get(f'r267_instruction_{i}',0)for l in labs];length=labs[0][f'r267_end_{i}']-pc[0];assert length in(1,2,3)
  if i in removed:
   assert pc[1]==0;continue
  assert pc[1]and labs[1][f'r267_end_{i}']-pc[1]==length
  encoded=[blob[at-0x801+2:at-0x801+2+length]for blob,at in zip(blobs,pc)];assert encoded[0][0]==encoded[1][0];text=line.strip()
  if encoded[0]!=encoded[1]:
   op,operand=text.split(None,1)
   if op in {'bcc','bcs','beq','bne','bmi','bpl','bvc','bvs'}:
    assert length==2
    for bs,l,at in zip(encoded,labs,pc):assert -128<=l[operand]-at-2<=127 and bs[1]==((l[operand]-at-2)&255)
   else:
    assert length==3;m=re.fullmatch(r'([A-Za-z_]\w*)(?:([+-]\d+))?',operand.removeprefix('@w ').split(',')[0]);assert m,text
    for bs,l in zip(encoded,labs):assert int.from_bytes(bs[1:],'little')==l[m[1]]+int(m[2]or'0')
  native_owner=next((s['owner'].removeprefix('function:')for s in code if s['start']<=pc[0]<s['end']),None);owner_id=names.index(native_owner)if native_owner in names else len(names);instructions.append((i,*pc,length,owner_id,text))
 markers=[]
 for i,line in orders[0]:
  m=re.fullmatch(r'\s*; zeropage_private_(arena|local)_store (.*)',line)
  if not m:continue
  fields=dict(v.split('=',1)for v in m[2].split());frame=layouts[fields['owner']];slot=next(s for s in frame['slots']if s['name']==fields['binding']);byte=int(fields['byte']);assert byte<slot['size'];reg='axyc'.index(fields['register'])
  if m[1]=='arena':assert frame['policy']=='stack'and int(fields['fp'])==contexts[frame['name']][0]and int(fields['offset'])==slot['offset']and int(fields['width'])==slot['size']
  else:assert fields['label']==frame['name']+'_'+slot['name']
  markers.append([*[l[f'r267_boundary_{i}']for l in labs],i,byte,reg])
 links=[]
 for byte,i in enumerate(removed):
  pc=labs[0][f'r267_instruction_{i}'];bs=blobs[0][pc-0x801+2:];assert bs[0]in(0x91,0x8d);assert bs[1]==stack['zp']['sp']if bs[0]==0x91 else int.from_bytes(bs[1:3],'little')==link+byte;links.append([i,pc,2 if bs[0]==0x91 else 3,link+byte,(saved_fp>>(8*byte))&255])
 plan=folder/'plan';lines=[f'{base} {base+stack["size"]} {stack["zp"]["sp"]} {stack["zp"]["fp"]} {names.index("main")} {names.index("benchmark")} {1 if name=="xor"else 2}',str(len(instructions)),*[f'{i} {a} {b} {n} {owner}'for i,a,b,n,owner,t in instructions],str(len(objects)),*[f'{a} {b} {n}'for a,b,n in objects],str(len(functions))]
 for f in functions:lines += [f'{f["pc"][0]} {f["pc"][1]} {f["fp"]} {f["sp"]} {len(f["params"])}',*[f'{a} {b} {n}'for a,b,n in f['params']]]
 lines += [str(len(markers)),*[' '.join(map(str,x))for x in markers],str(len(links)),*[' '.join(map(str,x))for x in links]];plan.write_text('\n'.join(lines)+'\n');row=dict(**task,images=[str(p)for p in images],plan=str(plan),instructions=instructions,objects=objects,functions=functions,markers=markers,removed_links=links,source_contexts=contexts);rows.append(row);print(name,'full source/ABI/native binding',len(instructions),'retained instructions',len(functions),'actual functions',len(markers),'actual source carriers','link',hex(link),flush=True)
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',scope='actual checked normal CLI candidate; not installed',rows=rows),indent=2)+'\n')
