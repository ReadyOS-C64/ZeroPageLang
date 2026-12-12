import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round213');rows=[]
def bind(a,b,source):
 for ext in('','.asm','.labels'):
  assert Path(str(a)+ext).read_bytes()==Path(str(b)+ext).read_bytes(),(a,b,ext)
 maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in(a,b)]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1];rows.append(dict(source=source,prototype=str(a),production=str(b),sha256={ext:digest(str(b)+ext)for ext in('','.asm','.labels','.zpmap.json')}))
profiles=json.loads((w/'production/profile-builds.json').read_text());probes={(r['compiler'],r['workload']):r for r in json.loads((w/'stage-combined/profile-builds.json').read_text())}
for r in profiles:bind(probes[r['compiler'],r['workload']]['artifact'],r['artifact'],r['source'])
(w/'production/bindings.json').write_text(json.dumps(dict(status='green',compiler_sha256=digest(w/'zp64c-after'),rows=rows),indent=2)+'\n');print(len(rows),'exact full-CLI prototype/production profile/family emissions')
