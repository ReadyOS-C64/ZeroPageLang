"""Bind final guarded compiler to measured targets and actual unchanged call sites."""
import json,re,subprocess,sys,os
from pathlib import Path
sys.path.insert(0,'scripts')
from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round248');binding=json.load(open(w/'binding-proof.json'));rows=[];bound=[]
env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
for task in binding['rows']:
 name=task['name'];new=Path(task['artifact']);bound.append(dict(name=name,final=str(new),sha256=sha(new)))
 before=Path(task['before_artifact']);after=new;inv=json.load(open(w/'inventory'/(name+'.json')))
 texts=[Path(str(p)+'.asm').read_text()for p in(before,after)];maps=[json.load(open(str(p)+'.zpmap.json'))for p in(before,after)]
 extents=[[(s['owner'],s['kind'],None if s['kind']=='code'else s['size'])for s in m['sections']]for m in maps];assert extents[0]==extents[1]
 meta=re.search(r'; static recurrence prefix owner=(\w+) callee=(\w+) counter=(\w+) state=(\w+) count=(\w+) minimum=4 preserve_y=(\d+)',texts[1]);assert meta
 owner,helper,counter,state,count,y=meta.groups();assert inv['plans'][next(i for i,p in enumerate(inv['plans'])if p['function_name']==helper)]['policy']=='static'
 calls=[]
 for phase,p,text in zip(('before','after'),(before,after),texts):
  lines=[];targets=[]
  for raw in text.splitlines():
   if raw.strip().startswith('jsr '):lines.append('zeropage_r248_call_'+str(len(targets))+':');targets.append(raw.strip()[4:])
   lines.append(raw)
  folder=w/'call-bindings';folder.mkdir(exist_ok=True);source=folder/(name+'-'+phase+'.asm');source.write_text('\n'.join(lines)+'\n');image=folder/(name+'-'+phase+'.prg');labs=Path(str(image)+'.labels')
  q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(labs),'-o',str(image),str(source)],capture_output=True,text=True);Path(str(image)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();assert image.read_bytes()==p.read_bytes()
  marked=labels(labs);original=labels(Path(str(p)+'.labels'));raw=p.read_bytes();current=[]
  for i,target in enumerate(targets):
   pc=marked['zeropage_r248_call_'+str(i)];at=pc-0x801+2;assert raw[at]==0x20;address=int.from_bytes(raw[at+1:at+3],'little');assert address==original[target];current.append(dict(target=target,pc=pc,address=address,id=i+1))
  calls.append(current)
 assert [r['target']for r in calls[0]]==[r['target']for r in calls[1]]
 # The retained helper code is byte-for-byte unchanged, including the full ABI.
 def helper_lines(text):return text.split(helper+':\n',1)[1].split('; zeropage_section_end owner=function:'+helper+' kind=code',1)[0]
 assert helper_lines(texts[0])==helper_lines(texts[1])
 if task['workload']=='nested':
  child='workload_mix'
  for text in texts:assert '    jsr '+child+'\n'in text
  def child_lines(text):return text.split(child+':\n',1)[1].split('; zeropage_section_end owner=function:'+child+' kind=code',1)[0]
  assert child_lines(texts[0])==child_lines(texts[1])
 growth=after.stat().st_size-before.stat().st_size;assert 0<growth<=256
 rows.append(dict(name=name,source=task['source'],before=str(before),after=str(after),owner=owner,helper=helper,counter=counter,state=state,count=count,y=int(y),actual_calls=calls,prg_growth=growth,full_helper_code_unchanged=True,data_extents_exact=True))
assert len(bound)==len(rows)==2
(w/'emission-proof.json').write_text(json.dumps(dict(status='green',compiler_sha256=sha(w/'zp64c-after'),provenance='Exact final source-bound normal CLI builds; shared original AST/stage bound independently. No prototype target or narrowed source.',bound_targets=bound,rows=rows),indent=2)+'\n')
print('2 final configured-static normal targets bound; complete helper trees and call sites verified',flush=True)
