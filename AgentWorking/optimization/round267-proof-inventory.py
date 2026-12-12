"""Actual complete current frontend inventory; no optimizer permission metadata."""
import json,os,subprocess
from pathlib import Path
w=Path('build/opt-after/round267');out=w/'source-proof';out.mkdir(exist_ok=True);control=json.loads((w/'benchmark-controls.json').read_text());r=next(r for r in control['rows']if r['changed']);d=next(r for r in control['additional']if r['name']=='divide-stack');tasks=[dict(name='xor',source=r['source'],before=r['reference'],after=r['artifact']),dict(name='divide',source=d['source'],before=d['reference'],after=d['artifact'])]
s=Path('build/opt-after/round222/source-proof/inventory.zig').read_text();helper=s[s.index('\nfn inventory('):s.index('\npub fn main(init:std.process.Init)!void {')];raw=Path('src/cli.zig').read_text()+helper+'\npub fn main(init:std.process.Init)!void {\n'
for row in tasks:
 images=[Path(row[k])for k in ['before','after']];lo=min(int.from_bytes(p.read_bytes()[:2],'little')for p in images);hi=max(int.from_bytes(p.read_bytes()[:2],'little')+p.stat().st_size-2 for p in images);row['inventory']=str(out/(row['name']+'.json'));raw+='try inventory(init,'+json.dumps(row['source'])+','+json.dumps(row['inventory'])+','+str(lo)+','+str(hi)+');\n'
raw+='}\n';(out/'inventory.zig').write_text(raw);shim=Path('src/.r267_inventory.zig');assert not shim.exists();shim.write_text(raw)
try:
 p=subprocess.run(['../zeropage-tooling/bin/zig','run',str(shim),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(out/'inventory.log').write_text(p.stdout+p.stderr);p.check_returncode()
finally:shim.unlink()
(out/'tasks.json').write_text(json.dumps(tasks,indent=2)+'\n');print('Two complete original frontend/frame inventories generated',flush=True)
