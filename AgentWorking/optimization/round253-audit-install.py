"""Atomically install exactly the frozen, checked candidate and verify outputs."""
import json,os,shutil,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round253');dest=Path('zig-out/bin/zp64c');old=sha(w/'zp64c-before');new=sha(w/'zp64c-after');assert sha(dest)==old
subprocess.run([sys.executable,str(w/'record.py'),'--check'],check=True)
bench=json.load(open(w/'benchmark-controls.json'))['rows'];wanted={'zeropage-real-call-static-leaf','zeropage-real-call-static-nested','zeropage-real-call-stack-leaf','zeropage-real-call-stack-nested','zeropage-static-leaf','zeropage-static-nested'}
selected=[dict(source=r['source'],artifact=r['artifact'])for r in bench if r['name']in wanted];assert len(selected)==6
selected.extend(dict(source=r['source'],artifact=r['artifact'])for r in bench if r['name'].startswith('paired-'))
selected.extend(dict(source=r['source'],artifact=r['after'])for r in json.load(open(w/'application-builds.json'))['rows'])
corpus=json.load(open(w/'production/corpus-after.json'))
for source in('tests/fixtures/emu/lang/pass/optimization_reference/mixed_induction.zp64','tests/fixtures/emu/lang/pass/optimization_reference/closed_affine_recurrence_stack.zp64'):selected.append(dict(source=source,artifact=corpus[source]['artifact']))
assert len(selected)==15
staged=dest.with_name('zp64c-r253.tmp');shutil.copy2(w/'zp64c-after',staged);assert sha(staged)==new;staged.replace(dest);rows=[];files={Path(__file__),dest,w/'zp64c-after'}
try:
 for i,row in enumerate(selected):
  folder=w/'installed-smoke'/str(i);folder.mkdir(parents=True,exist_ok=True);artifact=folder/'workload.prg';q=subprocess.run([str(dest),'compile',row['source'],'-o',str(artifact)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));log=folder/'compile.log';log.write_text(q.stdout+q.stderr);q.check_returncode()
  for suffix in('','.asm','.labels'):assert Path(row['artifact']+suffix).read_bytes()==Path(str(artifact)+suffix).read_bytes(),row['source']
  maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in(row['artifact'],artifact)]
  for m in maps:m['prg'].pop('path')
  assert maps[0]==maps[1];rows.append(dict(source=row['source'],reference=row['artifact'],installed_artifact=str(artifact)));files.update([log,*[Path(str(artifact)+suffix)for suffix in('','.asm','.labels','.zpmap.json')]])
 assert sha(dest)==new
 subprocess.run([sys.executable,str(w/'record.py'),'--check'],check=True)
except BaseException:
 shutil.copy2(w/'zp64c-before',staged);staged.replace(dest);raise
(w/'installation.json').write_text(json.dumps(dict(status='green',installed_sha256=new,previous_sha256=old,backup=str(w/'zp64c-before'),exact_installed_cli_emissions=15,rows=rows,method='Atomic promotion after final exact-source/unit/fullhost/assembler/native-image/history/36sourcecase/4planstep two-image normalIRQ-KERNAL binary/decimal VICE audits. Fifteen fresh installed normal CLI outputs match PRG/ASM/labels/full normalized maps: six original static/stack profiles, four matched ABI/arena source examples, three complete apps and two corpus controls. R253 shares actual private software-arena A/X/Y byte facts; three nested-stack contexts save5loaded bytes/6cycles per real handoff. Complete apps/static/paired controls exact R252; working/reserved/HW/ZP unchanged. Automatic rollback on any failure. No source/git/public ABI/arena policy mutation.',sha256={str(p):sha(p)for p in sorted(files)}),indent=2)+'\n');print('R253 installed',new,'fifteen exact normal CLI emissions green',flush=True)
