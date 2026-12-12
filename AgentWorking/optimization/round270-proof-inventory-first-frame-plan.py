import json,subprocess,os
from pathlib import Path
w=Path('build/opt-after/round270');out=w/'source-proof';out.mkdir(exist_ok=True);tasks=json.load(open(w/'binding-proof.json'))['rows'];s=Path('build/opt-after/round222/source-proof/inventory.zig').read_text();helper=s[s.index('\nfn inventory('):s.index('\npub fn main(init:std.process.Init)!void {')];raw=Path('src/cli.zig').read_text()+helper+'\npub fn main(init:std.process.Init)!void {\n'
for r in tasks:raw+='try inventory(init,'+json.dumps(r['source'])+','+json.dumps(str(out/(r['name']+'.json')))+',2049,'+str(2049+Path(r['before']).stat().st_size-2)+');\n'
raw+='}\n';(out/'inventory.zig').write_text(raw);shim=Path('src/.r270_inventory.zig');assert not shim.exists();shim.write_text(raw)
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','run',str(shim),'-lc','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve())],capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(out/'inventory.log').write_text(q.stdout+q.stderr);q.check_returncode()
finally:shim.unlink()
print('Fresh full original application bodies/types/layouts/options archived',flush=True)
