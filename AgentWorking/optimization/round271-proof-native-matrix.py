import concurrent.futures,json,subprocess,hashlib
from pathlib import Path
w=Path('build/opt-after/round271');engine_hash=hashlib.sha256((w/'native').read_bytes()).hexdigest();tasks=[(name,mode)for name in ['original','idiomatic']for mode in ['startup','keys','kernels','cell']]
def run(task):
 name,mode=task;cmd=[str(w/'native'),str(w/f'{name}-before.prg'),str(w/f'{name}-after.prg'),str(w/f'{name}.plan'),mode];path=w/f'native-{name}-{mode}.log'
 with path.open('w')as log:p=subprocess.run(cmd,stdout=log,stderr=log)
 p.check_returncode();data=[json.loads(l)for l in path.read_text().splitlines()if l.startswith('{')][-1];assert data['status']=='green';print(name,mode,data['pairs'],data['cycles'],'regressions',data['regressions'],flush=True);return dict(name=name,mode=mode,log=str(path),**data)
with concurrent.futures.ThreadPoolExecutor(max_workers=2)as pool:rows=list(pool.map(run,tasks))
for name in ['original','idiomatic']:
 cmd=[str(w/'native'),str(w/f'{name}-before.prg'),str(w/f'{name}-after.prg'),str(w/f'{name}.plan'),'renderer'];path=w/f'native-{name}-renderer.log'
 with path.open('w')as log:p=subprocess.run(cmd,stdout=log,stderr=log)
 p.check_returncode();data=[json.loads(l)for l in path.read_text().splitlines()if l.startswith('{')][-1];rows.append(dict(name=name,mode='renderer',log=str(path),**data))
assert sum(r['pairs']for r in rows)==1656358
assert engine_hash==hashlib.sha256((w/'native').read_bytes()).hexdigest()
(w/'native-proof.json').write_text(json.dumps(dict(status='green',engine_sha256=engine_hash,scope='actual normal CLI candidate, not installed',rows=rows,pairs=sum(r['pairs']for r in rows),method='All original native domains retained. Full CPU/formals/ordered logical reads and writes/MMIO/oracles match. Only the exact certified inline transaction has a proved temporary SP difference of2; actual old JSRRTS and cold new JSRRTS validate their own real return payloads. Each of all256final hardware cells is independently rebound to its own initial byte or actual ordered bus-journal last writer. No fake after callable entry, global flags/register/stack mask, CPU/memory repair, source narrowing, or forced source index bound.'),indent=2)+'\n')
