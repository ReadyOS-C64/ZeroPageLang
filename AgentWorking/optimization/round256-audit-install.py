"""Atomically promote the frozen checked compiler; verify 15 normal CLI outputs."""
import json,os,shutil,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round256');dest=Path('zig-out/bin/zp64c');old=sha(w/'zp64c-before');new=sha(w/'zp64c-after');assert sha(dest)==old
subprocess.run([sys.executable,str(w/'record.py'),'--check'],check=True)
bench=json.load(open(w/'benchmark-controls.json'))['rows'];wanted={'zeropage-real-call-static-leaf','zeropage-real-call-static-nested','zeropage-real-call-stack-leaf','zeropage-real-call-stack-nested','zeropage-static-leaf','zeropage-static-nested'}
selected=[dict(source=r['source'],artifact=r['artifact'])for r in bench if r['name']in wanted];assert len(selected)==6
selected.extend(dict(source=r['source'],artifact=r['artifact'])for r in bench if r['name'].startswith('paired-'))
selected.extend(dict(source=r['source'],artifact=r['after'])for r in json.load(open(w/'application-builds.json'))['rows'])
corpus=json.load(open(w/'production/corpus-after.json'))
for source in('tests/fixtures/emu/lang/pass/optimization_reference/mixed_induction.zp64','tests/fixtures/emu/lang/pass/optimization_reference/closed_affine_recurrence_stack.zp64'):selected.append(dict(source=source,artifact=corpus[source]['artifact']))
assert len(selected)==15
staged=dest.with_name('zp64c-r254.tmp');shutil.copy2(w/'zp64c-after',staged);assert sha(staged)==new;staged.replace(dest);rows=[];files={Path(__file__),dest,w/'zp64c-after'}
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
vice=json.load(open(w/'vice/proof.json'));assert len(vice['rows'])==2
(w/'installation.json').write_text(json.dumps(dict(status='green',installed_sha256=new,previous_sha256=old,backup=str(w/'zp64c-before'),exact_installed_cli_emissions=15,rows=rows,vice_steps=vice['steps'],method=f"Atomic promotion after exact-source/unit/fullhost/assembler/native-image/history/focused-mode and two-full-app normalIRQ-KERNAL interactive VICE audits ({vice['steps']} successful plan steps). Fifteen fresh installed normal CLI outputs match PRG/ASM/labels/full normalized maps: six original static/stack profiles, four first-class matched ABI/arena examples, three complete apps and two corpus controls. R256 reduces renderer cycles4.8233/4.7794% at unchanged loaded PRGs and working bytes; new pass decimal-safe; previous R255 fallback cost stays recorded; physical helper interfaces/source formals/arenas/ZP and all control histories preserved. Automatic rollback on failure. Goal active, main thread only, no git mutation.",sha256={str(p):sha(p)for p in sorted(files)}),indent=2)+'\n');print('R256 installed',new,'15 exact installed emissions; goal active',flush=True)
