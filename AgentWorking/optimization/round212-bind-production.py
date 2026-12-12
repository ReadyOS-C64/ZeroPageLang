import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round212');rows=[]
def bind(a,b,source):
 for ext in('','.asm','.labels'):
  assert Path(str(a)+ext).read_bytes()==Path(str(b)+ext).read_bytes(),(a,b,ext)
 maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in(a,b)]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1];rows.append(dict(source=source,prototype=str(a),production=str(b),sha256={ext:digest(str(b)+ext)for ext in('','.asm','.labels','.zpmap.json')}))
profiles=json.loads((w/'production/profile-builds.json').read_text());probes={(r['compiler'],r['workload']):r for r in json.loads((w/'stage-prototype/profile-builds.json').read_text())}
for r in profiles:bind(probes[r['compiler'],r['workload']]['artifact'],r['artifact'],r['source'])
for r in json.loads((w/'families/proof.json').read_text())['rows']:
 p=w/'production/families'/(r['name']+'.prg');p.parent.mkdir(exist_ok=True);q=subprocess.run([str(w/'zp64c-after'),'compile',r['source'],'-o',str(p)],capture_output=True,text=True);q.check_returncode();bind(r['images'][1],p,r['source'])
(w/'production/bindings.json').write_text(json.dumps(dict(status='green',compiler_sha256=digest(w/'zp64c-after'),rows=rows),indent=2)+'\n');print(len(rows),'exact full-CLI prototype/production profile/family emissions')
