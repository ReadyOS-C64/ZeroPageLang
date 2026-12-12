import json,shutil,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import load_snapshot,snapshot,digest,host_measurements
sys.path.insert(0,'build/opt-after/round193');from contracts import verify
w=Path('build/opt-after/round193');meta,before=load_snapshot(Path('AgentWorking/optimization/round192-after.jsonl'));assert meta['compiler_sha256']==digest(w/'zp64c-before');extras=[]
for s,a in before.items():
 if 'cycles' in a:continue
 p=w/'extras'/(Path(s).stem+'.prg');p.parent.mkdir(exist_ok=True);r=subprocess.run([str(w/'zp64c-after'),'compile',s,'-o',str(p)],capture_output=True);assert r.returncode==0,r.stderr;extras.append(s+'='+str(p))
after=snapshot(w/'host-final.log',extras);assert before.keys()==after.keys() and len(before)==345
for a in after.values():
 p=Path(a['artifact'])
 if p.is_relative_to('build/emu'):
  dest=w/'artifacts'/p.name;dest.parent.mkdir(exist_ok=True)
  for suffix in('','.asm','.labels','.zpmap.json'):shutil.copy2(str(p)+suffix,str(dest)+suffix)
  a['artifact']=str(dest)
changes={};contracts={}
for s,a in before.items():
 b=after[s];assert a['input_sha256']==b['input_sha256'];contracts[s]=verify(a['artifact'],b['artifact'],source=Path(s));delta={'bytes':b['prg_bytes']-a['prg_bytes'],'cycles':b.get('cycles',0)-a.get('cycles',0)}
 if a['prg_sha256']!=b['prg_sha256'] or any(delta.values()):changes[s]=delta
 assert delta['bytes']<=0 and delta['cycles']<=0,(s,delta)
(w/'corpus-before.json').write_text(json.dumps(before,indent=2)+'\n');(w/'corpus-after.json').write_text(json.dumps(after,indent=2)+'\n');(w/'corpus-contracts.json').write_text(json.dumps(contracts,indent=2)+'\n');(w/'corpus-changes.json').write_text(json.dumps(changes,indent=2)+'\n');print(len(before),len(changes),{k:sum(v[k] for v in changes.values()) for k in('bytes','cycles')})
