"""Bind research target execution to final production; all24 profiles retained."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round204');old=json.loads((w/'probe/corpus-after.json').read_text());new=json.loads((w/'corpus-after.json').read_text());tasks=[(s,old[s]['artifact'],new[s]['artifact'])for s in old]
a=json.loads((w/'probe/profile-builds.json').read_text());b=json.loads((w/'profile-builds.json').read_text())
for x,y in zip(a,b,strict=True):assert(x['compiler'],x['workload'],x['source_sha256'])==(y['compiler'],y['workload'],y['source_sha256']);tasks.append((x['source'],x['artifact'],y['artifact']))
rows=[];files=[Path(__file__),w/'zp64c-prototype',w/'zp64c-after',w/'host-final.log']
for source,a,b in tasks:
 for ext in('','.asm','.labels'):
  x,y=Path(a+ext),Path(b+ext);assert x.read_bytes()==y.read_bytes(),(source,ext);files.extend([x,y])
 paths=[Path(p+'.zpmap.json')for p in(a,b)];maps=[json.loads(p.read_text())for p in paths]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1],(source,'map');files+=paths;rows.append(dict(source=source,prototype=a,production=b,prg_sha256=digest(b)))
assert len(rows)==369
(w/'final-emission.json').write_text(json.dumps(dict(status='green',artifacts=369,compiler_source_prototype_sha256=digest(w/'zp64c-prototype'),compiler_production_sha256=digest(w/'zp64c-after'),rows=rows,method='All345 corpus and24 profile outputs bind exact prototype/production PRG/ASM/labels/maps except output path. New production uses a mode enum and shared closed proof helpers with unchanged early/real modes. Full production host execution supplies real dependency sidecars; only the changed225-case profile is freshly timed, with23 unchanged profiles transferring prior timings through exact targets.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print('369 prototype/production target bindings exact')
