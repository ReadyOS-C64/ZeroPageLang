import json,shutil,subprocess,sys,os
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import snapshot,input_digest
from run_call_calibration import sha
w=Path('build/opt-after/round247');out=w/'production';out.mkdir(exist_ok=True);before=json.load(open('build/opt-after/round246/production/corpus-after.json'));assert len(before)==356;extras=[]
assert 'host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'in(w/'host-final.log').read_text()
for source,row in before.items():
 assert sha(source)==row['source_sha256']and input_digest(source)==row['input_sha256'],source
 if'cycles'in row:continue
 artifact=out/'extras'/Path(row['artifact']).name;artifact.parent.mkdir(exist_ok=True);q=subprocess.run([str(w/'zp64c-after'),'compile',source,'-o',str(artifact)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(artifact)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();extras.append(source+'='+str(artifact))
after=snapshot(w/'host-final.log',extras);assert set(after)==set(before);changes={}
for source,row in after.items():
 assert row['input_sha256']==before[source]['input_sha256']and row['source_sha256']==before[source]['source_sha256'];p=Path(row['artifact']);target=out/'corpus-artifacts'/p.name;target.parent.mkdir(exist_ok=True)
 for suffix in('','.asm','.labels','.zpmap.json'):shutil.copy2(str(p)+suffix,str(target)+suffix)
 row['artifact']=str(target)
 if row['prg_sha256']!=before[source]['prg_sha256']or row.get('cycles')!=before[source].get('cycles'):changes[source]=dict(before=before[source],after=row)

for name,data in [('corpus-before.json',before),('corpus-after.json',after),('corpus-changes.json',changes)]:(out/name).write_text(json.dumps(data,indent=2)+'\n')
print('356 exact inputs; changed rows',[(s,r['before']['prg_bytes'],r['after']['prg_bytes'],r['before'].get('cycles'),r['after'].get('cycles'))for s,r in changes.items()],flush=True)
