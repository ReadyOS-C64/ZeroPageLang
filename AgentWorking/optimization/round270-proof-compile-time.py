import json,subprocess,time,statistics,os,hashlib
from pathlib import Path
w=Path('build/opt-after/round270');sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest();apps=json.load(open(w/'application-builds.json'))['rows'];compilers=dict(before=Path('zig-out/bin/zp64c'),after=w/'zp64c-candidate');hashes={k:sha(p)for k,p in compilers.items()};rows=[];folder=w/'compile-time';folder.mkdir(exist_ok=True)
for row in apps:
 samples={p:[]for p in compilers}
 for repeat in range(5):
  for phase in(['before','after']if repeat%2==0 else['after','before']):
   image=folder/(row['name']+'-'+phase+'.prg');start=time.perf_counter();q=subprocess.run([str(compilers[phase]),'compile',row['source'],'-o',str(image)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));elapsed=time.perf_counter()-start;q.check_returncode();assert image.read_bytes()==Path(row[phase]).read_bytes();samples[phase].append(elapsed)
 rows.append(dict(name=row['name'],samples_seconds=samples,medians_seconds={k:statistics.median(v)for k,v in samples.items()}));print(row['name'],rows[-1]['medians_seconds'],flush=True)
assert all(sha(compilers[k])==v for k,v in hashes.items());(w/'compile-time.json').write_text(json.dumps(dict(status='green',compiler_sha256=hashes,rows=rows,method='Five alternating real normal CLI+assembler calls per compiler/application, exact target-image validation. Host timings separate from target gains; concurrent verification/scheduling noise prevents a host speed claim.'),indent=2)+'\n')
