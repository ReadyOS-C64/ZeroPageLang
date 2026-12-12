import json,os,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
from support import pair,check,w,n
sys.path.insert(0,'scripts')
from optimization_report import digest
original=Path('examples/benchmarks/calls/nested_stack.zp64');source=n/'contexts.zp64';source.write_text(original.read_text().replace('export fn main() void { benchmark(); }','fn relay(value:u16) callconv(.stack) void {benchmark();_=value;}\nexport fn main() void {benchmark();relay(1);}'))
files=[Path(__file__),original,n/'compare.cpp',n/'compare',w/'zp64c-before',w/'zp64c-after'];images=[];rows=[]
for phase in ('before','after'):
 p=n/('contexts-'+phase+'.prg');r=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(source),'-o',str(p)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));assert r.returncode==0,r.stderr;images.append(p)
assert 'zeropage_byte_bound counter=workload_run_i high=0'in Path(str(images[1])+'.asm').read_text()
bundle=pair('contexts',source,images);files+=bundle['files']
for prefix in (0,7,127,193):
 name=f'contexts-{prefix}';proof,paths=check(name,images,bundle,[l['benchmark']for l in bundle['labels']],[0,0],2,prefix=prefix);files+=paths
 assert proof['gain_range'][0]>=0
 rows.append(dict(prefix=prefix,observed=proof));print(name,proof,flush=True)
(n/'contexts-proof.json').write_text(json.dumps(dict(status='green',paired_calls=sum(r['observed']['cases']for r in rows),rows=rows,method='Original nested computation in a separate whole-program profile that invokes the static benchmark from both main and an active stack relay. Conflicting source FP contexts force dynamic addressing. Actual benchmark entries at four software prefixes, every word seed at count one plus all byte counts for sixteen edge seeds. Independent recurrence, raw stack callee entry/RTS A/X/Y/P/SP, typed source roles, caller canaries and full ordinary RAM checked. It supplements rather than replaces the original fourteen benchmark profiles.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
