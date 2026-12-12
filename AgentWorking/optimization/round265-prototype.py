"""Unaccepted size experiment: original assembly, no source/ABI substitution."""
import json,re,subprocess,sys,shutil
from pathlib import Path
sys.path.insert(0,'scripts')
from call_calibration_measure import labels
from run_call_calibration import sha
w=Path('build/opt-after/round265');rows=[]
ops=set('lda ldx ldy sta stx sty adc sbc and ora eor cmp cpx cpy inc dec asl lsr rol ror bit tax txa tay tya tsx txs inx dex iny dey pha pla php plp clc sec cli sei cld sed clv nop jsr jmp rts rti brk bcc bcs beq bne bmi bpl bvc bvs'.split())
abi_rows=json.load(open('build/opt-after/round250/binding-proof.json'))['rows']
for name in ('original','idiomatic'):
 source=Path('sampleapps/tictactoe/tictactoe'+('_idiomatic'if name=='idiomatic'else'')+'.zp64');base=Path('build/opt-after/round264/applications/tictactoe_'+name+'-after.prg');raw=Path(str(base)+'.asm').read_text();oldlab=labels(Path(str(base)+'.labels'));meta=json.load(open(str(base)+'.zpmap.json'));lines=raw.splitlines()
 first=next(i for i,l in enumerate(lines)if l.startswith('; zeropage_section_begin owner=function:glyphFilled kind=code'))
 end=next(i for i in range(first+1,len(lines))if lines[i].startswith('; zeropage_section_begin owner=function:glyphFilled kind=static_frame'))
 body='\n'.join(lines[first:end]);dead_labels=set(re.findall(r'(?m)^([A-Za-z_]\w*):',body));assert 'glyphFilled'in dead_labels
 for i,line in enumerate(lines):
  if first<=i<end or line.strip().startswith(';'):continue
  assert not(dead_labels&set(re.findall(r'\b[A-Za-z_]\w*\b',line))),line
 code=[]
 for i,line in enumerate(lines):
  text=line.strip();op=text.split(' ',1)[0]if text else''
  if op in ops:
   code.append((i,text))
 text_by_id=dict(code);images=[];labs=[]
 for phase in ('before','after'):
  result=[]
  for i,line in enumerate(lines):
   if phase=='after'and first<=i<end:continue
   if i in text_by_id:result.append('r265_instruction_'+str(i)+':')
   result.append(line)
   if i in text_by_id:result.append('r265_end_'+str(i)+':')
  asm=w/(name+'-'+phase+'.asm');asm.write_text('\n'.join(result)+'\n');prg=w/(name+'-'+phase+'.prg');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(prg)+'.labels','-o',str(prg),str(asm)],capture_output=True,text=True);Path(str(prg)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();images.append(prg);labs.append(labels(Path(str(prg)+'.labels')))
 assert images[0].read_bytes()==base.read_bytes();assert images[0].stat().st_size-images[1].stat().st_size==201
 objects=[]
 for section in meta['sections']:
  if section['kind']not in ('static_frame','scratch','data','bss','return_slot','rodata')or section['start']is None:continue
  anchors=[lab for lab in section['labels']if lab in labs[0]and labs[0][lab]==section['start']];assert anchors,section
  a,b=[l[anchors[0]]for l in labs];size=section['size'];assert a==section['start'];assert all(labs[1][lab]-labs[0][lab]==b-a for lab in section['labels']);objects.append((a,b,size,section['owner'],section['kind']))
 instructions=[];blobs=[p.read_bytes()for p in images]
 for i,text in code:
  key='r265_instruction_'+str(i);finish='r265_end_'+str(i)
  if key not in labs[0]:assert key not in labs[1];continue # Disabled assembler-only padding.
  if first<=i<end:assert key not in labs[1];continue
  assert key in labs[1]
  at=[l[key]for l in labs];length=[l[finish]-p for l,p in zip(labs,at)];assert length[0]==length[1]and length[0]in(1,2,3)
  encoded=[blob[p-0x801+2:p-0x801+2+length[0]]for blob,p in zip(blobs,at)];assert encoded[0][0]==encoded[1][0]
  if encoded[0]!=encoded[1]:
   assert length[0]==3,text
   operand=text.split(None,1)[1].split(',')[0];operand=operand.removeprefix('@w ');m=re.fullmatch(r'([A-Za-z_]\w*)(?:([+-]\d+))?',operand);assert m,text
   offset=int(m[2]or'0');assert all(int.from_bytes(bs[1:],'little')==lab[m[1]]+offset for bs,lab in zip(encoded,labs)),text
  instructions.append((i,at[0],at[1],length[0],text))
 # Bind all31 original source declarations/types/frames. Only the unused normal
 # glyph body is absent after; actual inline entries/parameters remain.
 inventory=json.load(open('build/opt-after/round249/source-inventory-'+name+'.json'));
 def result_width(function):
  ty=next(f['return_type']for f in inventory['functions']if f['name']==function);tag=next(iter(ty));return 0 if tag=='void'else 2 if tag in('u16','i16','usize','pointer')else 1
 oldabi=next(r for r in abi_rows if r['name']==name);assert sha(source)==oldabi['source_sha256'];functions=[]
 for f in oldabi['full_ABI']:
  function=f['name'];params=[]
  for p in f['full_parameters']:
   key=function+'_'+p['original']['name'];params.append((labs[0][key],labs[1][key],p['width']))
  functions.append(dict(name=function,entry=[l.get(function,0)for l in labs],params=params,result=result_width(function)))
 names=[f['name']for f in functions];roles=[names.index(n)for n in ('main','drawBoard','pixelOffset','glyphFilled','glyphColor','moveCursor','firstPreferredEmpty')]
 def instruction_owner(at):
  for section in meta['sections']:
   if section['kind']!='code'or section['start']is None or not section['start']<=at<section['end']:continue
   owner=section['owner']
   if owner.startswith('function:'):owner=owner.removeprefix('function:')
   elif owner.startswith('compiler:loop_step_'):owner=owner.removeprefix('compiler:loop_step_')
   else:continue
   if owner in names:return names.index(owner)
  return len(functions)
 plan=w/(name+'.plan');p=[str(len(instructions)),*[f'{i} {a} {b} {n} {instruction_owner(a)}'for i,a,b,n,t in instructions],str(len(objects)),*[f'{a} {b} {n}'for a,b,n,_,_ in objects],str(len(functions))]
 for f in functions:p += [f'{f["entry"][0]} {f["entry"][1]} {f["result"]} {len(f["params"])}',*[f'{a} {b} {n}'for a,b,n in f['params']]]
 p += [' '.join(map(str,roles))]
 # Actual source-level inline hooks, not fabricated normal function entries.
 for label in ('zeropage_regional_inline_drawCell_glyphFilled_entry','zeropage_regional_inline_drawCell_glyphFilled_done'):
  p.append(' '.join(str(l[label])for l in labs))
 plan.write_text('\n'.join(p)+'\n');rows.append(dict(name=name,source=str(source),source_sha256=sha(source),before=str(images[0]),after=str(images[1]),plan=str(plan),prg_bytes=[p.stat().st_size for p in images],removed_owner='glyphFilled',removed_mapped_bytes=201,preserved_frame_bytes=3,instructions=instructions,objects=objects,functions=functions,original_code_labels_removed=sorted(dead_labels)))
 print(name,'unaccepted prototype bytes',rows[-1]['prg_bytes'],'retained instructions',len(instructions),'objects',len(objects),flush=True)
(w/'prototype-images.json').write_text(json.dumps(dict(status='unaccepted prototype',rows=rows,method='Original complete saved normal CLI assembly; remove only one unreferenced private normal code span201B including its retired fill. Keep actual inline code and complete3Bformalframe. All remaining source lines identical, all changed encoded bytes independently attributed to actual assembler symbol relocations. No candidate compiler pass or source/native admission claim.'),indent=2)+'\n')
