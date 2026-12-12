"""Independent typed alias graph, closed CFG and byte-lifetime certificate."""
import json,re,sys
from pathlib import Path
from alias_shape import shape,logical,Purity,READ,PARAM
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round198/native');from arena_addresses import Proof
from source_liveness import source_reads
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import instruction,BRANCH

def certify(texts,labs,maps,catalog,raw_ast):
 edit=shape(*texts);lines=[t.splitlines()for t in texts];contexts=[logical(ls)for ls in lines];physical=[c[1]for c in contexts];owners=[c[0]for c in contexts];parsers=[Proof(t,l)for t,l in zip(texts,labs,strict=True)];roots={c['label']:c for c in catalog['cells']};params={p['label']:p for p in catalog['parameters']};functions={f['name']:f for f in catalog['functions']};purity=Purity(raw_ast,catalog)
 assert catalog['closed_program']and catalog['image_unobserved']and catalog['stack_unobserved']and catalog['stack']is None and all(f['policy']=='static'for f in functions.values());assert not any('; inline asm'in t for t in texts)
 def token(line,label):return re.search(r'(?<!\w)'+re.escape(label)+r'(?!\w)',line)
 def cell(ph,label):
  c=roots[label];address=labs[ph][label];sections=[s for s in maps[ph]['sections']if s['kind']=='static_frame'and s['owner']=='function:'+c['owner']and s['size']and s['start']<=address and address+c['width']<=s['end']and label in s['labels']];assert len(sections)==1;s=sections[0];assert 0x200<=s['start']<s['end']<=0xa000;assert not [n for n in s['labels']if n!=label and address<=labs[ph][n]<address+c['width']];end=min([labs[ph][n]for n in s['labels']if labs[ph][n]>address]+[s['end']]);assert end==address+c['width'];return address,s
 graphs=[]
 for ph in(0,1):
  from alias_shape import records
  graph=records(texts[ph]);resolved={}
  for label,r in graph.items():
   assert label in params and params[label]==roots[label] and roots[label]['width']==r['width']and roots[label]['type_kind']in(('u16',)if r['width']==2 else('u8','i8','bool'));assert(r['owner'],r['binding'])==(roots[label]['owner'],roots[label]['binding']);assert functions[r['owner']]['root_reason']is None;assert roots[r['actual']]['owner']==r['caller']and roots[r['actual']]['type_kind']==roots[label]['type_kind']and roots[r['actual']]['width']==r['width'];assert label not in labs[ph]
   path=[];current=label;mask=(1<<r['width'])-1
   while current in graph:
    assert current not in path,('alias cycle',path,current);path.append(current);mask&=graph[current]['read_mask'];current=graph[current]['actual']
   cell(ph,current);resolved[label]=dict(root=current,physical_read_mask=mask,path=path,logical_width=r['width'])
  graphs.append(resolved)
 certificates=[]
 for label,r in edit['fresh'].items():
  assert purity.pure(r['owner']),('source effects not confined',r['owner']);old_target,frame=cell(0,label);actual=[cell(ph,r['actual'])[0]for ph in(0,1)];assert old_target+r['width']<=actual[0]or actual[0]+r['width']<=old_target;assert label not in labs[1]
  spans=[]
  for ph,ls in enumerate(lines):
   begin=[i for i,l in enumerate(ls)if l.strip()=='; zeropage_inline_begin function='+r['owner']];end=[i for i,l in enumerate(ls)if l.strip()=='; zeropage_inline_end function='+r['owner']];assert len(begin)==len(end)==1 and begin[0]<end[0];assert owners[ph][begin[0]]==owners[ph][end[0]]==r['caller'];assert not any(token(l,r['owner'])for l in ls if l.strip()and not l.lstrip().startswith(';'));spans.append((begin[0],end[0]))
  first=r['stores'][0][0];assert first+r['width']-1<spans[0][0]and owners[0][first]==r['caller'];assert lines[0][first-1].strip()=='lda '+r['actual']
  if r['width']==2:
   high=lines[0][first-2].strip();assert high=='ldx '+r['actual']+'+1'or r['read_mask']==1 and re.fullmatch(r'ldx #(?:\d+|\$[0-9a-fA-F]+)',high);assert high=='ldx '+r['actual']+'+1'or 0<=parsers[0].number(high.split('#')[1])<=255
  stores={p[0]for p in r['stores']};reads={p[0]for p in r['reads']}
  for oi,ni,byte in r['reads']:
   assert spans[0][0]<oi<spans[0][1]and spans[1][0]<ni<spans[1][1]and r['read_mask']&(1<<byte);assert parsers[0].direct(instruction(lines[0][oi])[1])==old_target+byte and parsers[1].direct(instruction(lines[1][ni])[1])==actual[1]+byte
  # Global physical reference closure, including numeric and symbolic aliases.
  for i,raw in enumerate(lines[0]):
   text=raw.strip()
   if not text or text.startswith(';')or i in r['allocation']:continue
   inst=instruction(text)
   if inst is None:assert not token(text,label);continue
   op,arg=inst
   if not arg or arg=='a'or arg.startswith('#')or op in BRANCH|{'jmp','jsr'}:assert not token(text,label);continue
   address=parsers[0].direct(arg)
   if address is not None:
    if old_target<=address<old_target+r['width']:assert i in stores|reads and re.fullmatch(re.escape(label)+r'(?:\+1)?',arg)
    else:assert not token(text,label)
   else:
    m=re.fullmatch(r'(?:@w )?([\w$]+(?:[+-](?:\$[\da-fA-F]+|\d+))?),[xy]',arg);assert m,('unknown alias',text);base=parsers[0].direct(m[1]);assert base is not None and 0<=base and base+256<=65536 and(base+256<=frame['start']or(base&0xff00)>=frame['end'])
  # Every branch/backedge retains the same immutable caller bytes. No join fact
  # is guessed: check every instruction in the dominated closed window.
  end=spans[0][1];scope=physical[0][first];assert scope is not None;labels={l.strip()[:-1]:i for i,l in enumerate(lines[0])if re.fullmatch(r'\w+:',l.strip())};interior={name:i for name,i in labels.items()if first<=i<end}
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
   if op in('sta','stx','sty','inc','dec','asl','lsr','rol','ror'):
    assert not actual[0]<=address<actual[0]+r['width']
    if old_target<=address<old_target+r['width']:assert i in stores
  for i,raw in enumerate(lines[0]):
   text=raw.strip()
   if not text or text.startswith(';')or text.endswith(':'):continue
   inst=instruction(text)
   if inst and inst[0]in BRANCH|{'jmp','jsr'}and inst[1]in interior:assert first<=i<end
   for name in interior:
    if token(text,name):assert inst and inst[0]in BRANCH|{'jmp'}and inst[1]==name and first<=i<end
  certificates.append(dict(**r,source_purity_independent=True,old_address=old_target,actual_addresses=actual,window=[first,end],closed_cfg=True,all_formal_references_bound=True,immutable_caller_word=True,full_logical_width=r['width']))
 return dict(edit=edit,aliases=certificates,graphs=graphs,pure_source_functions=[n for n,v in purity.states.items()if v is True])
