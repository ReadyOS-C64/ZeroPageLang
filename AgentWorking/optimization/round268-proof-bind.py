"""Bind actual source/ABI and full normal CLI images, including exact word packets."""
import json,re,subprocess,sys,difflib
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round268');tasks=json.load(open(w/'source-proof/tasks.json'));ops=set('lda ldx ldy sta stx sty adc sbc and ora eor cmp cpx cpy inc dec asl lsr rol ror bit tax txa tay tya tsx txs inx dex iny dey pha pla php plp clc sec cli sei cld sed clv nop jsr jmp rts rti brk bcc bcs beq bne bmi bpl bvc bvs'.split());rows=[]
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
   if layouts[c]['policy']=='stack':visit(c,next_sp,next_sp+layouts[c]['size'],active+(n,))
   else:visit(c,fp,next_sp,active+(n,))
 visit('main',base,base);assert all(base<=fp<=sp<=base+stack['size']for fp,sp in contexts.values())
 before,after=[Path(task[k]+'.asm').read_text().splitlines()for k in ['before','after']];orders=[list(enumerate(before)),[]];edits=[]
 for op,i,j,k,l in difflib.SequenceMatcher(None,before,after,autojunk=False).get_opcodes():
  if op=='equal':orders[1].extend(zip(range(i,j),after[k:l]))
  else:
   assert op=='replace';old=[x.strip()for x in before[i:j]];new=[x.strip()for x in after[k:l]];assert old[-2:]==['lda zeropage_stack_ret_lo','ldx zeropage_stack_ret_hi'];assert len(old)in(4,6,8,10,12,14,16,18)and len(new)==len(old)-2
   for at in range(0,len(new),2):assert old[at].startswith('lda #')and old[at+1].startswith('sta ')and new[at]=='ldy'+old[at][3:]and new[at+1]=='sty'+old[at+1][3:]
   assert before[i-2].strip()=='sta zeropage_stack_ret_lo'and before[i-1].strip()=='stx zeropage_stack_ret_hi';edits.append((i,j,k,l));orders[1].extend((100000+at,after[at])for at in range(k,l))
 assert len(edits)==1
 labs=[];images=[]
 for phase,normal,ordered in zip(['before','after'],[task['before'],task['after']],orders):
  raw=[]
  for i,line in ordered:
   raw.append(f'r268_line_{i}:');op=line.strip().split(' ',1)[0]
   if op in ops:raw.append(f'r268_instruction_{i}:')
   raw.append(line)
   if op in ops:raw.append(f'r268_end_{i}:')
  asm=folder/(phase+'.asm');asm.write_text('\n'.join(raw)+'\n');image=folder/(phase+'.prg');p=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(image)+'.labels','-o',str(image),str(asm)],capture_output=True,text=True);Path(str(image)+'.log').write_text(p.stdout+p.stderr);p.check_returncode();assert image.read_bytes()==Path(normal).read_bytes();images.append(image);labs.append(labels(Path(str(image)+'.labels')))
 maps=[json.load(open(task[k]+'.zpmap.json'))for k in ['before','after']];objects=[];sections=[[s for s in m['sections']if s['kind']!='code'and s['size']]for m in maps];assert len(sections[0])==len(sections[1])
 for x,y in zip(*sections):assert (x['kind'],x['owner'],x['size'],x['labels'])==(y['kind'],y['owner'],y['size'],y['labels']);objects.append((x['start'],y['start'],x['size']))
 names=[n for n in fs if n in labs[0]];assert set(names)==set(contexts)=={n for n in fs if n in labs[1]};functions=[]
 for n in names:
  f=fs[n];frame=layouts[n];params=[];typed=[s for s in frame['slots']if s['kind']=='param'];assert len(typed)==len(f['params'])
  for param,slot in zip(f['params'],typed):
   assert param['name']==slot['name']and param['ty']==slot['declared_type']and slot['size']in(1,2)
   locs=[contexts[n][0]+slot['offset']]*2 if frame['policy']=='stack'else[l[n+'_'+param['name']]for l in labs];params.append((*locs,slot['size']))
  functions.append(dict(name=n,pc=[l[n]for l in labs],fp=contexts[n][0],sp=contexts[n][1],params=params,original=f,layout=frame))
 instructions=[];blobs=[p.read_bytes()for p in images];all_lines=dict(orders[0]+orders[1]);codes=[[s for s in m['sections']if s['kind']=='code'and s['start']is not None]for m in maps]
 for i,line in sorted(all_lines.items()):
  pc=[l.get(f'r268_instruction_{i}',0)for l in labs]
  if not any(pc):continue
  phase=0 if pc[0]else 1;length=labs[phase][f'r268_end_{i}']-pc[phase];assert length in(1,2,3);encoded=[]
  for ph,at in enumerate(pc):encoded.append(blobs[ph][at-0x801+2:at-0x801+2+length]if at else None)
  if all(pc):
   assert labs[1][f'r268_end_{i}']-pc[1]==length and encoded[0][0]==encoded[1][0]
   if encoded[0]!=encoded[1]:
    op,operand=line.strip().split(None,1)
    if op in {'bcc','bcs','beq','bne','bmi','bpl','bvc','bvs'}:
     assert length==2
     for bs,l,at in zip(encoded,labs,pc):assert -128<=l[operand]-at-2<=127 and bs[1]==((l[operand]-at-2)&255)
    else:
     assert length==3;m=re.fullmatch(r'([A-Za-z_]\w*)(?:([+-]\d+))?',operand.removeprefix('@w ').split(',')[0]);assert m,line
     for bs,l in zip(encoded,labs):assert int.from_bytes(bs[1:],'little')==l[m[1]]+int(m[2]or'0')
  native_owner=next((s['owner'].removeprefix('function:')for s in codes[phase]if s['start']<=pc[phase]<s['end']),None);owner_id=names.index(native_owner)if native_owner in names else len(names);instructions.append((i,*pc,length,owner_id,line.strip()))
 markers=[]
 for i,line in orders[0]:
  m=re.fullmatch(r'\s*; zeropage_private_(arena|local)_store (.*)',line)
  if not m:continue
  fields=dict(v.split('=',1)for v in m[2].split());frame=layouts[fields['owner']];slot=next(s for s in frame['slots']if s['name']==fields['binding']);byte=int(fields['byte']);assert byte<slot['size'];reg='axyc'.index(fields['register'])
  if m[1]=='arena':assert frame['policy']=='stack'and int(fields['fp'])==contexts[frame['name']][0]and int(fields['offset'])==slot['offset']and int(fields['width'])==slot['size']
  else:assert fields['label']==frame['name']+'_'+slot['name']
  markers.append([*[l[f'r268_line_{i}']for l in labs],i,byte,reg])
 packets=[]
 for i,j,k,l in edits:
  # Exactly retain native publications. Source carrier comments at the join
  # are bound above, and must name only actual equal AX values.
  start=[labs[0][f'r268_line_{i}'],labs[1][f'r268_line_{100000+k}']];end=[labs[0][f'r268_line_{j}'],labs[1][f'r268_line_{j}']];stores=(j-i-2)//2
  owner=next(s['owner'].removeprefix('function:')for s in codes[0]if s['start']<=start[0]<s['end']);assert layouts[owner]['policy']=='stack'
  previous=next(re.fullmatch(r'\s*jsr (\w+)\s*',x)[1]for x in reversed(before[:i])if re.fullmatch(r'\s*jsr (\w+)\s*',x));assert previous in edges[owner]
  packet=[*start,*end,stores,*[l['zeropage_stack_ret_lo']for l in labs],*[l['zeropage_stack_ret_hi']for l in labs]]
  for marker in markers:
   if marker[0]==end[0]:assert marker[1]==end[1]and marker[-1]in(0,1)
  for ph in range(2):
   at=end[ph];b=blobs[ph];read=lambda p:b[p-0x801+2]
   assert read(at)==0x18 and read(at+1)in(0x6d,0x69) and read(at+(4 if read(at+1)==0x6d else 3))==0xa8 # CLC;ADC abs;TAY, actual full Y/NZ kill
  packets.append(packet)
 plan=folder/'plan';lines=[f'{base} {base+stack["size"]} {stack["zp"]["sp"]} {stack["zp"]["fp"]} {names.index("main")} {names.index("benchmark")} {1 if name=="xor"else 2}',str(len(instructions)),*[f'{i} {a} {b} {n} {owner}'for i,a,b,n,owner,t in instructions],str(len(objects)),*[f'{a} {b} {n}'for a,b,n in objects],str(len(functions))]
 for f in functions:lines += [f'{f["pc"][0]} {f["pc"][1]} {f["fp"]} {f["sp"]} {len(f["params"])}',*[f'{a} {b} {n}'for a,b,n in f['params']]]
 lines += [str(len(markers)),*[' '.join(map(str,x))for x in markers],str(len(packets)),*[' '.join(map(str,x))for x in packets]];plan.write_text('\n'.join(lines)+'\n');rows.append(dict(**task,images=[str(p)for p in images],plan=str(plan),instructions=instructions,objects=objects,functions=functions,markers=markers,packets=packets,source_contexts=contexts));print(name,'full source/ABI/native binding',len(instructions),'instructions',len(functions),'actual functions',len(markers),'source carriers',flush=True)
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',scope='Actual checked normal CLI candidate, source/ABI/native packet boundaries; not installed',rows=rows),indent=2)+'\n')
