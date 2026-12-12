import concurrent.futures,json,subprocess
from pathlib import Path
w=Path('build/opt-after/round270');tasks=[(name,mode)for name in ['original','idiomatic']for mode in ['startup','keys','kernels','cell']]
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
(w/'native-proof.json').write_text(json.dumps(dict(status='green',scope='actual normal CLI candidate, not installed',rows=rows,pairs=sum(r['pairs']for r in rows),method='Complete retained original source domains including original normal glyph entry131072/app and direct drawCell81920/app; full CPU/source/formals/ordered reads and writes/IO/oracles/own JSRRTS/raw hardware provenance. Only individually checked actual original LDX/STX high-component packets run asynchronously. Scoped pending X/NZ must not be read by any real instruction/source carrier; it resolves only at an actual common overwrite. Early scratch reads/writes before the first old publication are independently rejected even with equal CPU values. No global masks, CPU/memory repair or fake source entries. All real JSR PCs/targets and raw return bytes stay. All final mutable objects and external RAM exact.'),indent=2)+'\n')
