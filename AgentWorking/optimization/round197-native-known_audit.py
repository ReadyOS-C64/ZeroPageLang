"""Independent constant-register interpreter and staged dead pure-A proofs."""
import re
from legacy_shift_audit import scopes,KNOWN,BRANCH
from source_liveness import source_reads,effects,dead,A,X,Y,NZ
def inst(line):
 p=line.strip().split(None,1);return (p[0],p[1]if len(p)==2 else'')if p and p[0]in KNOWN else None
def literal(arg):
 if not re.fullmatch(r'#(?:\d+|\$[0-9a-fA-F]+)',arg):return None
 v=int(arg[2:],16)if arg.startswith('#$')else int(arg[1:]);return v if 0<=v<=255 else None
def states(text):
 lines=text.splitlines();owners=scopes(lines);values=[None]*3;result=[];previous=None
 for i,line in enumerate(lines):
  t=line.strip()
  if owners[i]!=previous or not owners[i]or t.endswith(':'):values=[None]*3
  previous=owners[i]
  if t.startswith(';')and source_reads(t)is None:values=[None]*3
  result.append(tuple(values));p=inst(t)
  if not p:continue
  op,arg=p;old=values.copy()
  if op in BRANCH|{'jmp','jsr','rts','rti','brk','cli','sei','cld','sed'}:values=[None]*3;continue
  effect=effects(op,arg)
  if effect is None:values=[None]*3;continue
  for k,mask in enumerate((A,X,Y)):
   if effect[1]&mask:values[k]=None
  if op in ('lda','ldx','ldy'):values[{'lda':0,'ldx':1,'ldy':2}[op]]=literal(arg)
  elif op in ('tax','tay','txa','tya'):
   src,dst={'tax':(0,1),'tay':(0,2),'txa':(1,0),'tya':(2,0)}[op];values[dst]=old[src]
  elif op in ('inx','dex','iny','dey'):
   k=1 if op in ('inx','dex')else 2
   if old[k]is not None:values[k]=(old[k]+(1 if op in ('inx','iny')else-1))&255
  elif op in ('and','ora','eor')and (v:=literal(arg))is not None:
   if old[0]is not None:values[0]={'and':old[0]&v,'ora':old[0]|v,'eor':old[0]^v}[op]
   elif op=='and'and v==0:values[0]=0
   elif op=='ora'and v==255:values[0]=255
  elif op in ('asl','lsr')and arg in ('','a')and old[0]is not None:values[0]=((old[0]<<1)&255)if op=='asl'else old[0]>>1
 return result
def pure(p):
 if p is None:return False
 op,arg=p
 return (op in ('lda','adc','sbc','and','ora','eor')and arg.startswith('#'))or(op in ('txa','tya')and not arg)or(op in ('asl','lsr','rol','ror')and arg in ('','a'))
def shape(before,after):
 old,new=before.splitlines(),after.splitlines();values=states(before);owners=scopes(old);staged=old.copy();i=j=0;drops=[];replacements=[];expansions={}
 while i<len(old)or j<len(new):
  if i<len(old)and j<len(new)and old[i].strip()==new[j].strip():i+=1;j+=1;continue
  assert i<len(old),('unexpected added text',j)
  p,q=inst(old[i]),inst(new[j])if j<len(new)else None
  if p and q and p[0]in ('and','ora','eor')and q==('lda',p[1])and owners[i]and values[i][0]==(255 if p[0]=='and'else 0):
   replacements.append(dict(old_line=i,new_line=j,op=p[0],arg=p[1],known_a=values[i][0]));staged[i]=new[j];expansions[j]=[old[i].strip()];i+=1;j+=1;continue
  assert owners[i]and pure(p),('removed real read/stack/source instruction or invalid identity',i,old[i],j,new[j]if j<len(new)else'EOF')
  drops.append(dict(old_line=i,op=p[0],arg=p[1]));i+=1
 return dict(changed=bool(drops or replacements),removed={r['old_line']for r in drops},expansions=expansions,drops=drops,replacements=replacements,folds=[],staged=staged)
def bind(texts,labels,maps,catalog,observers=None):
 p=shape(*texts)
 if not p['changed']:return dict(removed_loads=0,removed_copies=0,known_byte_identities=[])
 assert catalog and catalog['closed_program']and catalog['stack_unobserved']
 if not catalog['image_unobserved']:
  assert observers and observers['actual_images_unobserved']and observers['stack_unobserved']
  assert observers['ranges']==[dict(start=m['prg']['load'],end=m['prg']['load']+m['prg']['bytes']-2)for m in maps]
 removed=set();facts=[]
 for row in reversed(p['drops']):
  i=row['old_line'];mask=effects(row['op'],row['arg'])[1];assert mask&A
  trial=removed|{i};assert dead(p['staged'],i+1,trial,mask,owner_index=i),('live pure producer',row)
  removed=trial;facts.append(dict(**row,dead_mask=mask,source_aware=True))
 return dict(removed_loads=sum(r['op']=='lda'for r in p['drops']),removed_copies=sum(r['op']in ('txa','tya')for r in p['drops']),known_byte_identities=p['replacements'],dead_pure_producers=facts,every_memory_read_retained=True,every_stack_operation_retained=True,full_source_events_preserved=True,all_registers_and_flags_preserved=True)
