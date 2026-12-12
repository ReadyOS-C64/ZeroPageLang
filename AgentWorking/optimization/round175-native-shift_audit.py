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

def audit(before,after):
 a,b=significant(before),significant(after);old=before.splitlines();owner=scopes(old);plans=[];expansions={};new_labels=set();i=j=0
 while i<len(a) and j<len(b):
  packet=tuple(l for _,l in a[i:i+6]);stack=packet==STACK_PACKET
  if packet in(PACKET,STACK_PACKET):
   count=6 if stack else 5;target_prefix=STACK_PREFIX if stack else PREFIX;raw=[l for _,l in b[j:j+count]]
   if len(raw)==count:
    branch=re.fullmatch(r'bcc ('+target_prefix+r'\d+_done)',raw[2])
    if raw[:2]==['asl','pha' if stack else 'tay'] and branch and raw[3]=='inx' and raw[4]==branch[1]+':' and(not stack or raw[5]=='pla'):
     label=branch[1];assert label not in before and label not in new_labels;new_labels.add(label)
     indices=[index for index,_ in a[i:i+6]];assert owner[indices[0]] is not None and all(owner[x]==owner[indices[0]] for x in indices)
     assert zero_x(old,indices[0],owner)
     for x,y in zip(indices,indices[1:]):assert not any(l.strip().startswith('; zeropage_') for l in old[x+1:y])
     plans.append(dict(old=indices,new=[index for index,_ in b[j:j+count]],label=label,stack=stack))
     expansions[b[j+2][0]]=['txa'];expansions[b[j+3][0]]=['rol'];expansions[b[j+4][0]]=['tax'] if stack else ['tax','tya'];i+=6;j+=count;continue
  assert a[i][1]==b[j][1],('unproved assembly difference',a[i],b[j]);i+=1;j+=1
 assert i==len(a) and j==len(b),('unproved trailing assembly',a[i:],b[j:])
 removed={index for p in plans for index in p['old'][2:5 if p['stack'] else 6]}
 for p in plans:assert dead_flags(old,p['old'][-1]+1,owner,removed,C if p['stack'] else C|Z|N),('live shift flags',p)
 for prefix,stack in((PREFIX,False),(STACK_PREFIX,True)):
  expected=sum(p['stack']==stack for p in plans)
  assert sum(l.startswith('bcc '+prefix) for _,l in b)-sum(l.startswith('bcc '+prefix) for _,l in a)==expected
  assert sum(l.startswith(prefix) and l.endswith(':') for _,l in b)-sum(l.startswith(prefix) and l.endswith(':') for _,l in a)==expected
 return dict(plans=plans,expansions=expansions,new_labels=new_labels,proof=dict(packet_rewrites=len(plans),stack_packet_rewrites=sum(p['stack'] for p in plans),y_packet_rewrites=sum(not p['stack'] for p in plans),zero_x_reaching_definition=True,affected_flags_dead_on_all_paths=True,stack_push_pop_and_nz_restoration_retained=True,all_other_instructions_labels_and_data_unchanged=True))
