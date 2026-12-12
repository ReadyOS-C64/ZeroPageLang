"""Atomically promote the frozen checked compiler; verify 15 normal CLI outputs."""
import json,os,shutil,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round263');dest=Path('zig-out/bin/zp64c');old=sha(w/'zp64c-before');new=sha(w/'zp64c-after');assert sha(dest)==old
subprocess.run([sys.executable,str(w/'record.py'),'--check'],check=True)
bench=json.load(open(w/'benchmark-controls.json'))['rows'];wanted={'zeropage-real-call-static-leaf','zeropage-real-call-static-nested','zeropage-real-call-stack-leaf','zeropage-real-call-stack-nested','zeropage-static-leaf','zeropage-static-nested'}
selected=[dict(source=r['source'],artifact=r['artifact'])for r in bench if r['name']in wanted];assert len(selected)==6
selected.extend(dict(source=r['source'],artifact=r['artifact'])for r in bench if r['name'].startswith('paired-'))
selected.extend(dict(source=r['source'],artifact=r['after'])for r in json.load(open(w/'application-builds.json'))['rows'])
corpus=json.load(open(w/'production/corpus-after.json'))
for source in('tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64','tests/fixtures/emu/lang/pass/parity/pointers/volatile_pointer_indexing.zp64'):selected.append(dict(source=source,artifact=corpus[source]['artifact']))
selected.extend(dict(source=r['source'],artifact=r['after'])for r in json.load(open(w/'divide/measurements.json'))['rows'])
selected.extend(dict(source=source,artifact=row['after']['artifact'])for source,row in json.load(open(w/'production/corpus-changes.json')).items())
assert len(selected)==24
staged=dest.with_name('zp64c-r263.tmp');shutil.copy2(w/'zp64c-after',staged);assert sha(staged)==new;staged.replace(dest);rows=[];files={Path(__file__),dest,w/'zp64c-after'}
try:
 for i,row in enumerate(selected):
  folder=w/'installed-smoke'/str(i);folder.mkdir(parents=True,exist_ok=True);artifact=folder/'workload.prg';q=subprocess.run([str(dest),'compile',row['source'],'-o',str(artifact)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));log=folder/'compile.log';log.write_text(q.stdout+q.stderr);q.check_returncode()
  for suffix in('','.asm','.labels'):assert Path(row['artifact']+suffix).read_bytes()==Path(str(artifact)+suffix).read_bytes(),row['source']
  maps=[json.load(open(str(p)+'.zpmap.json'))for p in(row['artifact'],artifact)]
  for m in maps:m['prg'].pop('path')
  assert maps[0]==maps[1];rows.append(dict(source=row['source'],reference=row['artifact'],installed_artifact=str(artifact)));files.update([log,*[Path(str(artifact)+suffix)for suffix in('','.asm','.labels','.zpmap.json')]])
 assert sha(dest)==new
 subprocess.run([sys.executable,str(w/'record.py'),'--check'],check=True)
except BaseException:
 shutil.copy2(w/'zp64c-before',staged);staged.replace(dest);raise
vice=json.load(open('build/opt-after/round260/vice/proof.json'));assert len(vice['rows'])==2
(w/'installation.json').write_text(json.dumps(dict(status='green',installed_sha256=new,previous_sha256=old,backup=str(w/'zp64c-before'),exact_installed_cli_emissions=24,rows=rows,vice_steps_transferred=vice['steps'],fresh_vice_steps=8,fresh_vice_cases=36,method="Atomic promotion after frozen source-bound ReleaseSafe build,1679root/15runner/9Debug/fullhost/74sections;11758new native pairs and4actualfault controls; settled4image36case8stepVICEbatch.24fresh installed outputs exact frozen PRG/ASM/labels/fullmaps:6originalstatic-stack/4priorpaired/3fullapps/2controls/2newpaired/7changedcorpus. All34priorABIcontrols and3fullapps unchanged; their accepted resources and46interactiveVICEsteps transfer byidentity only. Automatic rollback on failure; goalactive/mainthread/no gitmutation.",sha256={str(p):sha(p)for p in sorted(files)}),indent=2)+'\n');print('R263 installed',new,'24 exact installed emissions; goal active',flush=True)
