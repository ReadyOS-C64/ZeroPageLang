"""Bind the measured development outputs to final test-only source revision."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round247');out=w/'final-targets';out.mkdir(exist_ok=True);tasks=[]
for row in json.load(open(w/'after/measurements.json'))['rows']:tasks.append(dict(name=row['compiler']+'-'+row['workload'],source=row['source'],artifact=row['artifact'],measurement=row['measurement']))
for row in json.load(open(w/'benchmark-builds.json'))['rows']:
 tasks.append(dict(name='paired-'+row['workload']+'-'+row['abi'],source=row['source'],artifact=row['phases']['after']['artifact']))
assert len(tasks)==34;rows=[];files=[Path(__file__),w/'compiler-build-evidence.json',w/'compiler-development-build-evidence.json',w/'zp64c-after',w/'after/measurements.json',w/'benchmark-measurements.json']
for r in tasks:
 artifact=out/(r['name']+'.prg');q=subprocess.run([str(w/'zp64c-after'),'compile',r['source'],'-o',str(artifact)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));log=Path(str(artifact)+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode()
 for s in('','.asm','.labels'):assert Path(r['artifact']+s).read_bytes()==Path(str(artifact)+s).read_bytes(),(r['name'],s)
 maps=[json.load(open(str(p)+'.zpmap.json'))for p in(r['artifact'],artifact)]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1];rows.append(dict(name=r['name'],source=r['source'],source_sha256=sha(r['source']),measurement_artifact=r['artifact'],final_artifact=str(artifact),prg_sha256=sha(artifact)));files.extend([log,*[Path(str(p)+s)for p in(r['artifact'],artifact)for s in('','.asm','.labels','.zpmap.json')]])
(w/'final-binding-proof.json').write_text(json.dumps(dict(status='green',compiler_sha256=sha(w/'zp64c-after'),measured_development_compiler_sha256=json.load(open(w/'compiler-development-build-evidence.json'))['binary_sha256'],exact_final_emissions=34,rows=rows,method='Only test-isolation changed after measured production build. Every measured34complete original profile/paired target re-emitted exact PRG/asm/labels/full normalized map by final checked source-bound normal CLI. Existing native/Peddle results transfer by exact images, never counted fresh. Full host/unit/section final compiler rerun separately.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('Final compiler bound to34exact measured targets',flush=True)
