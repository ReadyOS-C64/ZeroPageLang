import json,os,subprocess,shutil,hashlib
from pathlib import Path
w=Path('build/opt-after/round271');out=w/'applications';out.mkdir(exist_ok=True);rows=[]
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
for name,source in [('spreadsheet','sampleapps/spreadsheet/standalone.zp64'),('tictactoe_original','sampleapps/tictactoe/tictactoe.zp64'),('tictactoe_idiomatic','sampleapps/tictactoe/tictactoe_idiomatic.zp64')]:
 old=out/(name+'-before.prg');new=out/(name+'-after.prg');saved=Path('build/opt-after/round270/applications')/(name+'-after.prg')
 for suffix in ('','.asm','.labels','.zpmap.json','.log'):shutil.copy2(str(saved)+suffix,str(old)+suffix)
 p=subprocess.run([str(w/'zp64c-candidate'),'compile',source,'-o',str(new)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(new)+'.log').write_text(p.stdout+p.stderr);p.check_returncode();assert old.stat().st_size==new.stat().st_size
 if name=='spreadsheet':assert old.read_bytes()==new.read_bytes()
 else:
  text=Path(str(new)+'.asm').read_text();assert '; word recurrence inline owner=drawCell callee=pixelOffset growth=54 retained_entries=1' in text;assert '; loop word high argument owner=drawCell source=drawCell_base+1 target=zeropage_call_arg_0+1 count=9 bytes=0' in text;assert '; loop word recurrence owner=drawCell callee=pixelOffset count=9' in text
 rows.append(dict(name=name,source=source,source_sha256=sha(source),before=str(old),after=str(new),prg_bytes=new.stat().st_size));print(name,new.stat().st_size,'exact'if old.read_bytes()==new.read_bytes()else'changed',flush=True)
(w/'application-builds.json').write_text(json.dumps(dict(status='green',scope='normal checked ReleaseSafe candidate CLI, not installed',rows=rows,compiler_sha256=sha(w/'zp64c-candidate')),indent=2)+'\n')
