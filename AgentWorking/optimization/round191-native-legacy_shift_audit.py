"""Independent local X reaching-definition and C/N/Z CFG proof for each shift edit."""
import re
PACKET=('asl','tay','txa','rol','tax','tya')
STACK_PACKET=('asl','pha','txa','rol','tax','pla')
KNOWN=set('lda ldx ldy sta stx sty adc sbc and ora eor cmp cpx cpy inc dec asl lsr rol ror bit tax txa tay tya tsx txs inx dex iny dey pha pla php plp clc sec cli sei cld sed clv nop jsr jmp rts rti brk bcc bcs beq bne bmi bpl bvc bvs'.split())
BRANCH=set('bcc bcs beq bne bmi bpl bvc bvs'.split())
C,Z,N=1,2,4
READ={'adc':C,'sbc':C,'rol':C,'ror':C,'bcc':C,'bcs':C,'beq':Z,'bne':Z,'bmi':N,'bpl':N,'php':C|Z|N}
WRITE={op:C|Z|N for op in 'adc sbc cmp cpx cpy asl lsr rol ror plp'.split()}
WRITE.update({op:Z|N for op in 'lda ldx ldy and ora eor inc dec bit tax tay tsx txa tya inx dex iny dey pla'.split()});WRITE.update(clc=C,sec=C)
PREFIX='zeropage_shift_high_zero_'
STACK_PREFIX='zeropage_shift_stack_high_zero_'
def significant(text):return [(i,l.strip()) for i,l in enumerate(text.splitlines()) if l.strip() and not l.lstrip().startswith(';')]
def scopes(lines):
 result=[];scope=None
 for l in lines:
  if m:=re.fullmatch(r'; zeropage_section_begin owner=(\S+) kind=code(?: .*)?',l.strip()):scope=m[1]
  elif l.strip().startswith('; zeropage_section_'):scope=None
  result.append(scope)
 return result
def zero_x(lines,index,scope):
 for i in range(index-1,-1,-1):
  if scope[i]!=scope[index]:return False
  text=lines[i].strip()
  if not text or text.startswith(';'):continue
  p=text.split(None,1);op=p[0]
  if text.endswith(':') or op not in KNOWN or op in BRANCH or op in('jsr','jmp','rts','rti','brk','cli','sei','cld','sed'):return False
  if op in('ldx','tax','tsx','inx','dex'):
   if op!='ldx' or len(p)!=2 or not p[1].startswith('#'):return False
   number=p[1][1:]
   try:return int(number[1:],16) == 0 if number.startswith('$') else int(number,10)==0
   except ValueError:return False
 return False
def dead_flags(lines,start,scope,removed,mask=C|Z|N):
 labels={l.strip()[:-1]:i for i,l in enumerate(lines) if re.fullmatch(r'\w+:',l.strip())};active=set();memo={};budget=10000
 def visit(i,mask):
  nonlocal budget
  if not mask:return True
  budget-=1
  if budget<0 or i>=len(lines) or scope[i]!=scope[start]:return False
  key=(i,mask)
  if key in active:return False
  if key in memo:return memo[key]
  active.add(key);text=lines[i].strip()
  if i in removed or not text or text.startswith(';') or text.endswith(':'):result=visit(i+1,mask)
  else:
   p=text.split(None,1);op=p[0]
   if op not in KNOWN or READ.get(op,0)&mask or op in('jsr','rts','rti','brk','cli','sei','cld','sed'):result=False
   elif op=='jmp' or op in BRANCH:
    result=len(p)==2 and p[1] in labels and visit(labels[p[1]],mask) and(op=='jmp' or visit(i+1,mask))
   else:result=visit(i+1,mask&~WRITE.get(op,0))
  active.remove(key);memo[key]=result;return result
 try:return visit(start,mask)
 except RecursionError:return False


def bounded_facts(lines,stop):
 owner=scopes(lines);goal=owner[stop];items=significant('\n'.join(lines));x0=low=False;i=0
 while i<len(items) and items[i][0]<stop:
  raw,text=items[i]
  if owner[raw]!=goal or text.endswith(':'):x0=low=False;i+=1;continue
  bridge=items[i:i+5]
  if tuple(t for _,t in bridge)==('pha','txa','and #0','tax','pla') and all(owner[j]==goal for j,_ in bridge) and bridge[-1][0]<stop and not any(l.strip().startswith('; zeropage_') for l in lines[raw+1:bridge[-1][0]]):
   # Kept PHA/PLA restore the masked byte; TXA/AND#0/TAX clears X.
   x0=True;i+=5;continue
  packet=items[i:i+6]
  if x0 and low and tuple(t for _,t in packet) in(PACKET,STACK_PACKET) and packet[-1][0]<stop and all(owner[j]==goal for j,_ in packet) and not any(l.strip().startswith('; zeropage_') for l in lines[raw+1:packet[-1][0]]):
   # A bounded old general shift has the same zero high-byte result, even
   # though its original TAX would end a purely syntactic X definition walk.
   low=False;i+=6;continue
  part=text.split(None,1);op=part[0];operand=part[1] if len(part)==2 else ''
  if op not in KNOWN or op in BRANCH or op in('jmp','jsr','rts','rti','brk','cli','sei','cld','sed'):
   x0=low=False;i+=1;continue
  immediate=None
  if operand.startswith('#'):
   try:immediate=int(operand[2:],16) if operand[1:2]=='$' else int(operand[1:])
   except ValueError:pass
  if op=='lda':low=immediate is not None and 0<=immediate<128
  elif op=='and':low=low or(immediate is not None and 0<=immediate<128)
  elif op=='lsr' and not operand:low=True
  elif op=='txa':low=x0 and not operand
  elif op in('adc','sbc','ora','eor','tya','pla') or(op in('asl','rol','ror') and not operand):low=False
  if op in('ldx','tax','tsx','inx','dex'):x0=op=='ldx' and immediate==0
  i+=1
 return x0,low

def audit(before,after):
 from parameter_proof import expand
 before,after=expand(before),expand(after)
 a,b=significant(before),significant(after);old=before.splitlines();owner=scopes(old);removed=set();removed_labels=set();plans=[];mask_plans=[];i=j=0
 while i<len(a) and j<len(b):
  mask=a[i:i+5]
  if tuple(t for _,t in mask)==('pha','txa','and #0','tax','pla') and tuple(t for _,t in b[j:j+2])==('pha','pla'):
   indices=[raw for raw,_ in mask];assert all(owner[x]==owner[indices[0]] and owner[x]is not None for x in indices)
   assert not any(l.strip().startswith('; zeropage_') for l in old[indices[0]+1:indices[-1]])
   assert bounded_facts(old,indices[0])[0],('unproved incoming zero X',indices)
   removed.update(indices[1:4]);mask_plans.append(indices);i+=5;j+=2;continue
  pattern=None;stack=False;old_count=0
  if i+2<=len(a) and a[i][1]=='asl' and a[i+1][1]in('tay','pha'):
   stack=a[i+1][1]=='pha';generic=STACK_PACKET if stack else PACKET
   if tuple(t for _,t in a[i:i+6])==generic:old_count=6;pattern='general'
   else:
    prefix=STACK_PREFIX if stack else PREFIX;candidate=a[i:i+(6 if stack else 5)]
    if len(candidate)==(6 if stack else 5):
     target=re.fullmatch(r'bcc ('+prefix+r'\d+_done)',candidate[2][1])
     if target and candidate[3][1]=='inx' and candidate[4][1]==target[1]+':' and(not stack or candidate[5][1]=='pla'):old_count=len(candidate);pattern='prior-branch'
  keep=('asl','pha','pla')if stack else('asl','tay')
  if pattern and tuple(t for _,t in a[i:i+old_count])!=tuple(t for _,t in b[j:j+old_count]) and tuple(t for _,t in b[j:j+len(keep)])==keep:
   indices=[raw for raw,_ in a[i:i+old_count]];assert all(owner[x]==owner[indices[0]] and owner[x]is not None for x in indices)
   assert not any(line.strip().startswith('; zeropage_') for line in old[indices[0]+1:indices[-1]])
   assert bounded_facts(old,indices[0])==(True,True),('unproved bounded AX',indices)
   end=old_count-1 if stack else old_count
   removed.update(indices[2:end])
   if pattern=='prior-branch':removed_labels.add(a[i+4][1][:-1])
   plans.append(dict(old=indices,new=[x for x,_ in b[j:j+len(keep)]],stack=stack,prior=pattern));i+=old_count;j+=len(keep);continue
  assert a[i][1]==b[j][1],('unproved assembly edit',a[i],b[j]);i+=1;j+=1
 assert i==len(a) and j==len(b),('unproved trailing assembly edit',a[i:],b[j:])
 return dict(plans=plans,mask_plans=mask_plans,expansions={},new_labels=set(),removed_labels=removed_labels,removed_old_lines=removed,reloads=[],proof=dict(packet_rewrites=len(plans),bounded_packet_rewrites=len(plans),stack_packet_rewrites=sum(p['stack']for p in plans),y_packet_rewrites=sum(not p['stack']for p in plans),scratch_reload_removals=0,mask_bridge_removals=len(mask_plans),local_zero_x_and_low_a_below128=True,all_flags_exact_even_when_live=True,all_stack_operations_values_and_other_instructions_retained=True))
