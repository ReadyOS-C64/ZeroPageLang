"""Independent Y-loan shape and all-caller source-aware graph reachability."""
import re
from legacy_shift_audit import scopes,BRANCH,KNOWN
from source_liveness import source_reads,effects,Y,NZ
def inst(line):
 p=line.strip().split(None,1);return (p[0],p[1]if len(p)==2 else'')if p and p[0]in KNOWN else None
def shape(before,after):
 old,new=before.splitlines(),after.splitlines();assert len(old)==len(new),'loan must retain every line and byte width';owner=scopes(old);loans=[];expansions={};i=0
 while i<len(old):
  if old[i].strip()==new[i].strip():i+=1;continue
  assert i+4<len(old)and old[i].strip()=='pha'and new[i].strip()=='tay'and old[i+4].strip()=='pla'and new[i+4].strip()=='tya',('unproved register edit',i,old[i],new[i])
  assert old[i+1:i+4]==new[i+1:i+4]and old[i+3].strip()=='tax'and all(owner[k]==owner[i]for k in range(i,i+5))and owner[i]
  first,alu=inst(old[i+1]),inst(old[i+2]);assert first and (first==('txa','')or first[0]=='lda')
  assert alu and (alu[0]in ('adc','sbc','and','ora','eor')or alu[0]in ('asl','lsr','rol','ror')and alu[1]in ('','a'))
  for op,arg in (first,alu):
   if op=='txa'or op in ('asl','lsr','rol','ror'):continue
   assert re.fullmatch(r'#(?:[0-9]+|\$[0-9a-fA-F]+)|(?:@w )?[A-Za-z_]\w*(?:[+-](?:[0-9]+|\$[0-9a-fA-F]+))?',arg),('indexed/indirect/numeric memory not a loan',arg)
  loans.append(dict(push=i,pop=i+4,new_end=i+5,owner=owner[i]));expansions[i]=['pha'];expansions[i+4]=['pla'];i+=5
 return dict(changed=bool(loans),packets=loans,loans=loans,removed=set(),expansions=expansions,drops=[],replacements=[],folds=[])
def graph(text):
 lines=text.splitlines();owner=scopes(lines);labels={}
 for i,l in enumerate(lines):
  if m:=re.fullmatch(r'\s*([A-Za-z_]\w*):\s*',l):assert m[1]not in labels;labels[m[1]]=i
 return lines,owner,labels
def dead_y(g,start,scope,return_dead):
 lines,owners,labels=g;todo=[start];seen=set()
 while todo:
  i=todo.pop()
  if i in seen:continue
  seen.add(i)
  if i>=len(lines)or owners[i]!=scope:return False
  text=lines[i].strip()
  if not text or text.endswith(':'):todo.append(i+1);continue
  if text.startswith(';'):
   read=source_reads(text)
   if read is None or read&Y:return False
   todo.append(i+1);continue
  op,arg=inst(text)or ('','')
  if op=='rts':
   if not return_dead:return False
   continue
  if op in BRANCH|{'jmp'}:
   if arg not in labels:return False
   todo.append(labels[arg])
   if op!='jmp':todo.append(i+1)
   continue
  if op not in KNOWN or op in ('jsr','brk','rti','tsx','txs','php','plp'):return False
  effect=effects(op,arg)
  if effect is None:return False
  reads,writes=effect
  if reads&Y:return False
  if writes&Y:continue
  # Addressing reads the index even when the base opcode does not.
  if re.search(r',\s*y\s*$',arg):return False
  todo.append(i+1)
 return True
def returns(g,catalog):
 lines,owner,labels=g;functions={f['name']:f for f in catalog['functions']if f['name']in labels};calls={name:[]for name in functions};bad=set()
 for i,l in enumerate(lines):
  instruction=inst(l)
  if not instruction:continue
  op,arg=instruction
  if op not in BRANCH|{'jsr','jmp'}or arg not in labels:continue
  target=labels[arg];callee=owner[target].removeprefix('function:')if owner[target]else''
  if callee not in functions:continue
  caller=owner[i].removeprefix('function:')if owner[i]else''
  if caller==callee and op!='jsr':continue
  if op!='jsr'or arg!=callee or caller not in functions:bad.add(callee);continue
  calls[callee].append((caller,i))
 # Require an actual terminating predecessor for non-root bodies, ignoring
 # data/directives but rejecting unsectioned aliases of the function address.
 for name in functions:
  entry=labels[name]
  if owner[entry]!='function:'+name:bad.add(name)
  before=entry-1
  while before>=0 and (not lines[before].strip()or lines[before].lstrip().startswith(';')):before-=1
  if before>=0 and lines[before].strip().endswith(':'):bad.add(name)
 dead=set();changed=True
 while changed:
  changed=False
  for name,f in functions.items():
   if name=='main'or f['root_reason']in ('source_export','module_export','fixed_placement')or name in bad|dead or not calls[name]:continue
   if all(dead_y(g,i+1,'function:'+caller,caller in dead)for caller,i in calls[name]):dead.add(name);changed=True
 return dead,calls
def bind(texts,labels,maps,catalog,observers=None):
 r=shape(*texts)
 if not r['changed']:return dict(removed_loads=0,removed_copies=0,constant_masks=0,constant_destinations=0,register_loans=[],dead_y_returns=[])
 assert catalog and catalog['closed_program']and catalog['stack_unobserved']
 if not catalog['image_unobserved']:
  assert observers and observers['actual_images_unobserved']and observers['stack_unobserved']
  assert observers['ranges']==[dict(start=m['prg']['load'],end=m['prg']['load']+m['prg']['bytes']-2)for m in maps]
 g=graph(texts[0]);dead,calls=returns(g,catalog)
 for row in r['loans']:
  assert dead_y(g,row['pop']+1,row['owner'],row['owner'].removeprefix('function:')in dead),('live Y after loan',row)
  from arena_addresses import Proof
  parser=Proof(texts[0],labels[0])
  for line in (row['push']+1,row['push']+2):
   op,arg=inst(g[0][line])
   if arg.startswith('#')or not arg:continue
   address=parser.direct(arg);assert address is not None
   assert any(s['kind']in ('static_frame','scratch','data','bss','return_slot')and s['size']and s['start']<=address<s['end']for s in maps[0]['sections']),('not actual owned RAM',arg,address)
 return dict(removed_loads=0,removed_copies=0,constant_masks=0,constant_destinations=0,register_loans=r['loans'],dead_y_returns=sorted(dead),all_callers_checked=True,cycles_use_read_reachability=True,full_source_events_retained=True,return_y_only_dead_at_actual_callers=True)
