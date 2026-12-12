"""Independent forward literal-byte interpreter for actual stack addresses.

Starts unknown at real main. Joins all branch paths; recursively interprets
actual callees with no AST FP assumption. Sparse memory tracks only known bytes.
Unresolved writes clear memory facts. No production pointer certificate is read.
"""
import collections,re
from dataclasses import dataclass
from legacy_shift_audit import scopes,KNOWN,BRANCH
@dataclass(frozen=True)
class State:
 regs:tuple=(None,None,None)
 carry:object=None
 memory:tuple=()
def meet(left,right):
 a,b=dict(left.memory),dict(right.memory)
 return State(tuple(x if x==y else None for x,y in zip(left.regs,right.regs,strict=True)),left.carry if left.carry==right.carry else None,tuple(sorted((k,v)for k,v in a.items()if b.get(k)==v)))
def instruction(line):
 p=line.strip().split(None,1)
 return(p[0],p[1]if len(p)==2 else'')if p and p[0]in KNOWN else None
class Proof:
 def __init__(self,text,labels):
  self.lines=text.splitlines();self.owners=scopes(self.lines);self.labels=dict(labels);self.named={l.strip()[:-1]:i for i,l in enumerate(self.lines)if re.fullmatch(r'\w+:',l.strip())};self.addresses={};self.stores=collections.defaultdict(set);self.cache={};self.active=set();self.steps=0;self.call_contexts=0
  # VICE label files omit assembler equates. Resolve actual literal/alias
  # declarations independently; no compiler-looking name implies a value.
  pending={};seen=set()
  for line in self.lines:
   if m:=re.fullmatch(r'(\w+) = (.+)',line.strip()):
    assert m[1]not in seen;seen.add(m[1]);pending[m[1]]=m[2]
  while pending:
   progress=False
   for name,arg in list(pending.items()):
    if arg.startswith('address(')and arg.endswith(')'):arg=arg[8:-1]
    value=self.direct(arg)
    if value is not None:
     assert name not in self.labels or self.labels[name]==value
     self.labels[name]=value;del pending[name];progress=True
   if not progress:break
 def number(self,text):
  try:return int(text[1:],16)if text.startswith('$')else int(text)
  except ValueError:return None
 def direct(self,text):
  text=text.removeprefix('@w ');m=re.fullmatch(r'([\w$]+)([+-](?:\$[\da-fA-F]+|\d+))?',text)
  if not m:return None
  value=self.labels.get(m[1]);value=self.number(m[1])if value is None else value
  if value is None:return None
  if m[2]:value+=(-1 if m[2][0]=='-'else 1)*self.number(m[2][1:])
  return value if 0<=value<=65535 else None
 def address(self,arg,regs,memory):
  if m:=re.fullmatch(r'\((\w+)\),y',arg):
   base=self.direct(m[1]);y=regs[2]
   if base is None or y is None:return None
   low,high=memory.get(base),memory.get(base+1)
   if low is None or high is None:return None
   result=low+(high<<8)+y;return result if result<=65535 else None
  if m:=re.fullmatch(r'(.+),([xy])',arg):
   base=self.direct(m[1]);index=regs[1 if m[2]=='x'else 2]
   if base is None or index is None or base<256:return None
   result=base+index;return result if result<=65535 else None
  return self.direct(arg)
 def step(self,index,state,op,arg):
  regs=list(state.regs);mem=dict(state.memory);carry=state.carry;address=None
  if arg and not arg.startswith('#')and op not in('jmp','jsr'):
   address=self.address(arg,regs,mem)
   if index not in self.addresses:self.addresses[index]=address
   elif self.addresses[index]!=address:self.addresses[index]=None
  if op in('sta','stx','sty')and re.fullmatch(r'zeropage_stack_(?:sp|fp)(?:\+1)?',arg.removeprefix('@w ')):
   source={'sta':0,'stx':1,'sty':2}[op];self.stores[index].add((address,mem.get(address),regs[source]))
  value=self.number(arg[1:])if arg.startswith('#')else mem.get(address)
  if value is not None and not 0<=value<=255:value=None
  def store(value):
   if address is None or address in(0,1)or address>=0xd000:mem.clear()
   elif value is None:mem.pop(address,None)
   else:mem[address]=value
  if op in('lda','ldx','ldy'):regs[{'lda':0,'ldx':1,'ldy':2}[op]]=value
  elif op in('sta','stx','sty'):store(regs[{'sta':0,'stx':1,'sty':2}[op]])
  elif op in('tax','tay','txa','tya'):
   src,dst={'tax':(0,1),'tay':(0,2),'txa':(1,0),'tya':(2,0)}[op];regs[dst]=regs[src]
  elif op in('inx','dex','iny','dey'):
   reg=1 if op in('inx','dex')else 2;regs[reg]=None if regs[reg]is None else(regs[reg]+(1 if op in('inx','iny')else-1))&255
  elif op in('adc','sbc'):
   if regs[0]is None or value is None or carry is None:regs[0]=None;carry=None
   else:
    total=regs[0]+(value if op=='adc'else value^255)+int(carry);regs[0]=total&255;carry=total>255
  elif op in('cmp','cpx','cpy'):
   left=regs[{'cmp':0,'cpx':1,'cpy':2}[op]];carry=None if left is None or value is None else left>=value
  elif op in('and','ora','eor'):
   left=regs[0];regs[0]=None if left is None or value is None else{'and':lambda:left&value,'ora':lambda:left|value,'eor':lambda:left^value}[op]()
  elif op in('inc','dec'):store(None if value is None else(value+(1 if op=='inc'else-1))&255)
  elif op in('asl','lsr','rol','ror'):
   accumulator=arg in('','a');old=regs[0]if accumulator else value;result=None
   if old is not None and(op in('asl','lsr')or carry is not None):
    result=((old<<1)|int(carry or False))&255 if op=='rol'else((old>>1)|(int(carry or False)<<7))if op=='ror'else(old<<1)&255 if op=='asl'else old>>1
   carry=None if old is None else bool(old&(0x80 if op in('asl','rol')else 1))
   if accumulator:regs[0]=result
   else:store(result)
  elif op in('clc','sec'):carry=op=='sec'
  elif op=='pla':regs[0]=None
  elif op=='plp':raise AssertionError('unmodeled restored decimal status')
  elif op=='tsx':regs[1]=None
  elif op in('pha','php','txs','clv','cld','cli','sei','nop','bit'):pass
  elif op=='sed':raise AssertionError('decimal mode is outside the source ABI')
  else:raise AssertionError(('unmodeled address-proof instruction',index,op,arg))
  return State(tuple(regs),carry,tuple(sorted(mem.items())))
 def function(self,name,incoming):
  key=(name,incoming)
  if key in self.cache:return self.cache[key]
  assert name not in self.active,('recursive address proof',name)
  self.call_contexts+=1;assert self.call_contexts<=4096,'address proof context budget'
  entry=self.named[name];owner=self.owners[entry]
  # Actual unsectioned RTS-only test hooks have no machine register effect.
  if owner is None:
   nxt=next(i for i in range(entry+1,len(self.lines))if self.lines[i].strip()and not self.lines[i].lstrip().startswith(';'));assert self.lines[nxt].strip()=='rts';return incoming
  self.active.add(name);states={entry:incoming};todo=collections.deque([entry]);returned=None
  def enqueue(index,state):
   assert index<len(self.lines)and self.owners[index]==owner,('address proof escaped function',name,index)
   previous=states.get(index);merged=state if previous is None else meet(previous,state)
   if previous!=merged:states[index]=merged;todo.append(index)
  while todo:
   self.steps+=1;assert self.steps<=200000,'address proof work budget'
   index=todo.popleft();state=states[index];line=self.lines[index].strip();inst=instruction(line)
   if not inst:
    assert not line or line.startswith(';')or re.fullmatch(r'\w+:',line),('unknown executable line',index,line)
    enqueue(index+1,state);continue
   op,arg=inst
   if op=='rts':returned=state if returned is None else meet(returned,state);continue
   if op=='brk':continue
   if op=='jsr':
    result=self.function(arg,state)
    if result is not None:enqueue(index+1,result)
   elif op=='jmp'or op in BRANCH:
    target=self.named[arg];decision=True if op=='jmp'else(state.carry==(op=='bcs')if op in('bcc','bcs')and state.carry is not None else None)
    if decision is not False:
     if self.owners[target]!=owner:
      assert arg=='zeropage_stack_overflow_trap'
      tail=[l.strip()for l in self.lines[target+1:]if l.strip()and not l.lstrip().startswith(';')]
      assert tail[:2]==['brk','jmp '+arg], 'noncanonical overflow path'
     else:enqueue(target,state)
    if decision is not True:enqueue(index+1,state)
   else:enqueue(index+1,self.step(index,state,op,arg))
  self.active.remove(name);self.cache[key]=returned;return returned
 def run(self):
  self.function('main',State());return self.addresses
