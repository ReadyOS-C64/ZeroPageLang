"""Actual full-program Peddle runs; raw CPU/ABI/full stack params at real calls."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from call_calibration_measure import labels
from call_calibration_protocol import cases,required_input_offsets,Case,oracle,SEEDS
from parameter_alias_protocol import cases as parameter_cases,required_input_offsets as parameter_inputs
from byte_call_protocol import cases as byte_cases,required_input_offsets as byte_inputs
from run_call_calibration import sha
w=Path('build/opt-after/round235');out=w/'native-proof';out.mkdir(exist_ok=True)
binding=json.load(open(w/'binding-proof.json'));rows=[];files=[Path(__file__),w/'native.cpp',w/'native',w/'binding-proof.json']
for r in binding['rows']:
 if not r['changed']:continue
 name=r['name'];current=Path(r['artifact']);before=Path(str(current).replace('/after/','/before/'));inventory=json.load(open(w/'inventory'/(name+'.json')))
 assert sha(r['source'])==r['source_sha256'];stack=inventory['options']['stack'];base=stack['base'];capacity=stack['size'];fp=stack['zp']['fp'];sp=stack['zp']['sp'];native=[]
 # New metadata supplies the same actual original-source frame plan for both images.
 new_asm=Path(str(current)+'.asm').read_text();plans=re.findall(r'; loop stack reservation owner=(\w+) loop=(\w+) base=(\d+) top=(\d+)',new_asm);assert plans
 for phase,artifact in [('before',before),('after',current)]:
  lab=labels(Path(str(artifact)+'.labels'));m=json.load(open(str(artifact)+'.zpmap.json'));fn=[];code=[];allowed=[[2,256],[base,base+capacity]]
  for i,p in enumerate(inventory['plans']):
   section=next(s for s in m['sections']if s['owner']=='function:'+p['function_name']and s['kind']=='code');assert section['start']is not None
   params=[b for s in p['slots']if s['kind']=='param'for b in range(s['offset'],s['offset']+s['size'])]if p['policy']=='stack'else[]
   offset=inventory['offsets'][i]if p['policy']=='stack'else 0;assert offset is not None
   fn.append([i,section['start'],section['end'],int(p['policy']=='stack'),p['byte_size'],offset,len(params),*params])
  for s in m['sections']:
   if s['start']is None:continue
   if s['kind']=='code':code.append([s['start'],s['end']])
   elif s['kind']in ('static_frame','scratch','data','bss','return_slot'):allowed.append([s['start'],s['end']])
  native.append([lab['main'],base,capacity,fp,sp]);native.append([len(fn)]);native.extend(fn)
  for ranges in(allowed,code):native.append([len(ranges)]);native.extend(ranges)
  native.append([len(plans)])
  for owner,stem,b,t in plans:
   b,t=int(b),int(t);top=lab.get(stem+'_top',lab.get(stem+'_start'));end=lab.get(stem+'_done',lab.get(stem+'_end'));assert top and end
   # Each moved byte is immediate LD r (2 bytes) + zero-page ST r (2 bytes).
   restored=end+4*sum((b>>(8*k)&255)!=(t>>(8*k)&255)for k in range(2))if phase=='after'else end
   native.append([top,end,restored,b,t])
  files.extend(Path(str(artifact)+s)for s in('','.asm','.labels','.zpmap.json'))
 plan=out/(name+'.plan');plan.write_text('\n'.join(' '.join(map(str,v))for v in native)+'\n')
 workload=next((s for s in('byte_branch','byte_nested','xor','branch','nested','leaf')if name.endswith('-'+s)), 'leaf')
 source=parameter_cases if workload=='xor'else byte_cases if workload.startswith('byte_')else cases
 required=parameter_inputs if workload=='xor'else byte_inputs if workload.startswith('byte_')else required_input_offsets
 samples=[]
 def add(c,bits,index):
  # Decimal clear; encode N/V/Z/C/I and vary four independent caller SPs.
  flags=0x20|(bits&7)|((bits&8)<<3)|((bits&16)<<3);samples.append([flags,(16,127,241,247)[index%4],len(c.inputs),*c.inputs,len(c.outputs),*c.outputs,len(required(workload,c)),*required(workload,c)])
 for j,c in enumerate(source(workload)):
  for bits in (0,7,24,31):add(c,bits,j+bits)
 if name in('zeropage-stack-leaf','stack_caller','cross_page','cross_page_stack_caller'):
  for seed in SEEDS:
   for count in range(256):
    c=Case(f'grid_{seed}_{count}',seed.to_bytes(2,'little')+bytes([count]),oracle('leaf',seed,count).to_bytes(2,'little'),count=count);add(c,(seed^count)&31,count)
  if name=='zeropage-stack-leaf':
   for seed in range(65536):
    c=Case(str(seed),seed.to_bytes(2,'little')+b'\1',oracle('leaf',seed,1).to_bytes(2,'little'),count=1);add(c,(seed^(seed>>8))&31,seed)
 casefile=out/(name+'.cases');casefile.write_text(str(len(samples))+'\n'+'\n'.join(' '.join(map(str,v))for v in samples)+'\n')
 q=subprocess.run([str(w/'native'),str(before),str(current),str(plan),str(casefile)],capture_output=True,text=True);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();result=json.loads(q.stdout);assert result['pairs']==len(samples);rows.append(dict(name=name,source=r['source'],source_sha256=sha(r['source']),before=str(before),after=str(current),result=result));files.extend([plan,casefile,log,w/'inventory'/(name+'.json')]);print(name,result,flush=True)
assert len(rows)==17
(w/'native-proof.json').write_text(json.dumps(dict(status='green',rows=rows,pairs=sum(r['result']['pairs']for r in rows),method='Actual normal saved/current full source PRGs from original main to its real RTS via real harness JSR. Four initial raw status/SP contexts per retained oracle case; all256 counts/16 full-word seeds for four original/additional configurations, exhaustive65536 leaf seeds at count1. All actual source entry/RTS raw AXYP/HWSP, initialized real FP/SP and full physical stack-parameter bytes match (raw main entry CPU/HWSP also matches; its pre-initialization FP/SP is not interpreted), including all original word high bytes, source source frame plans unchanged. Actual JSR/RTS/PHA/PLA hardware bytes validated separately against each image own PC; code/call PC may relocate. Ordered outputs checked against independent original numeric protocols, required read-only inputs, full memory write domain/arenas/edge and caller canaries. At loop cuts old caller SP=base, current SP=top; after actual new restoration current=base. No fabricated pre-optimization stack snapshots, stack entries/returns equal; reservation lifetime changes only between calls. Static raw RAM slots may be optimized carriers, so no invented static-parameter RAM claim. Every changed retained profile plus three explicit additional full-source QA variants; no changed standalone app.' ,sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
