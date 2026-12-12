"""Freeze full prototype host/extra comparison against R207; not a shipped gain."""
import json,shutil,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import load_snapshot,snapshot
w=Path('build/opt-after/round212/host-prototype');_,before=load_snapshot(Path('AgentWorking/optimization/round211-after.jsonl'));extras=[]
for s,a in before.items():
 if 'cycles'in a:continue
 p=w/'extras'/(Path(s).stem+'.prg');p.parent.mkdir(parents=True,exist_ok=True);q=subprocess.run(['build/opt-after/round212/zp64c-prototype','compile',s,'-o',str(p)],capture_output=True);q.check_returncode();extras.append(s+'='+str(p))
after=snapshot(w/'host.log',extras);assert before.keys()<=after.keys(); assert len(after)==348
for r in after.values():
 p=Path(r['artifact']);new=w/'corpus-artifacts'/p.name;new.parent.mkdir(exist_ok=True)
 if p.is_relative_to('build/emu'):
  for ext in('','.asm','.labels','.zpmap.json'):shutil.copy2(str(p)+ext,str(new)+ext)
  r['artifact']=str(new)
changes={s:dict(bytes=b['prg_bytes']-before[s]['prg_bytes'],cycles=b.get('cycles',0)-before[s].get('cycles',0))for s,b in after.items()if s in before and (b['prg_sha256']!=before[s]['prg_sha256']or b.get('cycles')!=before[s].get('cycles'))}
for name,data in [('corpus-before.json',before),('corpus-after.json',after),('corpus-changes.json',changes)]:(w/name).write_text(json.dumps(data,indent=2)+'\n')
print('PROTOTYPE',len(changes),{k:sum(r[k]for r in changes.values())for k in('bytes','cycles')})
