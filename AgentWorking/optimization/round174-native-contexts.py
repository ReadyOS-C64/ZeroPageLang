import json,os,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
from support import pair,check,w,n
sys.path.insert(0,'scripts')
from optimization_report import digest
original=Path('examples/benchmarks/calls/nested_stack.zp64');files=[Path(__file__),original,n/'compare.cpp',n/'compare',w/'zp64c-before',w/'zp64c-after'];rows=[]
text=original.read_text().replace('export fn main() void { benchmark(); }','fn relay(value:u16) callconv(.stack) void {benchmark();_=value;}\nexport fn main() void {benchmark();relay(1);}')
for profile in ('private','exported'):
 source=n/('contexts'+('-exported'if profile=='exported'else'')+'.zp64');source.write_text(text.replace('fn benchmark(', 'export fn benchmark(')if profile=='exported'else text)
 images=[]
 for phase in ('before','after'):
  p=n/('contexts-'+profile+'-'+phase+'.prg');r=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(source),'-o',str(p)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));assert r.returncode==0,r.stderr;images.append(p)
 if profile=='private':assert 'zeropage_byte_bound counter=workload_run_i high=0'in Path(str(images[1])+'.asm').read_text()
 bundle=pair('contexts-'+profile,source,images);files+=bundle['files']
 if profile=='private':assert all(next(f for f in m['frames']if f['name']=='relay')['size']+2==4 for m in bundle['metadata'])
 else:assert not any(m['private_frames_and_image'] for m in bundle['metadata']) and not bundle['selected']
 for prefix in ((0,4)if profile=='private'else(0,7,127,193)):
  name=f'contexts-{profile}-{prefix}';proof,paths=check(name,images,bundle,[l['benchmark']for l in bundle['labels']],[0,0],2,prefix=prefix);files+=paths
  assert proof['gain_range'][0]>=0
  rows.append(dict(profile=profile,prefix=prefix,observed=proof));print(name,proof,flush=True)
(n/'contexts-proof.json').write_text(json.dumps(dict(status='green',paired_calls=sum(r['observed']['cases']for r in rows),rows=rows,method='Original nested computation invoked from main and an active two-byte stack relay. Private source-valid prefixes zero/four follow the actual frame plus saved-link plan. A separate exported benchmark variant retains arbitrary zero/seven/127/193 prefixes and must retain every frame/interface byte; only the independently audited pure register packet may change its body. Every word seed at count one plus all byte counts for sixteen edge seeds. Independent recurrence, raw callee state, typed source roles, caller canaries and full ordinary RAM checked. Original fourteen benchmark sources remain unchanged.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
