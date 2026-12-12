import json,os,subprocess,shutil,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest
w=Path('build/opt-after/round257');out=w/'applications';out.mkdir(exist_ok=True);rows=[]
for name,source in [('spreadsheet','sampleapps/spreadsheet/standalone.zp64'),('tictactoe_original','sampleapps/tictactoe/tictactoe.zp64'),('tictactoe_idiomatic','sampleapps/tictactoe/tictactoe_idiomatic.zp64')]:
 old=out/(name+'-before.prg');new=out/(name+'-after.prg');saved=Path('build/opt-after/round256/applications')/(name+'-after.prg')
 for suffix in ('','.asm','.labels','.zpmap.json','.log'):shutil.copy2(str(saved)+suffix,str(old)+suffix)
 q=subprocess.run([str(w/'zp64c-after'),'compile',source,'-o',str(new)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(new)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();assert old.stat().st_size==new.stat().st_size;assert (old.read_bytes()!=new.read_bytes())==(name!='spreadsheet');rows.append(dict(name=name,source=source,source_sha256=sha(source),input_sha256=input_digest(source),before=str(old),after=str(new),prg_bytes=new.stat().st_size));print(name,new.stat().st_size,flush=True)
(w/'application-builds.json').write_text(json.dumps(dict(status='green',rows=rows,after_mode='fresh source-bound checked ReleaseSafe normal CLI',before_mode='saved accepted R256 normal CLI outputs'),indent=2)+'\n')
