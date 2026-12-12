import json,re,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import digest
w=Path('build/opt-after/round157');n=w/'native';files=[Path(__file__),n/'compare.cpp',n/'compare',w/'zp64c-before',w/'zp64c-after'];rows=[]
def labels(p):return{m[2]:int(m[1],16)for line in Path(str(p)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))}
for profile,paths in(('primary',[Path('build/opt-after/round156/calls/zeropage-builds.json'),w/'calls/zeropage-builds.json']),('default',[w/'controls-before-builds.json',w/'controls-after-builds.json'])):
 manifests=[json.loads(p.read_text())for p in paths];files+=paths
 for a,b in zip(*manifests,strict=True):
  assert(a['compiler'],a['workload'],a['source_sha256'])==(b['compiler'],b['workload'],b['source_sha256']);assert a['compiler_sha256']==digest(w/'zp64c-before')and b['compiler_sha256']==digest(w/'zp64c-after')
  images=[Path(x['artifact'])for x in(a,b)];maps=[];lab=[]
  for p,x in zip(images,(a,b),strict=True):
   assert digest(p)==x['files']['workload.prg'];maps.append(json.loads(Path(str(p)+'.zpmap.json').read_text()));lab.append(labels(p));files.extend(Path(str(p)+s)for s in('','.asm','.labels','.zpmap.json'))
  source=Path(a['source']);assert digest(source)==a['source_sha256'];files.append(source)
  def sections(m):return[x for x in m['sections']if x['kind']in('static_frame','scratch','data','bss','return_slot')and x['start']is not None and x['size']]
  spans=[]
  for x,y in zip(sections(maps[0]),sections(maps[1]),strict=True):
   assert[x[k]for k in('kind','owner','size','labels')]==[y[k]for k in('kind','owner','size','labels')];spans.append([x['start'],y['start'],x['size']])
  pointers=[]
  for p in images:
   asm=Path(str(p)+'.asm').read_text()
   for symbol in('zeropage_stack_sp','zeropage_stack_fp'):
    match=re.search(r'(?m)^'+symbol+r' = \$([0-9a-fA-F]+)$',asm);pointers.append(int(match[1],16)if match else 0)
  name=profile+'-'+a['compiler']+'-'+a['workload'];plan=n/(name+'.txt');plan.write_text(' '.join(map(str,[lab[0]['benchmark'],lab[1]['benchmark'],('branch','leaf','nested').index(a['workload']),len(spans)]))+'\n'+''.join(' '.join(map(str,s))+'\n'for s in spans)+' '.join(map(str,pointers))+'\n');files.append(plan)
  r=subprocess.run([str(n/'compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=n/(name+'.log');log.write_text(r.stdout+r.stderr);files.append(log);assert r.returncode==0,(name,r.returncode,r.stderr)
  proof=json.loads(r.stdout);assert proof['excluded_nonterminating_decimal_cases']==0 and proof['cases']==69632 and proof['decimal_cases']==0 and proof['cycles'][1]<=proof['cycles'][0]and proof['entry_hardware_peak'][1]<=proof['entry_hardware_peak'][0];rows.append(dict(profile=profile,compiler=a['compiler'],workload=a['workload'],observed=proof));print(name,proof,flush=True)
(n/'proof.json').write_text(json.dumps(dict(status='green',paired_calls=sum(r['observed']['cases']for r in rows),decimal_cases=sum(r['observed']['decimal_cases']for r in rows),rows=rows,method='Actual primary and default-entry images for all three workloads under both static and software-stack calling policies. All 65536 word seeds at count one plus sixteen edge seeds at every byte count, in binary mode as required by the source ABI. Independent integer oracles, exact full benchmark A/X/Y/P/SP, nonzero writable cells, ordered port events, live caller stack, owner-relative ordinary storage and all ordinary RAM outside images including software-stack stores. Inactive hardware-stack bytes and executable image bytes excluded. Four hardware entry-SP contexts and peak checks. Software SP/FP are initialized to the declared C800 arena exactly as startup does; bare benchmark entry otherwise bypasses that initialization. Ambient D1 behavior is outside this arithmetic specialization; separately bounded primitive tests retain explicit D1 coverage',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
