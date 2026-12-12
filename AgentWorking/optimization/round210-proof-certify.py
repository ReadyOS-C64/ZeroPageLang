"""Independent bounded CPU packet and full original source argument certificate."""
import re,sys
from pathlib import Path
sys.path.insert(0,'build/opt-after/round204/proof');from unread_shape import logical
PUB=re.compile(r'; zeropage_private_parameter_store caller=(\w+) owner=(\w+) binding=(\w+) label=(\w+) byte=0 register=a$')
def pure_value(e,names):
 if set(e)=={'value'}:
  v=e['value'];return set(v)=={'int'}or(set(v)=={'ident'}and v['ident']in names)
 if len(e)!=1:return False
 op,v=next(iter(e.items()))
 if op in('add','sub','mul','bit_and','bit_or','bit_xor','shl','shr'):return pure_value(v['lhs'],names)and pure_value(v['rhs'],names)
 if op=='bit_not':return pure_value(v,names)
 return False
def pure_function(f):
 names={p['name']for p in f['params']}
 if f['return_type']not in({'u16':{}},{'u8':{}})or any(p['ty']not in({'u16':{}},{'u8':{}})for p in f['params']):return False
 if not f['body']or set(f['body'][-1])!={'return_expr'}:return False
 for i,s in enumerate(f['body']):
  if set(s)=={'var_decl'}:
   v=s['var_decl']
   if v['mutable']or v['ty']not in(None,{'u16':{}},{'u8':{}})or not pure_value(v['init'],names):return False
   names.add(v['name'])
  elif set(s)=={'return_expr'}:
   if i!=len(f['body'])-1 or not pure_value(s['return_expr'],names):return False
  else:return False
 return True
def certify(texts,asm,inventory):
 assembled_ram=asm
 old,new=[s.splitlines()for s in texts];assert len(old)==len(new);assert inventory['closed']and inventory['image_unobserved']and inventory['hardware_unobserved'];assert all(f['policy']=='static'for f in inventory['layouts']);functions={f['name']:f for f in inventory['functions']};layouts={f['name']:f for f in inventory['layouts']};owners=logical(old)[0];groups=[];edits=set()
 for i in range(len(old)-11):
  if old[i].strip()!='tax'or old[i+1].strip()!='tya'or old[i]==new[i]:continue
  m=PUB.fullmatch(old[i+2].strip())
  if not m:continue
  caller,owner,binding,label=m.groups();f=functions[owner];frame=layouts[owner];assert not f['exported']and frame['root_reason']is None and pure_function(f);assert f['params'][-1]=={'name':binding,'ty':{'u16':{}}};slot=next(s for s in frame['slots']if s['name']==binding);assert slot['kind']=='param'and slot['size']==2 and slot['declared_type']=={'u16':{}};assert label==owner+'_'+binding
  expected=f'; zeropage_private_parameter_store caller={caller} owner={owner} binding={binding} label={label} byte=1 register=x';assert old[i+3].strip()==expected and old[i+4].strip()==f'; zeropage_inline_begin function={owner}';assert owners[i]==owners[i+2]==caller and owners[i+6]==owner
  match=re.fullmatch(r'; zeropage_word_low_zero immediate=(\d+) op=(add|sub)',old[i+5].strip());assert match;constant=int(match[1]);assert constant&255==0 and constant<=65535;op='adc'if match[2]=='add'else'sbc';assert old[i+6].strip()==('clc'if op=='adc'else'sec')and old[i+7].strip()=='tay'and old[i+8].strip()=='txa'and old[i+9].strip()==f'{op} #{constant>>8}'and old[i+10].strip()=='tax'and old[i+11].strip()=='tya'
  assert sum(s.strip()==f'; zeropage_inline_begin function={owner}'for s in old)==1
  assert any(s.strip()==f'; zeropage_elided_static_parameter owner={owner} binding={binding} label={label} width=2'for s in old)
  assert not any(re.search(r'(?<!\w)'+re.escape(label)+r'(?!\w)',s)for s in old if s.strip()and not s.lstrip().startswith(';'))
  for line in(i,i+1,i+7,i+8):assert new[line].strip()=='; zeropage_value_cleanup inline_word_transfer';edits.add(line)
  for byte,reg in((0,'y'),(1,'a')):
   line=i+2+byte;assert new[line].strip()==old[line].strip().rsplit('register=',1)[0]+'register='+reg;edits.add(line)
  groups.append(dict(first=i,last=i+11,caller=caller,owner=owner,binding=binding,label=label,declared_type='u16',width=2,constant=constant,op=op,pubs=[i+2,i+3],logical_begin=i+4,drops=[i,i+1,i+7,i+8]))
 ram_sources=[]
 for i,line in enumerate(old):
  if not line.strip().startswith('; zeropage_private_parameter_store ')or'memory='not in line:continue
  fields=dict(t.split('=',1)for t in line.strip().split()[2:]if'='in t);assert set(fields)=={'caller','owner','binding','label','memory','byte'}and len(line.strip().split())==8;caller,owner,binding,label,actual,byte=[fields[k]for k in('caller','owner','binding','label','memory','byte')];byte=int(byte);assert byte in(0,1)and label==owner+'_'+binding and owners[i]==caller and new[i]==line
  assert [p for p in functions[owner]['params']if p['name']==binding]==[{'name':binding,'ty':{'u16':{}}}]
  formal_slot=next(s for s in layouts[owner]['slots']if s['name']==binding);assert formal_slot['kind']=='param'and formal_slot['size']==2 and formal_slot['declared_type']=={'u16':{}}
  assert sum(s.strip()==f'; zeropage_readonly_parameter_alias caller={caller} owner={owner} binding={binding} label={label} actual={actual} width=2'for s in old)==1
  slot=next(s for s in layouts[caller]['slots']if actual==caller+'_'+s['name']);assert slot['kind']in('local','param')and slot['size']==2 and slot['declared_type']=={'u16':{}};addresses=[]
  for a in assembled_ram:
   address=a['labels'][actual];frames=[f for f in a['inventory']['sections']if f['kind']=='static_frame'and f['owner']=='function:'+caller and actual in f['labels']and f['start']<=address and address+2<=f['end']];assert len(frames)==1 and 0x200<=frames[0]['start']<frames[0]['end']<=0xa000
   frame=frames[0];assert not[n for n in frame['labels']if n!=actual and address<=a['labels'][n]<address+2];assert min([a['labels'][n]for n in frame['labels']if a['labels'][n]>address]+[frame['end']])==address+2;addresses.append(address+byte)
  ram_sources.append(dict(line=i,byte=byte,addresses=addresses,caller=caller,owner=owner,binding=binding,label=label,actual=actual))
 assert groups
 assert all(a==b for i,(a,b)in enumerate(zip(old,new,strict=True))if i not in edits)
 spans=[]
 for a,b in zip(asm[0]['inventory']['sections'],asm[1]['inventory']['sections'],strict=True):
  assert(a['kind'],a['owner'],a['size'],a['labels'])==(b['kind'],b['owner'],b['size'],b['labels'])if a['kind']!='code'else(a['kind'],a['owner'],a['labels'])==(b['kind'],b['owner'],b['labels'])
  if a['kind']=='code'or not a['size']:continue
  for n in a['labels']:assert asm[0]['labels'][n]-a['start']==asm[1]['labels'][n]-b['start']
  spans.append([a['start'],b['start'],a['size']])
 return dict(groups=groups,spans=spans,ram_sources=ram_sources,method='Only four register transfers and two actual register carrier fields change in a fixed straight-line private pure inline word packet; no other instruction, publication, allocation or logical identity changes. Existing RAM-backed complete parameter publications remain byte-identical and are independently type/address checked. Complete original u16 argument/slot, pure raw AST, private source policy and original caller ownership are independent prerequisites. Every packet has exact raw entry/exit CPU and complete actual source-byte values; internal inline entry specifies source arguments rather than a public physical register ABI.')
