"""Independent actual-byte CFG clone/caller reconstruction and original source ABI."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round251');prior=json.load(open('build/opt-after/round250/binding-proof.json'));rows=[];files=[Path(__file__),w/'inventory.py',w/'prototype.py']
# Actual NMOS instruction widths used by these unchanged complete regions.
widths={0x85:2,0x86:2,0x84:2,0xa5:2,0xa6:2,0xa4:2,0x65:2,0xe6:2,0xc5:2,0xad:3,0xae:3,0xac:3,0x8d:3,0x8e:3,0x8c:3,0xcd:3,0x6d:3,0xee:3,0x4c:3,0x20:3,0xa9:2,0xa2:2,0xa0:2,0xc9:2,0x69:2,0x29:2,0x49:2,0x91:2,0x90:2,0xb0:2,0xf0:2,0xd0:2,0x10:2,0x30:2,0x50:2,0x70:2,0x48:1,0x68:1,0x18:1,0x38:1,0x8a:1,0x60:1,0xea:1}
branch={0x90,0xb0,0xf0,0xd0,0x10,0x30,0x50,0x70};pure={0xad,0xa9,0xc9,0x29,0x49,0x38,0x18,0x4c,0x60,0xea,*branch}
for name in('original','idiomatic'):
 paths=[w/'applications'/('tictactoe_'+name+'-'+p+'.prg')for p in('before','after')];images=[p.read_bytes()for p in paths];asm=[Path(str(p)+'.asm').read_text()for p in paths];lab=[labels(Path(str(p)+'.labels'))for p in paths];maps=[json.load(open(str(p)+'.zpmap.json'))for p in paths];inv=json.load(open(w/('source-inventory-'+name+'.json')));oldinv=json.load(open('build/opt-after/round250/source-inventory-'+name+'.json'))
 assert all(inv[k]==oldinv[k]for k in('functions','type_declarations','arrays','options','module'))and inv['regional_changed']and len(inv['lookups'])==1
 assert images[0][:2]==images[1][:2]==b'\1\10'and len(images[0])==len(images[1])==(7518 if name=='original'else 7677)
 caller=next(s for s in maps[0]['sections']if s['owner']=='function:drawCell'and s['kind']=='code');oldrow=next(r for r in prior['rows']if r['name']==name);gid=next(i for i,f in enumerate(oldrow['full_ABI'])if f['name']=='glyphFilled');fn=oldrow['full_ABI'][gid];prefix='zeropage_regional_inline_drawCell_glyphFilled_';entry=lab[1][prefix+'entry'];done=lab[1][prefix+'done'];origin=0x801
 assert re.findall(r'; regional leaf inline owner=(\w+) callee=(\w+)',asm[1])==[('drawCell','glyphFilled')]
 # Zero-byte annotation of actual OLD normal assembly binds every original
 # instruction PC and each code-end separately from its retired tail padding.
 marked=[];owner=None;instructions={'drawCell':[],'glyphFilled':[]}
 for raw in asm[0].splitlines():
  m=re.match(r'; zeropage_section_begin owner=function:(\w+) kind=code',raw)
  if m:owner=m[1]
  if owner in instructions:
   text=raw.strip()
   if text and text[0]!=';'and not text.endswith(':'):
    label='r251_'+owner+'_instruction_'+str(len(instructions[owner]));marked.append(label+':');instructions[owner].append((label,text))
   if raw.startswith('; zeropage_section_end '):marked.append('r251_'+owner+'_end:')
  marked.append(raw)
  if raw.startswith('; zeropage_section_end '):owner=None
 annotated=w/(name+'-old-instructions.asm');marked_prg=w/(name+'-old-instructions.prg');annotated.write_text('\n'.join(marked)+'\n');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(marked_prg)+'.labels','-o',str(marked_prg),str(annotated)],capture_output=True,text=True);log=Path(str(marked_prg)+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert marked_prg.read_bytes()==images[0];addresses=labels(Path(str(marked_prg)+'.labels'));decoded={}
 def rawat(pc,n):return images[0][pc-origin+2:pc-origin+2+n]
 for owner in instructions:
  seq=instructions[owner];nodes={}
  for i,(label,text)in enumerate(seq):
   pc=addresses[label];end=addresses[seq[i+1][0]]if i+1<len(seq)else addresses['r251_'+owner+'_end'];raw=rawat(pc,end-pc);assert raw and raw[0]in widths and widths[raw[0]]==len(raw),(owner,text,raw.hex());nodes[pc]=raw
  decoded[owner]=nodes
 leaf=decoded['glyphFilled'];assert set(raw[0]for raw in leaf.values())<=pure;todo=[fn['first']];live=set()
 while todo:
  pc=todo.pop();assert pc in leaf
  if pc in live:continue
  live.add(pc);raw=leaf[pc];op=raw[0]
  if op==0x60:continue
  if op==0x4c:to=int.from_bytes(raw[1:],'little');assert to>pc;todo.append(to);continue
  if op in branch:
   to=pc+2+int.from_bytes(raw[1:],'little',signed=True);assert to>pc;todo.append(to)
  todo.append(pc+len(raw))
 ordered=sorted(live);assert leaf[ordered[-1]]==b'\x60';position={};pc=entry
 for oldpc in ordered:position[oldpc]=pc;pc+=0 if oldpc==ordered[-1]else 3 if leaf[oldpc][0]==0x60 else len(leaf[oldpc])
 assert pc==done and done-entry==61
 clone=bytearray()
 for oldpc in ordered:
  raw=leaf[oldpc];op=raw[0]
  if op==0x60:
   if oldpc!=ordered[-1]:clone.extend(b'\x4c'+done.to_bytes(2,'little'))
  elif op in branch:
   target=oldpc+2+int.from_bytes(raw[1:],'little',signed=True);delta=position[target]-position[oldpc]-2;assert -128<=delta<=127;clone.extend(bytes([op,delta&255]))
  elif op==0x4c:clone.extend(b'\x4c'+position[int.from_bytes(raw[1:],'little')].to_bytes(2,'little'))
  else:
   if op==0xad:assert int.from_bytes(raw[1:],'little')in{p['address']for p in fn['full_parameters']}
   clone.extend(raw)
 assert len(clone)==61 and rawat(entry,3)==b'\x20'+fn['first'].to_bytes(2,'little')
 growth=58;end=addresses['r251_drawCell_end'];tail=caller['end']-end;assert tail==79 and rawat(end,tail)==bytes(tail)
 offset=lambda pc:pc-origin+2
 expected=bytearray(images[0][:offset(entry)]+clone+images[0][offset(entry+3):offset(end)]+images[0][offset(end+growth):])
 remap=lambda pc:pc+growth if entry+3<=pc<end else pc
 old_calls=[]
 for pc,raw in decoded['drawCell'].items():
  op=raw[0]
  if pc==entry:assert op==0x20;continue
  at=remap(pc)
  if op in branch:
   to=pc+2+int.from_bytes(raw[1:],'little',signed=True);delta=remap(to)-at-2;assert -128<=delta<=127;expected[offset(at)+1]=delta&255
  elif op==0x4c:
   to=int.from_bytes(raw[1:],'little');assert caller['start']<=to<end;expected[offset(at)+1:offset(at)+3]=remap(to).to_bytes(2,'little')
  elif op==0x20:assert pc<entry;old_calls.append(dict(pc=pc,target=int.from_bytes(raw[1:],'little')))
 assert bytes(expected)==images[1]
 prototype=w/'prototype'/(name+'.prg');assert images[1]==prototype.read_bytes()
 assert set(lab[1])-set(lab[0])and all(k.startswith(prefix)for k in set(lab[1])-set(lab[0]));assert set(lab[0])<=set(lab[1])
 for label,at in lab[0].items():assert lab[1][label]==(remap(at)if caller['start']<=at<end else at),(label,at,lab[1][label])
 normalized=json.loads(json.dumps(maps))
 for m in normalized:
  m['prg'].pop('path')
  for s in m['sections']:s['labels']=sorted(k for k in s['labels']if not k.startswith(prefix))
 assert normalized[0]==normalized[1]
 # All ordinary remaining JSR PCs/targets are byte-exact because the clone is
 # the last actual call in its caller and every following physical entry stays.
 for before,after in zip(images[0][2:offset(caller['start'])],images[1][2:offset(caller['start'])],strict=True):assert before==after
 assert images[0][offset(caller['end']):]==images[1][offset(caller['end']):]
 plan=Path(oldrow['native_plan']).read_text();assert plan.splitlines()[-1]=='0';plan+=f'{entry} {gid} {entry} {done}\n';native_plan=w/('native-'+name+'.plan');native_plan.write_text(plan)
 rows.append(dict(name=name,source_sha256=sha('sampleapps/tictactoe/tictactoe'+('_idiomatic'if name=='idiomatic'else'')+'.zp64'),prg_bytes=len(images[1]),caller=caller,callee=fn['name'],native_plan=str(native_plan),full_ABI=oldrow['full_ABI'],removed_call_pc=entry,inline_entry=entry,inline_done=done,cloned_bytes=61,retired_padding_consumed=58,remaining_caller_padding=21,remaining_caller_calls=old_calls,all_source_frames_and_function_entries_exact=True,all_remaining_actual_call_PCs_exact=True,all_other_loaded_bytes_exact=True,full_maps_exact_except_added_inline_labels=True,independent_byte_CFG_and_entire_PRG_reconstruction=True))
 files.extend([annotated,marked_prg,Path(str(marked_prg)+'.labels'),log,prototype,native_plan,w/('source-inventory-'+name+'.json'),w/('source-inventory-'+name+'.zig'),w/('source-inventory-'+name+'.log'),*[Path(str(p)+s)for p in paths for s in('','.asm','.labels','.zpmap.json')]])
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Actual original CLI-loader AST/types/options/arrays/module unchanged; shared pre-inline stage equals R250 normal output and shared inliner equals final normal CLI output. Independent zero-byte instruction annotation/reassembly binds actual original NMOS bytes. Separate actual-byte reachable CFG reconstructs61B pure glyph clone and every relocated caller control; consuming58B of79B zero tail padding reconstructs ENTIRE final PRG exactly. Every other loaded byte/function entry/full frame/all retained callPCs stays, full maps identical except added inline label names. Original callable helper body/ABI remains intact. Actual raw inline/source/SP/HW proof is separate, no simulated source snapshots.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('Independent source/native byte CFG/whole PRG/physical ABI binding green:',[(r['name'],r['cloned_bytes'],r['retired_padding_consumed'])for r in rows],flush=True)
