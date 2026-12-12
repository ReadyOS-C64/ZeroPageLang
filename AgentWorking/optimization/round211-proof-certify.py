"""Independent whole-emission edit, original AST/type and real-address certificate."""
import re,sys
sys.path.insert(0,'build/opt-after/round204/proof');from unread_shape import logical

def fields(s):
 parts=s.strip().split();d=dict(x.split('=',1)for x in parts[2:]);assert len(d)==len(parts)-2;return d

def certify(texts,asm,inventory):
 old,new=[[s.strip()for s in text.splitlines()]for text in texts];assert len(old)==len(new)
 assert inventory['closed']and inventory['image_unobserved']and inventory['hardware_unobserved']and inventory['stack']is None
 fs={f['name']:f for f in inventory['functions']};ls={f['name']:f for f in inventory['layouts']};assert all(f['policy']=='static'for f in ls.values());owners=logical(old)[0];newowners=logical(new)[0];assert owners==newowners
 def slot(owner,binding):return next(s for s in ls[owner]['slots']if s['name']==binding)
 def scalar(t):return len(t)==1 and next(iter(t))in('bool','u8','i8','u16','i16','usize')
 pure_cache={}
 def pure(name,active=()):
  if name in active:return False
  if name in pure_cache:return pure_cache[name]
  f=fs[name];names={s['name']for s in ls[name]['slots']if s['kind']in('local','param')and scalar(s['declared_type'])}
  if not scalar(f['return_type'])or any(not scalar(p['ty'])for p in f['params']):return False
  def expr(e):
   if len(e)!=1:return False
   tag,v=next(iter(e.items()))
   if tag=='value':return len(v)==1 and (next(iter(v))in('int','bool','char')or ('ident'in v and v['ident']in names))
   if tag in('add','sub','mul','bit_and','bit_or','bit_xor','shl','shr','lt','lte','gt','gte','eq','ne','bool_and','bool_or'):return expr(v['lhs'])and expr(v['rhs'])
   if tag in('not','bit_not'):return expr(v)
   if tag=='as_cast':return scalar(v['ty'])and expr(v['expr'])
   if tag=='call':return v['target']in fs and all(expr(a)for a in v['args'])and pure(v['target'],active+(name,))
   return False
  def body(ss):
   for s in ss:
    if len(s)!=1:return False
    tag,v=next(iter(s.items()))
    if tag=='var_decl':
     if v['name']not in names or (v['ty']is not None and not scalar(v['ty']))or not expr(v['init']):return False
    elif tag in('assign','add_assign','sub_assign','mul_assign','bit_and_assign','bit_or_assign','bit_xor_assign','shl_assign','shr_assign'):
     if v['name']not in names or not expr(v['value']):return False
    elif tag in('return_expr','discard'):
     if not expr(v):return False
    elif tag=='while_stmt':
     if not expr(v['condition'])or not body(v['body']):return False
    else:return False
   return True
  pure_cache[name]=body(f['body']);return pure_cache[name]
 def private(owner):assert not fs[owner]['exported']and ls[owner]['root_reason']is None and pure(owner)
 def typed(label):
  matches=[(f['name'],s)for f in ls.values()for s in f['slots']if label==f['name']+'_'+s['name']];assert len(matches)==1;owner,s=matches[0];assert s['kind']in('local','param');return owner,s
 def allocation(label,width,ph):
  a=asm[ph];addr=a['labels'][label];secs=[s for s in a['inventory']['sections']if s['kind']=='static_frame'and label in s['labels']and s['start']<=addr and addr+width<=s['end']];assert len(secs)==1;sec=secs[0];assert 0x200<=sec['start']<sec['end']<=0xa000;assert not[n for n in sec['labels']if n!=label and addr<=a['labels'][n]<addr+width];assert min([a['labels'][n]for n in sec['labels']if a['labels'][n]>addr]+[sec['end']])==addr+width;return addr
 edits=set();deleted={};stores=[];groups=[];ram=[]
 # Reclaimed allocations must correspond to the original explicitly typed local.
 for i,(a,b)in enumerate(zip(old,new)):
  if not a.endswith(':')or not b.startswith('; zeropage_elided_static_local '):continue
  p=fields(b);assert set(p)=={'owner','binding','label','width'};label=a[:-1];assert p['label']==label==p['owner']+'_'+p['binding']and p['width']=='2';owner=p['owner'];private(owner);s=slot(owner,p['binding']);assert s['kind']=='local'and s['size']==2 and s['declared_type']=={'u16':{}};v=next(t['var_decl']for t in fs[owner]['body']if 'var_decl'in t and t['var_decl']['name']==p['binding']);assert v['ty']==s['declared_type'];assert old[i+1]=='.word 0'and new[i+1]=='; zeropage_elided_static_allocation';assert label not in asm[1]['labels'];allocation(label,2,0);deleted[label]=dict(owner=owner,binding=p['binding'],width=2,declared_type=s['declared_type'],mutable=v['mutable'],declaration_line=i,address=asm[0]['labels'][label]);edits.update((i,i+1))
 for i,(a,b)in enumerate(zip(old,new)):
  m=re.fullmatch(r'(sta|stx) (\w+)(\+1)?',a)
  if not m or m[2]not in deleted:continue
  p=fields(b);d=deleted[m[2]];byte=int(bool(m[3]));assert m[1]==('stx'if byte else'sta');assert b.startswith('; zeropage_private_local_store ')and p==dict(owner=d['owner'],binding=d['binding'],label=m[2],byte=str(byte),register='x'if byte else'a');assert owners[i]==d['owner'];assert (old[i-1]if byte else old[i+1])==('sta '+m[2]if byte else'stx '+m[2]+'+1');stores.append(dict(line=i,label=m[2],byte=byte,address=d['address']+byte));edits.add(i)
 for label,d in deleted.items():
  assert sum(r['label']==label and r['byte']==0 for r in stores)==sum(r['label']==label and r['byte']==1 for r in stores)>0
  for i,line in enumerate(old):
   if not re.search(r'(?<!\w)'+re.escape(label)+r'(?!\w)',line):continue
   if i==d['declaration_line']or i in {r['line']for r in stores if r['label']==label}:continue
   # Exactly the A group may consume a removed scalar's high byte.
   assert re.fullmatch(r'(adc|and|ora|eor) '+label+r'\+1',line)and new[i]!=line
  for line in new:assert not(re.search(r'(?<!\w)'+re.escape(label)+r'(?!\w)',line)and line and not line.startswith(';'))
 # Cross-X permutations: independently identify exact storage bytes and reads.
 for i,(a,b)in enumerate(zip(old,new)):
  if b!='txa'or not a.startswith('lda ')or a==b:continue
  m=re.fullmatch(r'lda (\w+)\+1',a);assert m;left=m[1];j=i+1
  if old[j]in('clc','sec'):assert new[j]==old[j];j+=1
  op,right=re.fullmatch(r'(adc|and|ora|eor) (\w+)\+1',old[j]).groups();assert new[j]==op+' '+left+'+1';assert all(old[k]==new[k]for k in range(i+1,j));assert owners[i]==owners[j]
  for label in(left,right):owner,s=typed(label);assert s['size']==2 and s['declared_type']=={'u16':{}};allocation(label,2,0)
  allocation(left,2,1)
  # The real high byte must have been written from X and not changed since.
  previous=None
  for k in range(i-1,-1,-1):
   if not old[k]or old[k].startswith(';'):continue
   if old[k]=='stx '+right+'+1':previous=k;break
   assert old[k]in('clc','tya','tay')or re.fullmatch(r'(?:sta|adc) \w+',old[k]),(i,k,old[k])
  assert previous is not None
  groups.append(dict(kind='x',first=i,last=j,left=left,right=right,addresses=[asm[0]['labels'][left]+1,asm[0]['labels'][right]+1,asm[1]['labels'][left]+1]));edits.update((i,j))
 # Carry fusion: original complete u16 input is observed in YA / Y + carry.
 for i,(a,b)in enumerate(zip(old,new)):
  if not b.endswith('byte=1 register=c')or a==b:continue
  p=fields(b);assert a==b[:-1]+'a';owner=p['owner'];private(owner);assert pure(p['caller']);f=fs[owner];assert f['params'][-1]=={'name':p['binding'],'ty':{'u16':{}}};s=slot(owner,p['binding']);assert s['kind']=='param'and s['size']==2 and s['declared_type']=={'u16':{}};assert p['label']==owner+'_'+p['binding'];assert old[i-1]==new[i-1]and old[i-1].endswith('byte=0 register=y');assert old[i+1]==f'; zeropage_inline_begin function={owner}'and sum(s==old[i+1]for s in old)==1
  start=i-9;xzero=old[start-1]=='ldx #0';start-=int(xzero);assert old[i-8]=='clc'and old[i-6]=='tay';assert re.fullmatch(r'lda \w+',old[i-9]);assert re.fullmatch(r'adc (?:#\d+|\w+)',old[i-7]);assert old[i-5]==('txa'if xzero else'lda #0')and old[i-4]=='adc #0';assert all(old[k]=='; zeropage_value_cleanup inline_word_transfer'for k in(i-3,i-2))
  j=i+4
  while old[j]=='; zeropage_value_cleanup inline_word_transfer':j+=1
  k=int(re.fullmatch(r'adc #(\d+)',old[j])[1]);assert old[i+2]==f'; zeropage_word_low_zero immediate={k*256} op=add'and old[i+3]=='clc'and old[j+1:j+3]==['tax','tya'];assert new[i-5]==f'lda #{k}'and new[i-4]==new[i+3]=='; zeropage_value_cleanup widening_carry'and new[j]=='adc #0'
  changed={i-5,i-4,i,i+3,j}
  if xzero:assert new[start]=='; zeropage_value_cleanup widening_carry';changed.add(start)
  for at in range(start,j+3):assert old[at]==new[at]or at in changed
  for at in(i-9,i-7):
   m=re.fullmatch(r'(lda|adc) (\w+)',old[at])
   if m:actual=m[2];o,s=typed(actual);assert o==p['caller']and s['declared_type']in({'u8':{}},{'u16':{}});allocation(actual,s['size'],0);allocation(actual,s['size'],1)
  groups.append(dict(kind='carry',first=start,last=j+2,logical_begin=i+1,owner=owner,caller=p['caller'],binding=p['binding'],width=2,declared_type='u16',constant=k));edits.update(changed)
 assert all(a==b for i,(a,b)in enumerate(zip(old,new))if i not in edits)
 # Every source publication resolves back to its complete original frame type.
 for ph,lines in enumerate((old,new)):
  for i,line in enumerate(lines):
   if not line.startswith(('; zeropage_private_parameter_store ','; zeropage_private_local_store ')):continue
   p=fields(line);o,s=typed(p['label']);assert(o,s['name'])==(p['owner'],p['binding']);assert 0<=int(p['byte'])<s['size']<=2;assert owners[i]==p.get('caller',o)
   if 'memory'in p:
    assert ph==0 or old[i]==line;actual=p['memory'];ao,ac=typed(actual);assert ao==p['caller']and ac['declared_type']==s['declared_type']and ac['size']==s['size'];addr=allocation(actual,ac['size'],ph)+int(p['byte'])
    if ph==0:ram.append(dict(line=i,byte=int(p['byte']),addresses=[addr,allocation(actual,ac['size'],1)+int(p['byte'])]))
   else:assert p['register']in('a','x','y')or(s['kind']=='param'and s['size']==2 and p['byte']=='1'and p['register']=='c')
 spans=[]
 for a,b in zip(asm[0]['inventory']['sections'],asm[1]['inventory']['sections'],strict=True):
  assert (a['owner'],a['kind'])==(b['owner'],b['kind'])
  if a['kind']=='code':assert a['labels']==b['labels'];continue
  assert [n for n in a['labels']if n not in deleted]==b['labels']
  if not a['labels']:
   assert a['size']==b['size']
   if a['size']:spans.append([a['start'],b['start'],a['size']])
  for label in a['labels']:
   start=asm[0]['labels'][label];end=min([asm[0]['labels'][n]for n in a['labels']if asm[0]['labels'][n]>start]+[a['end']]);width=end-start
   if label in deleted:assert width==2;continue
   other=asm[1]['labels'][label];end2=min([asm[1]['labels'][n]for n in b['labels']if asm[1]['labels'][n]>other]+[b['end']]);assert end2-other==width;spans.append([start,other,width])
 return dict(groups=groups,stores=stores,deleted=deleted,spans=spans,ram_sources=ram,edited_lines=sorted(edits),original_source_types_and_mutability=True,whole_text_except_exact_certified_edits=True)
