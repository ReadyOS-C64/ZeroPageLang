import json,os,subprocess,sys,shutil
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest
w=Path('build/opt-after/round246');prior=json.load(open('AgentWorking/optimization/round245-loop-capture-high.json'));archives=prior['source_archive'];assert len(archives)==117
for row in archives:assert sha(row['source'])==sha(row['archived_source'])==row['sha256']and input_digest(row['source'])==row['input_sha256']
reference=json.load(open('build/opt-after/round227/module-controls.json'));sidecars=[]
for p,h in reference['sha256'].items():
 if '/module-sidecars/'not in p:continue
 current=Path('build/emu')/Path(p).name;assert sha(current)==h,p;target=w/'module-sidecars'/current.name;target.parent.mkdir(exist_ok=True);shutil.copy2(current,target);sidecars.append(target)
assert len(sidecars)==818
rows=[]
(w/'applications').mkdir(exist_ok=True)
for name,source in [('spreadsheet','sampleapps/spreadsheet/standalone.zp64'),('tictactoe_original','sampleapps/tictactoe/tictactoe.zp64'),('tictactoe_idiomatic','sampleapps/tictactoe/tictactoe_idiomatic.zp64')]:
 old=w/'applications'/(name+'-before.prg');new=w/'applications'/(name+'-after.prg')
 saved=Path('build/opt-after/round245/applications')/(name+'-after.prg');accepted=json.load(open('build/opt-after/round245/production/corpus-after.json')).get(source)
 if accepted is not None:
  assert input_digest(source)==accepted['input_sha256']and sha(saved)==accepted['prg_sha256']
  for suffix in('','.asm','.labels','.zpmap.json','.log'):shutil.copy2(str(saved)+suffix,str(old)+suffix)
 for binary,artifact in[(w/'zp64c-before',old),(w/'zp64c-after',new)]:
  if artifact==old and artifact.exists():
   assert artifact.read_bytes()==Path('build/opt-after/round245/applications/'+name+'-after.prg').read_bytes();continue
  q=subprocess.run([str(binary),'compile',source,'-o',str(artifact)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(artifact)+'.log').write_text(q.stdout+q.stderr);q.check_returncode()
 assert old.stat().st_size==new.stat().st_size
 changed=old.read_bytes()!=new.read_bytes();assert changed==(name!='spreadsheet')
 rows.append(dict(name=name,source=source,source_sha256=sha(source),input_sha256=input_digest(source),before_mode='saved accepted R245 exact-source target'if accepted is not None else'fresh R245 CLI baseline for current complete source inputs',before=str(old),after=str(new),prg_bytes=new.stat().st_size,changed=changed))
 print(name,new.stat().st_size,'changed',changed,flush=True)
(w/'application-builds.json').write_text(json.dumps(dict(status='green',rows=rows,before_provenance='Saved accepted R245 Tic normal CLI outputs with exact source/dependency digests, not fresh compilation. Spreadsheet baseline freshly compiled saved R245 CLI because its prior dependency digest is not in corpus.',after_provenance='Fresh final ReleaseSafe normal CLI outputs, supported source/diagnostic/target equivalence separately checked against same-source Debug.'),indent=2)+'\n')
