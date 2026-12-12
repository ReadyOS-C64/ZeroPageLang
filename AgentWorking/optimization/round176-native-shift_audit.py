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
 a,b=significant(before),significant(after);old=before.splitlines();scope=scopes(old);removed=[];i=j=0
 pattern=re.compile(r'(lda|ldx|ldy) (?:@w )?([A-Za-z_][\w]*)(?:([+-])(\$[0-9a-fA-F]+|\d+))?')
 while i<len(a) and j<len(b):
  if a[i][1]==b[j][1]:i+=1;j+=1;continue
  match=pattern.fullmatch(a[i][1]);assert match and i>0,('unproved edit',a[i],b[j])
  store='st'+match[1][2:];assert a[i-1][1]==store+a[i][1][3:]
  index=a[i][0];previous=a[i-1][0];assert scope[index] is not None and scope[previous]==scope[index]
  assert not any(line.strip().startswith('; zeropage_') for line in old[previous+1:index])
  number=match[4] or '0';offset=int(number[1:],16) if number.startswith('$') else int(number)
  if match[3]=='-':offset=-offset
  removed.append(dict(line=index,store_line=previous,operand=match[2],offset=offset,register=match[1][-1],owner=scope[index]));i+=1
 assert i==len(a) and j==len(b),('unproved trailing edit',a[i:],b[j:])
 indices={r['line'] for r in removed}
 for r in removed:assert dead_flags(old,r['line']+1,scope,indices,Z|N),('live reload flags',r)
 return dict(plans=[],expansions={},new_labels=set(),removed_old_lines=indices,reloads=removed,proof=dict(packet_rewrites=0,stack_packet_rewrites=0,y_packet_rewrites=0,scratch_reload_removals=len(removed),adjacent_same_register_store=True,affected_flags_dead_on_all_paths=True,all_stores_and_other_instructions_labels_and_data_unchanged=True))
