"""Independent staged byte-constant, copy, ordinary-load and source-use proof."""
import re
from legacy_shift_audit import KNOWN,scopes
from source_liveness import dead,A,X,Y,NZ

def instruction(line):
 parts=line.strip().split(None,1)
 return (parts[0],parts[1]if len(parts)==2 else'')if parts and parts[0]in KNOWN else None

def byte(arg):
 if not re.fullmatch(r'#(?:\d+|\$[0-9a-fA-F]+)',arg):return None
 value=int(arg[2:],16)if arg.startswith('#$')else int(arg[1:])
 return value if 0<=value<=255 else None

def constant(inst):
 if inst is None:return None
 op,arg=inst;value=byte(arg)
 if op=='lda':return value
 if op=='and'and value==0:return 0
 if op=='ora'and value==255:return 255
 return None

def shape(before,after):
 old,new=before.splitlines(),after.splitlines();owners=scopes(old);i=j=0;drops=[];replacements=[];folds=[];expansions={};staged=old.copy();folded=set()
 while i<len(old)or j<len(new):
  if i<len(old)and j<len(new)and old[i].strip()==new[j].strip():i+=1;j+=1;continue
  if i==len(old)and all(not l.strip()for l in new[j:]):break
  if j==len(new)and all(not l.strip()for l in old[i:]):break
  assert i<len(old),('unexpected added constant text',j,new[j])
  left=instruction(old[i]);right=instruction(new[j])if j<len(new)else None
  if owners[i]and left and right:
   value=constant(left)
   if value is not None and right[0]in('ldx','ldy')and byte(right[1])==value and i+2<len(old)and j+1<len(new):
    copy='tax'if right[0]=='ldx'else'tay'
    if old[i+1].strip()==copy and old[i+2].strip()==new[j+1].strip()=='pla'and owners[i]==owners[i+1]==owners[i+2]:
     folds.append(dict(old_line=i,copy_line=i+1,new_line=j,op=right[0],value=value));expansions[j]=[old[i].strip(),old[i+1].strip()];staged[i]=new[j];staged[i+1]='';folded.add(i+1);i+=2;j+=1;continue
   if left[0]in('and','ora')and value is not None and right==('lda','#'+str(value)):
    replacements.append(dict(old_line=i,new_line=j,value=value,old=left[0]));staged[i]=new[j];expansions[j]=[old[i].strip()];i+=1;j+=1;continue
  assert owners[i]and left and (left[0]in('lda','ldx','ldy','tax','tay','txa','tya')or(left[0]in('and','ora')and constant(left)is not None)),('unproved constant edit',i,old[i],j,new[j]if j<len(new)else'EOF')
  drops.append(dict(old_line=i,owner=owners[i],op=left[0],arg=left[1]));
  if left[0]in('and','ora'):staged[i]='    lda #'+str(constant(left))
  i+=1
 return dict(drops=drops,replacements=replacements,folds=folds,staged=staged,folded=folded,expansions=expansions,removed={r['old_line']for r in drops},changed=bool(drops or replacements or folds))

def bind(texts,labels,maps,catalog,observers=None):
 plan=shape(*texts)
 if not plan['changed']:return dict(removed_loads=0,removed_copies=0,constant_masks=0,constant_destinations=0)
 assert catalog and catalog['closed_program']and catalog['stack_unobserved']
 if not catalog['image_unobserved']:
  assert observers and observers['actual_images_unobserved']and observers['stack_unobserved']
  assert observers['ranges']==[dict(start=m['prg']['load'],end=m['prg']['load']+m['prg']['bytes']-2)for m in maps]
 from arena_addresses import Proof
 parser=Proof(texts[0],labels[0]);old=texts[0].splitlines();owners=scopes(old);removed=set(plan['folded']);facts=[]
 # First verify deletions of copies, then loads, in reverse source order. The
 # staged graph contains only independently certified replacements above.
 for copies in(True,False):
  for row in reversed(plan['drops']):
   op=row['op'];copy=op in('tax','tay','txa','tya')
   if copy!=copies:continue
   i=row['old_line'];reg={'lda':A,'ldx':X,'ldy':Y,'tax':X,'tay':Y,'txa':A,'tya':A,'and':A,'ora':A}[op]
   if not copy and op not in('and','ora'):
    if byte(row['arg'])is None:
     assert re.fullmatch(r'(?:@w )?[A-Za-z_]\w*(?:[+-](?:\d+|\$[0-9a-fA-F]+))?',row['arg']),('not a plain ordinary symbolic read',row)
     address=parser.direct(row['arg']);assert address is not None
     sections=[s for s in maps[0]['sections']if s['kind']in('static_frame','scratch','data','bss','return_slot')and s['size']and s['start']<=address<s['end']and((0x200<=s['start']<s['end']<=0xa000)or(0xc000<=s['start']<s['end']<=0xd000))];assert len(sections)==1,('not visible owned RAM',row,address)
     stack=catalog['stack']
     if stack:assert sections[0]['end']<=stack['base']or sections[0]['start']>=stack['base']+stack['capacity']
   trial=removed|{i}
   assert dead(plan['staged'],i+1,trial,reg|NZ,owner_index=i),('live physical/source output after staged constant fold',row)
   removed.add(i);facts.append(dict(**row,dead_register_and_nz=True,ordinary_or_literal_read=op in('lda','ldx','ldy'),staged_source_aware=True))
 assert len(facts)==len(plan['drops'])
 return dict(removed_loads=sum(r['op']in('lda','ldx','ldy')for r in plan['drops']),removed_copies=sum(r['op']in('tax','tay','txa','tya')for r in plan['drops']),constant_masks=len(plan['replacements']),removed_constant_results=sum(r['op']in('and','ora')for r in plan['drops']),constant_destinations=len(plan['folds']),drops=facts,replacements=plan['replacements'],folds=plan['folds'],all_status_constant_identities=True,complete_source_consumers=True,every_physical_stack_operation_retained=True,actual_ordinary_ram_addresses_verified=True)
