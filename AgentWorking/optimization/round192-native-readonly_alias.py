"""Independently verify operand coalescing against actual assembled byte addresses.

No production alias/value IDs are trusted. Shape authorizes only the exact two
snapshot stores, direct read substitutions and standalone word allocation.
Binding checks source privacy/types, every old formal reference and every write
between the original loads and all inlined reads, using real assembler labels.
"""
import re
from legacy_shift_audit import scopes,KNOWN,BRANCH
ALIAS=re.compile(r'^\s*; zeropage_readonly_parameter_(?:alias|byte_alias) caller=(\w+) owner=(\w+) binding=(\w+) label=(\w+) actual=(\w+) width=2(?: read_mask=(1))?$')
PARAM=re.compile(r'^\s*; zeropage_private_parameter_store caller=(\w+) owner=(\w+) binding=(\w+) label=(\w+) byte=([01]) register=([axy])$')
ELIDED=re.compile(r'^\s*; zeropage_elided_static_parameter owner=(\w+) binding=(\w+) label=(\w+) width=2$')
READ={'lda','ldx','ldy','adc','sbc','and','ora','eor','cmp','cpx','cpy','bit'}
WRITE={'sta','stx','sty','inc','dec','asl','lsr','rol','ror'}

def records(text):
 result={}
 for i,line in enumerate(text.splitlines()):
  if m:=ALIAS.fullmatch(line):
   caller,owner,binding,label,actual,mask=m.groups();assert ('_byte_alias 'in line)==(mask is not None);mask=int(mask)if mask is not None else 3;assert label==owner+'_'+binding and label not in result and actual!=label
   result[label]=dict(caller=caller,owner=owner,binding=binding,label=label,actual=actual,width=2,read_mask=mask,line=i)
 return result

def shape(before,after):
 old,new=before.splitlines(),after.splitlines();old_records,new_records=records(before),records(after)
 assert old_records.keys()<=new_records.keys()
 for label,r in old_records.items():assert {k:v for k,v in r.items()if k!='line'}=={k:v for k,v in new_records[label].items()if k!='line'}
 aliases={k:dict(v,stores=[],reads=[],allocation=[])for k,v in new_records.items()if k not in old_records};unread={};removed=set();plans=[];expansions={};owners=scopes(old);i=j=0
 while i<len(old)or j<len(new):
  if i<len(old)and j<len(new)and old[i]==new[j]:i+=1;j+=1;continue
  if j<len(new)and(m:=ALIAS.fullmatch(new[j]))and m[4]in aliases:
   assert aliases[m[4]]['line']==j;j+=1;continue
  assert i<len(old)and j<len(new),('unexpected end',i,j)
  if(m:=ELIDED.fullmatch(new[j]))and m[3]in aliases:
   r=aliases[m[3]];assert(m[1],m[2])==(r['owner'],r['binding'])and old[i].strip()==r['label']+':'
   assert not r['allocation']and i+1<len(old)and j+1<len(new)and old[i+1].strip()=='.word 0'and new[j+1].strip()=='; zeropage_elided_static_allocation'
   r['allocation']=[i,i+1];i+=2;j+=2;continue
  if(m:=PARAM.fullmatch(new[j]))and m[4]in aliases:
   r=aliases[m[4]];assert(m[1],m[2],m[3])==(r['caller'],r['owner'],r['binding']);byte=int(m[5]);assert m[6]==('a','x')[byte]
   assert old[i].strip()=='st'+m[6]+' '+r['label']+('+'+str(byte)if byte else'');r['stores'].append((i,j,byte));i+=1;j+=1;continue
  if(m:=PARAM.fullmatch(new[j]))and m[4]not in new_records:
   caller,owner,binding,label,byte,reg=m.groups();assert byte=='0'and label==owner+'_'+binding
   assert old[i].strip()=='st'+reg+' '+label and label not in unread
   unread[label]=dict(caller=caller,owner=owner,binding=binding,old_line=i,new_line=j);i+=1;j+=1;continue
  if(m:=re.fullmatch(r'\s*; zeropage_elided_static_parameter owner=(\w+) binding=(\w+) label=(\w+) width=1',new[j])):
   owner,binding,label=m.groups();assert label not in new_records
   assert old[i].strip()==label+':'and i+1<len(old)and j+1<len(new)
   assert old[i+1].strip()=='.byte 0'and new[j+1].strip()=='; zeropage_elided_static_allocation'
   # Publication can precede or follow its declaration in section order;
   # full typed binding and exact allocation closure follow in parameter_proof.
   i+=2;j+=2;continue
  parts=old[i].strip().split(None,1);other=new[j].strip().split(None,1)
  if len(parts)==len(other)==2 and parts[0]==other[0]and parts[0]in READ:
   ref=re.fullmatch(r'(\w+)(\+1)?',parts[1]);found=False
   if ref and ref[1]in aliases:
    r=aliases[ref[1]];offset=1 if ref[2]else 0
    assert other[1]==r['actual']+(''+ref[2]if offset else'');r['reads'].append((i,j,offset));expansions[j]=[old[i].strip()];found=True
   if found:i+=1;j+=1;continue
  op=old[i].strip();assert op in {'tax','tay','txa','tya'}and owners[i],('unexpected alias/transfer edit',i,old[i],j,new[j]);plans.append(dict(owner=owners[i],old_line=i,op=op));removed.add(i);i+=1
 for r in aliases.values():
  assert len(r['allocation'])==2 and len(r['stores'])==2 and sorted(x[2]for x in r['stores'])==[0,1]and r['reads']
  assert r['stores'][1][0]==r['stores'][0][0]+1
 return dict(aliases=aliases,unread=unread,removed=removed,plans=plans,expansions=expansions)

def snapshot(lines,first,actual,read_mask):
 assert first>=2 and read_mask in(1,3)
 pair=[line.strip()for line in lines[first-2:first]]
 loads=['ldx '+actual+'+1','lda '+actual]
 publication=['sta '+actual,'stx '+actual+'+1']
 def literal(line,op):
  match=re.fullmatch(op+r' #([\w$]+)',line)
  if not match:return None
  try:value=int(match[1][1:],16)if match[1].startswith('$')else int(match[1])
  except ValueError:return None
  return value if 0<=value<=255 else None
 if read_mask==3:
  assert pair==loads or pair==publication,('incomplete full-word snapshot producer',actual,pair)
  return dict(kind='loads'if pair==loads else'publication',source_lines=[first-2,first-1],complete_word=True,caller_equal_mask=3,complete_formal_snapshot=True,raw_producers_retained=True)
 if pair[1]=='lda '+actual and literal(pair[0],'ldx')is not None:
  return dict(kind='literal-high',source_lines=[first-2,first-1],complete_word=False,caller_equal_mask=1,complete_formal_snapshot=True,raw_producers_retained=True)
 assert first>=7
 packet=[line.strip()for line in lines[first-7:first]]
 assert packet[:2]==loads and packet[2:4]==['pha','txa']and packet[5:]==['tax','pla']and literal(packet[4],'and')is not None,('incomplete retained mask packet',actual,packet)
 return dict(kind='masked-high',source_lines=list(range(first-7,first)),complete_word=False,caller_equal_mask=1,complete_formal_snapshot=True,raw_producers_retained=True,hardware_packet_retained=True)

def window(lines,owners,parser,first,end,caller,actual,target=None,stores=frozenset()):
 depth=peak=pushes=pops=0;source=parser.labels[actual]
 assert all(owners[i]=='function:'+caller for i in range(first,end+1))
 for i in range(first,end):
  line=lines[i].strip()
  if not line or line.startswith(';'):continue
  p=line.split(None,1);op=p[0];arg=p[1]if len(p)==2 else''
  if op in ('pha','pla'):
   assert not arg,('malformed stack operation',line)
   if op=='pha':depth+=1;pushes+=1;peak=max(peak,depth);assert depth<256
   else:assert depth>0,('stack underflow',line);depth-=1;pops+=1
   continue
  assert op in KNOWN and op not in BRANCH|{'jsr','jmp','rts','rti','brk','tsx','txs','php','plp','cli','sei','cld','sed'},('window barrier',line)
  if not arg or arg=='a':continue
  if arg.startswith('#'):
   value=parser.number(arg[1:]);assert value is not None and 0<=value<=255;continue
  address=parser.direct(arg);assert address is not None,('non-direct window address',line)
  if op in WRITE:
   assert not source<=address<source+2,('caller mutation after snapshot',line)
   if target is not None and target<=address<target+2:assert i in stores
 assert depth==0,('live hardware temporary at inline exit',depth)
 return dict(relative_depth_peak=peak,pushes=pushes,pops=pops,balanced=True,underflow_absent=True,all_stack_operations_retained=True)

def bind(texts,labels,maps,catalog):
 from arena_addresses import Proof
 edits=shape(*texts);aliases=edits['aliases'];existing=records(texts[0]);allowed=[set(),set()]
 if not aliases and not existing:return dict(aliases=[],allowed_reads=allowed,proof=dict(coalesced_parameters=0,retained_aliases=0,redirected_reads=0,reclaimed_bytes=0))
 assert catalog and catalog['closed_program']and catalog['image_unobserved']and catalog['stack_unobserved']and catalog['stack']is None
 assert all(f['policy']=='static'for f in catalog['functions'])
 functions={r['name']:r for r in catalog['functions']};params={r['label']:r for r in catalog['parameters']};cells={r['label']:r for r in catalog['cells']}
 assert len(cells)==len(catalog['cells']);proofs=[]
 lines=[t.splitlines()for t in texts];parsers=[Proof(t,l)for t,l in zip(texts,labels,strict=True)];owners=[scopes(ls)for ls in lines]
 assert not any('; inline asm'in t for t in texts)
 def section(ph,label,owner):
  address=labels[ph][label];found=[s for s in maps[ph]['sections']if s['kind']=='static_frame'and s['owner']=='function:'+owner and s['size']and s['start']<=address and address+2<=s['end']and label in s['labels']];assert len(found)==1
  s=found[0];assert 0x200<=s['start']<s['end']<=0xa000
  assert not[k for k in s['labels']if k!=label and address<=labels[ph][k]<address+2]
  return s
 def outside(start,end,s):return end<=s['start']or start>=s['end']
 for label,r in aliases.items():
  formal=params[label];actual=cells[r['actual']];assert formal['width']==actual['width']==2 and formal['type_kind']==actual['type_kind']=='u16'
  assert(formal['owner'],formal['binding'])==(r['owner'],r['binding'])and actual['owner']==r['caller']
  assert functions[r['owner']]['root_reason']is None
  target=labels[0][label];source=labels[0][r['actual']];assert target+2<=source or source+2<=target
  old_section=section(0,label,r['owner']);section(0,r['actual'],r['caller']);section(1,r['actual'],r['caller'])
  assert label not in labels[1]and not any(label in s['labels']for s in maps[1]['sections'])
  next_address=min([labels[0][k]for k in old_section['labels']if labels[0][k]>target]+[old_section['end']]);assert next_address==target+2
  starts=[];ends=[]
  for ph,ls in enumerate(lines):
   begin=[i for i,l in enumerate(ls)if l.strip()=='; zeropage_inline_begin function='+r['owner']];end=[i for i,l in enumerate(ls)if l.strip()=='; zeropage_inline_end function='+r['owner']];assert len(begin)==len(end)==1 and begin[0]<end[0]
   assert owners[ph][begin[0]]==owners[ph][end[0]]=='function:'+r['caller'];starts.append(begin[0]);ends.append(end[0])
   assert not any(re.search(r'(?<!\w)'+re.escape(r['owner'])+r'(?!\w)',l,re.I)for l in ls if l.strip()and not l.lstrip().startswith(';'))
  stores=sorted(r['stores']);first=stores[0][0]
  assert first>=2 and stores[1][0]==first+1 and [s[2]for s in stores]==[0,1]and first+1<starts[0]
  producer=snapshot(lines[0],first,r['actual'],r['read_mask'])
  assert all(owners[0][i]=='function:'+r['caller']for i in range(producer['source_lines'][0],ends[0]+1))
  read_lines={x[0]for x in r['reads']};store_lines={x[0]for x in stores}
  for old_i,new_i,byte in r['reads']:
   assert r['read_mask']&(1<<byte),('uncertified formal byte',label,byte)
   assert starts[0]<old_i<ends[0]and starts[1]<new_i<ends[1];allowed[0].add(old_i);allowed[1].add(new_i)
   p=lines[0][old_i].strip().split(None,1);q=lines[1][new_i].strip().split(None,1);assert p[0]==q[0]in READ and parsers[0].direct(p[1])==target+byte and parsers[1].direct(q[1])==labels[1][r['actual']]+byte
  # Global reference closure uses actual assembled addresses, not label prefixes.
  for i,raw in enumerate(lines[0]):
   line=raw.strip()
   if not line or line.startswith(';')or i in r['allocation']:continue
   p=line.split(None,1);token=re.search(r'(?<!\w)'+re.escape(label)+r'(?!\w)',line,re.I)
   if p[0]not in KNOWN:
    assert not token;continue
   op=p[0];arg=p[1]if len(p)==2 else''
   if not arg or arg=='a' or arg.startswith('#')or op in BRANCH or op in('jsr','jmp'):
    assert not token;continue
   address=parsers[0].direct(arg)
   if address is not None:
    if target<=address<target+2:assert i in store_lines|read_lines and re.fullmatch(label+r'(?:\+1)?',arg)
    else:assert not token
   else:
    m=re.fullmatch(r'(?:@w )?([\w$]+(?:[+-](?:\$[\da-fA-F]+|\d+))?),[xy]',arg);assert m,('unbounded global alias',line)
    base=parsers[0].direct(m[1]);assert base is not None and 0<=base and base+256<=65536 and outside(base&0xff00,base+256,old_section)
  stack=window(lines[0],owners[0],parsers[0],first,ends[0],r['caller'],r['actual'],target,store_lines)
  proofs.append(dict(**r,old_address=target,actual_addresses=[l[r['actual']]for l in labels],old_frame=[old_section['start'],old_section['end']],actual_loads_retained=producer['kind']=='loads',actual_publication_retained=producer['kind']=='publication',stable_through_all_later_arguments_and_reads=True,all_formal_references_accounted=True,raw_cpu_producers_retained=True,source_typed_private_word=True,existing=False,stack=stack,snapshot=producer))
 # Retain complete read protocols for aliases already present in both images.
 # Reprove their actual loads, virtual snapshot, stable word and real reads in
 # each phase. No prior compiler marker or missing allocation proves equality.
 for label,r in existing.items():
  formal=params[label];actual=cells[r['actual']]
  assert formal['width']==actual['width']==2 and formal['type_kind']==actual['type_kind']=='u16'
  assert(formal['owner'],formal['binding'])==(r['owner'],r['binding'])and actual['owner']==r['caller']and functions[r['owner']]['root_reason']is None
  read_pairs=[];phase_reads=[];stack=[];producers=[]
  for ph,ls in enumerate(lines):
   assert label not in labels[ph]and not any(label in sec['labels']for sec in maps[ph]['sections'])
   section(ph,r['actual'],r['caller'])
   definition=next(i for i,line in enumerate(ls)if line.strip()==r['actual']+':');assert ls[definition+1].strip()=='.word 0'
   assert len([line for line in ls if(m:=ELIDED.fullmatch(line))and m[3]==label])==1
   begins=[i for i,line in enumerate(ls)if line.strip()=='; zeropage_inline_begin function='+r['owner']];ends=[i for i,line in enumerate(ls)if line.strip()=='; zeropage_inline_end function='+r['owner']];assert len(begins)==len(ends)==1 and begins[0]<ends[0]
   snapshots=[(i,m)for i,line in enumerate(ls)if(m:=PARAM.fullmatch(line))and m[4]==label];assert len(snapshots)==2
   assert[s[1][5]for s in snapshots]==['0','1']and[s[1][6]for s in snapshots]==['a','x']
   first=snapshots[0][0];assert first>=2 and snapshots[1][0]==first+1 and first+1<begins[0]
   for _,m in snapshots:assert(m[1],m[2],m[3])==(r['caller'],r['owner'],r['binding'])
   producers.append(snapshot(ls,first,r['actual'],r['read_mask']))
   assert all(owners[ph][i]=='function:'+r['caller']for i in range(producers[-1]['source_lines'][0],ends[0]+1))
   assert not any(re.search(r'(?<!\w)'+re.escape(label)+r'(?!\w)',line,re.I)for line in ls if line.strip()and not line.lstrip().startswith(';'))
   assert not any(re.search(r'(?<!\w)'+re.escape(r['owner'])+r'(?!\w)',line,re.I)for line in ls if line.strip()and not line.lstrip().startswith(';'))
   reads=[]
   for i in range(begins[0]+1,ends[0]):
    line=ls[i].strip()
    if not line or line.startswith(';'):continue
    parts=line.split(None,1)
    if len(parts)!=2:continue
    match=re.fullmatch(re.escape(r['actual'])+r'(\+1)?',parts[1])
    if match:assert parts[0]in READ and r['read_mask']&(1<<int(bool(match[1])));reads.append((i,parts[0],int(bool(match[1]))));allowed[ph].add(i)
   assert reads;phase_reads.append(reads)
   stack.append(window(ls,owners[ph],parsers[ph],first,ends[0],r['caller'],r['actual']))
  for old,new in zip(*phase_reads,strict=True):assert old[1:]==new[1:];read_pairs.append((old[0],new[0],old[2]))
  proofs.append(dict(**r,reads=read_pairs,old_address=0,actual_addresses=[l[r['actual']]for l in labels],existing=True,stack=stack,snapshot=producers,actual_loads_retained=all(p['kind']=='loads'for p in producers),actual_publication_retained=all(p['kind']=='publication'for p in producers),stable_through_all_later_arguments_and_reads=True,raw_cpu_producers_retained=True,source_typed_private_word=True))
 return dict(aliases=proofs,allowed_reads=allowed,proof=dict(coalesced_parameters=len(aliases),retained_aliases=len(existing),redirected_reads=sum(len(r['reads'])for r in proofs if not r['existing']),retained_snapshot_reads=sum(len(r['reads'])for r in proofs if r['existing']),reclaimed_bytes=2*len(aliases),independent_actual_byte_addresses=True,relative_stack_windows_verified=True,complete_load_or_publication_producers_verified=True,byte_read_footprints_verified=True,coalesced_low_parameters=sum(r['read_mask']==1 for r in aliases.values()),retained_low_parameters=sum(r['read_mask']==1 for r in existing.values())))
