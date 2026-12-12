"""Independent instruction-byte reconstruction; full retained ABI and actual JSR sites."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round254');rows=[]
widths={0x85:2,0x86:2,0x84:2,0xa5:2,0xa6:2,0xa4:2,0x65:2,0xe6:2,0xc5:2,0xad:3,0xae:3,0xac:3,0x8d:3,0x8e:3,0x8c:3,0xcd:3,0x6d:3,0xee:3,0x4c:3,0x20:3,0xa9:2,0xa2:2,0xa0:2,0xc9:2,0x69:2,0x29:2,0x49:2,0x91:2,0x90:2,0xb0:2,0xf0:2,0xd0:2,0x10:2,0x30:2,0x50:2,0x70:2,0x48:1,0x68:1,0x18:1,0x38:1,0x8a:1,0x60:1,0xea:1,0x4e:3,0x6e:3}
widths.update({0xb1:2,0x11:2,0x05:2,0x0d:3,0x25:2,0x2d:3,0x45:2,0x4d:3,0xa1:2,0x81:2,0x9a:1,0xba:1,0x78:1,0x58:1,0xd8:1,0xf8:1,0xb8:1,0xbe:3,0xbc:3,0xbd:3,0xb9:3,0x9d:3,0x99:3,0xdd:3,0xd9:3,0x09:2,0x0a:1,0x4a:1,0x88:1,0xc8:1,0xe8:1,0xca:1,0xaa:1,0xa8:1,0x98:1,0x08:1,0x28:1,0x2a:1,0x6a:1,0xe9:2,0xed:3,0xc0:2,0xe0:2})
branches={0x90,0xb0,0xf0,0xd0,0x10,0x30,0x50,0x70};off=lambda pc:pc-0x801+2
for name in ('original','idiomatic'):
 paths=[w/'applications'/('tictactoe_'+name+'-'+p+'.prg')for p in('before','after')];images=[p.read_bytes()for p in paths];labs=[labels(Path(str(p)+'.labels'))for p in paths];asms=[Path(str(p)+'.asm').read_text()for p in paths];decoded=[];ends=[]
 for phase,path,img,asm in zip(('before','after'),paths,images,asms,strict=True):
  marked=[];seq=[];owner=None;code_ends={}
  for raw in asm.splitlines():
   m=re.match(r'; zeropage_section_begin owner=([^ ]+) kind=code',raw)
   if m:owner=m[1][9:]if m[1].startswith('function:')else re.sub(r'[^a-zA-Z0-9_]','_',m[1])
   if owner:
    text=raw.strip()
    if text and text[0]!=';'and not text.endswith(':'):
     label='r254_instruction_'+str(len(seq));marked.append(label+':');seq.append((label,owner,text))
    if raw.startswith('; zeropage_section_end '):
     label='r254_end_'+owner;marked.append(label+':');code_ends[owner]=label
   marked.append(raw)
   if raw.startswith('; zeropage_section_end '):owner=None
  src=w/(name+'-'+phase+'-instructions.asm');out=src.with_suffix('.prg');src.write_text('\n'.join(marked)+'\n');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(out)+'.labels','-o',str(out),str(src)],capture_output=True,text=True);Path(str(out)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();assert out.read_bytes()==img;lab=labels(Path(str(out)+'.labels'));nodes=[]
  for j,(label,fn,text)in enumerate(seq):
   pc=lab[label];end=lab[seq[j+1][0]]if j+1<len(seq)and seq[j+1][1]==fn else lab[code_ends[fn]];raw=img[off(pc):off(end)];assert raw and raw[0]in widths and len(raw)==widths[raw[0]],(fn,text,raw.hex());nodes.append(dict(pc=pc,owner=fn,raw=raw))
  decoded.append(nodes);ends.append({fn:lab[label]for fn,label in code_ends.items()})
 old,new=labs;prefix='zeropage_loop_mask_drawCell_8_';ep='zeropage_regional_inline_drawCell_glyphFilled_';top=old['for_8_top'];entry=old[ep+'entry'];done=old[ep+'done'];lo=new[prefix+'low'];hi=new[prefix+'high'];assert hi==lo+1
 assert new['drawCell']==old['drawCell']and ends[1]['drawCell']==ends[0]['drawCell']+2
 assert lo==ends[1]['drawCell']+17 and hi+1==ends[0]['drawCell']+21
 # Independent 9-bit source oracle: empty selected -> 0x1ff, cross ->
 # 0x155, other physical values -> 0x1ef. Assemble that bounded setup only;
 # it does not import or execute the compiler's generator.
 setup=f''' sta ${hi:04x}
 lda ${old['glyphFilled_cell']:04x}
 bne nonempty
 lda ${old['glyphFilled_selected']:04x}
 beq empty
 lda #255
 sta ${lo:04x}
 lda #1
 sta ${hi:04x}
 jmp ready
empty:
 sta ${lo:04x}
 jmp ready
nonempty:
 cmp #1
 bne ring
 lda #85
 sta ${lo:04x}
 lda #1
 sta ${hi:04x}
 jmp ready
ring:
 lda #239
 sta ${lo:04x}
 lda #1
 sta ${hi:04x}
ready:
'''
 src=w/(name+'-independent-setup.asm');dest=src.with_suffix('.prg');src.write_text(f'* = ${top:04x}\n'+setup);q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','-o',str(dest),str(src)],capture_output=True,text=True);Path(str(dest)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();prefix_bytes=dest.read_bytes()[2:];assert len(prefix_bytes)==59
 nodes=[n for n in decoded[0]if n['owner']=='drawCell'];positions={};pc=old['drawCell'];replacement=b'\x4e'+hi.to_bytes(2,'little')+b'\x6e'+lo.to_bytes(2,'little')
 for n in nodes:
  at=n['pc']
  if at==top:pc+=len(prefix_bytes)
  positions[at]=pc
  if at==entry:pc+=len(replacement)
  elif entry<at<done or at==done:pass
  else:pc+=len(n['raw'])
 assert pc==ends[1]['drawCell'];code=bytearray()
 for n in nodes:
  at=n['pc'];raw=n['raw'];op=raw[0]
  if at==top:code.extend(prefix_bytes)
  if at==entry:code.extend(replacement);continue
  if entry<at<done or at==done:continue
  if at==done+2:assert op==0xf0;raw=bytes([0x90,raw[1]])
  if op in branches:
   target=at+2+int.from_bytes(raw[1:],'little',signed=True);delta=positions[target]-positions[at]-2;assert -128<=delta<=127;raw=bytes([raw[0],delta&255])
  elif op==0x4c:
   target=int.from_bytes(raw[1:],'little');assert target in positions;raw=raw[:1]+positions[target].to_bytes(2,'little')
  code.extend(raw)
 expected=images[0][:off(old['drawCell'])]+code+bytes(19)+images[0][off(ends[0]['drawCell']+21):];assert expected==images[1]
 assert set(old)<=set(new)and all(k.startswith(prefix)for k in set(new)-set(old))
 for label,at in old.items():
  target=positions.get(at,at)
  if entry<at<=done:target=new[ep+'done']
  assert new[label]==target,(label,hex(at),hex(new[label]),hex(target))
 # Every actual call is paired by complete function owner and original order;
 # target entry remains fixed. Both own PC+2 payloads are checked dynamically.
 calls=[[n for n in seq if n['raw'][0]==0x20]for seq in decoded];assert len(calls[0])==len(calls[1]);sites=[]
 for j,(x,y)in enumerate(zip(*calls,strict=True),1):
  assert x['owner']==y['owner']and x['raw'][1:]==y['raw'][1:];sites.append(dict(id=j,before=x['pc'],after=y['pc'],target=int.from_bytes(x['raw'][1:],'little')))
 for label in ('keyboardWaitPetsciiDown','keyboardWaitPetsciiUp'):
  x,y=old[label],new[label];assert x==y and images[0][off(x):off(x)+3]==images[1][off(y):off(y)+3]==b'\x20\xe4\xff';sites.append(dict(id=len(sites)+1,before=x,after=y,target=0xffe4))
 base=Path('build/opt-after/round251/native-'+name+'.plan').read_text().splitlines();base=base[:-1]
 # Existing31 full source function interfaces and roles are unmodified.
 plan='\n'.join(base)+'\n'+f"0 21 {old[ep+'entry']} {old[ep+'done']}\n{new[ep+'entry']} {new[ep+'done']} {new[prefix+'initialize']} {new['for_8_top']} {lo} {hi}\n"+str(len(sites))+'\n'+''.join(f"{s['before']} {s['after']} {s['id']} {s['target']}\n"for s in sites)
 native=w/('native-'+name+'.plan');native.write_text(plan)
 prior=next(r for r in json.load(open('build/opt-after/round251/binding-proof.json'))['rows']if r['name']==name)
 rows.append(dict(name=name,native_plan=str(native),full_ABI=prior['full_ABI'],mask_addresses=[lo,hi],setup_bytes=59,old_predicate_bytes=61,new_shift_bytes=6,code_growth=2,padding_before=21,padding_after=17,new_mutable_bytes=2,loaded_bytes_saved=0,actual_jsr_sites=sites,entire_image_independently_reconstructed=True))
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Independent zero-byte annotation/reassembly binds every original/final native function instruction. Independent 9-bit oracle assembles setup, remaps original retained control bytes, substitutes exact absolute LSR/ROR and BCC, preserves all original labels and frame/function addresses, reconstructs entire final PRGs. Pair every actual JSR by retained owner/order/target; no scanning data for opcodes.'),indent=2)+'\n');print([(r['name'],r['setup_bytes'],r['new_mutable_bytes'])for r in rows],flush=True)
