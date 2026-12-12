"""Exact alias edits, source contexts and independent scalar-source effects."""
import re
ALIAS=re.compile(r'^\s*; zeropage_readonly_parameter_(alias|byte_alias) caller=(\w+) owner=(\w+) binding=(\w+) label=(\w+) actual=(\w+) width=([12])(?: read_mask=(1))?$')
PARAM=re.compile(r'^\s*; zeropage_private_parameter_store caller=(\w+) owner=(\w+) binding=(\w+) label=(\w+) byte=([01]) register=([axy])$')
ELIDED=re.compile(r'^\s*; zeropage_elided_static_parameter owner=(\w+) binding=(\w+) label=(\w+) width=([12])$')
READ=set('lda ldx ldy adc sbc and ora eor cmp cpx cpy bit'.split())
def records(text):
 out={}
 for i,line in enumerate(text.splitlines()):
  if m:=ALIAS.fullmatch(line):
   kind,caller,owner,binding,label,actual,width,low=m.groups();width=int(width);assert label==owner+'_'+binding and label not in out and label!=actual and(kind=='byte_alias')==bool(low)and(not low or width==2);out[label]=dict(caller=caller,owner=owner,binding=binding,label=label,actual=actual,read_mask=1 if low or width==1 else 3,width=width,line=i)
 return out

def shape(before,after):
 old,new=before.splitlines(),after.splitlines();a,b=records(before),records(after);assert a.keys()<=b.keys()
 for label,r in a.items():assert {k:v for k,v in r.items()if k!='line'}=={k:v for k,v in b[label].items()if k!='line'}
 fresh={k:dict(v,stores=[],reads=[],allocation=[])for k,v in b.items()if k not in a};i=j=0;mapping={}
 while i<len(old)or j<len(new):
  if i<len(old)and j<len(new)and old[i].strip()==new[j].strip():mapping[i]=j;i+=1;j+=1;continue
  if j<len(new)and(m:=ALIAS.fullmatch(new[j]))and m[5]in fresh:j+=1;continue
  assert i<len(old)and j<len(new),('unexpected end',i,j)
  if(m:=ELIDED.fullmatch(new[j]))and m[3]in fresh:
   r=fresh[m[3]];assert(m[1],m[2])==(r['owner'],r['binding'])and int(m[4])==r['width']and old[i].strip()==r['label']+':'and not r['allocation'];assert old[i+1].strip()==('.word 0'if r['width']==2 else'.byte 0')and new[j+1].strip()=='; zeropage_elided_static_allocation';r['allocation']=[i,i+1];i+=2;j+=2;continue
  if(m:=PARAM.fullmatch(new[j]))and m[4]in fresh:
   r=fresh[m[4]];assert(m[1],m[2],m[3])==(r['caller'],r['owner'],r['binding']);byte=int(m[5]);assert m[6]=='ax'[byte]and old[i].strip()=='st'+m[6]+' '+r['label']+('+1'if byte else'');r['stores'].append((i,j,byte));mapping[i]=j;i+=1;j+=1;continue
  p,q=old[i].strip().split(),new[j].strip().split();assert len(p)==len(q)==2 and p[0]==q[0]and p[0]in READ,('uncertified edit',i,old[i],j,new[j]);m=re.fullmatch(r'(\w+)(\+1)?',p[1]);assert m and m[1]in fresh;r=fresh[m[1]];byte=int(bool(m[2]));assert r['read_mask']&(1<<byte)and q[1]==r['actual']+('+1'if byte else'');r['reads'].append((i,j,byte));mapping[i]=j;i+=1;j+=1
 for r in fresh.values():assert len(r['allocation'])==2 and len(r['stores'])==r['width']and[s[2]for s in r['stores']]==list(range(r['width']))and(r['width']==1 or r['stores'][1][0]==r['stores'][0][0]+1) and r['reads']
 assert len(old)-len(new)==-len(fresh) # label/word become three comments; stores retain one source event each
 return dict(fresh=fresh,all=b,mapping=mapping)

def logical(lines):
 stack=[];out=[];scopes=[];physical=None
 for line in lines:
  s=line.strip()
  if m:=re.fullmatch(r'; zeropage_section_begin owner=function:(\w+) kind=code(?: .*)?',s):assert not stack and physical is None;physical=m[1];stack=[physical]
  elif s.startswith('; zeropage_section_end ')and physical is not None:assert len(stack)==1;stack=[];physical=None
  parent=stack[-1]if stack else None
  if m:=re.fullmatch(r'; zeropage_inline_begin function=(\w+)',s):assert stack and m[1]not in stack;stack.append(m[1])
  elif m:=re.fullmatch(r'; zeropage_inline_end function=(\w+)',s):assert len(stack)>1 and stack[-1]==m[1];stack.pop();parent=stack[-1]
  if s.startswith('; zeropage_private_'):
   fields=dict(t.split('=')for t in s.split()[2:]);assert stack;want=fields['caller']if 'parameter_store'in s else fields['owner'];assert stack[-1]==want
  out.append(parent);scopes.append(physical)
 assert not stack;return out,scopes

class Purity:
 def __init__(self,raw,catalog):
  self.functions={f['name']:f for f in raw['functions']};self.cells={f:( {c['binding']:c for c in catalog['cells']if c['owner']==f})for f in self.functions};self.states={};self.enums={d['enum']['name']for d in raw['types']if'enum'in d}
 def scalar(self,t):
  if isinstance(t,str):return t in('bool','u8','i8','u16','i16','usize')
  return isinstance(t,dict)and len(t)==1 and(next(iter(t))in('bool','u8','i8','u16','i16','usize')or t.get('custom')in self.enums)
 def binding(self,f,n):return n in self.cells[f]and(self.cells[f][n]['type_kind']in('bool','u8','i8','u16','i16','usize')or self.cells[f][n]['enum_scalar'])
 def value(self,f,v):
  if not isinstance(v,dict)or len(v)!=1:return False
  k,x=next(iter(v.items()));return k in('int','bool','char','enum_literal')or k=='ident'and self.binding(f,x)
 def expr(self,f,e):
  if not isinstance(e,dict)or len(e)!=1:return False
  k,x=next(iter(e.items()))
  if k=='value':return self.value(f,x)
  if k in('add','sub','mul','bit_and','bit_or','bit_xor','shl','shr','eq','ne','lt','lte','gt','gte','bool_and','bool_or'):return self.expr(f,x['lhs'])and self.expr(f,x['rhs'])
  if k in('bit_not','not'):return self.expr(f,x)
  if k=='call':return x['target']in self.functions and len(x['args'])==len(self.functions[x['target']]['params'])and all(self.expr(f,a)for a in x['args'])and self.pure(x['target'])
  if k=='as_cast':return self.scalar(x['ty'])and self.expr(f,x['expr'])
  if k in('size_of','align_of','offset_of'):return True
  if k=='if_expr':return x['payload_name']is None and all(self.expr(f,x[n])for n in('condition','then_expr','else_expr'))
  if k=='switch_expr':return self.expr(f,x['operand'])and all(p['payload_name']is None and self.selectors(f,p['selectors'])and self.expr(f,p['value'])for p in x['prongs'])
  if k=='block_expr':return self.body(f,x['body'])
  return False
 def selectors(self,f,ss):
  for s in ss:
   if s=='else_prong':continue
   k,x=next(iter(s.items()))
   if k=='else_prong':continue
   if k=='scalar'and self.value(f,x):continue
   if k=='range'and self.value(f,x['first'])and self.value(f,x['last']):continue
   return False
  return True
 def body(self,f,body):
  for s in body:
   if s in('break_stmt','continue_stmt'):continue
   if not isinstance(s,dict)or len(s)!=1:return False
   k,x=next(iter(s.items()))
   if k in('break_stmt','continue_stmt'):okay=True
   elif k=='var_decl':okay=self.binding(f,x['name'])and self.expr(f,x['init'])
   elif k in('assign','add_assign','sub_assign','mul_assign','bit_and_assign','bit_or_assign','bit_xor_assign','shl_assign','shr_assign'):okay=self.binding(f,x['name'])and self.expr(f,x['value'])
   elif k in('return_expr','discard'):okay=self.expr(f,x)
   elif k=='call':okay=self.expr(f,{'call':x})
   elif k=='if_stmt':okay=x['payload_name']is None and self.expr(f,x['condition'])and self.body(f,x['then_body'])and self.body(f,x['else_body'])
   elif k=='while_stmt':okay=self.expr(f,x['condition'])and self.body(f,x['body'])
   elif k=='switch_stmt':okay=self.expr(f,x['operand'])and all(p['payload_name']is None and self.selectors(f,p['selectors'])and self.body(f,p['body'])for p in x['prongs'])
   elif k=='break_expr':okay=self.expr(f,x['value'])
   else:okay=False
   if not okay:return False
  return True
 def pure(self,f):
  if f not in self.functions:return False
  if f in self.states:return self.states[f]is True
  self.states[f]=None;data=self.functions[f];okay=((data['return_type']=='void'or data['return_type']=={'void':{}})or self.scalar(data['return_type']))and all(self.scalar(p['ty'])for p in data['params'])and all(self.binding(f,n)for n in self.cells[f])and self.body(f,data['body']);self.states[f]=okay;return okay
