import json,os,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
from support import pair,check,w,n
sys.path.insert(0,'scripts')
from optimization_report import digest
files=[Path(__file__),n/'compare.cpp',n/'compare',w/'zp64c-before',w/'zp64c-after'];rows=[]
for workload,capacity,mode in (('leaf',7,1),('nested',20,2),('nested',21,2)):
 original=Path(f'examples/benchmarks/calls/{workload}_stack.zp64');files.append(original)
 for base,zp in ((0xc8fd,0xe0),(0xd000-capacity,0xf7)):
  name=f'placement-{workload}-{capacity}-{base:x}-{zp:x}'
  source=n/(name+'.zp64');source.write_text(original.read_text().replace('at 0xc800 size 256',f'at {base} size {capacity}').replace('stack in frames;',f'stack in frames zp sp {zp} fp {zp+2};'))
  images=[]
  for phase in ('before','after'):
   p=n/(name+'-'+phase+'.prg');r=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(source),'-o',str(p)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));assert r.returncode==0,r.stderr;images.append(p)
  assert images[1].stat().st_size<=images[0].stat().st_size
  bundle=pair(name,source,images);files+=bundle['files']
  proof,paths=check(name,images,bundle,[l['benchmark']for l in bundle['labels']],[0,0],mode);files+=paths
  assert proof['software_peak']==([7,7]if workload=='leaf'else[20,20])
  penalty=-proof['gain_range'][0];assert penalty in(0,1)and(penalty==0 or workload=='nested')
  per_iteration=8 if workload=='leaf'else 28
  assert proof['gain_range']==[-penalty,per_iteration*255-penalty]
  assert proof['cycles'][0]-proof['cycles'][1]==per_iteration*(65536+16*sum(range(256)))-proof['cases']*penalty
  rows.append(dict(workload=workload,base=base,capacity=capacity,zp=zp,observed=proof));print(name,proof,flush=True)
(n/'placements-proof.json').write_text(json.dumps(dict(status='green',paired_calls=sum(r['observed']['cases']for r in rows),rows=rows,method='Original leaf and nested sources placed in seven/twenty-byte exact-fit and twenty-one-byte sufficient arenas crossing a page at C8FD with E0/E2 and ending at D000 with F7/F9. Every word seed at count one, sixteen edge seeds at all byte counts; independent integer oracle, full machine state and source-role/frame ownership and raw callee entry/return register and flag checks from the R168 native engine. Active source bytes and all ordinary RAM match; caller stack and arena canaries retained.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
