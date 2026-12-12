import json,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
from support import pair,check,w,n
sys.path.insert(0,'scripts')
from optimization_report import digest
files=[Path(__file__),n/'compare.cpp',n/'compare',w/'zp64c-before',w/'zp64c-after'];rows=[]
for profile,paths in(('primary',[Path('build/opt-after/round184/calls/zeropage-builds.json'),w/'calls/zeropage-builds.json']),('default',[w/'controls-before-builds.json',w/'controls-after-builds.json']),('expression-chain',[Path('build/opt-after/round184/expressions-after/expression-builds.json'),w/'expressions-after/expression-builds.json'])):
 manifests=[json.loads(p.read_text())for p in paths];files+=paths
 for a,b in zip(*manifests,strict=True):
  assert(a['compiler'],a['workload'],a['source_sha256'])==(b['compiler'],b['workload'],b['source_sha256'])
  assert a['compiler_sha256']==digest(w/'zp64c-before')and b['compiler_sha256']==digest(w/'zp64c-after')
  images=[Path(x['artifact'])for x in(a,b)]
  for p,x in zip(images,(a,b),strict=True):assert digest(p)==x['files']['workload.prg']
  source=Path(a['source']);assert digest(source)==a['source_sha256']
  name=profile+'-'+a['compiler']+'-'+a['workload'];bundle=pair(name,source,images);files+=bundle['files']
  proof,paths=check(name,images,bundle,[l['benchmark']for l in bundle['labels']],[0,0],('branch','leaf','nested').index(a['workload']));files+=paths
  assert proof['cycles'][1]<=proof['cycles'][0]
  rows.append(dict(profile=profile,compiler=a['compiler'],workload=a['workload'],selected=bundle['selected'],observed=proof));print(name,proof,flush=True)
(n/'proof.json').write_text(json.dumps(dict(status='green',paired_calls=sum(r['observed']['cases']for r in rows),rows=rows,method='Fourteen actual benchmark profiles, every word seed at count one plus sixteen edge seeds at all byte counts. Independent integer oracles; exact final A/X/Y/P/SP, ordered ports, resident storage and ordinary RAM outside images/inactive hardware stack (the additional strong engine separately checks every hardware byte/bus event). Source frame plans are independently generated from the identical R179/R180 planners. Matching activation sequences compare typed parameter values at entry, all writes to live source slots, initialized source cells at return, and declared return values. Every software-arena write must be covered by an actual allocated frame or verified saved-FP link. Final dead-frame differences require actual owned writes; caller prefixes and untouched arena bytes remain exact. Software state restores and hardware/software peaks cannot grow. D-clear source ABI',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
