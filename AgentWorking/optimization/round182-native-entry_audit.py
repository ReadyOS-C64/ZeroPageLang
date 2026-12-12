"""Exact legal load-to-transfer edits, forward source bytes, roots and identical NZ."""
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
 old,new=before.splitlines(),after.splitlines();owners=scopes(old);removed=set();plans=[];i=j=0;entries={}
 for k,line in enumerate(old):
  text=line.strip()
  if re.fullmatch(r'\w+:',text)and owners[k]=='function:'+text[:-1]:
   name=text[:-1];assert name not in entries;entries[name]=k
 assert len(old)==len(new), 'transfer pass may not insert/delete raw lines'
 for i,(left,right)in enumerate(zip(old,new,strict=True)):
  if left==right:continue
  inst=instruction(left);replacement=instruction(right)
  assert inst and inst[0]in LOAD and replacement and replacement[1]=='',('unexpected transfer edit',i,left,right)
  table={'tax':('lda','ldx'),'tay':('lda','ldy'),'txa':('ldx','lda'),'tya':('ldy','lda')}
  assert replacement[0]in table
  source,dest=table[replacement[0]];assert inst[0]==dest
  assert owners[i]and owners[i].startswith('function:');owner=owners[i][len('function:'):];entry=entries[owner]
  header=next((k for k in range(entry-1,-1,-1)if old[k].strip()),None)
  assert header is not None and re.fullmatch(r'; zeropage_section_begin owner=function:'+re.escape(owner)+r' kind=code(?: .*)?',old[header].strip())
  prior=next((k for k in range(header-1,-1,-1)if owners[k]is not None and old[k].strip()and not old[k].lstrip().startswith(';')),None)
  assert prior is not None and instruction(old[prior])and instruction(old[prior])[0]in('rts','jmp')
  calls=[]
  for k,line in enumerate(old):
   text=line.strip()
   if k==entry or not text or text.startswith(';'):continue
   if not re.search(r'(?<![\w$])'+re.escape(owner)+r'(?![\w$])',text,re.I):continue
   assert text=='jsr '+owner and owners[k]is not None and owners[k]!=owners[i],('alternate entry/reference',owner,k,text)
   calls.append(k)
  assert calls and '; inline asm'not in before
  removed.add(i);plans.append(dict(owner=owner,old_line=i,entry_line=entry,op=source,original_op=dest,replacement=replacement[0],operand=inst[1],call_lines=calls))
 return dict(plans=[],entry_plans=plans,mask_plans=[],expansions={i:[]for i in removed},new_labels=set(),removed_labels=set(),removed_old_lines=removed,reloads=[],proof=dict(packet_rewrites=0,bounded_packet_rewrites=0,stack_packet_rewrites=0,y_packet_rewrites=0,scratch_reload_removals=0,mask_bridge_removals=0,entry_load_removals=0,private_cfg_transfer_rewrites=len(plans),exact_legal_transfer_edits=True,identical_NZ_definitions=True,all_other_raw_lines_retained=True))

def bind(texts,labels,maps,catalog,observers=None):
 shape=audit(*texts);plans=shape['entry_plans']
 if not plans:return dict(removed_loads=0,replaced_loads=0,edges=0)
 assert catalog and catalog['closed_program']and catalog['stack_unobserved']
 if not catalog['image_unobserved']:
  assert observers and observers['actual_images_unobserved']and observers['stack_unobserved']
  expected=[dict(start=m['prg']['load'],end=m['prg']['load']+m['prg']['bytes']-2)for m in maps]
  assert observers['ranges']==expected,('wrong observer extent',observers['ranges'],expected)
 funcs={f['name']:f for f in catalog['functions']};assert all(f['policy']=='static'for f in funcs.values())
 old=texts[0].splitlines();owners=scopes(old);proofs=[]
 def owned(operand,phase=0):
  m=re.fullmatch(r'(?:@w )?([\w$]+)([+-](?:\$[0-9a-fA-F]+|\d+))?',operand)
  if not m:return None
  address=labels[phase].get(m[1]);address=number(m[1])if address is None else address
  if address is None:return None
  if m[2]:address+=(-1 if m[2][0]=='-'else 1)*number(m[2][1:])
  sections=[s for s in maps[phase]['sections']if s['kind']in('static_frame','scratch','rodata')and s['size']and 0x200<=s['start']<=address<s['end']<=0xa000]
  return address if len(sections)==1 else None
 path_proofs=[]
 from path_values import path_proof
 for plan in plans:
  path_proofs.append(path_proof(old,plan,set(),owned,number))
  f=funcs[plan['owner']];assert f['root_reason']is None and f['policy']=='static'
  assert plan['owner']in labels[0]and plan['owner']in labels[1]
  aliases=[s for s,a in labels[0].items()if a==labels[0][plan['owner']]];assert aliases==[plan['owner']],('aliased entry',aliases)
  reg=REG[plan['op']];operand=plan['operand'];literal=number(operand[1:])if operand.startswith('#')else None
  if literal is not None:assert 0<=literal<256
  else:
   target=owned(operand);assert target is not None and owned(operand,1)is not None
  for call in plan['call_lines']:
   caller=owners[call]
   assert caller and caller.startswith('function:')and caller[len('function:'):]in funcs
   # Forward simulation deliberately uses different reasoning from production's
   # backward search. Opaque value numbers denote byte values, not addresses.
   registers={r:None for r in'axy'};memory={};serial=0
   def fresh():
    nonlocal serial
    serial+=1;return('opaque',serial)
   def getreg(r):
    if registers[r]is None:registers[r]=fresh()
    return registers[r]
   def clear():
    registers.update({r:None for r in'axy'});memory.clear()
   for k in range(call):
    if owners[k]!=owners[call]:clear();continue
    text=old[k].strip()
    if not text or text.startswith(';'):continue
    inst=instruction(text)
    if inst is None:clear();continue
    op,arg=inst
    if op in BRANCH or op in('jsr','jmp','rts','rti','brk','pha','pla','php','plp','tsx','txs','cli','sei','cld','sed'):clear();continue
    if op in LOAD:
     val=number(arg[1:])if arg.startswith('#')else None
     if val is not None:value=('literal',val)
     else:
      address=owned(arg)
      if address is None:clear();value=fresh()
      else:
       if address not in memory:memory[address]=fresh()
       value=memory[address]
     registers[REG[op]]=value;continue
    if op in STORE:
     address=owned(arg)
     if address is None:clear()
     else:memory[address]=getreg(REG[op])
     continue
    if op in('tax','tay','txa','tya'):
     src,dst={'tax':('a','x'),'tay':('a','y'),'txa':('x','a'),'tya':('y','a')}[op];registers[dst]=getreg(src);continue
    if op in('inx','dex'):registers['x']=None;continue
    if op in('iny','dey'):registers['y']=None;continue
    if op in('inc','dec','asl','lsr','rol','ror')and arg and arg!='a':
     address=owned(arg)
     if address is None:clear()
     else:memory.pop(address,None)
     continue
    if op in('adc','sbc','and','ora','eor','asl','lsr','rol','ror'):registers['a']=None
    if arg and not arg.startswith('#')and op in('adc','sbc','and','ora','eor','cmp','cpx','cpy','bit')and owned(arg)is None:clear()
   expected=('literal',literal)if literal is not None else memory.get(target)
   assert expected is not None and registers[reg]==expected,('unproved incoming register',plan['owner'],call,reg,registers[reg],expected)
   proofs.append(dict(owner=plan['owner'],caller=owners[call],call_line=call,register=reg,source='literal'if literal is not None else'owned_byte'))
 return dict(removed_loads=0,replaced_loads=len(plans),identical_transfer_dest_and_NZ=True,edges=len(proofs),incoming_edges=proofs,path_proofs=path_proofs,all_internal_predecessors_agree=True,private_roots_from_actual_frontend=True,forward_byte_values_agree=True,visible_owned_RAM=True,all_source_storage_retained=True)
