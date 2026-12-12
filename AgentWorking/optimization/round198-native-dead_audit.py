"""Independent full-output def/use for pure NMOS CPU instruction deletion."""
import re
from legacy_shift_audit import scopes
from source_liveness import effects,dead,SP
PURE_IMPLIED=set('tax tay txa tya inx dex iny dey clc sec clv asl lsr rol ror'.split())
PURE_IMMEDIATE=set('lda ldx ldy adc sbc and ora eor cmp cpx cpy'.split())
def pure(line):
 p=line.strip().split(None,1)
 if not p:return None
 op=p[0];arg=p[1]if len(p)>1 else''
 if not(op in PURE_IMPLIED and not arg or op in PURE_IMMEDIATE and re.fullmatch(r'#(?:\d+|\$[0-9a-fA-F]+)',arg)):return None
 e=effects(op,arg);assert e and e[1]and not(e[0]|e[1])&SP
 return op,arg,e[1]
def shape(before,after):
 old,new=before.splitlines(),after.splitlines();owners=scopes(old);i=j=0;drops=[];mapping={}
 while i<len(old)or j<len(new):
  if i<len(old)and j<len(new)and old[i].strip()==new[j].strip():mapping[i]=j;i+=1;j+=1;continue
  assert i<len(old),('added text',j)
  p=pure(old[i]);assert owners[i]and p,('removed real memory/stack/source instruction',i,old[i])
  drops.append(dict(old_line=i,new_line=j,op=p[0],arg=p[1],dead_mask=p[2]));i+=1
 removed=set()
 for r in reversed(drops):
  trial=removed|{r['old_line']};assert dead(old,r['old_line']+1,trial,r['dead_mask'],owner_index=r['old_line']),('live CPU or source output',r)
  removed=trial
 return dict(changed=bool(drops),removed=removed,expansions={},drops=drops,replacements=[],folds=[],staged=old,mapping=mapping)
def bind(texts,labels,maps,catalog,observers=None):
 p=shape(*texts)
 if not p['changed']:return dict(removed_loads=0,removed_copies=0,known_byte_identities=[],reloads=[])
 assert catalog and catalog['closed_program']and catalog['stack_unobserved']
 if not catalog['image_unobserved']:
  assert observers and observers['actual_images_unobserved']and observers['stack_unobserved']
  assert observers['ranges']==[dict(start=m['prg']['load'],end=m['prg']['load']+m['prg']['bytes']-2)for m in maps]
 return dict(removed_loads=sum(r['op']in('lda','ldx','ldy')for r in p['drops']),removed_copies=sum(r['op']in('tax','tay','txa','tya')for r in p['drops']),known_byte_identities=[],reloads=[],dead_pure_producers=p['drops'],every_memory_read_retained=True,every_stack_operation_retained=True,full_source_events_preserved=True,all_register_and_physical_flag_consumers_preserved=True)
