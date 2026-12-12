"""Independent full-type, ordinary source-RAM and exact load/kill certificate."""
import re,sys
from pathlib import Path
sys.path.insert(0,'build/opt-after/round204/proof');from unread_shape import logical
sys.path.insert(0,'build/opt-after/round202/proof');from alias_shape import Purity
PUB=re.compile(r'; zeropage_private_parameter_store caller=(\w+) owner=(\w+) binding=(\w+) label=(\w+) byte=0 register=a$')
def token(s,n):return re.search(r'(?<!\w)'+re.escape(n)+r'(?!\w)',s)
def certify(texts,asm,inventory):
 old,new=[s.splitlines()for s in texts];assert len(old)==len(new);assert inventory['closed']and inventory['image_unobserved']and inventory['hardware_unobserved']and inventory['stack']is None;assert all(f['policy']=='static'for f in inventory['layouts']);assert all(not f['exported']or f['name']=='main'for f in inventory['functions']);assert not any('; inline asm'in t for t in texts)
 functions={f['name']:f for f in inventory['functions']};layouts={f['name']:f for f in inventory['layouts']};owners=logical(old)[0];catalog={'cells':[dict(owner=f['name'],binding=s['name'],type_kind=next(iter(s['declared_type'])),width=s['size'],enum_scalar=False)for f in inventory['layouts']for s in f['slots']if s['kind']in('local','param')]};pure=Purity(inventory,catalog);groups=[];edits=set()
 def slot(owner,label,word):
  slots=[s for s in layouts[owner]['slots']if label==owner+'_'+s['name']];assert len(slots)==1;s=slots[0];assert s['kind']in('param','local');assert s['declared_type']in(({'u16':{}},)if word else({'u16':{}},{'u8':{}}));width=2 if s['declared_type']=={'u16':{}}else 1;assert s['size']==width;addresses=[]
  for a in asm:
   address=a['labels'][label];frames=[f for f in a['inventory']['sections']if f['kind']=='static_frame'and f['owner']=='function:'+owner and label in f['labels']and f['start']<=address and address+width<=f['end']];assert len(frames)==1;f=frames[0];assert 0x200<=f['start']<f['end']<=0xa000;assert not[n for n in f['labels']if n!=label and address<=a['labels'][n]<address+width];end=min([a['labels'][n]for n in f['labels']if a['labels'][n]>address]+[f['end']]);assert end==address+width;addresses.append(address)
  return dict(declared_type=s['declared_type'],kind=s['kind'],width=width,addresses=addresses)
 for i in range(len(old)-6):
  m=PUB.fullmatch(old[i+2].strip())
  if not m or old[i].lstrip().startswith(';')or old[i]==new[i]:continue
  load=re.fullmatch(r'ldx (\w+)\+1',old[i].strip());assert load;actual=load[1];assert old[i+1].strip()=='lda '+actual
  caller,owner,binding,label=m.groups();f=functions[owner];assert not f['exported']and layouts[owner]['root_reason']is None and pure.pure(owner)and pure.pure(caller);assert [p for p in f['params']if p['name']==binding]==[{'name':binding,'ty':{'u16':{}}}];formal=next(s for s in layouts[owner]['slots']if s['name']==binding);assert formal['kind']=='param'and formal['size']==2 and formal['declared_type']=={'u16':{}};assert label==owner+'_'+binding;assert owners[i]==owners[i+2]==owners[i+4]==caller
  assert old[i+3].strip()==f'; zeropage_private_parameter_store caller={caller} owner={owner} binding={binding} label={label} byte=1 register=x'
  kill=re.fullmatch(r'ldx #([0-9]+|\$[0-9a-fA-F]+)',old[i+4].strip());assert kill;k=int(kill[1][1:],16)if kill[1].startswith('$')else int(kill[1]);assert 0<=k<=255;nextload=re.fullmatch(r'lda (\w+)',old[i+5].strip());assert nextload
  source=slot(caller,actual,True);nextsource=slot(caller,nextload[1],False)
  alias=f'; zeropage_readonly_parameter_alias caller={caller} owner={owner} binding={binding} label={label} actual={actual} width=2';assert sum(s.strip()==alias for s in old)==1;assert not[s for s in old if s.strip().startswith('; zeropage_readonly_parameter_')and token(s,label)and s.strip()!=alias]
  assert sum(s.strip()==f'; zeropage_elided_static_parameter owner={owner} binding={binding} label={label} width=2'for s in old)==1;assert not any(token(s,label)for s in old if s.strip()and not s.lstrip().startswith(';'))
  begins=[n for n,s in enumerate(old)if s.strip()=='; zeropage_inline_begin function='+owner];ends=[n for n,s in enumerate(old)if s.strip()=='; zeropage_inline_end function='+owner];assert len(begins)==len(ends)==1 and i+5<begins[0]<ends[0]and owners[begins[0]]==caller
  for line in(i,i+1):assert new[line].strip()=='; zeropage_value_cleanup readonly_argument_load';edits.add(line)
  for byte in(0,1):
   line=i+2+byte;assert new[line].strip()==old[line].strip().rsplit('register=',1)[0]+'memory='+actual;edits.add(line)
  assert not[s for n,s in enumerate(old)if s.strip().startswith('; zeropage_private_parameter_store ')and token(s,label)and n not in(i+2,i+3)]
  groups.append(dict(first=i,last=i+5,caller=caller,owner=owner,binding=binding,label=label,declared_type={'u16':{}},width=2,actual=actual,source=source,next_source=nextsource,pubs=[i+2,i+3],drops=[i,i+1],kill_x=k,kill_a=nextload[1]))
 assert groups and all(a==b for i,(a,b)in enumerate(zip(old,new,strict=True))if i not in edits)
 spans=[]
 for a,b in zip(asm[0]['inventory']['sections'],asm[1]['inventory']['sections'],strict=True):
  assert(a['kind'],a['owner'],a['labels'])==(b['kind'],b['owner'],b['labels'])
  if a['kind']=='code':continue
  assert a['size']==b['size']
  if not a['size']:continue
  for name in a['labels']:assert asm[0]['labels'][name]-a['start']==asm[1]['labels'][name]-b['start']
  spans.append([a['start'],b['start'],a['size']])
 return dict(groups=groups,spans=spans,pure_source_functions=[n for n,v in pure.states.items()if v is True],method='Full original raw AST and slot u16 type/width, independent recursive scalar purity, exact complete readonly alias and unique inline/source ownership. Only two adjacent ordinary canonical word loads disappear; both actual source publications explicitly use the same mapped RAM object, followed by exact X/A/NZ kills. Independent actual read-versus-RAM witnesses and raw CPU group entry/exit are mandatory; all data allocations remain exact.')
