"""Independent NMOS register/NZ def-use graph, including logical source events."""
import re
from legacy_shift_audit import scopes,KNOWN,BRANCH
A,X,Y,SP,C,Z,N,V,I,D=1,2,4,8,16,32,64,128,256,512
NZ=N|Z;FLAGS=C|NZ|V|I|D
COPY={'tax':(A,X),'tay':(A,Y),'txa':(X,A),'tya':(Y,A)}
NOTES=set('inline_begin inline_end word_low_zero value_cleanup loop_begin loop_end loop_capture scalar_call_selection pointer_read loop_range switch_result loop_pointer_read stack_literal loop_invariant pointer_reuse liveness stride_selection byte_bound'.split())
EVENT=re.compile(r'; zeropage_private_(local|parameter|arena)_store (.*)')
def source_reads(text):
 text=text.strip()
 if not text.startswith(';'):return 0
 # Match metadata lexically rather than depending on one printed space.
 text='; '+text[1:].lstrip()
 if not text.startswith('; zeropage_'):return 0
 if m:=EVENT.fullmatch(text):
  kind,body=m.groups();tokens=body.split();fields={}
  for token in tokens:
   if token.count('=')!=1:return None
   key,value=token.split('=')
   if key in fields or not value:return None
   fields[key]=value
  wanted={'owner','binding','register','byte'}|({'offset','width','fp'}if kind=='arena'else{'label'})|({'caller'}if kind=='parameter'else set())
  if fields.keys()!=wanted:return None
  for key,value in fields.items():
   if key=='register':
    if value not in ('a','x','y'):return None
   elif key in ('byte','offset','width','fp'):
    if not value.isascii()or not value.isdecimal()or int(value)>65535:return None
   elif not re.fullmatch(r'[A-Za-z_]\w*',value,flags=re.ASCII):return None
  width=int(fields.get('width','2'));byte=int(fields['byte'])
  if not 1<=width<=2 or byte>=width:return None
  return {'a':A,'x':X,'y':Y}[fields['register']]
 tag=text.split()[1].removeprefix('zeropage_')
 return 0 if tag in NOTES else None

def effects(op,arg):
 read=write=0
 if op in COPY:read,reg=COPY[op];write=reg|NZ
 elif op in ('lda','ldx','ldy'):write={'lda':A,'ldx':X,'ldy':Y}[op]|NZ
 elif op in ('sta','stx','sty'):read={'sta':A,'stx':X,'sty':Y}[op]
 elif op in ('adc','sbc'):read=A|C|D;write=A|C|NZ|V
 elif op in ('and','ora','eor'):read=A;write=A|NZ
 elif op in ('cmp','cpx','cpy'):read={'cmp':A,'cpx':X,'cpy':Y}[op];write=C|NZ
 elif op in ('inc','dec'):write=NZ
 elif op in ('asl','lsr','rol','ror'):
  read=(A if arg in('','a')else 0)|(C if op in ('rol','ror')else 0);write=C|NZ|(A if arg in('','a')else 0)
 elif op=='bit':read=A;write=NZ|V
 elif op in ('inx','dex'):read=X;write=X|NZ
 elif op in ('iny','dey'):read=Y;write=Y|NZ
 elif op=='tsx':read=SP;write=X|NZ
 elif op=='txs':read=X;write=SP
 elif op=='pha':read=A|SP;write=SP
 elif op=='php':read=FLAGS|SP;write=SP
 elif op=='pla':read=SP;write=A|NZ|SP
 elif op=='plp':read=SP;write=FLAGS|SP
 elif op in ('clc','sec'):write=C
 elif op=='clv':write=V
 elif op in BRANCH:read={'bcc':C,'bcs':C,'beq':Z,'bne':Z,'bmi':N,'bpl':N,'bvc':V,'bvs':V}[op]
 elif op in ('nop','jmp'):pass
 else:return None
 if arg and not arg.startswith('#')and op not in BRANCH|{'jmp'}:
  if arg.startswith('('):
   if re.fullmatch(r'\(\w+\),y',arg):read|=Y
   elif re.fullmatch(r'\(\w+,x\)',arg):read|=X
   else:return None
  elif ','in arg:
   m=re.fullmatch(r'(\w+(?:[+-]\d+)?|\$[0-9a-fA-F]+),([xy])',arg.removeprefix('@w '))
   if not m:return None
   numeric=m[1].startswith('$')or m[1].isdigit()
   if numeric and(op not in ('lda','sta','ldx')or(op=='ldx'and m[2]!='y')or int(m[1].removeprefix('$'),16 if m[1].startswith('$')else 10)<256):return None
   read|=X if m[2]=='x'else Y
  elif not re.fullmatch(r'(?:@w )?(?:\w+|\$[0-9a-fA-F]+)(?:[+-](?:\d+|\$[0-9a-fA-F]+))?',arg):return None
 return read,write

def dead(lines,start,removed,mask,owner_index=None):
 owners=scopes(lines);owner=owners[start]if owner_index is None else owners[owner_index];labels={};duplicates=set()
 for i,line in enumerate(lines):
  if m:=re.fullmatch(r'(\w+):',line.strip()):
   if m[1]in labels:duplicates.add(m[1])
   labels[m[1]]=i
 active=set();memo={};budget=20000
 def visit(i,mask):
  nonlocal budget
  if not mask:return True
  budget-=1
  if budget<0 or i>=len(lines)or owners[i]!=owner or owner is None:return False
  key=i,mask
  if key in active:return False
  if key in memo:return memo[key]
  active.add(key);text=lines[i].strip()
  if i in removed or not text or text.endswith(':'):result=visit(i+1,mask)
  elif text.startswith(';'):
   read=source_reads(text);result=read is not None and not read&mask and visit(i+1,mask)
  else:
   parts=text.split(None,1);op=parts[0];arg=parts[1]if len(parts)==2 else'';effect=effects(op,arg)
   if effect is None or effect[0]&mask:result=False
   elif op in BRANCH|{'jmp'}:
    target=labels.get(arg);result=target is not None and arg not in duplicates and visit(target,mask)and(op=='jmp'or visit(i+1,mask))
   else:result=visit(i+1,mask&~effect[1])
  active.remove(key);memo[key]=result;return result
 try:return visit(start,mask)
 except RecursionError:return False
