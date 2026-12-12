"""Independent forward value meets on a complete, acyclic path slice."""
import re
from legacy_shift_audit import KNOWN,BRANCH,scopes
REG={'lda':'a','sta':'a','ldx':'x','stx':'x','ldy':'y','sty':'y'}
LOAD={'lda','ldx','ldy'};STORE={'sta','stx','sty'}
def instruction(line):
 p=line.strip().split(None,1)
 return(p[0],p[1]if len(p)==2 else'')if p and p[0]in KNOWN else None
def graph(lines):
 owners=scopes(lines);nodes=[i for i,l in enumerate(lines)if l.strip()and not l.lstrip().startswith(';')]
 labels={};pred={i:[]for i in nodes}
 for i in nodes:
  if re.fullmatch(r'\w+:',lines[i].strip()):
   name=lines[i].strip()[:-1];assert name not in labels;labels[name]=i
 for k,i in enumerate(nodes):
  inst=instruction(lines[i]);op,arg=inst if inst else('label','')
  if op in('rts','rti','brk'):continue
  if op in BRANCH or op in('jmp','jsr'):
   # Runtime test hooks may be outside section comments. Index every literal
   # label and every control edge, including unscoped incoming entries. ROM
   # calls have no local target; a call on a candidate path clears all facts.
   if arg in labels:pred[labels[arg]].append(i)
   if op=='jmp':continue
  if k+1<len(nodes)and owners[i]is not None and owners[nodes[k+1]]==owners[i]:pred[nodes[k+1]].append(i)
 return owners,pred,labels
def path_proof(lines,plan,removed,owned,number):
 owners,pred,labels=graph(lines);entry=plan['entry_line'];stop=plan['old_line'];owner=owners[entry];cone=set();pending=[stop]
 while pending:
  i=pending.pop()
  if i in cone:continue
  assert owners[i]==owner and i>=entry
  cone.add(i)
  if i==entry:continue
  assert pred[i],('unrooted path',plan['owner'],i)
  for p in pred[i]:
   assert p<i and p>=entry and owners[p]==owner,('external entry/backedge',plan['owner'],p,i)
   pending.append(p)
 assert entry in cone
 reg=REG[plan['op']];arg=plan['operand'];literal=number(arg[1:])if arg.startswith('#')else None;target=None if literal is not None else owned(arg);assert literal is not None or target is not None
 serial=0
 def fresh():
  nonlocal serial
  serial+=1;return('body-opaque',serial)
 seed_regs={r:('incoming',r)for r in'axy'};seed_mem={}
 if literal is None:seed_mem[target]=seed_regs[reg]
 else:seed_regs[reg]=('literal',literal)
 states={entry:(seed_regs,seed_mem)}
 for i in sorted(cone):
  if i==entry:continue
  inputs=[states[p]for p in pred[i]]
  regs={r:inputs[0][0][r]if all(s[0][r]==inputs[0][0][r]for s in inputs)else None for r in'axy'}
  mem={k:v for k,v in inputs[0][1].items()if all(s[1].get(k)==v for s in inputs)}
  if i==stop:
   expected=('literal',literal)if literal is not None else mem.get(target)
   assert expected is not None and regs[reg]==expected,('forward path value differs',plan['owner'],i,reg,regs[reg],expected)
   return dict(nodes=len(cone),edges=sum(len(pred[k])for k in cone if k!=entry),all_predecessor_values_agree=True,original_instruction_values_proved=True,exact_transfer_equivalence_checked_separately=True)
  if i in removed or lines[i].strip().endswith(':'):states[i]=(regs,mem);continue
  inst=instruction(lines[i]);assert inst,('unknown path instruction',i,lines[i]);op,arg=inst
  def clear():
   regs.update({r:None for r in'axy'});mem.clear()
  def getreg(r):
   if regs[r]is None:regs[r]=fresh()
   return regs[r]
  if op in('jsr','rts','rti','brk','pha','pla','php','plp','tsx','txs','cli','sei','cld','sed'):clear()
  elif op in LOAD:
   value=number(arg[1:])if arg.startswith('#')else None
   if value is not None:value=('literal',value)
   else:
    address=owned(arg)
    if address is None:clear();value=fresh()
    else:
     if address not in mem:mem[address]=fresh()
     value=mem[address]
   regs[REG[op]]=value
  elif op in STORE:
   address=owned(arg)
   if address is None:clear()
   else:mem[address]=getreg(REG[op])
  elif op in('tax','tay','txa','tya'):
   src,dst={'tax':('a','x'),'tay':('a','y'),'txa':('x','a'),'tya':('y','a')}[op];regs[dst]=getreg(src)
  elif op in('inx','dex'):regs['x']=fresh()
  elif op in('iny','dey'):regs['y']=fresh()
  elif op in('inc','dec','asl','lsr','rol','ror')and arg and arg!='a':
   address=owned(arg)
   if address is None:clear()
   else:mem[address]=fresh()
  elif op in('adc','sbc','and','ora','eor','asl','lsr','rol','ror'):regs['a']=fresh()
  if arg and not arg.startswith('#')and op in('adc','sbc','and','ora','eor','cmp','cpx','cpy','bit')and owned(arg)is None:clear()
  states[i]=(regs,mem)
 raise AssertionError('missing path target')
