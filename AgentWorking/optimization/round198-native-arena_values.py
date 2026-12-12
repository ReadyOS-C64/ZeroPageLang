"""Forward relational byte values from real matching loads, with complete meets."""
from path_values import graph,instruction
REG={'lda':'a','sta':'a','ldx':'x','stx':'x','ldy':'y','sty':'y'}
def prove(lines,stop,target,addresses,number):
 owners,pred,labels=graph(lines);owner=owners[stop];cone=set();roots=set();pending=[stop]
 while pending:
  i=pending.pop()
  if i in cone:continue
  assert owners[i]==owner,('external interior entry',i)
  cone.add(i);inst=instruction(lines[i])
  if i!=stop and inst and inst[0]=='lda'and addresses.get(i)==target:roots.add(i);continue
  assert pred[i],('no actual byte producer',i)
  for p in pred[i]:
   assert p<i and owners[p]==owner,('external entry/backedge',p,i)
   pending.append(p)
 assert roots
 seed=('root-byte',target);states={i:({'a':seed,'x':('root',i,'x'),'y':('root',i,'y')},{target:seed})for i in roots};serial=0
 def fresh():
  nonlocal serial
  serial+=1;return('opaque',serial)
 for i in sorted(cone):
  if i in roots:continue
  inputs=[states[p]for p in pred[i]];regs={r:inputs[0][0][r]if all(s[0][r]==inputs[0][0][r]for s in inputs)else None for r in'axy'};mem={k:v for k,v in inputs[0][1].items()if all(s[1].get(k)==v for s in inputs)}
  if i==stop:
   assert mem.get(target)is not None and regs['a']==mem[target],('loaded A/byte differs',i,regs['a'],mem.get(target))
   return dict(roots=sorted(roots),nodes=len(cone),edges=sum(len(pred[k])for k in cone if k not in roots),all_path_values_agree=True,no_incoming_register_promise=True,original_instruction_values_proved=True)
  if lines[i].strip().endswith(':'):states[i]=(regs,mem);continue
  inst=instruction(lines[i]);assert inst,('unknown local byte instruction',i,lines[i]);op,arg=inst;address=addresses.get(i)
  def clear():regs.update({r:None for r in'axy'});mem.clear()
  def getreg(r):
   if regs[r]is None:regs[r]=fresh()
   return regs[r]
  if op in('jsr','rts','rti','brk','pha','pla','php','plp','tsx','txs','cli','sei','cld','sed'):clear()
  elif op in('lda','ldx','ldy'):
   literal=number(arg[1:])if arg.startswith('#')else None
   if literal is not None:value=('literal',literal)
   elif address is None:clear();value=fresh()
   else:
    if address not in mem:mem[address]=fresh()
    value=mem[address]
   regs[REG[op]]=value
  elif op in('sta','stx','sty'):
   if address is None:clear()
   else:mem[address]=getreg(REG[op])
  elif op in('tax','tay','txa','tya'):
   src,dst={'tax':('a','x'),'tay':('a','y'),'txa':('x','a'),'tya':('y','a')}[op];regs[dst]=getreg(src)
  elif op in('inx','dex'):regs['x']=fresh()
  elif op in('iny','dey'):regs['y']=fresh()
  elif op in('inc','dec','asl','lsr','rol','ror')and arg and arg!='a':
   if address is None:clear()
   else:mem[address]=fresh()
  elif op in('adc','sbc','and','ora','eor','asl','lsr','rol','ror'):regs['a']=fresh()
  states[i]=(regs,mem)
 raise AssertionError('missing local byte target')
