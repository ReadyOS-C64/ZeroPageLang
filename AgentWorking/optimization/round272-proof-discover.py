import json,subprocess,os,hashlib,difflib
from pathlib import Path
w=Path('build/opt-after/round272');old=json.load(open('build/opt-after/round271/installation.json'));rows=[];sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
for i,r in enumerate(old['rows']):
 dest=w/'current-emissions'/str(i)/'workload.prg';dest.parent.mkdir(parents=True,exist_ok=True);q=subprocess.run([str(w/'zp64c-candidate'),'compile',r['source'],'-o',str(dest)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(dest)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();before=r['installed_artifact'];changed=Path(before).read_bytes()!=dest.read_bytes();row=dict(name=r['name'],source=r['source'],before=before,after=str(dest),changed=changed,prg_bytes=[Path(before).stat().st_size,dest.stat().st_size],source_sha256=sha(r['source']))
 if changed:
  a=Path(before+'.asm').read_text().splitlines();b=Path(str(dest)+'.asm').read_text().splitlines();(dest.parent/'change.diff').write_text('\n'.join(difflib.unified_diff(a,b,fromfile=before,tofile=str(dest)))+'\n')
 else:
  for suffix in('.asm','.labels'):assert Path(before+suffix).read_bytes()==Path(str(dest)+suffix).read_bytes()
  maps=[json.load(open(str(p)+'.zpmap.json'))for p in[before,dest]]
  for m in maps:m['prg'].pop('path')
  assert maps[0]==maps[1]
 rows.append(row);print(i,r['name'],row['prg_bytes'],'changed'if changed else'exact',flush=True)
(w/'discovery.json').write_text(json.dumps(dict(status='green',rows=rows,compiler_sha256=sha(w/'zp64c-candidate')),indent=2)+'\n')
