"""Atomically promote the exact final normal compiler after frozen checks."""
import json,os,shutil,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round230');dest=Path('zig-out/bin/zp64c');old=sha(w/'zp64c-before');new=sha(w/'zp64c-after');assert sha(dest)==old
subprocess.run([sys.executable,str(w/'record.py'),'--check'],check=True)
profiles=json.load(open(w/'after/measurements.json'))['rows'];wanted={('zeropage-stack','nested'),('zeropage-default-stack','nested'),('zeropage-byte-stack','byte_nested'),('zeropage-real-call-stack','nested'),('zeropage-static','nested'),('zeropage-real-call-static','nested')};selected=[dict(source=r['source'],artifact=r['artifact'])for r in profiles if(r['compiler'],r['workload'])in wanted];assert len(selected)==6
for r in json.load(open(w/'benchmark-builds.json'))['rows']:selected.append(dict(source=r['source'],artifact=r['phases']['after']['artifact']))
for source,artifact in [('sampleapps/tictactoe/tictactoe_idiomatic.zp64',w/'applications/tictactoe_idiomatic-after.prg'),('sampleapps/tictactoe/tictactoe.zp64',w/'applications/tictactoe_original-after.prg'),('sampleapps/spreadsheet/standalone.zp64',w/'applications/spreadsheet-after.prg'),('build/opt-after/round228/word_packet.zp64',Path('build/opt-after/round228/word_packet-after.prg'))]:selected.append(dict(source=source,artifact=str(artifact)))
source='tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_width_compare.zp64';selected.append(dict(source=source,artifact=json.load(open(w/'production/corpus-after.json'))[source]['artifact']));assert len(selected)==15
staged=dest.with_name('zp64c-r230.tmp');shutil.copy2(w/'zp64c-after',staged);assert sha(staged)==new;staged.replace(dest);assert sha(dest)==new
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
(w/'installation.json').write_text(json.dumps(dict(status='green',installed_sha256=new,previous_sha256=old,backup=str(w/'zp64c-before'),exact_installed_cli_emissions=15,rows=rows,method='Atomic promotion of identical verified normal src/main.zig compiler after full source/native/host/assembler/batchedVICE/frozen audits. Fifteen fresh exact PRG/asm/labels/normalized-map emissions: six static/stack/default/realcall profiles, four retained matched ABI benchmark sources, both unchanged full Tic apps, exact spreadsheet, actual word-packet source and prior recursive mixed-stack fixture. Rollback on any failure.',sha256={str(p):sha(p)for p in sorted(files)}),indent=2)+'\n');subprocess.run([sys.executable,str(w/'record.py'),'--check'],check=True);print('R230 installed',new,'fifteen exact normal CLI emissions green',flush=True)
