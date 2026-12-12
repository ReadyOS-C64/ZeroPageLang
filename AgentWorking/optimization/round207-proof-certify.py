"""Independent exact pointer-store/allocation edits and original declaration/literal witnesses."""
import re,sys
from pathlib import Path
sys.path.insert(0,'build/opt-after/round198/native');from source_liveness import effects,A,X,Y
sys.path.insert(0,'build/opt-after/round204/proof');from unread_shape import logical
ELIDED=re.compile(r'; zeropage_elided_static_local owner=(\w+) binding=(\w+) label=(\w+) width=(\d+)$')
PUB=re.compile(r'; zeropage_private_local_store owner=(\w+) binding=(\w+) label=(\w+) byte=([01]) register=([axy])$')
def instruction(line):
 text=line.strip().split(None,1)
 return (text[0],text[1]if len(text)>1 else'')if text and re.fullmatch('[a-z]{3}',text[0])else None
def literal(text):
 try:return int(text[1:],16)if text.startswith('$')else int(text,10)
 except ValueError:return None
def certify(texts,assembled,inventory):
 old,new=[s.splitlines()for s in texts];assert len(old)==len(new);fresh={};layouts={f['name']:f for f in inventory['layouts']};functions={f['name']:f for f in inventory['functions']};assert inventory['closed']and inventory['image_unobserved']and inventory['hardware_unobserved'];assert all(not f['exported']or f['name']=='main'for f in functions.values());assert all('; inline asm'not in s for s in texts)
 for i,(a,b)in enumerate(zip(old,new,strict=True)):
  if a.strip()==b.strip():continue
  if m:=ELIDED.fullmatch(b.strip()):
   owner,binding,label,width=m.groups();width=int(width);assert width==2 and label==owner+'_'+binding and label not in fresh and a.strip()==label+':'and old[i+1].strip()=='.word 0'and new[i+1].strip()=='; zeropage_elided_static_allocation';f=functions[owner];layout=layouts[owner];assert not f['exported']or owner=='main';assert layout['policy']=='static';slots=[s for s in layout['slots']if s['name']==binding];assert len(slots)==1;slot=slots[0];decls=[s['var_decl']for s in f['body']if'var_decl'in s and s['var_decl']['name']==binding];assert len(decls)==1;decl=decls[0];assert slot['kind']=='local'and slot['size']==2 and not decl['mutable']and decl['ty']==slot['declared_type']and set(decl['ty'])=={'pointer'};pointer=decl['ty']['pointer'];assert set(pointer)=={'child','is_volatile','is_many'}and isinstance(pointer['is_volatile'],bool)and isinstance(pointer['is_many'],bool);init=decl['init'];assert set(init)=={'ptr_from_int'}and set(init['ptr_from_int'])=={'value'}and set(init['ptr_from_int']['value'])=={'int'};address=init['ptr_from_int']['value']['int'];assert isinstance(address,int)and 0<=address<=65535;fresh[label]=dict(owner=owner,binding=binding,label=label,width=width,declared_type=decl['ty'],literal=address,allocation=[i,i+1],stores=[])
 assert fresh
 for i,(a,b)in enumerate(zip(old,new,strict=True)):
  if a.strip()==b.strip()or any(i in r['allocation']for r in fresh.values()):continue
  m=PUB.fullmatch(b.strip());assert m and m[3]in fresh,('uncertified edit',i,a,b);owner,binding,label,byte,register=m.groups();byte=int(byte);r=fresh[label];assert(owner,binding)==(r['owner'],r['binding'])and register=='ax'[byte]and a.strip()=='st'+register+' '+label+('+1'if byte else'');r['stores'].append((i,byte,register))
 owners=logical(old)[0];labs=[a['labels']for a in assembled];sections=[a['inventory']['sections']for a in assembled];allowed={}
 for label,r in fresh.items():
  assert len(r['stores'])==2 and r['stores'][1][0]==r['stores'][0][0]+1 and [s[1]for s in r['stores']]==[0,1];assert owners[r['stores'][0][0]]==owners[r['stores'][1][0]]==r['owner'];assert label in labs[0]and label not in labs[1];address=labs[0][label];frames=[s for s in sections[0]if s['kind']=='static_frame'and s['owner']=='function:'+r['owner']and label in s['labels']and s['start']<=address and address+2<=s['end']and 0x200<=s['start']<s['end']<=0xa000];assert len(frames)==1;frame=frames[0];assert not[n for n in frame['labels']if n!=label and address<=labs[0][n]<address+2];assert min([labs[0][n]for n in frame['labels']if labs[0][n]>address]+[frame['end']])==address+2;r['old_address']=address
  positions={*r['allocation'],*[s[0]for s in r['stores']]}
  for i,line in enumerate(old):
   if not re.search(r'(?<!\w)'+re.escape(label)+r'(?!\w)',line):continue
   if line.lstrip().startswith(';'):assert not line.strip().startswith('; zeropage_readonly_parameter_');continue
   assert i in positions,('escaped pointer value storage',i,label,line)
  for line,byte,reg in r['stores']:allowed[line]=(r,byte,reg)
 # Independently establish literal bytes at the original actual store sites.
 regs=[None,None,None]
 for i,line in enumerate(old):
  if line.strip().endswith(':'):regs=[None,None,None]
  if i in allowed:
   r,byte,reg=allowed[i];assert regs['axy'.index(reg)]==(r['literal']>>(8*byte)&255),('literal producer mismatch',i,r['label'],regs,r['literal']);r.setdefault('literal_register_witnesses',[]).append(dict(line=i,register=reg,byte=byte,value=regs['axy'.index(reg)]))
  item=instruction(line)
  if not item:continue
  op,arg=item
  if op in('lda','ldx','ldy'):regs[{'lda':0,'ldx':1,'ldy':2}[op]]=literal(arg[1:])if arg.startswith('#')else None;continue
  if op in('tax','tay','txa','tya'):
   src,dst={'tax':(0,1),'tay':(0,2),'txa':(1,0),'tya':(2,0)}[op];regs[dst]=regs[src];continue
  effect=effects(op,arg)
  if effect is None or op in('jsr','jmp','rts','rti','brk','bcc','bcs','beq','bne','bpl','bmi','bvc','bvs'):regs=[None,None,None];continue
  for k,mask in enumerate((A,X,Y)):
   if effect[1]&mask:regs[k]=None
 spans=[]
 for a,b in zip(sections[0],sections[1],strict=True):
  assert(a['kind'],a['owner'])==(b['kind'],b['owner'])
  if a['kind']=='code':continue
  removed=sorted((labs[0][label],label)for label in fresh if label in a['labels']);assert b['size']==a['size']-2*len(removed)and b['labels']==[n for n in a['labels']if n not in fresh];cursor=a['start'];target=b['start']or 0
  if not a['size']:continue
  for address,label in removed:
   assert cursor<=address and address+2<=a['end'];length=address-cursor
   if length:spans.append([cursor,target,length]);target+=length
   cursor=address+2
  if cursor<a['end']:length=a['end']-cursor;spans.append([cursor,target,length]);target+=length
  if b['size']:assert target==b['end']
 return dict(fresh=fresh,spans=spans,exact_same_line_edits=True,complete_original_pointer_type=True,all_symbolic_references_accounted=True,actual_literal_register_witnesses=True,numeric_scope='Existing production numeric/arena guard remains; runtime source replay must also check every actual effective access against the candidate cells. This shape certificate alone is not a general independent static pointer-range proof.')
