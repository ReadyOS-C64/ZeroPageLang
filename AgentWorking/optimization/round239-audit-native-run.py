"""Actual full-program Peddle runs; raw CPU/ABI/full stack params at real calls."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from call_calibration_measure import labels
from call_calibration_protocol import cases,required_input_offsets,Case,oracle,SEEDS
from parameter_alias_protocol import cases as parameter_cases,required_input_offsets as parameter_inputs
from byte_call_protocol import cases as byte_cases,required_input_offsets as byte_inputs
from run_call_calibration import sha
def paired_cases(kind):
 counts=(0,1,2,3,7,8,15,16,31,32,63,64,127,128,254,255);bytes_=(0,1,2,7,17,31,63,127,128,129,159,160,192,253,254,255)
 def relations(x,y):return int(x==y)+2*int(x!=y)+4*int(x<y)+8*int(x<=y)+16*int(x>y)+32*int(x>=y)
 for seed in SEEDS:
  for byte in counts if kind=='affine_sum'else bytes_:
   if kind=='affine_sum':
    values=[]
    for slope,bias in((3,7),(7,509),(256,65535)):
     value=seed
     for j in range(byte):value=(value+slope*j+bias)&65535
     values.append(value.to_bytes(2,'little'))
    inputs=bytes([byte,0x83])+seed.to_bytes(2,'little');outputs=b''.join(values)
   else:inputs=seed.to_bytes(2,'little')+bytes([byte]);outputs=bytes([relations(seed,byte),relations(byte,seed)])
   yield Case(f'{seed}_{byte}',inputs,outputs,count=byte)
def paired_required(kind,c):return(0,2,3)if kind=='affine_sum'else(0,1,2)
w=Path('build/opt-after/round239');out=w/'native-proof';out.mkdir(exist_ok=True)
binding=json.load(open(w/'binding-proof.json'));rows=[];files=[Path(__file__),w/'native.cpp',w/'native',w/'binding-proof.json']
for r in binding['rows']:
 if not r['changed']:continue
 name=r['name'];current=Path(r['artifact']);before=Path(r['before_artifact']);inventory=json.load(open(w/'inventory'/(name+'.json')))
 assert sha(r['source'])==r['source_sha256'];stack=inventory['options']['stack'];base=stack['base'];capacity=stack['size'];fp=stack['zp']['fp'];sp=stack['zp']['sp'];native=[]
 # New metadata supplies the same actual original-source frame plan for both images.
 new_asm=Path(str(current)+'.asm').read_text();plans=re.findall(r'; loop stack reservation owner=(\w+) loop=(\w+) base=(\d+) top=(\d+)',new_asm)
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
   restored=end+4*sum((b>>(8*k)&255)!=(t>>(8*k)&255)for k in range(2))
   native.append([top,end,restored,b,t])
  mapping=[[s['start'],s['end'],i+1]for i,s in enumerate(m['sections'])if s['start']is not None and s['kind']!='code'];native.append([len(mapping)]);native.extend(mapping);native.append([2 if r['workload']in('affine_sum','mixed_compare')else 1])
  files.extend(Path(str(artifact)+s)for s in('','.asm','.labels','.zpmap.json'))
 plan=out/(name+'.plan');plan.write_text('\n'.join(' '.join(map(str,v))for v in native)+'\n')
 workload=r['workload']
 source=paired_cases if workload in('affine_sum','mixed_compare')else parameter_cases if workload=='xor'else byte_cases if workload.startswith('byte_')else cases
 required=paired_required if workload in('affine_sum','mixed_compare')else parameter_inputs if workload=='xor'else byte_inputs if workload.startswith('byte_')else required_input_offsets
 samples=[]
 def add(c,bits,index):
  # Decimal clear; encode N/V/Z/C/I and vary four independent caller SPs.
  flags=0x20|(bits&7)|((bits&8)<<3)|((bits&16)<<3);samples.append([flags,(16,127,241,247)[index%4],len(c.inputs),*c.inputs,len(c.outputs),*c.outputs,len(required(workload,c)),*required(workload,c)])
 for j,c in enumerate(source(workload)):
  for bits in (0,7,24,31):add(c,bits,j+bits)
 if name=='zeropage-stack-nested':
  for seed in SEEDS:
   for count in range(256):
    c=Case(f'grid_{seed}_{count}',seed.to_bytes(2,'little')+bytes([count]),oracle('nested',seed,count).to_bytes(2,'little'),count=count);add(c,(seed^count)&31,count)
  for seed in range(65536):
   c=Case(str(seed),seed.to_bytes(2,'little')+b'\1',oracle('nested',seed,1).to_bytes(2,'little'),count=1);add(c,(seed^(seed>>8))&31,seed)
 casefile=out/(name+'.cases');casefile.write_text(str(len(samples))+'\n'+'\n'.join(' '.join(map(str,v))for v in samples)+'\n')
 q=subprocess.run([str(w/'native'),str(before),str(current),str(plan),str(casefile)],capture_output=True,text=True);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();result=json.loads(q.stdout);assert result['pairs']==len(samples);rows.append(dict(name=name,source=r['source'],source_sha256=sha(r['source']),before=str(before),after=str(current),result=result));files.extend([plan,casefile,Path(str(casefile)+'.jsonl'),log,w/'inventory'/(name+'.json')]);print(name,result,flush=True)
assert len(rows)==6
(w/'native-proof.json').write_text(json.dumps(dict(status='green',rows=rows,pairs=sum(r['result']['pairs']for r in rows),method='Fresh actual normal saved R238/current whole original sources from real main to real RTS. Six changed retained sources: four nested/default/byte/real-call stack profiles and both original cross-page matched stack examples. Four binary raw status/HWSP contexts per independent original input oracle case, plus all256counts/16fullwordseeds and all65536wordseeds/count1 in original nested source. Raw AXYP/HWSP/FP/SP and full physical stack formal bytes compared at every actual source entry/RTS; full original source frame plans/capacity/traps unchanged. Both images already include historical R235 parked SP, checked as top at loop cuts and base after restoration. Every actual JSR/RTS/PHA/PLA hardware byte checked against its own image PC/SP; code/data may relocate. All ordinary/source/arena write events compare in order with raw values, only target addresses into corresponding map-owned resident sections mapped to identical section/byte roles. Configured SP/FP transient write events alone are excluded from that journal under independently bound overwrite-before-read proofs; all full source boundaries/final pointers remain exact. No arbitrary source/formal/HW register masking, no mid-source CPU substitution. Independent full output protocols/required input reads/arena/hardware/caller canaries. Each timing pair and every regression retained. Public/module/observer source guards and native faults tested separately.' ,sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
