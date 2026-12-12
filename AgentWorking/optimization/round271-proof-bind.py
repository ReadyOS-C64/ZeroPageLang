"""Independently bind the exact original/inline native recipes and unchanged objects."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import labels
from run_call_calibration import sha
w=Path('build/opt-after/round271');prior=json.load(open('build/opt-after/round270/binding-proof.json'))['rows'];rows=[]
ops=set('lda ldx ldy sta stx sty adc sbc and ora eor cmp cpx cpy inc dec asl lsr rol ror bit tax txa tay tya tsx txs inx dex iny dey pha pla php plp clc sec cli sei cld sed clv nop jsr jmp rts rti brk bcc bcs beq bne bmi bpl bvc bvs'.split());branches={'bcc','bcs','beq','bne','bmi','bpl','bvc','bvs'}
for name in ['original','idiomatic']:
 phases=[w/'applications'/f'tictactoe_{name}-{phase}.prg'for phase in ['before','after']];raw=[Path(str(p)+'.asm').read_text().splitlines()for p in phases];old=raw[0];prefix='zeropage_loop_step_drawCell_pixelOffset_8_';newprefix=prefix.replace('loop_step','loop_inline');call=old.index('    jsr '+prefix+'entry');first=old.index('; zeropage_section_begin owner=compiler:loop_step_pixelOffset kind=code lifetime=static address=near');end=old.index('; zeropage_section_end owner=compiler:loop_step_pixelOffset kind=code');caller_end=old.index('; zeropage_section_end owner=function:drawCell kind=code');cold=old.index('    jmp pixelOffset',first,end);rets=[i for i in range(first,end)if old[i].strip()=='rts'];assert len(rets)==2
 clone=[]
 for i in range(first+1,end):
  text=old[i];changed=('    jmp '+newprefix+'done')if i in rets else '    jsr pixelOffset'if i==cold else text if text.strip()=='lda @w '+prefix+'steps,x'else text.replace(prefix,newprefix);clone.append(('clone',i,changed))
 clone.append(('done',-1,newprefix+'done:'));expected=[];left=54
 for i,line in enumerate(old):
  if i==call:expected += [('note',-1,'; word recurrence inline owner=drawCell callee=pixelOffset growth=54 retained_entries=1'),*clone];continue
  if i>caller_end and left:
   text=line.strip()
   if not text or(text.startswith(';')and not text.startswith('; zeropage_')):pass
   else:
    m=re.fullmatch(r'\.fill (\d+),0',text);assert m,(left,text);n=int(m[1]);take=min(left,n);left-=take
    if n==take:continue
    line=f'    .fill {n-take},0'
  expected.append(('old',i,line))
 assert left==0;assert [l for _,_,l in expected if l.strip()]==[l for l in raw[1]if l.strip()],'Unexplained source/native transform';orders=[[('old',i,l)for i,l in enumerate(old)],expected];labs=[];images=[]
 for phase,ordered,normal in zip(['before','after'],orders,phases):
  annotated=[]
  for kind,i,line in ordered:
   if not line.strip():continue
   stem=f'r271_{kind}_{i}'if i>=0 else 'r271_'+kind
   annotated.append(stem+':');op=line.strip().split()[0]
   if op in ops:annotated.append(stem+'_instruction:')
   annotated.append(line)
   if op in ops:annotated.append(stem+'_end:')
  asm=w/f'{name}-{phase}.asm';asm.write_text('\n'.join(annotated)+'\n');prg=w/f'{name}-{phase}.prg';p=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(prg)+'.labels','-o',str(prg),str(asm)],capture_output=True,text=True);Path(str(prg)+'.log').write_text(p.stdout+p.stderr);p.check_returncode();assert prg.read_bytes()==normal.read_bytes();images.append(prg);labs.append(labels(Path(str(prg)+'.labels')))
 oldrow=next(r for r in prior if r['name']==name);assert sha(oldrow['source'])==oldrow['source_sha256'];functions=[dict(f,entry=[l[f['name']]for l in labs],params=[(a,a,n)for a,b,n in f['params']])for f in oldrow['functions']];names=[f['name']for f in functions];meta=json.load(open(str(phases[0])+'.zpmap.json'));instructions=[];blobs=[p.read_bytes()for p in images]
 def owner(pc):
  for s in meta['sections']:
   if s['kind']=='code'and s['start']is not None and s['start']<=pc<s['end']:
    n=s['owner'].removeprefix('function:').removeprefix('compiler:loop_step_');return names.index(n)if n in names else len(names)
  return len(names)
 def add(i,keys,kind='same'):
  at=[l.get(k+'_instruction',65536)if k else 65536 for l,k in zip(labs,keys)];lens=[l[k+'_end']-p for l,k,p in zip(labs,keys,at)if k];assert lens and all(n==lens[0]for n in lens)and lens[0]in(1,2,3);n=lens[0];enc=[blob[p-0x801+2:p-0x801+2+n]if p<65536 else None for blob,p in zip(blobs,at)]
  if kind=='same':
   assert enc[0][0]==enc[1][0],(i,old[i]);text=old[i].strip();op=text.split()[0]
   if op=='jsr':assert at[0]==at[1]and enc[0]==enc[1]
   if enc[0]!=enc[1]:
    operand=text.split(None,1)[1]
    if op in branches:
     assert n==2
     for bs,l,pc in zip(enc,labs,at):
      target=operand.replace(prefix,newprefix)if keys[1].startswith('r271_clone')and l is labs[1]else operand;assert -128<=l[target]-pc-2<=127 and bs[1]==((l[target]-pc-2)&255)
    else:
     assert n==3;operand=operand.removeprefix('@w ').split(',')[0];m=re.fullmatch(r'([A-Za-z_]\w*)(?:([+-]\d+))?',operand);assert m,text
     for bs,l in zip(enc,labs):assert int.from_bytes(bs[1:],'little')==l[m[1]]+int(m[2]or'0')
  instructions.append((i,*at,n,owner(at[0])if at[0]<65536 else names.index('pixelOffset'),old[i]if i<len(old)else kind));return at
 for i,line in enumerate(old):
  if not line.strip()or line.strip().split()[0]not in ops:continue
  key=f'r271_old_{i}'
  if key+'_instruction'not in labs[0]:
   assert key+'_instruction'not in labs[1];continue
  if i==call:add(i,[key,None],'old-call')
  elif first<i<end:
   if i in rets or i==cold:
    add(i,[key,None],'old-control');add(i+100000,[None,f'r271_clone_{i}'],'new-control')
   else:add(i,[key,f'r271_clone_{i}'])
   # Retained original private recipe remains actual separately bound code.
   assert labs[0][key+'_instruction']==labs[1][key+'_instruction']
  else:add(i,[key,key])
 objects=[(a,a,n)for a,b,n in oldrow['objects']]
 for section in meta['sections']:
  if section['kind']in('static_frame','scratch','data','bss','return_slot','rodata')and section['start']is not None:
   for label in section['labels']:assert labs[0][label]==labs[1][label]
 roles=[names.index(n)for n in ['main','drawBoard','pixelOffset','glyphFilled','glyphColor','moveCursor','firstPreferredEmpty','drawCell']];plan=[str(len(instructions)),*[f'{i} {a} {b} {n} {own}'for i,a,b,n,own,text in instructions],str(len(objects)),*[f'{a} {b} {n}'for a,b,n in objects],str(len(functions))]
 for f in functions:plan += [f'{f["entry"][0]} {f["entry"][1]} {f["result"]} {len(f["params"])}',*[f'{a} {b} {n}'for a,b,n in f['params']]]
 plan+=[' '.join(map(str,roles))]
 for label in ['zeropage_regional_inline_drawCell_glyphFilled_entry','zeropage_regional_inline_drawCell_glyphFilled_done']:plan+=[' '.join(str(l[label])for l in labs)]
 markers=[]
 for i,line in enumerate(old):
  if not re.match(r'\s*; zeropage_private_(arena|local)_store ',line):continue
  fields=dict(v.split('=',1)for v in line.strip().split()[2:]);assert fields['register']in'axyc';markers.append([labs[0][f'r271_old_{i}'],labs[1][f'r271_old_{i}'],'axyc'.index(fields['register']),fields])
 plan += [str(len(markers)),*[' '.join(map(str,m[:3]))for m in markers]]
 callpc=labs[0][f'r271_old_{call}_instruction'];join=labs[0][f'r271_old_{call}_end'];newentry=labs[1][newprefix+'entry'];newjoin=labs[1][newprefix+'done'];slow=[labs[0][prefix+'slow'],labs[1][newprefix+'slow']];retpc=[labs[0][f'r271_old_{i}_instruction']for i in rets];newret=[labs[1][f'r271_clone_{i}_instruction']for i in rets];transaction=[callpc,join,newentry,newjoin,*slow,*retpc,*newret];plan+=[' '.join(map(str,transaction))];path=w/f'{name}.plan';path.write_text('\n'.join(plan)+'\n');rows.append(dict(name=name,source=oldrow['source'],source_sha256=sha(oldrow['source']),before=str(images[0]),after=str(images[1]),normal_images=[str(p)for p in phases],plan=str(path),instructions=instructions,functions=functions,objects=objects,markers=markers,inline=transaction,prg_bytes=[p.stat().st_size for p in images]));print(name,'exact inline/unchanged object binding green',transaction,flush=True)
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows),indent=2)+'\n')
