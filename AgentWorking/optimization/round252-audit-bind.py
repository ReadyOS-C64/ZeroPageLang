"""Independent emitted NMOS-byte reconstruction for PHA/PLA-to-store forwarding."""
import json,re,subprocess,sys,hashlib
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round252');rows=[];prior=json.loads(Path('build/opt-after/round251/binding-proof.json').read_text());files=[Path(__file__)]
widths={0xae:3,0xad:3,0x8d:3,0x8e:3,0xa9:2,0xc9:2,0x69:2,0x6d:3,0xbd:3,0x4c:3,0x90:2,0xb0:2,0xf0:2,0xd0:2,0x48:1,0x68:1,0x8a:1,0xaa:1,0x18:1,0x38:1,0x60:1,0xea:1}
branches={0x90,0xb0,0xf0,0xd0};origin=0x801;off=lambda pc:pc-origin+2
for name in('original','idiomatic'):
 paths=[w/'applications'/('tictactoe_'+name+'-'+p+'.prg')for p in('before','after')];images=[p.read_bytes()for p in paths];asm=[Path(str(p)+'.asm').read_text()for p in paths];lab=[labels(Path(str(p)+'.labels'))for p in paths];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in paths];oldrow=next(r for r in prior['rows']if r['name']==name);assert len(images[0])==len(images[1]);assert re.findall(r'; native spill forwarding owner=(\w+) pairs=(\d+) bytes=(\d+)',asm[1])==[('pixelOffset','3','6')]
 owner=None;marked=[];instructions=[]
 for raw in asm[0].splitlines():
  m=re.match(r'; zeropage_section_begin owner=function:(\w+) kind=code',raw)
  if m:owner=m[1]
  if owner=='pixelOffset':
   text=raw.strip()
   if text and text[0]!=';'and not text.endswith(':'):
    label='r252_pixel_instruction_'+str(len(instructions));marked.append(label+':');instructions.append((label,text))
   if raw.startswith('; zeropage_section_end '):marked.append('r252_pixel_end:')
  marked.append(raw)
  if raw.startswith('; zeropage_section_end '):owner=None
 src=w/(name+'-old-pixel-instructions.asm');dest=w/(name+'-old-pixel-instructions.prg');src.write_text('\n'.join(marked)+'\n');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(dest)+'.labels','-o',str(dest),str(src)],capture_output=True,text=True);Path(str(dest)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();assert dest.read_bytes()==images[0];addresses=labels(Path(str(dest)+'.labels'));nodes=[]
 for i,(label,text)in enumerate(instructions):
  pc=addresses[label];end=addresses[instructions[i+1][0]]if i+1<len(instructions)else addresses['r252_pixel_end'];raw=images[0][off(pc):off(end)];assert raw[0]in widths and len(raw)==widths[raw[0]],(text,raw.hex());nodes.append((pc,raw))
 pairs=[];skip=set();replace={}
 for i,(pc,raw)in enumerate(nodes):
  if raw!=b'\x48':continue
  j=next(j for j in range(i+1,min(i+10,len(nodes)))if nodes[j][1]==b'\x68');storepc,store=nodes[j+1];assert store[0]==0x8d;target=int.from_bytes(store[1:],'little');assert 0x200<=target<0x8000
  assert all(not(pc<at<=storepc)for at in lab[0].values())
  for _,cross in nodes[i+1:j]:
   assert cross[0]in(0x8a,0x69,0xaa,0xad)
   if cross[0]==0xad:assert int.from_bytes(cross[1:],'little')!=target
  skip.update((nodes[j][0],storepc));replace[pc]=store;pairs.append(dict(before_push=pc,before_pop=nodes[j][0],before_store=storepc,target=target))
 assert len(pairs)==3
 positions={};pc=lab[0]['pixelOffset']
 for oldpc,raw in nodes:
  positions[oldpc]=pc
  if oldpc not in skip:pc+=len(replace.get(oldpc,raw))
 oldend=addresses['r252_pixel_end'];assert pc==oldend-6
 code=bytearray()
 for oldpc,raw in nodes:
  if oldpc in skip:continue
  raw=replace.get(oldpc,raw)
  if raw[0]in branches:
   target=oldpc+2+int.from_bytes(raw[1:],'little',signed=True);delta=positions[target]-positions[oldpc]-2;assert -128<=delta<=127;raw=bytes([raw[0],delta&255])
  elif raw[0]==0x4c:raw=raw[:1]+positions[int.from_bytes(raw[1:],'little')].to_bytes(2,'little')
  code.extend(raw)
 expected=images[0][:off(lab[0]['pixelOffset'])]+code+bytes(6)+images[0][off(oldend):];assert expected==images[1]
 for label,at in lab[0].items():
  if lab[0]['pixelOffset']<=at<oldend:assert lab[1][label]==positions[at],(label,at)
  else:assert lab[1][label]==at,(label,at)
 assert set(lab[0])==set(lab[1])
 for p in pairs:p['after_store']=positions[p['before_push']]
 normalized=json.loads(json.dumps(maps))
 for m in normalized:m['prg'].pop('path',None)
 assert normalized[0]==normalized[1]
 plan=Path('build/opt-after/round251/native-'+name+'.plan').read_text()+str(len(pairs))+'\n'+''.join(f"{r['before_push']} {r['after_store']} {r['before_pop']} {r['before_store']} {r['target']}\n"for r in pairs)
 watched=next(f for f in oldrow['full_ABI']if f['name']=='pixelOffset')['full_parameters'];watch=set()
 for p in watched:
  for at in range(p['address'],p['address']+p['width']):watch.add(at)
 watch.update([lab[0]['pixelOffset_offset'],lab[0]['pixelOffset_offset']+1]);plan+=str(len(watch))+'\n'+' '.join(map(str,sorted(watch)))+'\n';nativeplan=w/('native-'+name+'.plan');nativeplan.write_text(plan)
 rows.append(dict(name=name,pairs=pairs,prg_bytes=len(images[1]),bytes_to_padding=6,full_ABI=oldrow['full_ABI'],native_plan=str(nativeplan),all_original_function_entries_frames_remaining_JSR_PCs_fixed=True,all_other_loaded_bytes_exact=True,full_maps_exact=True,entire_PRG_independently_reconstructed=True))
 files.extend([src,dest,Path(str(dest)+'.labels'),Path(str(dest)+'.log'),nativeplan,*[Path(str(p)+s)for p in paths for s in('','.asm','.labels','.zpmap.json')]])
(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Fresh normal CLI targets. Zero-byte annotation/reassembly proves actual original instruction PCs. Separate actual NMOS decoder identifies all three literal PHA/pure-or-disjoint-read/PLA/STA packets in pixelOffset, checks no original label enters them, moves only the exact STA bytes, removes actual48/68/8d bytes, independently remaps every remaining branch/JMP, appends6zero bytes and reconstructs ENTIRE final PRG. Original function/frame/remaining JSR PCs and full maps unchanged. No other changed code/data. Source types and regional observer admission are tested separately; execution/hardware correspondence is separate.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('Independent complete-image spill reconstruction green',[(r['name'],len(r['pairs']))for r in rows],flush=True)
