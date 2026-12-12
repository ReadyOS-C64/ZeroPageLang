"""Independent exact operand-permutation certificate. No production pass imports."""
import re,sys
from pathlib import Path
sys.path.insert(0,'build/opt-after/round198/native')
from source_liveness import source_reads,effects,A,X,Y,SP
from legacy_shift_audit import KNOWN,BRANCH
OPS={'adc','and','ora','eor'}
DIRECT=re.compile(r'(\w+)(?:\+(\d+))?$')
def inst(line):
 t=line.strip().split(None,1)
 return (t[0],t[1]if len(t)>1 else'')if t and t[0]in KNOWN else None
def number(arg):
 try:return int(arg[1:],16)if arg.startswith('$')else int(arg,10)
 except ValueError:return None
def parse_operand(arg,labs,sections,width=1):
 if arg.startswith('#'):
  n=number(arg[1:]);assert n is not None and 0<=n<=255;return dict(literal=n)
 m=DIRECT.fullmatch(arg);assert m and m[1]in labs;offset=int(m[2]or 0);address=labs[m[1]]+offset
 matches=[s for s in sections if s['kind']=='static_frame'and s['start']is not None and s['start']<=address and address+width<=s['end']and 0x200<=s['start']<s['end']<=0xa000];assert len(matches)==1
 return dict(address=address,name=m[1],byte=offset)
def shape(before,after):
 old,new=before.splitlines(),after.splitlines();i=j=0;mapping={};groups=[]
 def following(k):
  k+=1
  while k<len(old)and not inst(old[k]):
   text=old[k].strip();assert not text or text.startswith(';')and source_reads(text)==0 and not text.startswith('; zeropage_inline_'),('observer in group',k,text)
   k+=1
  assert k<len(old);return k
 while i<len(old)or j<len(new):
  if i<len(old)and j<len(new)and old[i].strip()==new[j].strip():mapping[i]=j;i+=1;j+=1;continue
  start=i;first=inst(old[i]);assert first and first[0]in('lda','ldx'),('uncertified edit',i,j,old[i:i+3],new[j:j+3]);high=first[0]=='ldx';loads=[i]
  if high:
   hm=DIRECT.fullmatch(first[1]);assert hm and hm[2]=='1';i=following(i);assert inst(old[i])==('lda',hm[1]);loads.append(i)
  left=inst(old[i])[1];assert DIRECT.fullmatch(left)and '+'not in left
  i=following(i)
  if inst(old[i])in(('clc',''),('sec','')):i=following(i)
  op,right=inst(old[i]);assert op in OPS;low=i;rhs=[right];operations=[i]
  if high:
   for want in[('tay',''),('txa','')]:i=following(i);assert inst(old[i])==want
   i=following(i);hi=inst(old[i]);assert hi and hi[0]==op
   if right.startswith('#'):assert hi[1].startswith('#')
   else:assert hi[1]==right+'+1'
   operations.append(i);rhs.append(hi[1])
   for want in[('tax',''),('tya','')]:i=following(i);assert inst(old[i])==want
  end=i+1;new_start=j
  for oi in range(start,end):
   if oi in loads:continue
   want=old[oi].strip()
   if oi in operations:want=op+' '+left+('+1'if oi==operations[-1]and high else'')
   assert j<len(new)and new[j].strip()==want,('bad replacement',oi,j,want,new[j]if j<len(new)else'EOF');mapping[oi]=j;j+=1
  groups.append(dict(old_start=start,old_end=end,new_start=new_start,new_end=j,loads=loads,operations=operations,op=op,left=left,right=rhs,width=2 if high else 1));i=end
 assert groups and len(mapping)+sum(len(g['loads'])for g in groups)==len(old)
 return dict(groups=groups,mapping=mapping)
def certify(texts,assembled):
 result=shape(*texts);old=texts[0].splitlines();labs=assembled[0]['labels'];sections=assembled[0]['inventory']['sections'];regs=[None]*3;memory={};serial=0;wanted={g['old_start']:g for g in result['groups']}
 def clear():regs[:]=[None]*3;memory.clear()
 def fresh():
  nonlocal serial
  serial+=1;return ('id',serial)
 def owned(arg):
  try:r=parse_operand(arg,labs,sections);return r.get('address')
  except AssertionError:return None
 def value(arg):
  if arg.startswith('#'):
   n=number(arg[1:]);return ('const',n)if n is not None and 0<=n<=255 else None
  address=owned(arg)
  if address is None:return None
  if address not in memory:memory[address]=fresh()
  return memory[address]
 for i,line in enumerate(old):
  text=line.strip()
  if i in wanted:
   g=wanted[i];g['left_bytes']=[parse_operand(g['left']+('+1'if b else''),labs,sections)for b in range(g['width'])];g['right_bytes']=[parse_operand(arg,labs,sections)for arg in g['right']]
   for k,arg in enumerate(g['right']):assert regs[k]is not None and regs[k]==value(arg),('unknown incoming operand',i,k,arg,regs[k],value(arg))
   for b in range(g['width']):g['left_bytes'][b]['after_address']=parse_operand(g['left']+('+1'if b else''),assembled[1]['labels'],assembled[1]['inventory']['sections'])['address']
   g['source_observers_retained']=True;g['exact_incoming_AX_identity']=True
  if text.endswith(':'):clear();continue
  if text.startswith(';'):
   if source_reads(text)is None:clear()
   continue
  item=inst(line)
  if not item:continue
  op,arg=item;effect=effects(op,arg)
  if effect is None or effect[0]&SP or effect[1]&SP or op in BRANCH|{'jmp','jsr','rts','rti','brk','cli','sei','sed','cld'}:clear();continue
  if op in('lda','ldx','ldy'):
   v=value(arg)
   if v is None:clear()
   regs[{'lda':0,'ldx':1,'ldy':2}[op]]=v;continue
  if op in('sta','stx','sty'):
   address=owned(arg)
   if address is None:clear()
   else:
    k={'sta':0,'stx':1,'sty':2}[op]
    if regs[k]is None:regs[k]=fresh()
    memory[address]=regs[k]
   continue
  if op in('tax','tay','txa','tya'):
   src,dst={'tax':(0,1),'tay':(0,2),'txa':(1,0),'tya':(2,0)}[op];regs[dst]=regs[src];continue
  if arg and not arg.startswith('#'):
   address=owned(arg)
   if address is None:clear()
   elif op in('inc','dec','asl','lsr','rol','ror'):memory.pop(address,None)
  for k,mask in enumerate((A,X,Y)):
   if effect[1]&mask:regs[k]=None
 for a,b in zip(assembled[0]['inventory']['sections'],assembled[1]['inventory']['sections'],strict=True):
  if a['kind']=='code':continue
  assert (a['owner'],a['kind'],a['size'],a['labels'])==(b['owner'],b['kind'],b['size'],b['labels'])
 return result
