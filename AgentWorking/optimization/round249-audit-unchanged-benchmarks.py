"""Fresh normal compilation binds unchanged controls to prior measured timings."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round249');prior=Path('build/opt-after/round248');tasks=[];rows=[]
prior_rows=json.load(open(prior/'benchmark-controls.json'))['rows']
pairs=json.load(open(prior/'benchmark-measurements.json'))['rows']
for r in prior_rows:
 if 'measurement'in r:measurement=r['measurement'];origin=str(prior/'after/measurements.json')
 else:
  kind,abi=r['name'].removeprefix('paired-').rsplit('-',1);measurement=next(row['measurement']for row in pairs if row['workload']==kind and row['abi']==abi and row['phase']=='after');origin=str(prior/'benchmark-measurements.json')
 tasks.append(dict(name=r['name'],source=r['source'],reference=r['artifact'],measurement=measurement,measurement_origin=origin))
assert len(tasks)==34
for r in tasks:
 artifact=w/'benchmark-controls'/(r['name']+'.prg');artifact.parent.mkdir(exist_ok=True);q=subprocess.run([str(w/'zp64c-after'),'compile',r['source'],'-o',str(artifact)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(artifact)+'.log').write_text(q.stdout+q.stderr);q.check_returncode()
 for suffix in('','.asm','.labels'):assert Path(str(artifact)+suffix).read_bytes()==Path(r['reference']+suffix).read_bytes(),(r['name'],suffix)
 maps=[json.load(open(str(p)+'.zpmap.json'))for p in(artifact,r['reference'])]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1],r['name'];rows.append(dict(r,artifact=str(artifact),source_sha256=sha(r['source']),prg_sha256=sha(artifact),exact=True));print(r['name'],'PRG/asm/labels/full map exact; prior timing retained',flush=True)
(w/'benchmark-controls.json').write_text(json.dumps(dict(status='green',rows=rows,compiler_sha256=sha(w/'zp64c-after'),fresh_timing_cases=0,prior_profile_timing_cases=7070,prior_paired_timing_cases=2048,method='34 fresh final normal CLI control emissions. All original full-width source/ABI/arena contexts retained, exact PRG/asm/labels/normalized complete maps against R248. Prior accepted timings/footprints and detailed regressions reused by image identity; no fresh Peddle timing claim for unchanged controls. Includes both static/stack matched examples and explicit-call/default/byte/expression profiles. Fresh native work targets changed complete applications.'),indent=2)+'\n')
