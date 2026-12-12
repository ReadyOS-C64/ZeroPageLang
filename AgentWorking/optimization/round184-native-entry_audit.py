"""Exact private pointer-store deletions and independent before-store bytes."""
import re
from legacy_shift_audit import KNOWN,BRANCH,scopes,dead_flags,N,Z
REG={'lda':'a','sta':'a','ldx':'x','stx':'x','ldy':'y','sty':'y'}
LOAD=set(('lda','ldx','ldy'));STORE=set(('sta','stx','sty'))
def number(s):
 try:return int(s[1:],16)if s.startswith('$')else int(s)
 except ValueError:return None
def instruction(line):
 p=line.strip().split(None,1)
 return (p[0],p[1]if len(p)==2 else'')if p and p[0]in KNOWN else None
def audit(before,after):
 old,new=before.splitlines(),after.splitlines();owners=scopes(old);removed=set();plans=[];i=j=0
 while i<len(old):
  if j<len(new)and old[i]==new[j]:i+=1;j+=1;continue
  inst=instruction(old[i]);assert inst and inst[0]in('sta','stx','sty'),('unexpected non-store edit',i,old[i])
  operand=inst[1].removeprefix('@w ');m=re.fullmatch(r'(zeropage_stack_(?:sp|fp))(?:\+(1))?',operand);assert m,('non-pointer store edit',i,operand)
  assert owners[i]and owners[i].startswith('function:');plans.append(dict(owner=owners[i][len('function:'):],old_line=i,op=inst[0],operand=operand,pointer=m[1],byte=int(m[2]or 0)));removed.add(i);i+=1
 assert j==len(new),'unexpected inserted/trailing content'
 return dict(plans=[],entry_plans=plans,mask_plans=[],expansions={},new_labels=set(),removed_labels=set(),removed_old_lines=removed,reloads=[],proof=dict(packet_rewrites=0,bounded_packet_rewrites=0,stack_packet_rewrites=0,y_packet_rewrites=0,scratch_reload_removals=0,mask_bridge_removals=0,entry_load_removals=0,idempotent_pointer_store_removals=len(plans),exact_pointer_store_only_edits=True,all_producers_flags_and_other_raw_lines_retained=True))

def bind(texts,labels,maps,catalog,observers=None):
 shape=audit(*texts);plans=shape['entry_plans']
 if not plans:return dict(removed_loads=0,replaced_loads=0,pointer_stores=0,edges=0)
 assert catalog and catalog['closed_program']and catalog['stack_private']and catalog['stack_unobserved']
 if not catalog['image_unobserved']:
  assert observers and observers['actual_images_unobserved']and observers['stack_unobserved']
  expected=[dict(start=m['prg']['load'],end=m['prg']['load']+m['prg']['bytes']-2)for m in maps];assert observers['ranges']==expected
 funcs={f['name']:f for f in catalog['functions']};assert all(f['root_reason']in(None,'entry','explicit_abi_policy')for f in funcs.values());assert all(p['owner']in funcs for p in plans)
 stack=catalog['stack'];assert stack and 0xc000<=stack['base']<stack['base']+stack['capacity']<=0xd000
 from arena_addresses import Proof
 machine=Proof(texts[0],labels[0]);machine.run();assert machine.labels['zeropage_stack_fp']==stack['zp_fp']and machine.labels['zeropage_stack_sp']==stack['zp_sp']
 facts=[]
 for p in plans:
  expected=stack['zp_fp'if p['pointer'].endswith('fp')else'zp_sp']+p['byte'];observed=machine.stores.get(p['old_line'])
  if not observed:
   # Every direct store visits step(), which records its actual address even
   # if unknown. No record after the complete closed-main worklist therefore
   # proves this specific instruction unreachable, not equal unknown bytes.
   # Source roots above exclude exported/foreign arbitrary entry contexts.
   assert p['old_line']not in machine.addresses
   facts.append(dict(owner=p['owner'],old_line=p['old_line'],address=expected,observations=[],unreachable_from_closed_main=True,all_known_bytes_equal=False))
   continue
  assert all(address==expected and old is not None and new is not None and old==new for address,old,new in observed),('nonidentical old/stored pointer bytes',p,observed)
  facts.append(dict(owner=p['owner'],old_line=p['old_line'],address=expected,observations=sorted(observed),all_known_bytes_equal=True))
 return dict(removed_loads=0,replaced_loads=0,pointer_stores=len(plans),edges=0,store_proofs=facts,all_reachable_old_and_stored_bytes_agree=True,unreachable_stores=sum(bool(f.get('unreachable_from_closed_main'))for f in facts),all_producer_and_source_assignments_retained=True,source_private_pointer_fields=True,before_store_analysis=dict(steps=machine.steps,call_contexts=machine.call_contexts,main_starts_unknown=True,actual_equates_checked=True,production_certificates_not_used=True))
