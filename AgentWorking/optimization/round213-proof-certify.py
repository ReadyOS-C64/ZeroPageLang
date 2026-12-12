"""Independent exact edit, source type/frame and post-edit demand certificate."""
import re
A,X,Y,C,NZ,V,D,SP=1,2,4,8,16,32,64,128
INST=re.compile(r'([a-z]{3})(?:\s+(.*))?')
def inst(line):
 m=INST.fullmatch(line.strip());return m.groups()if m else None
def number(s):return int(s[1:],16)if s.startswith('$')else int(s,0)
def imm(line,op):
 m=re.fullmatch(op+r' #(.+)',line)
 return number(m[1])if m else None
def fields(line):
 tokens=line.split()[2:];result=dict(t.split('=',1)for t in tokens);assert len(result)==len(tokens);return result
def scalarEffect(line):
 op,arg=inst(line)or ('','')
 if op in ('lda','ldx','ldy'):return 0,dict(lda=A,ldx=X,ldy=Y)[op]|NZ
 if op in ('sta','stx','sty'):return dict(sta=A,stx=X,sty=Y)[op],0
 if op in ('adc','sbc'):return A|C|D,A|C|NZ|V
 if op in ('and','ora','eor'):return A,A|NZ
 if op in ('cmp','cpx','cpy'):return dict(cmp=A,cpx=X,cpy=Y)[op],C|NZ
 if op in ('tax','tay','txa','tya'):return {'tax':A,'tay':A,'txa':X,'tya':Y}[op],{'tax':X,'tay':Y,'txa':A,'tya':A}[op]|NZ
 if op in ('iny','dey','inx','dex'):r=Y if op in('iny','dey')else X;return r,r|NZ
 if op in ('clc','sec'):return 0,C
 if op=='clv':return 0,V
 if op=='nop':return 0,0
 raise AssertionError(('demand outside supported straight-line envelope',line))
def effect(line):
 reads,writes=scalarEffect(line)
 operation=inst(line);arg=operation[1]or''
 # Indexed addresses consume their index even when the data operation does not.
 if arg.endswith(',x'):reads|=X
 if arg.endswith(',y'):reads|=Y
 return reads,writes

def sourceReads(line):
 if not line.startswith('; zeropage_private_'):
  if line.startswith('; zeropage_'):assert line.startswith(('; zeropage_value_cleanup ','; zeropage_word_low_zero ','; zeropage_inline_begin ','; zeropage_inline_end ')),('unknown source note',line)
  return 0
 f=fields(line)
 if 'register'in f:return {'a':A,'x':X,'y':Y,'c':C}[f['register']]
 assert 'memory'in f;return 0

def certify(texts,assembled,catalog):
 assert catalog['closed']and catalog['image_unobserved']and catalog['hardware_unobserved']and catalog['stack']is not None
 stack=catalog['stack'];start=stack['base'];end=start+stack['size'];assert 0xc000<=start<end<=0xd000
 assert all(not f['exported']or f['name']=='main'for f in catalog['functions'])
 layouts={r['name']:r for r in catalog['layouts']};old,new=[[s.strip()for s in t.splitlines()]for t in texts];mapping={};groups=[];i=j=0
 def ordinary(arg):
  if arg.startswith('#'):return number(arg[1:])<=255
  if arg.startswith('$'):return start<=number(arg)<end
  m=re.fullmatch(r'(\w+)(?:\+(\d+))?',arg);assert m
  label,offset=m[1],int(m[2]or 0);assert all(label in a['labels']for a in assembled)
  for a in assembled:
   address=a['labels'][label]+offset;assert any(s['kind']in('static_frame','scratch')and 0x200<=s['start']<=address<s['end']<=0xa000 for s in a['inventory']['sections'])
  return True
 while i<len(old)and j<len(new):
  if old[i]==new[j]:mapping[i]=j;i+=1;j+=1;continue
  first,other=i,j;kind=None;dirty=0;push=None;pop=None
  if imm(old[i],'ldx')==0 and i+9<=len(old):
   p=old[i:i+9];assert inst(p[1])[0]=='lda'and ordinary(inst(p[1])[1]);lo=imm(p[3],'adc');hi=imm(p[6],'adc');assert p[2]=='clc'and p[5]=='txa'and p[7]=='tax'and lo is not None and hi is not None and 0<=hi<=8
   spill=p[4]=='pha'and p[8]=='pla';assert spill or (p[4]=='tay'and p[8]=='tya');wanted=[p[1],'clc',f'adc #{lo}'];keep=j+3<len(new)and new[j+3]=='tay'
   if keep:wanted+=['tay']
   at=j+len(wanted);assert new[j:at]==wanted;assert new[at]==f'ldx #{hi}'
   branch=re.fullmatch(r'bcc (zeropage_stack_bias_carry_\d+)',new[at+1]);assert branch and new[at+2:at+4]==['inx',branch[1]+':'];at+=4
   restores=[]
   for instruction,mask in [('clc',C),('clv',V),('ora #0',NZ)]:
    if at<len(new)and new[at]==instruction:restores.append(instruction);at+=1
    else:dirty|=mask
   if not spill and not keep:dirty|=Y
   if spill:assert not keep;push=i+4;pop=i+8
   old_cost=19 if spill else 16;assert 10+2*(int(keep)+len(restores))<=old_cost
   kind='byte_bias';i+=9;j=at
  elif old[i]=='pha':
   at=i+1;pairs=[]
   while at+1<len(old)and len(pairs)<8:
    value=imm(old[at],'lda');store=inst(old[at+1]);assert value is not None and value<=255 and store and store[0]=='sta';target=store[1]
    assert target in('zeropage_stack_sp','zeropage_stack_sp+1','zeropage_stack_fp','zeropage_stack_fp+1')or(target.startswith('$')and start<=number(target)<end)
    pairs.append((old[at],target));at+=2
    if old[at]=='pla':break
   assert old[at]=='pla'and pairs
   op=inst(new[j])[0];assert op in('ldx','ldy');reg='x'if op=='ldx'else'y';wanted=[]
   for load,target in pairs:wanted.extend([op+' '+inst(load)[1],'st'+reg+' '+target])
   assert new[j:j+len(wanted)]==wanted;j+=len(wanted);dirty|=X if reg=='x'else Y
   if j<len(new)and new[j]=='ora #0':j+=1
   else:dirty|=NZ
   push=i;pop=at;i=at+1;kind='return_save'
  else:
   assert old[i:i+2]==['txa','iny'];op,arg=inst(old[i+2]);assert op=='sta'and arg.startswith('$')and start<=number(arg)<end
   assert new[j:j+2]==['iny','stx '+arg];i+=3;j+=2;dirty=A;kind='high_store'
  groups.append(dict(kind=kind,first=first,new_first=other,old_end=i,new_end=j,dirty=dirty,push=push,pop=pop))
 assert i==len(old)and j==len(new),('unexplained text tail',i,j,len(old),len(new))
 for group in groups:
  oi,ni=group['old_end'],group['new_end'];remaining=group['dirty']
  while remaining:
   assert oi in mapping and mapping[oi]==ni and old[oi]==new[ni],('overlapping demand envelopes',group,oi,ni)
   line=old[oi]
   if not line or line.startswith(';'):assert sourceReads(line)&remaining==0
   else:
    reads,writes=effect(line);assert reads&remaining==0,('live changed output',line,remaining);remaining&=~writes
   oi+=1;ni+=1;assert oi-group['old_end']<64
  group.update(stop=oi,new_stop=ni)
 for a,b in zip(groups,groups[1:]):assert a['stop']<=b['first']and a['new_stop']<=b['new_first']
 # All original declarations/full types and source publications remain unchanged.
 pubs=[]
 for oi,ni in mapping.items():
  line=old[oi]
  if not line.startswith('; zeropage_private_'):continue
  f=fields(line);owner=f['owner'];assert owner in layouts;slot=next(s for s in layouts[owner]['slots']if s['name']==f['binding']);assert 0<=int(f['byte'])<slot['size']
  if line.startswith('; zeropage_private_arena_store '):assert int(f['offset'])==slot['offset']and int(f['width'])==slot['size']and start<=int(f['fp'])and int(f['fp'])+int(f['offset'])+int(f['width'])<=end
  else:assert f['label']==owner+'_'+f['binding']
  if 'register'in f:assert f['register']in('a','x','y','c')
  else:assert 'memory'in f and all(f['memory']in a['labels']for a in assembled)
  pubs.append(dict(old_line=oi,new_line=ni,fields=f,declared_type=slot['declared_type'],width=slot['size']))
 spans=[];ss=[[s for s in a['inventory']['sections']if s['kind']!='code']for a in assembled];assert len(ss[0])==len(ss[1])
 for a,b in zip(*ss):
  assert(a['owner'],a['kind'],a['size'],a['labels'])==(b['owner'],b['kind'],b['size'],b['labels'])
  if a['size']:spans.append([a['start'],b['start'],a['size']])
 return dict(groups=groups,mapping=mapping,publications=pubs,spans=spans,source_declarations_and_complete_types_unchanged=True,all_frame_allocations_and_layouts_unchanged=True,all_other_text_exact=True,private_stack_region=[start,end],stack=stack)
