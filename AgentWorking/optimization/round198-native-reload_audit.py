"""Independent owned-byte value numbers and simultaneous source NZ demand."""
import re
from legacy_shift_audit import scopes,KNOWN,BRANCH
from source_liveness import source_reads,effects,dead,A,X,Y,NZ,SP
from arena_addresses import Proof
LOAD={'lda':0,'ldx':1,'ldy':2};STORE={'sta':0,'stx':1,'sty':2}
COPY={'tax':(0,1),'tay':(0,2),'txa':(1,0),'tya':(2,0)}
def shape(before,after):
 old,new=before.splitlines(),after.splitlines();owners=scopes(old);i=j=0;drops=[];mapping={}
 while i<len(old)or j<len(new):
  if i<len(old)and j<len(new)and old[i].strip()==new[j].strip():mapping[i]=j;i+=1;j+=1;continue
  assert i<len(old)and j<len(new),('added text or missing anchor',i,j)
  m=re.fullmatch(r'\s*(lda|ldx|ldy) (\w+(?:\+\d+)?)\s*',old[i]);assert m and owners[i],('not an owned direct reload',i,old[i])
  drops.append(dict(old_line=i,new_line=j,op=m[1],arg=m[2],register=LOAD[m[1]]));i+=1
 removed={r['old_line']for r in drops}
 for r in drops:assert dead(old,r['old_line']+1,removed,NZ,owner_index=r['old_line']),('live simultaneous source NZ',r)
 return dict(changed=bool(drops),removed=removed,expansions={},drops=drops,replacements=[],folds=[],staged=old,mapping=mapping)
def bind(texts,labels,maps,catalog,observers=None):
 p=shape(*texts)
 if not p['changed']:return dict(removed_loads=0,removed_copies=0,known_byte_identities=[],reloads=[])
 assert catalog and catalog['closed_program']and catalog['stack_unobserved']
 if not catalog['image_unobserved']:
  assert observers and observers['actual_images_unobserved']and observers['stack_unobserved']
  assert observers['ranges']==[dict(start=m['prg']['load'],end=m['prg']['load']+m['prg']['bytes']-2)for m in maps]
 parser=Proof(texts[0],labels[0]);owners=scopes(p['staged']);regs=[None]*3;memory={};serial=0;previous=None;cert=[]
 wanted={r['old_line']:r for r in p['drops']}
 def clear():regs[:]=[None]*3;memory.clear()
 def fresh():
  nonlocal serial
  serial+=1;return('opaque',serial)
 def register(k):
  if regs[k]is None:regs[k]=fresh()
  return regs[k]
 def owned(arg):
  if not re.fullmatch(r'\w+(?:\+\d+)?',arg):return None
  address=parser.direct(arg)
  if address is None:return None
  found=[s for s in maps[0]['sections']if s['kind']=='static_frame'and s['start']is not None and s['start']<=address<s['end']and(0x200<=s['start']<s['end']<=0xa000 or 0xc000<=s['start']<s['end']<=0xd000)]
  return address if len(found)==1 else None
 for i,line in enumerate(p['staged']):
  text=line.strip()
  if owners[i]!=previous or not owners[i]or text.endswith(':'):clear()
  previous=owners[i]
  if text.startswith(';'):
   if source_reads(text)is None:clear()
   continue
  parts=text.split(None,1)
  if not parts or parts[0]not in KNOWN:continue
  op=parts[0];arg=parts[1]if len(parts)>1 else'';effect=effects(op,arg)
  if effect is None or effect[0]&SP or effect[1]&SP or op in BRANCH|{'jmp','jsr','rts','rti','brk','cli','sei','sed','cld'}:clear();continue
  if op in LOAD:
   k=LOAD[op];literal=parser.number(arg[1:])if arg.startswith('#')else None;address=owned(arg)
   if literal is not None:value=('literal',literal)
   elif address is not None:
    if address not in memory:memory[address]=fresh()
    value=memory[address]
   else:clear();value=fresh()
   if i in wanted:
    r=wanted[i];assert address is not None and regs[k]is not None and regs[k]==value,('register byte differs from owned memory',r,regs[k],value)
    new_address=Proof(texts[1],labels[1]).direct(arg);assert new_address is not None
    found=[s for s in maps[1]['sections']if s['kind']=='static_frame'and s['start']is not None and s['start']<=new_address<s['end']];assert len(found)==1
    cert.append(dict(**r,addresses=[address,new_address],same_actual_register_byte=True,simultaneous_source_nz_dead=True))
   regs[k]=value;continue
  if op in STORE:
   address=owned(arg)
   if address is None:clear()
   else:memory[address]=register(STORE[op])
   continue
  if op in COPY:
   src,dst=COPY[op];regs[dst]=register(src);continue
  if arg and not arg.startswith('#'):
   address=owned(arg)
   if address is None:clear()
   elif op in ('inc','dec','asl','lsr','rol','ror'):memory.pop(address,None)
  for k,mask in enumerate((A,X,Y)):
   if effect[1]&mask:regs[k]=None
 assert len(cert)==len(p['drops'])
 return dict(removed_loads=len(cert),removed_copies=0,known_byte_identities=[],reloads=cert,every_stack_operation_retained=True,full_source_events_preserved=True,actual_owned_register_read_required=True,volatile_reads_unchanged=True)
