"""Bind final guarded compiler to measured targets and actual unchanged call sites."""
import json,re,subprocess,sys,os
from pathlib import Path
sys.path.insert(0,'scripts')
from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round240');binding=json.load(open(w/'binding-proof.json'));rows=[];bound=[]
env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
for task in binding['rows']:
 name=task['name'];new=w/'final-targets'/(name+'.prg');new.parent.mkdir(exist_ok=True)
 q=subprocess.run([str(w/'zp64c-after'),'compile',task['source'],'-o',str(new)],env=env,capture_output=True,text=True);Path(str(new)+'.log').write_text(q.stdout+q.stderr);q.check_returncode()
 for suffix in ('','.asm','.labels'):
  assert Path(str(new)+suffix).read_bytes()==Path(task['artifact']+suffix).read_bytes(),(name,suffix)
 def normalized(path):
  j=json.load(open(path));j['prg'].pop('path');return j
 # Map provenance paths may differ; section structure and placement must match.
 assert normalized(str(new)+'.zpmap.json')==normalized(task['artifact']+'.zpmap.json')
 bound.append(dict(name=name,final=str(new),prototype=task['artifact'],sha256=sha(new)))
 if not task['changed']:continue
 before=Path(task['before_artifact']);after=new;inv=json.load(open(w/'inventory'/(name+'.json')))
 texts=[Path(str(p)+'.asm').read_text()for p in(before,after)];maps=[json.load(open(str(p)+'.zpmap.json'))for p in(before,after)]
 extents=[[(s['owner'],s['kind'],None if s['kind']=='code'else s['size'])for s in m['sections']]for m in maps];assert extents[0]==extents[1]
 meta=re.search(r'; stack recurrence prefix owner=(\w+) callee=(\w+) counter=(\w+) state=(\w+) count=(\w+) minimum=4 y=(\d+)',texts[1]);assert meta
 owner,helper,counter,state,count,y=meta.groups();assert inv['plans'][next(i for i,p in enumerate(inv['plans'])if p['function_name']==helper)]['policy']=='stack'
 calls=[]
 for phase,p,text in zip(('before','after'),(before,after),texts):
  lines=[];targets=[]
  for raw in text.splitlines():
   if raw.strip().startswith('jsr '):lines.append('zeropage_r240_call_'+str(len(targets))+':');targets.append(raw.strip()[4:])
   lines.append(raw)
  folder=w/'call-bindings';folder.mkdir(exist_ok=True);source=folder/(name+'-'+phase+'.asm');source.write_text('\n'.join(lines)+'\n');image=folder/(name+'-'+phase+'.prg');labs=Path(str(image)+'.labels')
  q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(labs),'-o',str(image),str(source)],capture_output=True,text=True);Path(str(image)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();assert image.read_bytes()==p.read_bytes()
  marked=labels(labs);original=labels(Path(str(p)+'.labels'));raw=p.read_bytes();current=[]
  for i,target in enumerate(targets):
   pc=marked['zeropage_r240_call_'+str(i)];at=pc-0x801+2;assert raw[at]==0x20;address=int.from_bytes(raw[at+1:at+3],'little');assert address==original[target];current.append(dict(target=target,pc=pc,address=address,id=i+1))
  calls.append(current)
 assert [r['target']for r in calls[0]]==[r['target']for r in calls[1]]
 # The retained helper code is byte-for-byte unchanged, including the full ABI.
 def helper_lines(text):return text.split(helper+':\n',1)[1].split('; zeropage_section_end owner=function:'+helper+' kind=code',1)[0]
 assert helper_lines(texts[0])==helper_lines(texts[1])
 assert after.stat().st_size-before.stat().st_size==130
 rows.append(dict(name=name,source=task['source'],before=str(before),after=str(after),owner=owner,helper=helper,counter=counter,state=state,count=count,y=int(y),actual_calls=calls,prg_growth=130,full_helper_code_unchanged=True,data_extents_exact=True))
assert len(bound)==34 and len(rows)==4
(w/'emission-proof.json').write_text(json.dumps(dict(status='green',compiler_sha256=sha(w/'zp64c-after'),prototype_compiler_sha256=sha(w/'zp64c-prototype'),prototype_difference='Final candidate additionally re-proves original source entries and RTS FP/SP bounds; not a test-only difference. All34 measured target images, labels and section maps independently match final normal compiler.',bound_targets=bound,rows=rows),indent=2)+'\n')
print('34 final normal compiler targets bound;4 retained complete helpers and call sites verified',flush=True)
