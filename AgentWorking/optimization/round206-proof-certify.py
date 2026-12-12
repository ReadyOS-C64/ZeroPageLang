"""Independent source/type, global access and closed snapshot proof for no-read formals."""
import re,sys
from unread_shape import shape,logical,Purity,records
sys.path.insert(0,'build/opt-after/round198/native');from arena_addresses import Proof
from source_liveness import source_reads
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import instruction,BRANCH

def certify(texts,labs,maps,catalog,raw_ast):
 edit=shape(*texts);lines=[t.splitlines()for t in texts];contexts=[logical(ls)for ls in lines];owners=[c[0]for c in contexts];physical=[c[1]for c in contexts];parsers=[Proof(t,l)for t,l in zip(texts,labs,strict=True)];roots={c['label']:c for c in catalog['cells']};params={c['label']:c for c in catalog['parameters']};functions={f['name']:f for f in catalog['functions']};purity=Purity(raw_ast,catalog)
 assert catalog['closed_program']and catalog['image_unobserved']and catalog['stack_unobserved']and catalog['stack']is None and all(f['policy']=='static'for f in functions.values());assert not any('; inline asm'in t for t in texts)
 def token(text,label):return re.search(r'(?<!\w)'+re.escape(label)+r'(?!\w)',text)
 def cell(ph,label):
  c=roots[label];address=labs[ph][label];width=c['width'];sections=[s for s in maps[ph]['sections']if s['kind']=='static_frame'and s['owner']=='function:'+c['owner']and s['size']and s['start']<=address and address+width<=s['end']and label in s['labels']];assert len(sections)==1;s=sections[0];assert 0x200<=s['start']<s['end']<=0xa000;assert not[n for n in s['labels']if n!=label and address<=labs[ph][n]<address+width];assert min([labs[ph][n]for n in s['labels']if labs[ph][n]>address]+[s['end']])==address+width;return address,s
 # Existing alias graphs must retain their physical roots and typed byte paths.
 graphs=[]
 for ph in(0,1):
  graph=records(texts[ph]);resolved={}
  for label,r in graph.items():
   assert label in params and params[label]==roots[label]and roots[label]['width']==r['width'];assert roots[r['actual']]['width']==r['width']and roots[r['actual']]['type_kind']==roots[label]['type_kind'];assert roots[r['actual']]['owner']==r['caller']and functions[r['owner']]['root_reason']is None and label not in labs[ph];path=[];current=label;mask=(1<<r['width'])-1
   while current in graph:assert current not in path;path.append(current);mask&=graph[current]['read_mask'];current=graph[current]['actual']
   cell(ph,current);resolved[label]=dict(root=current,physical_read_mask=mask,path=path,logical_width=r['width'])
  graphs.append(resolved)
 certificates=[]
 for label,r in edit['fresh'].items():
  declaration=next(p for f in raw_ast['functions']if f['name']==r['owner']for p in f['params']if p['name']==r['binding'])
  declared=declaration['ty'];kind=declared if isinstance(declared,str)else next(iter(declared));assert roots[label]['type_kind']==kind
  expected_width=1 if kind in('bool','u8','i8')or kind=='custom'and roots[label]['enum_scalar']else 2 if kind in('u16','i16','usize')else 0
  assert expected_width and roots[label]['width']==expected_width==r['width']
  assert label in params and params[label]==roots[label]and roots[label]['width']==r['width']and(roots[label]['type_kind']in('bool','u8','i8','u16','i16','usize')or roots[label]['enum_scalar']);assert(roots[label]['owner'],roots[label]['binding'])==(r['owner'],r['binding'])and functions[r['owner']]['root_reason']is None;assert r['caller']in functions and purity.pure(r['owner']);old_target,frame=cell(0,label);assert label not in labs[1];spans=[]
  for ph,ls in enumerate(lines):
   begin=[i for i,l in enumerate(ls)if l.strip()=='; zeropage_inline_begin function='+r['owner']];end=[i for i,l in enumerate(ls)if l.strip()=='; zeropage_inline_end function='+r['owner']];assert len(begin)==len(end)==1 and begin[0]<end[0];assert owners[ph][begin[0]]==owners[ph][end[0]]==r['caller'];assert not any(token(l,r['owner'])for l in ls if l.strip()and not l.lstrip().startswith(';'));spans.append((begin[0],end[0]))
  first=r['stores'][0][0];assert first+r['width']-1<spans[0][0]and owners[0][first]==owners[1][first]==r['caller'];stores={x[0]for x in r['stores']}
  # Account every real reference, not just symbolic reads in the moved body.
  for i,raw in enumerate(lines[0]):
   text=raw.strip()
   if not text or text.startswith(';')or i in r['allocation']:continue
   inst=instruction(text)
   if inst is None:assert not token(text,label);continue
   op,arg=inst
   if not arg or arg=='a'or arg.startswith('#')or op in BRANCH|{'jmp','jsr'}:assert not token(text,label);continue
   address=parsers[0].direct(arg)
   if address is not None:
    if old_target<=address<old_target+r['width']:assert i in stores and op=='st'+'ax'[address-old_target]and re.fullmatch(re.escape(label)+r'(?:\+1)?',arg)
    else:assert not token(text,label)
   else:
    m=re.fullmatch(r'(?:@w )?([\w$]+(?:[+-](?:\$[\da-fA-F]+|\d+))?),[xy]',arg);assert m,('unknown alias',text);base=parsers[0].direct(m[1]);assert base is not None and 0<=base and base+256<=65536 and(base+256<=frame['start']or(base&0xff00)>=frame['end'])
  end=spans[0][1];scope=physical[0][first];assert scope is not None;labels={l.strip()[:-1]:i for i,l in enumerate(lines[0])if re.fullmatch(r'\w+:',l.strip())};interior={n:i for n,i in labels.items()if first<=i<end}
  for i in range(first,end):
   text=lines[0][i].strip();assert physical[0][i]==scope
   if text.startswith(';'):assert source_reads(text)is not None;continue
   if not text or text.endswith(':'):continue
   inst=instruction(text);assert inst;op,arg=inst
   if op in BRANCH|{'jmp'}:assert arg in interior;continue
   assert op not in{'jsr','rts','rti','brk','pha','pla','php','plp','tsx','txs','cli','sei','cld','sed'}
   if not arg or arg=='a':continue
   if arg.startswith('#'):value=parsers[0].number(arg[1:]);assert value is not None and 0<=value<=255;continue
   address=parsers[0].direct(arg);assert address is not None and re.fullmatch(r'\w+(?:\+\d+)?',arg)
   if old_target<=address<old_target+r['width']:assert i in stores
  for i,raw in enumerate(lines[0]):
   text=raw.strip()
   if not text or text.startswith(';')or text.endswith(':'):continue
   inst=instruction(text)
   if inst and inst[0]in BRANCH|{'jmp','jsr'}and inst[1]in interior:assert first<=i<end
   for n in interior:
    if token(text,n):assert inst and inst[0]in BRANCH|{'jmp'}and inst[1]==n and first<=i<end
  certificates.append(dict(**r,source_purity_independent=True,old_address=old_target,window=[first,end],closed_cfg=True,all_formal_references_bound=True,machine_reads=0,full_logical_width=r['width']))
 return dict(edit=edit,publications=certificates,graphs=graphs,pure_source_functions=[n for n,v in purity.states.items()if v is True])
