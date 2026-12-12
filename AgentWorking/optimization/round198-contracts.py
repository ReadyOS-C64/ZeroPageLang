"""Structural corpus gate; typed source/frame/activation proofs live in native suite."""
import json,re,sys
from pathlib import Path
sys.path.insert(0,'build/opt-after/round198/native')
from assignments import STATIC,ARENA,STORE,INSTRUCTION,number
from allocation import audit as audit_allocation, records as allocation_records
from shift_audit import audit as audit_shift
from parameter_proof import PARAM,ELIDED_PARAM,has_parameters,audit as audit_parameters,records as parameter_records
from parameter_inventory import record_parameters
from entry_audit import bind as bind_entries
from observer_inventory import record_observers

def labels(path):return {m[2]:int(m[1],16) for l in Path(str(path)+'.labels').read_text().splitlines() if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',l))}
def target(text,symbols):
 m=re.fullmatch(r'(?:@w )?([\w$]+)([+-](?:\$[0-9a-fA-F]+|\d+))?',text)
 if not m:return None
 base=symbols.get(m[1]);base=number(m[1]) if base is None and(m[1].startswith('$') or m[1].isdigit()) else base
 if base is None:return None
 off=m[2] or '+0';return base+(-1 if off.startswith('-') else 1)*number(off.lstrip('+-'))
def verify(old,new,source=None):
 images=[Path(old),Path(new)];texts=[Path(str(p)+'.asm').read_text() for p in images];labs=[labels(p) for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text()) for p in images];marks=[{},{}];cells={};counts=[0,0]
 shift=audit_shift(*texts)
 catalog=None;parameter_files=[]
 if has_parameters(texts)or shift['entry_plans']or shift['constant_plans']['changed']:
  assert source is not None
  import hashlib
  path=Path('build/opt-after/round198/corpus-parameters')/(hashlib.sha256(str(source).encode()).hexdigest()[:16]+'.json');catalog,parameter_files=record_parameters(source,path)
 parameters=audit_parameters(texts,labs,maps,catalog)
 observers=None
 if(shift['entry_plans']or shift['constant_plans']['changed'])and not catalog['image_unobserved']:
  observers,extra=record_observers(source,images,path.with_name(path.stem+'-observers.json'));parameter_files+=extra
 entries=bind_entries(texts,labs,maps,catalog,observers)
 allowed_alias_reads=__import__("readonly_alias").bind(texts,labs,maps,catalog)["allowed_reads"]
 allocation_proof=audit_allocation(texts,labs,maps,parameters);elided=[dict(allocation_records(t),**parameter_records(t)) for t in texts]
 for phase,text in enumerate(texts):
  owner=None
  for order,line in enumerate(text.splitlines()):
   section=re.fullmatch(r'; zeropage_section_begin owner=function:(\w+) kind=code(?: .*)?',line)
   if section:owner=section[1]
   if line.startswith('; zeropage_section_end '):owner=None
   sm,am=STATIC.fullmatch(line),ARENA.fullmatch(line)
   pm=PARAM.fullmatch(line)
   if pm:
    caller,fn,binding,label,byte,reg=pm.groups();sm=(fn,binding,label,byte,reg)
   if not(sm or am):continue
   counts[phase]+=1
   if sm:
    fn,binding,label,byte,reg=sm if pm else sm.groups();assert label==fn+'_'+binding;key=(0,fn,binding)
    for ph in(0,1):
     addr=labs[ph].get(label,0)
     if not addr:assert label in elided[ph];continue
     sections=[s for s in maps[ph]['sections'] if s['kind']=='static_frame' and s['owner']=='function:'+fn and s['start'] is not None and s['start']<=addr and addr+int(byte)<s['end'] and label in s['labels']];assert len(sections)==1 and 0x200<=addr+int(byte)<0xa000
    addresses=[l.get(label,0) for l in labs]
   else:
    fn,binding,offset,width,fp,byte,reg=am.groups();offset,width,fp,byte=map(int,(offset,width,fp,byte));assert owner==fn and byte<width and 0xc000<=fp<=fp+offset and fp+offset+width<=0xd000
    key=(1,fn,binding);addresses=[fp+offset]*2
   if key not in cells:cells[key]=dict(addresses=addresses,bytes=set())
   assert cells[key]['addresses']==addresses;cells[key]['bytes'].add(int(byte));marks[phase][order]=(key,int(byte),'st'+reg)
 streams=[]
 for phase,text in enumerate(texts):
  owned={c['addresses'][phase]+byte:(key,byte) for key,c in cells.items() if c['addresses'][phase] for byte in c['bytes']};assert len(owned)==sum(len(c['bytes']) for c in cells.values() if c['addresses'][phase]);stream=[]
  for order,line in enumerate(text.splitlines()):
   if phase==0 and order in shift['removed_old_lines']:continue
   if order in marks[phase]:stream.append(marks[phase][order]);continue
   if phase==1 and order in shift['expansions']:
    stream.extend(shift['expansions'][order]);continue
   line=line.strip();m=STORE.fullmatch(line)
   if m and (addr:=target(line.split(None,1)[1],labs[phase])) in owned:
    key,byte=owned[addr];stream.append((key,byte,m[1]))
   elif INSTRUCTION.match(line):
    stream.append(line);parts=line.split(None,1)
    if len(parts)==2 and parts[0] in {'lda','ldx','ldy','adc','sbc','and','ora','eor','cmp','cpx','cpy','inc','dec','asl','lsr','rol','ror','bit'}:assert order in allowed_alias_reads[phase] or target(parts[1],labs[phase]) not in owned,(old,new,'read of selected cell',line)
  streams.append(stream)
 assert streams[0]==streams[1],(old,new,'retained instructions or source assignments changed')
 from optimization_report import digest
 return dict(parameter_evidence={str(p):digest(p) for p in parameter_files},entry_certificate=entries,allocation_proof=allocation_proof,removed_stores=counts[1]-counts[0],logical_cells=len(cells),arena_cells=sum(key[0] for key in cells),retained_instructions_unchanged_outside_shift=True,code_owner_and_address_match=True,noncoalesced_direct_read_absence=True)
