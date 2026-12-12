"""Exact target binding across research and production compilers."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round203');old=json.loads((w/'probe/corpus-after.json').read_text());new=json.loads((w/'corpus-after.json').read_text());tasks=[(s,old[s]['artifact'],new[s]['artifact'],'initial-host-prototype')for s in old]
a=json.loads((w/'byte-canonical/byte-builds.json').read_text());b=json.loads((w/'byte-production/byte-builds.json').read_text())
for x,y in zip(a,b,strict=True):assert(x['compiler'],x['workload'],x['source_sha256'])==(y['compiler'],y['workload'],y['source_sha256']);tasks.append((x['source'],x['artifact'],y['artifact'],'canonical-source-prototype'))
for r in json.loads((w/'production-profile-emissions.json').read_text())['rows']:tasks.append((r['source'],r['before'],r['after'],'unchanged-R202-profile'))
rows=[];files=[Path(__file__),w/'zp64c-prototype-initial',w/'zp64c-prototype',w/'zp64c-after',w/'host-final.log',w/'production-profile-emissions.json']
for source,a,b,origin in tasks:
 for ext in('','.asm','.labels'):
  x,y=Path(a+ext),Path(b+ext);assert x.read_bytes()==y.read_bytes(),(source,ext);files.extend([x,y])
 paths=[Path(p+'.zpmap.json')for p in(a,b)];maps=[json.loads(p.read_text())for p in paths]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1],(source,'map');files+=paths;rows.append(dict(source=source,prototype=a,production=b,origin=origin,prg_sha256=digest(b)))
assert len(rows)==369
(w/'final-emission.json').write_text(json.dumps(dict(status='green',artifacts=369,compiler_initial_host_sha256=digest(w/'zp64c-prototype-initial'),compiler_source_prototype_sha256=digest(w/'zp64c-prototype'),compiler_production_sha256=digest(w/'zp64c-after'),rows=rows,method='Exact PRG/ASM/labels and full maps except output path bind345 initial-host-prototype outputs and4 canonical byte-source-prototype outputs to final production. Original20 R202 profiles are also exact final emissions, so saved timing/memory transfers without fresh native call claims. The third source domain executes a real production image directly. Full production host execution uses actual dependency sidecars.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print('369 target bindings exact, including original20 profiles')
