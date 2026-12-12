"""Exact dead-copy and idempotent transfer edits with independent staged proofs."""
import re
from legacy_shift_audit import KNOWN,BRANCH,scopes,WRITE,N as OLD_N,Z as OLD_Z
from source_liveness import dead as outputs_dead,A,X,Y,N,Z,NZ
COPY={'tax':(0,1),'tay':(0,2),'txa':(1,0),'tya':(2,0)}
def audit(before,after):
 old,new=before.splitlines(),after.splitlines();owners=scopes(old);removed=set();plans=[];i=j=0
 while i<len(old):
  if j<len(new)and old[i]==new[j]:i+=1;j+=1;continue
  op=old[i].strip();assert op in COPY and owners[i],('unexpected non-transfer/code edit',i,old[i]);plans.append(dict(owner=owners[i],old_line=i,op=op));removed.add(i);i+=1
 assert j==len(new),'unexpected inserted/trailing content'
 return dict(plans=[],entry_plans=plans,mask_plans=[],expansions={},new_labels=set(),removed_labels=set(),removed_old_lines=removed,reloads=[],proof=dict(packet_rewrites=0,bounded_packet_rewrites=0,stack_packet_rewrites=0,y_packet_rewrites=0,scratch_reload_removals=0,mask_bridge_removals=0,entry_load_removals=0,idempotent_transfer_removals=len(plans),exact_transfer_only_edits=True,all_loads_source_markers_stores_and_other_raw_lines_retained=True))
def bind(texts,labels,maps,catalog,observers=None):
 shape=audit(*texts);plans=shape['entry_plans']
 if not plans:return dict(removed_loads=0,replaced_loads=0,pointer_stores=0,register_transfers=0,edges=0)
 assert catalog and catalog['closed_program']and catalog['stack_unobserved']
 assert all(f['root_reason']in(None,'entry','explicit_abi_policy')for f in catalog['functions'])
 if not catalog['image_unobserved']:
  assert observers and observers['actual_images_unobserved']and observers['stack_unobserved']
  expected=[dict(start=m['prg']['load'],end=m['prg']['load']+m['prg']['bytes']-2)for m in maps];assert observers['ranges']==expected
 stack=catalog['stack']
 if any(f['policy']!='static'for f in catalog['functions']):assert catalog['stack_private']
 from arena_addresses import Proof
 parser=Proof(texts[0],labels[0]);symbols=parser.labels
 owned=set()
 for section in maps[0]['sections']:
  if section['kind']in('static_frame','scratch','data','bss','return_slot')and section['start']is not None:
   first,end=section['start'],section['end'];assert first>=0x200 and(end<=0xa000 or 0xc000<=first<end<=0xd000)
   owned.update(range(first,end))
 if stack and catalog['stack_private']:owned.update(range(stack['base'],stack['base']+stack['capacity']))
 lines=texts[0].splitlines();owners=scopes(lines);removed=shape['removed_old_lines'];target={p['old_line']:p for p in plans};facts=[];next_id=0
 dead_removed=set()
 for p in reversed(plans):
  mask={'tax':X,'tay':Y,'txa':A,'tya':A}[p['op']]|NZ
  if outputs_dead(lines,p['old_line']+1,dead_removed,mask,owner_index=p['old_line']):
   dead_removed.add(p['old_line']);facts.append(dict(**p,dead_outputs=True,mask=mask,proved_against_retained_reader_graph=True))
 def fresh():
  nonlocal next_id
  next_id+=1;return ('opaque',next_id)
 def clear():return [fresh()for _ in range(3)],None,{}
 regs,nz,mem=clear();owner=None
 for raw,line in enumerate(lines):
  if raw in dead_removed:continue
  text=line.strip()
  if owners[raw]!=owner:regs,nz,mem=clear();owner=owners[raw]
  if not text or text.startswith(';'):continue
  if owner is None or text.endswith(':'):regs,nz,mem=clear();continue
  parts=text.split(None,1);op=parts[0];arg=parts[1]if len(parts)==2 else''
  if op in COPY and not arg:
   src,dest=COPY[op]
   if raw in target:
    assert regs[src]==regs[dest],('nonidentical transfer byte',target[raw],regs)
    same=nz==regs[src];dead=False if same else outputs_dead(lines,raw+1,removed,NZ,owner_index=raw)
    assert same or dead,('different live NZ',target[raw])
    facts.append(dict(**target[raw],same_register_byte=True,same_nz_byte=same,simultaneous_nz_dead=dead))
   regs[dest]=regs[src];nz=regs[src];continue
  if op not in KNOWN or op in BRANCH or op in('jsr','jmp','rts','rti','brk','pha','pla','php','plp','txs','tsx','cli','sei','cld','sed'):
   regs,nz,mem=clear();continue
  address=parser.direct(arg)
  if op in ('lda','ldx','ldy'):
   value=None
   if arg.startswith('#'):
    number=parser.number(arg[1:]);value=('literal',number)if number is not None and 0<=number<=255 else None
   elif address in owned:
    if address not in mem:mem[address]=fresh()
    value=mem[address]
   if value is None:regs,nz,mem=clear()
   else:regs[{'lda':0,'ldx':1,'ldy':2}[op]]=value;nz=value
   continue
  if op in ('sta','stx','sty'):
   if address in owned:mem[address]=regs[{'sta':0,'stx':1,'sty':2}[op]]
   else:regs,nz,mem=clear()
   continue
  if WRITE.get(op,0)&(OLD_N|OLD_Z):nz=None
  if op in('adc','sbc','and','ora','eor')or(op in('asl','lsr','rol','ror')and arg in('','a')):regs[0]=fresh()
  elif op in('inx','dex'):regs[1]=fresh()
  elif op in('iny','dey'):regs[2]=fresh()
  elif op in('inc','dec','asl','lsr','rol','ror'):
   if address in owned:mem.pop(address,None)
   else:regs,nz,mem=clear()
 assert len(facts)==len(plans)
 return dict(removed_loads=0,replaced_loads=0,pointer_stores=0,register_transfers=len(plans),edges=0,transfer_proofs=facts,dead_output_transfers=len(dead_removed),idempotent_transfers=len(plans)-len(dead_removed),all_deletions_staged_and_source_aware=True,all_idempotent_bytes_and_nz_proved_from_retained_operations=True,actual_assembler_addresses_used=True,all_loads_stores_source_markers_retained=True,production_value_ids_not_used=True)
