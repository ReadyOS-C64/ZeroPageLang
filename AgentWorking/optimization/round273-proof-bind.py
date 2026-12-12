import json,re,difflib,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import labels
from run_call_calibration import sha
w=Path('build/opt-after/round273');discovery=json.load(open(w/'discovery.json'))['rows'];prior=json.load(open('build/opt-after/round271/binding-proof.json'))['rows'];ops=set('lda ldx ldy sta stx sty adc sbc and ora eor cmp cpx cpy inc dec asl lsr rol ror bit tax txa tay tya tsx txs inx dex iny dey pha pla php plp clc sec cli sei cld sed clv nop jsr jmp rts rti brk bcc bcs beq bne bmi bpl bvc bvs'.split());branches=set('bcc bcs beq bne bmi bpl bvc bvs'.split());rows=[]
for name in ['original','idiomatic']:
 r=next(r for r in discovery if r['name']=='tictactoe_'+name);phases=[Path(r[p])for p in ['before','after']];old,new=[[(i,l)for i,l in enumerate(Path(str(p)+'.asm').read_text().splitlines())if l.strip()]for p in phases];left=[l for i,l in old];right=[l for i,l in new];orders=[old,[]];drops=[];pads=[]
 for tag,a,b,c,d in difflib.SequenceMatcher(a=left,b=right,autojunk=False).get_opcodes():
  if tag=='equal':orders[1] +=[(old[a+j][0],right[c+j])for j in range(b-a)]
  elif tag=='delete':
   for i,l in old[a:b]:assert l.strip()in {'clc','sec','clv'};drops.append(dict(raw=i,text=l.strip()))
  elif tag=='insert':
   assert right[c:d]==['; exact flag flow owner=drawCell definitions=2 tail_bytes=2','    .fill 2,0'];pads +=right[c:d];orders[1]+=[(100000+j,right[j])for j in range(c,d)]
  else:raise AssertionError((tag,left[a:b],right[c:d]))
 assert len(drops)==2 and len(pads)==2;images=[];labs=[]
 for phase,ordered,normal in zip(['before','after'],orders,phases):
  annotation=[]
  for i,line in ordered:
   annotation.append(f'r273_line_{i}:');op=line.strip().split()[0]
   if op in ops:annotation.append(f'r273_instruction_{i}:')
   annotation.append(line)
   if op in ops:annotation.append(f'r273_end_{i}:')
  asm=w/f'{name}-{phase}.asm';asm.write_text('\n'.join(annotation)+'\n');image=w/f'{name}-{phase}.prg';q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(image)+'.labels','-o',str(image),str(asm)],capture_output=True,text=True);Path(str(image)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();assert image.read_bytes()==normal.read_bytes();images.append(image);labs.append(labels(Path(str(image)+'.labels')))
 oldrow=next(x for x in prior if x['name']==name);assert sha(oldrow['source'])==r['source_sha256'];functions=[dict(f,entry=[l[f['name']]for l in labs],params=[(x,x,n)for x,y,n in f['params']])for f in oldrow['functions']];names=[f['name']for f in functions];maps=[json.load(open(str(p)+'.zpmap.json'))for p in phases];objects=[]
 sections=[[s for s in m['sections']if s['kind']!='code'and s['start']is not None]for m in maps];assert len(sections[0])==len(sections[1])
 for section,after in zip(*sections):
  assert section==after
  if section['size']:objects.append((section['start'],section['start'],section['size']))
 def owner(pc):
  for s in maps[0]['sections']:
   if s['kind']=='code'and s['start']is not None and s['start']<=pc<s['end']:
    n=s['owner'].removeprefix('function:').removeprefix('compiler:loop_step_');return names.index(n)if n in names else len(names)
  return len(names)
 instructions=[];blobs=[p.read_bytes()for p in images]
 for i,line in orders[0]:
  key=f'r273_instruction_{i}'
  if key not in labs[0]:assert key not in labs[1];continue
  pc=[l.get(key,65536)for l in labs];length=labs[0][f'r273_end_{i}']-pc[0];assert length in(1,2,3);enc=[bs[p-2049+2:p-2049+2+length]if p<65536 else None for bs,p in zip(blobs,pc)]
  if pc[1]==65536:
   drop=next(x for x in drops if x['raw']==i);assert length==1 and enc[0][0]=={'clc':0x18,'sec':0x38,'clv':0xb8}[drop['text']];nextid=next(j for j,l in orders[0]if j>i and f'r273_instruction_{j}'in labs[1]);drop.update(pc=pc[0],next_after=labs[1][f'r273_instruction_{nextid}'],opcode=enc[0][0])
  else:
   assert length==labs[1][f'r273_end_{i}']-pc[1]and enc[0][0]==enc[1][0]
   if enc[0]!=enc[1]:
    op,operand=line.strip().split(None,1)
    if op in branches:
     for bs,l,p in zip(enc,labs,pc):assert length==2 and -128<=l[operand]-p-2<=127 and bs[1]==((l[operand]-p-2)&255)
    else:
     assert length==3;m=re.fullmatch(r'([A-Za-z_]\w*)(?:([+-]\d+))?',operand.removeprefix('@w ').split(',')[0]);assert m
     for bs,l in zip(enc,labs):assert int.from_bytes(bs[1:],'little')==l[m[1]]+int(m[2]or'0')
  instructions.append((i,*pc,length,owner(pc[0]),line.strip()))
 roles=[names.index(n)for n in ['main','drawBoard','pixelOffset','glyphFilled','glyphColor','moveCursor','firstPreferredEmpty','drawCell']];plan=[str(len(instructions)),*[f'{i} {a} {b} {n} {own}'for i,a,b,n,own,text in instructions],str(len(objects)),*[f'{a} {b} {n}'for a,b,n in objects],str(len(functions))]
 for f in functions:plan +=[f'{f["entry"][0]} {f["entry"][1]} {f["result"]} {len(f["params"])}',*[f'{a} {b} {n}'for a,b,n in f['params']]]
 plan+=[' '.join(map(str,roles))]
 for label in ['zeropage_regional_inline_drawCell_glyphFilled_entry','zeropage_regional_inline_drawCell_glyphFilled_done']:plan+=[' '.join(str(l[label])for l in labs)]
 markers=[]
 for i,line in orders[0]:
  if not re.match(r'\s*; zeropage_private_(arena|local)_store ',line):continue
  fields=dict(v.split('=',1)for v in line.strip().split()[2:]);assert fields['register']in'axyc';markers.append([labs[0][f'r273_line_{i}'],labs[1][f'r273_line_{i}'],'axyc'.index(fields['register']),fields])
 assert all(m[0]not in {d['pc']for d in drops}for m in markers);assert all(f['entry'][0]not in {d['pc']for d in drops}for f in functions)
 plan +=[str(len(markers)),*[' '.join(map(str,m[:3]))for m in markers],str(len(drops)),*[f'{d["pc"]} {d["next_after"]} {d["opcode"]}'for d in drops]];path=w/f'{name}.plan';path.write_text('\n'.join(plan)+'\n');rows.append(dict(name=name,source=r['source'],source_sha256=r['source_sha256'],before=str(images[0]),after=str(images[1]),normal_images=[str(p)for p in phases],plan=str(path),instructions=instructions,functions=functions,objects=objects,markers=markers,removals=drops,prg_bytes=[p.stat().st_size for p in images]));print(name,'exact old-only flag binding',drops,flush=True)
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows),indent=2)+'\n')
