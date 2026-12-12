"""Independent exact straight-line dead hardware temporary certificates."""
import re
from legacy_shift_audit import scopes
from source_liveness import dead,NZ
def split(line):
 p=line.strip().split(None,1);return (p[0],p[1]if len(p)==2 else'')if p else ('','')
def n(arg):
 if not re.fullmatch(r'#(?:[0-9]+|\$[0-9a-fA-F]+)',arg):return None
 return int(arg[2:],16)if arg.startswith('#$')else int(arg[1:])
def a_nz(line):
 op,arg=split(line)
 return op in ('lda','txa','tya','pla','and','ora','eor','adc','sbc')or op in ('asl','lsr','rol','ror')and arg in ('','a')
def packet(lines,start):
 assert lines[start].strip()=='pha'
 end=next((i for i in range(start+1,min(len(lines),start+10))if lines[i].strip()=='pla'),None);assert end is not None,('unpaired push',start)
 body=[split(l)for l in lines[start+1:end]];identity=False
 if len(body)in (2,3)and body[0]in [('txa',''),('tya','')]:
  identity=body[-1]==(('tax','')if body[0][0]=='txa'else('tay',''))and(len(body)==2 or body[1][0]in('ora','eor')and n(body[1][1])==0 or body[1][0]=='and'and n(body[1][1])==255)
 same=start>0 and a_nz(lines[start-1])
 if not identity:
  assert len(body)<=7
  for op,arg in body:
   assert (op in ('ldx','ldy')and n(arg)is not None)or(op in ('tax','tay','inx','dex','iny','dey','nop','clc','sec','clv')and not arg),('observing or A-changing body',start,body)
   if op in ('ldx','ldy','tax','tay','inx','dex','iny','dey'):same=op in ('tax','tay')
 return end,identity,same
def shape(before,after):
 old,new=before.splitlines(),after.splitlines();owners=scopes(old);i=j=0;removed=set();expansions={};packets=[];needs=[];fixed=set()
 while i<len(old)or j<len(new):
  if i<len(old)and j<len(new)and old[i].strip()==new[j].strip():i+=1;j+=1;continue
  assert i<len(old)and old[i].strip()=='pha'and owners[i],('uncertified edit',i,j)
  end,identity,same=packet(old,i);assert all(owners[k]==owners[i]for k in range(i,end+1))
  dropped=set(range(i,end+1))if identity else {i,end};kept=[]if identity else old[i+1:end]
  assert [l.strip()for l in new[j:j+len(kept)]]==[l.strip()for l in kept]
  j+=len(kept);fix=j<len(new)and new[j].strip()=='ora #0'and (end+1==len(old)or old[end+1].strip()!='ora #0'or j+1<len(new)and new[j+1].strip()=='ora #0')
  if fix:expansions[j]=[];j+=1;fixed.add(end)
  removed|=dropped
  if not fix:needs.append((i,end,j>0 and (a_nz(new[j-1])or split(new[j-1])in [('tax',''),('tay','')])) )
  packets.append(dict(push=i,pop=end,new_end=j,discard_body=identity,same_nz=same,flag_fix=fix,old_lines=sorted(dropped)));i=end+1
 for start,end,already_nz in needs:
  if not already_nz:assert dead(old,end+1,removed-fixed,NZ,owner_index=end),('live PLA NZ omitted after complete kill closure',start,end)
 return dict(changed=bool(packets),removed=removed,expansions=expansions,packets=packets,drops=[dict(old_line=i,op=split(old[i])[0],arg=split(old[i])[1])for i in sorted(removed)],replacements=[],folds=[])
def bind(texts,labels,maps,catalog,observers=None):
 r=shape(*texts)
 if r['changed']:
  assert catalog and catalog['closed_program']and catalog['stack_unobserved']
  if not catalog['image_unobserved']:
   assert observers and observers['actual_images_unobserved']and observers['stack_unobserved']
   assert observers['ranges']==[dict(start=m['prg']['load'],end=m['prg']['load']+m['prg']['bytes']-2)for m in maps]
 return dict(removed_loads=0,removed_copies=0,constant_masks=0,constant_destinations=0,dead_hardware_temporaries=r['packets'],exact_packet_lifetimes=True,live_stack_and_source_preserved=True)
