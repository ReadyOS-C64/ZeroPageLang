"""Atomically promote the exact verified normal CLI, with installed output checks."""
import json,os,shutil,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round239');dest=Path('zig-out/bin/zp64c');old=sha(w/'zp64c-before');new=sha(w/'zp64c-after');assert sha(dest)==old
subprocess.run([sys.executable,str(w/'record.py'),'--check'],check=True)
profiles=json.load(open(w/'after/measurements.json'))['rows'];wanted={('zeropage-stack','nested'),('zeropage-default-stack','nested'),('zeropage-byte-stack','byte_nested'),('zeropage-real-call-stack','nested'),('zeropage-static','nested'),('zeropage-real-call-static','nested')};selected=[dict(source=r['source'],artifact=r['artifact'])for r in profiles if(r['compiler'],r['workload'])in wanted];assert len(selected)==6
for r in json.load(open(w/'benchmark-builds.json'))['rows']:selected.append(dict(source=r['source'],artifact=r['phases']['after']['artifact']))
for r in json.load(open(w/'application-builds.json'))['rows']:selected.append(dict(source=r['source'],artifact=r['after']))
corpus=json.load(open(w/'production/corpus-after.json'))
for source in('tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_width_compare.zp64','tests/fixtures/emu/lang/pass/optimization_reference/closed_affine_recurrence_stack.zp64'):selected.append(dict(source=source,artifact=corpus[source]['artifact']))
assert len(selected)==15
staged=dest.with_name('zp64c-r239.tmp');shutil.copy2(w/'zp64c-after',staged);assert sha(staged)==new;staged.replace(dest);assert sha(dest)==new
rows=[];files={Path(__file__),dest,w/'zp64c-after'}
try:
 for i,row in enumerate(selected):
  folder=w/'installed-smoke'/str(i);folder.mkdir(parents=True,exist_ok=True);artifact=folder/'workload.prg';q=subprocess.run([str(dest),'compile',row['source'],'-o',str(artifact)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));log=folder/'compile.log';log.write_text(q.stdout+q.stderr);q.check_returncode()
  for suffix in('','.asm','.labels'):assert Path(row['artifact']+suffix).read_bytes()==Path(str(artifact)+suffix).read_bytes(),row['source']
  maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in(row['artifact'],artifact)]
  for m in maps:m['prg'].pop('path')
  assert maps[0]==maps[1];rows.append(dict(source=row['source'],reference=row['artifact'],installed_artifact=str(artifact)));files.update([log,*[Path(str(artifact)+suffix)for suffix in('','.asm','.labels','.zpmap.json')]])
except BaseException:
 shutil.copy2(w/'zp64c-before',staged);staged.replace(dest);raise
(w/'installation.json').write_text(json.dumps(dict(status='green',installed_sha256=new,previous_sha256=old,backup=str(w/'zp64c-before'),exact_installed_cli_emissions=15,rows=rows,method='Atomic promotion after full current source/native/host/assembler/oneFullInteractiveNormalIRQVICE/frozen audits. Fifteen fresh exact installed CLI PRG/asm/labels/normalized maps: six convention/default/realcall profiles, allfour original matched ABI/arena benchmarks, with both stack forms improved, both unchanged original fullTic apps, unchanged Spreadsheet, mixed-width recursive stack and closed-affine stack source controls. Automatic rollback on failure. No source, git, module/DLL interface or declared arena policy mutation.',sha256={str(p):sha(p)for p in sorted(files)}),indent=2)+'\n');subprocess.run([sys.executable,str(w/'record.py'),'--check'],check=True);print('R239 installed',new,'fifteen exact normal CLI emissions green',flush=True)
