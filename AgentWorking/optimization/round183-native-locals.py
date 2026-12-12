import json,os,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
from support import pair,check,w,n
sys.path.insert(0,'scripts')
from optimization_report import digest
rows=[];files=[Path(__file__),n/'compare.cpp',n/'compare',w/'zp64c-before',w/'zp64c-after'];env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
for profile,prefixes in (('known',[0]),('relative',[0,4]),('exported',[0,7,127,193])):
 original=Path('build/opt-after/round182/native')/('locals-'+profile+'.zp64');fixed=n/('locals-'+profile+'.zp64');fixed.write_text(original.read_text());files.extend((original,fixed));assert digest(original)==digest(fixed)
 main='export fn main() void {const input:*volatile u16=@ptrFromInt(0xc100);_=root(input.*);'+('_=relay(input.*);'if profile!='known'else'')+'}\n'
 runtime=n/('locals-runtime-'+profile+'.zp64');runtime.write_text(fixed.read_text().split('export fn main()')[0]+main)
 images=[]
 for phase in ('before','after'):
  compiler=w/('zp64c-'+phase)
  old=n/('locals-'+profile+'-'+phase+'.prg');r=subprocess.run([str(compiler),'compile',str(fixed),'-o',str(old)],env=env,capture_output=True,text=True);assert r.returncode==0,r.stderr;files.extend(Path(str(old)+suffix)for suffix in('','.asm','.labels','.zpmap.json'))
  if phase=='before':assert digest(old)==digest(Path('build/opt-after/round182/native')/('locals-'+profile+'-after.prg'))
  p=n/('locals-runtime-'+profile+'-'+phase+'.prg');r=subprocess.run([str(compiler),'compile',str(runtime),'-o',str(p)],env=env,capture_output=True,text=True);assert r.returncode==0,r.stderr;images.append(p)
 bundle=pair('locals-runtime-'+profile,runtime,images);files+=bundle['files'];assert 'local'not in bundle['selected']
 if profile=='relative':assert all(next(f for f in m['frames']if f['name']=='relay')['size']+2==4 for m in bundle['metadata'])
 if profile=='exported':assert not any(m['private_frames_and_image']for m in bundle['metadata'])and images[0].read_bytes()==images[1].read_bytes()
 for prefix in prefixes:
  proof,paths=check('locals-runtime-'+profile+'-'+str(prefix),images,bundle,[l['root']for l in bundle['labels']],[l['root_value']for l in bundle['labels']],10,257,prefix);files+=paths
  rows.append(dict(profile=profile,prefix=prefix,observed=proof));print(profile,prefix,proof,flush=True)
(n/'locals-proof.json').write_text(json.dumps(dict(status='green',paired_calls=sum(r['observed']['cases']for r in rows),rows=rows,method='Runtime-volatile input variants make every word argument source-reachable for exhaustive private calls. Known prefix zero; relative zero/four derived from actual relay plus saved link; exported zero/seven/127/193 controls retain arbitrary callers and identical images. Original fixed-input sources/images are retained and before images reproduce R173; actual-main proof executes those original programs separately. Each compiler is paired on identical variant source. All source locals, parameters, writes, raw callee state, returns, links, ownership, caller canaries and ordinary RAM checked without weakening the native comparator.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
