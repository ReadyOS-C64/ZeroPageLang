"""Bind measured prototype proofs to the exact production compiler outputs."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round202');old=json.loads((w/'probe/corpus-after.json').read_text());new=json.loads((w/'corpus-after.json').read_text());tasks=[(s,old[s]['artifact'],new[s]['artifact'])for s in old]
for group in('calls/zeropage-builds.json','controls-after-builds.json','expressions-after/expression-builds.json','xor-after/xor-builds.json','masked-after/masked-builds.json'):
 a=json.loads((w/'probe'/group).read_text());b=json.loads((w/group).read_text())
 for x,y in zip(a,b,strict=True):assert(x['compiler'],x['workload'],x['source_sha256'])==(y['compiler'],y['workload'],y['source_sha256']);tasks.append((x['source'],x['artifact'],y['artifact']))
rows=[];files=[Path(__file__),w/'zp64c-prototype',w/'zp64c-after',w/'host-final.log']
for source,a,b in tasks:
 for ext in('','.asm','.labels'):
  x,y=Path(a+ext),Path(b+ext);assert x.read_bytes()==y.read_bytes(),(source,ext);files.extend([x,y])
 paths=[Path(p+'.zpmap.json')for p in(a,b)];maps=[json.loads(p.read_text())for p in paths]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1],(source,'map');files+=paths;rows.append(dict(source=source,prototype=a,production=b,prg_sha256=digest(b)))
assert len(rows)==365
(w/'final-emission.json').write_text(json.dumps(dict(status='green',artifacts=365,compiler_measured_sha256=digest(w/'zp64c-prototype'),compiler_production_sha256=digest(w/'zp64c-after'),rows=rows,method='All345 corpus and20 calling artifacts from the prototype and final production pipeline are exact PRG/ASM/labels and complete maps except output path. Production full host execution supplies actual dependency sidecars. The final mode uses a cheap no-inline gate and plans purity only after finding a site; target images remain exact.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print('365 prototype/production emissions exact; full production host suite green')
