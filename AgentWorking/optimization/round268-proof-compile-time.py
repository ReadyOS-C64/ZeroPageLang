import json,os,subprocess,time,statistics,hashlib
from pathlib import Path
w=Path('build/opt-after/round268');sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest();folder=w/'compile-time';folder.mkdir(exist_ok=True);binding=json.load(open(w/'binding-proof.json'))['rows'];bench=json.load(open(w/'benchmark-controls.json'))['rows'];tasks=[(r['name'],r['source'],r['before'],r['after'])for r in binding];control=next(r for r in bench if r['name']=='zeropage-byte-stack-byte_nested');tasks.append(('byte-nested-control',control['source'],control['reference'],control['artifact']));compilers=dict(before=Path('zig-out/bin/zp64c'),after=w/'zp64c-after');hashes={k:sha(p)for k,p in compilers.items()};rows=[]
for name,source,old,new in tasks:
 samples={p:[]for p in compilers}
 for repeat in range(5):
  for phase in (['before','after']if repeat%2==0 else['after','before']):
   dest=folder/(name+'-'+phase+'.prg');start=time.perf_counter();p=subprocess.run([str(compilers[phase]),'compile',source,'-o',str(dest)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));elapsed=time.perf_counter()-start;p.check_returncode();assert dest.read_bytes()==Path(old if phase=='before'else new).read_bytes();samples[phase].append(elapsed)
 rows.append(dict(name=name,source=source,samples_seconds=samples,medians_seconds={p:statistics.median(v)for p,v in samples.items()}));print(name,rows[-1]['medians_seconds'],flush=True)
assert all(sha(compilers[k])==h for k,h in hashes.items());(w/'compile-time.json').write_text(json.dumps(dict(status='green',compiler_sha256=hashes,rows=rows,method='Five alternating normal CLI+assembler calls per phase, with exact target image checks; host timings remain separate from target cycle improvements. No host speed claim, Other verification work was running concurrently so local scheduling noise is possible.'),indent=2)+'\n')
