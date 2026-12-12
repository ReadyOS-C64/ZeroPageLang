"""Prove each saved image differs only by the specifically marked private stores."""
import json,re
from pathlib import Path
MARKER=re.compile(r'^\s*; zeropage_private_local_store owner=(\w+) binding=(\w+) label=(\w+) byte=([01]) register=([axy])$')
DIRECT=re.compile(r'^(?:@w )?(\w+)([+-](?:\$[0-9a-fA-F]+|\d+))?$')
def labels(path):return{m[2]:int(m[1],16)for l in Path(str(path)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',l))}
def target(text,symbols):
 m=DIRECT.fullmatch(text)
 if not m or m[1]not in symbols:return None
 offset=m[2]or'0';sign=-1 if offset.startswith('-')else 1;value=offset.lstrip('+-');return symbols[m[1]]+sign*int(value[1:]if value.startswith('$')else value,16 if value.startswith('$')else 10)
def verify(old,new):
 old,new=Path(old),Path(new);texts=[Path(str(p)+'.asm').read_text()for p in(old,new)];labs=[labels(p)for p in(old,new)];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in(old,new)];old_code=[l.strip()for l in texts[0].splitlines()if re.match(r'^[a-z]{3}(?:\s|$)',l.strip())];new_code=[];markers=[];cells={}
 for line in texts[1].splitlines():
  if(m:=MARKER.fullmatch(line)):
   owner,binding,label,byte,reg=m.groups();byte=int(byte);assert label==owner+'_'+binding
   for phase in(0,1):
    address=labs[phase][label];sections=[s for s in maps[phase]['sections']if s['kind']=='static_frame'and s['owner']=='function:'+owner and s['start']is not None and s['start']<=address and address+byte<s['end']and label in s['labels']];assert len(sections)==1
    assert 0x200<=address+byte<0xa000
    assert not [alias for alias in sections[0]['labels']if alias!=label and address<=labs[phase].get(alias,-1)<=address+byte]
   marker=(label,byte,reg);markers.append(marker);new_code.append(marker);cells.setdefault(label,set()).add(byte)
  elif re.match(r'^[a-z]{3}(?:\s|$)',line.strip()):new_code.append(line.strip())
 assert len(old_code)==len(new_code),(old,new,'non-store instruction count')
 for a,b in zip(old_code,new_code,strict=True):
  if isinstance(b,tuple):
   label,byte,reg=b;parts=a.split(None,1);assert parts[0]=='st'+reg and len(parts)==2 and target(parts[1],labs[0])==labs[0][label]+byte,(old,new,a,b)
  else:assert a==b,(old,new,'retained instruction changed',a,b)
 # Supplementary actual assembler-address audit for every direct byte read.
 # Indirect effects are certified by the production closed emitted-byte engine;
 # this check is a structural corpus gate, not a replacement for that proof.
 read_ops={'lda','ldx','ldy','adc','sbc','and','ora','eor','cmp','cpx','cpy','inc','dec','asl','lsr','rol','ror','bit'}
 for phase,text in enumerate(texts):
  owned={labs[phase][label]+byte for label,bytes_ in cells.items()for byte in bytes_}
  for line in text.splitlines():
   parts=line.strip().split(None,1)
   if len(parts)==2 and parts[0]in read_ops:assert target(parts[1],labs[phase])not in owned,(old,new,'direct read of removed write',line)
 return dict(removed_stores=len(markers),logical_cells=len(cells),retained_instructions_unchanged=True,ordinary_frame_ownership=True,direct_read_absence=True)
