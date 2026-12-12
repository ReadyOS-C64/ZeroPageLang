"""Exact indirect read deletions, independent addresses and local byte/flag proofs."""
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
  inst=instruction(old[i]);assert inst and inst[0]=='lda'and re.fullmatch(r'\(zeropage_stack_(?:fp|sp)\),y',inst[1]),('unexpected non-stack-read edit',i,old[i])
  assert owners[i]and owners[i].startswith('function:');plans.append(dict(owner=owners[i][len('function:'):],old_line=i,op='lda',operand=inst[1]));removed.add(i);i+=1
 assert j==len(new),'unexpected inserted/trailing lines'
 for p in plans:assert dead_flags(old,p['old_line']+1,owners,removed,mask=N|Z),('live removed NZ',p)
 return dict(plans=[],entry_plans=plans,mask_plans=[],expansions={},new_labels=set(),removed_labels=set(),removed_old_lines=removed,reloads=[],proof=dict(packet_rewrites=0,bounded_packet_rewrites=0,stack_packet_rewrites=0,y_packet_rewrites=0,scratch_reload_removals=0,mask_bridge_removals=0,entry_load_removals=0,stack_available_read_removals=len(plans),exact_indirect_read_only_edits=True,all_Y_setup_and_other_raw_lines_retained=True,simultaneous_dead_NZ=True))

def bind(texts,labels,maps,catalog,observers=None):
 shape=audit(*texts);plans=shape['entry_plans']
 if not plans:return dict(removed_loads=0,replaced_loads=0,edges=0,address_queries=0)
 assert catalog and catalog['closed_program']and catalog['stack_private']and catalog['stack_unobserved']
 if not catalog['image_unobserved']:
  assert observers and observers['actual_images_unobserved']and observers['stack_unobserved']
  expected=[dict(start=m['prg']['load'],end=m['prg']['load']+m['prg']['bytes']-2)for m in maps];assert observers['ranges']==expected
 funcs={f['name']:f for f in catalog['functions']};assert all(f['root_reason']in(None,'entry','explicit_abi_policy')for f in funcs.values())
 assert all(p['owner']in funcs for p in plans)
 stack=catalog['stack'];assert stack and 0xc000<=stack['base']<stack['base']+stack['capacity']<=0xd000
 from arena_addresses import Proof
 from arena_values import prove
 machine=Proof(texts[0],labels[0]);addresses=machine.run();assert machine.labels['zeropage_stack_fp']==stack['zp_fp']and machine.labels['zeropage_stack_sp']==stack['zp_sp']
 local=[]
 for plan in plans:
  address=addresses.get(plan['old_line']);assert address is not None and stack['base']<=address<stack['base']+stack['capacity'],('unproved effective arena address',plan,address)
  byte=prove(machine.lines,plan['old_line'],address,addresses,number);local.append(dict(owner=plan['owner'],old_line=plan['old_line'],address=address,proof=byte))
 return dict(removed_loads=len(plans),replaced_loads=0,edges=sum(p['proof']['edges']for p in local),edge_kind='local_value_predecessors',address_queries=len(plans),address_proof=dict(steps=machine.steps,call_contexts=machine.call_contexts,main_starts_unknown=True,literal_equates_checked=True,production_pointer_certificate_not_used=True),path_proofs=local,all_internal_predecessors_agree=True,source_private_arena=True,all_Y_and_source_storage_retained=True)
