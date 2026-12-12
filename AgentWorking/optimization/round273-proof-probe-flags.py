"""Read-only cost probe, not an admission/optimization proof."""
import json,re,sys
from collections import deque
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import labels
w=Path('build/opt-after/round273');conditional={'bcc':('c',0),'bcs':('c',1),'beq':('z',1),'bne':('z',0),'bmi':('n',1),'bpl':('n',0),'bvc':('v',0),'bvs':('v',1)};writes={'lda':'nz','ldx':'nz','ldy':'nz','tax':'nz','tay':'nz','txa':'nz','tya':'nz','tsx':'nz','inx':'nz','dex':'nz','iny':'nz','dey':'nz','pla':'nz','adc':'nzcv','sbc':'nzcv','cmp':'nzc','cpx':'nzc','cpy':'nzc','and':'nz','ora':'nz','eor':'nz','bit':'nzv','asl':'nzc','lsr':'nzc','rol':'nzc','ror':'nzc','inc':'nz','dec':'nz','clc':'c','sec':'c','clv':'v','cld':'d','sed':'d','cli':'i','sei':'i'};pure={'sta','stx','sty','nop','pha','php'};rows=[]
profiles=json.load(open('build/opt-after/round271/current-profiles.json'))['rows']
for name,image in [('original','build/opt-after/round272/installed/39/workload.prg'),('idiomatic','build/opt-after/round272/installed/40/workload.prg'),('spreadsheet','build/opt-after/round272/installed/38/workload.prg')]:
 lines=Path(image+'.asm').read_text().splitlines();lab=labels(Path(image+'.labels'));nodes=[];targets={};owner=None;scopes={}
 for raw,line in enumerate(lines):
  t=line.strip();begin=re.match(r'; zeropage_section_begin owner=(\S+) kind=code',t)
  if begin:owner=begin[1];scopes.setdefault(owner,[]);continue
  if t.startswith('; zeropage_section_end '):owner=None;continue
  if not owner or not t or t.startswith(';'):continue
  if t.endswith(':'):targets[t[:-1]]=len(nodes)
  scopes[owner].append(len(nodes));nodes.append((raw,t,owner))
 incoming=[None]*len(nodes);queue=deque()
 def add(i,f):
  old=incoming[i];new=f if old is None else {k:v for k,v in old.items()if f.get(k)==v}
  if old is None or old!=new:incoming[i]=new;queue.append(i)
 for indices in scopes.values():add(indices[0],{})
 for i,(raw,t,scope)in enumerate(nodes):
  p=t.split(None,1)
  if p[0]in set(conditional)|{'jmp','jsr'}and len(p)==2 and p[1]in targets:
   j=targets[p[1]]
   if p[0]=='jsr'or nodes[j][2]!=scope:add(j,{})
 while queue:
  i=queue.popleft();f=dict(incoming[i]);raw,t,scope=nodes[i];p=t.split(None,1);op=p[0]
  if t.endswith(':'):pass
  elif op in {'rts','rti','brk'}:continue
  elif op in conditional:
   if len(p)!=2 or p[1]not in targets:continue
   k,v=conditional[op];j=targets[p[1]]
   if nodes[j][2]==scope and (k not in f or f[k]==v):add(j,dict(f,**{k:v}))
   if k in f and f[k]==v:continue
   f[k]=1-v
  elif op=='jmp':
   if len(p)==2 and p[1]in targets and nodes[targets[p[1]]][2]==scope:add(targets[p[1]],f)
   continue
  else:
   if op in writes:
    for k in writes[op]:f.pop(k,None)
    if op in {'clc','sec','clv','cld','sed','cli','sei'}:f[{'clc':'c','sec':'c','clv':'v','cld':'d','sed':'d','cli':'i','sei':'i'}[op]]=int(op in {'sec','sed','sei'})
   elif op not in pure:f={}
  if i+1<len(nodes)and nodes[i+1][2]==scope:add(i+1,f)
 redundant=[];folds=[];profile=next((p['actual_profile']for p in profiles if p['name']==name),{})
 # Instruction PCs from labels and a minimal independent fixed operand-width scan.
 pc=None
 for i,(raw,t,scope)in enumerate(nodes):
  if t.endswith(':'):pc=lab.get(t[:-1],pc);continue
  p=t.split(None,1);op=p[0];operand=p[1]if len(p)==2 else'';at=pc
  if pc is not None:
   if op in conditional:pc+=2
   elif not operand or operand=='a':pc+=1
   elif operand.startswith('#'):pc+=2
   elif operand.startswith('('):pc+=2 if operand.endswith(',y')or operand.endswith(',x)')else 3
   else:
    ref=operand.removeprefix('@w ').split(',')[0];m=re.fullmatch(r'(\w+)(?:([+-]\d+))?',ref);value=lab.get(m[1],99999)+int(m[2]or'0')if m else int(ref[1:],16)if re.fullmatch(r'\$[0-9a-fA-F]+',ref)else 99999;pc+=3 if operand.startswith('@w ')or value>=256 else 2
  if op in conditional and incoming[i]is not None:
   k,v=conditional[op]
   if k in incoming[i]:folds.append(dict(raw=raw,line=t,owner=scope,pc=at,taken=incoming[i][k]==v,visits=profile.get(str(at),{}).get('visits',0)))
  if op in {'clc','sec','clv','cld','sed','cli','sei'}:
   key={'clc':'c','sec':'c','clv':'v','cld':'d','sed':'d','cli':'i','sei':'i'}[op];value=int(op in {'sec','sed','sei'})
   if incoming[i]is not None and incoming[i].get(key)==value:
    visits=profile.get(str(at),{}).get('visits',0);redundant.append(dict(raw=raw,line=t,owner=scope,pc=at,visits=visits,cycles=visits*2))
 rows.append(dict(name=name,redundant=redundant,foldable_branches=folds,renderer_cycles=sum(r['cycles']for r in redundant)));print(name,len(redundant),rows[-1]['renderer_cycles'],'branch folds',folds,[(r['line'],r['owner'],r['visits'])for r in redundant if r['visits']],flush=True)
(w/'flag-probe.json').write_text(json.dumps(dict(status='read-only opportunity probe; no target change',rows=rows),indent=2)+'\n')
