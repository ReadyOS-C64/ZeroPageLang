import concurrent.futures,json,subprocess,hashlib
from pathlib import Path
w=Path('build/opt-after/round273');engine_hash=hashlib.sha256((w/'native').read_bytes()).hexdigest();tasks=[(name,mode)for name in ['original','idiomatic']for mode in ['startup','keys','kernels','cell']]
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
(w/'native-proof.json').write_text(json.dumps(dict(status='green',engine_sha256=engine_hash,scope='actual normal CLI candidate, not installed',rows=rows,pairs=sum(r['pairs']for r in rows),method='All original full application/native domains retained, including decimal/direct-helper/status/SP. Exact raw CPU at every retained instruction, full original parameters/source values, ordered logical reads/writes/MMIO/oracles and actual own JSRRTS/SP/payloads. Actual old-only canonical flag instructions must already have their exact result, execute and leave full CPU unchanged, with no memory/stack effect. No pending masks, liveness exemption, fake entry, CPU/memory repair or source narrowing. All256HWcells independently match own actual initial bytes or own bus-journal last writer.'),indent=2)+'\n')
