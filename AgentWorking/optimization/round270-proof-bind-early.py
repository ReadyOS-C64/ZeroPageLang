"""Exact normal CLI bytes and source/native binding for the moved high packet."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import labels
from run_call_calibration import sha
w=Path('build/opt-after/round270');prior=json.load(open('build/opt-after/round266/binding-proof.json'))['rows'];rows=[];ops=set('lda ldx ldy sta stx sty adc sbc and ora eor cmp cpx cpy inc dec asl lsr rol ror bit tax txa tay tya tsx txs inx dex iny dey pha pla php plp clc sec cli sei cld sed clv nop jsr jmp rts rti brk bcc bcs beq bne bmi bpl bvc bvs'.split())
for name in ['original']:
 phases=[w/'applications'/f'tictactoe_{name}-{phase}.prg'for phase in ['before','after']];raw=[Path(str(p)+'.asm').read_text().splitlines()for p in phases];old=raw[0];first=old.index('drawCell:');top=old.index('for_8_top:');body=old.index('for_8_body:');nxt=old.index('for_8_next:');end=old.index('; zeropage_section_end owner=function:drawCell kind=code');zero=next(i for i in range(first,top)if old[i].strip()=='lda #0'and old[i+1].strip()=='sta drawCell_for_8_index');lo=next(i for i in range(body,nxt)if old[i].strip()=='ldx drawCell_base+1');st=next(i for i in range(lo,nxt)if old[i].strip()=='stx zeropage_call_arg_0+1');moved=[lo,st];expected=[]
 for i,line in enumerate(old):
  if i==zero:expected.extend((j,old[j])for j in moved)
  if i not in moved:expected.append((i,line))
 wanted=[(i,line)for i,line in expected if line.strip()];current=[line for line in raw[1]if line.strip()and not line.startswith('; loop word high argument owner=')];assert [l for i,l in wanted]==current,'Unexpected native/source change';orders=[[(i,l)for i,l in enumerate(old)if l.strip()],wanted]
 fill=next(i for i in range(end+1,len(old))if old[i].strip()=='; literal formal reads owner=drawCell reads=8 bytes=8')+1;assert old[fill].strip()=='.fill 8,0'
 for phase in range(2):
  changed=[]
  for i,line in orders[phase]:
   if i==zero:changed.append((100000,'    lda zeropage_call_arg_0+1'))
   changed.append((i,'    .fill 5,0'if i==fill else line))
  orders[phase]=changed
 labs=[];images=[]
 for phase,ordered,normal in zip(['before','after'],orders,phases):
  annotated=[]
  for i,line in ordered:
   annotated.append(f'r270_line_{i}:');op=line.strip().split()[0]
   if op in ops:annotated.append(f'r270_instruction_{i}:')
   annotated.append(line)
   if op in ops:annotated.append(f'r270_end_{i}:')
  asm=w/f'early-{name}-{phase}.asm';asm.write_text('\n'.join(annotated)+'\n');prg=w/f'early-{name}-{phase}.prg';p=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(prg)+'.labels','-o',str(prg),str(asm)],capture_output=True,text=True);Path(str(prg)+'.log').write_text(p.stdout+p.stderr);p.check_returncode();assert prg.stat().st_size==normal.stat().st_size;images.append(prg);labs.append(labels(Path(str(prg)+'.labels')))
 meta=json.load(open(str(phases[0])+'.zpmap.json'));raw_owners={};active=None
 for i,l in enumerate(old):
  m=re.match(r'; zeropage_section_begin owner=(?:function:|compiler:loop_step_)(\w+) kind=code',l)
  if m:active=m[1]
  if active:raw_owners[i]=active
  if l.startswith('; zeropage_section_end '):active=None
 raw_owners[100000]='drawCell';oldrow=next(r for r in prior if r['name']==name);assert sha(oldrow['source'])==oldrow['source_sha256'];functions=[dict(f,entry=[lab[f['name']]for lab in labs],params=[(a,a,n)for a,b,n in f['params']])for f in oldrow['functions']];names=[f['name']for f in functions];instructions=[]
 def owner(pc):
  for s in meta['sections']:
   if s['kind']=='code'and s['start']is not None and s['start']<=pc<s['end']:
    n=s['owner'].removeprefix('function:').removeprefix('compiler:loop_step_');return names.index(n)if n in names else len(names)
  return len(names)
 blobs=[p.read_bytes()for p in images];branches={'bcc','bcs','beq','bne','bmi','bpl','bvc','bvs'}
 for i,line in orders[0]:
  text=line.strip();op=text.split()[0];key=f'r270_instruction_{i}';finish=f'r270_end_{i}'
  if op not in ops or key not in labs[0]:continue
  assert key in labs[1];at=[l[key]for l in labs];lens=[l[finish]-p for l,p in zip(labs,at)];assert lens[0]==lens[1]and lens[0]in(1,2,3)
  encoded=[blob[p-0x801+2:p-0x801+2+lens[0]]for blob,p in zip(blobs,at)];assert encoded[0][0]==encoded[1][0]
  if op=='jsr':assert at[0]==at[1]and encoded[0]==encoded[1]
  if encoded[0]!=encoded[1]:
   operand=text.split(None,1)[1]
   if op in branches:
    assert lens[0]==2
    for bs,l,pc in zip(encoded,labs,at):assert -128<=l[operand]-pc-2<=127 and bs[1]==((l[operand]-pc-2)&255)
   else:
    assert lens[0]==3;operand=operand.removeprefix('@w ').split(',')[0];m=re.fullmatch(r'([A-Za-z_]\w*)(?:([+-]\d+))?',operand);assert m,text
    for bs,l in zip(encoded,labs):assert int.from_bytes(bs[1:],'little')==l[m[1]]+int(m[2]or'0')
  instructions.append((i,*at,lens[0],names.index(raw_owners[i])if i in raw_owners and raw_owners[i]in names else len(names),text))
 objects=[(a,a,n)for a,b,n in oldrow['objects']]
 for section in meta['sections']:
  if section['kind']in('static_frame','scratch','data','bss','return_slot','rodata')and section['start']is not None:
   for label in section['labels']:assert labs[0][label]==labs[1][label]
 roles=[names.index(n)for n in ['main','drawBoard','pixelOffset','glyphFilled','glyphColor','moveCursor','firstPreferredEmpty','drawCell']];plan=[str(len(instructions)),*[f'{i} {a} {b} {n} {own}'for i,a,b,n,own,text in instructions],str(len(objects)),*[f'{a} {b} {n}'for a,b,n in objects],str(len(functions))]
 for f in functions:plan += [f'{f["entry"][0]} {f["entry"][1]} {f["result"]} {len(f["params"])}',*[f'{a} {b} {n}'for a,b,n in f['params']]]
 plan+=[' '.join(map(str,roles))]
 for label in ['zeropage_regional_inline_drawCell_glyphFilled_entry','zeropage_regional_inline_drawCell_glyphFilled_done']:plan+=[' '.join(str(l[label])for l in labs)]
 packet=[labs[0][f'r270_instruction_{lo}'],labs[0][f'r270_instruction_{st}'],labs[1][f'r270_instruction_{lo}'],labs[1][f'r270_instruction_{st}'],labs[0]['drawCell_base']+1,labs[0]['zeropage_call_arg_0']+1];plan+=['1',' '.join(map(str,packet))]
 # Retained real source-value carriers remain observable, including before
 # an actual X/NZ kill. Independent full frontend layouts are bound later.
 markers=[]
 for i,line in orders[0]:
  if not re.match(r'\s*; zeropage_private_(arena|local)_store ',line):continue
  fields=dict(v.split('=',1)for v in line.strip().split()[2:]);assert fields['register']in'axyc';markers.append([labs[0][f'r270_line_{i}'],labs[1][f'r270_line_{i}'],'axyc'.index(fields['register']),fields])
 plan += [' '.join(str(l['zeropage_loop_step_drawCell_pixelOffset_8_entry'])for l in labs)]
 plan += [str(len(markers)),*[' '.join(map(str,m[:3]))for m in markers]];path=w/f'early-{name}.plan';path.write_text('\n'.join(plan)+'\n');rows.append(dict(name=name,source=oldrow['source'],source_sha256=sha(oldrow['source']),before=str(images[0]),after=str(images[1]),normal_images=[str(p)for p in phases],plan=str(path),instructions=instructions,functions=functions,objects=objects,packets=[packet],markers=markers,prg_bytes=[p.stat().st_size for p in images]));print(name,'actual normal image/packet binding green',packet,len(markers),'source carriers',flush=True)
(w/'early-binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows),indent=2)+'\n')
