"""Both phases retain the same accepted prefix: compare every actual source boundary."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from call_calibration_measure import labels
from call_calibration_protocol import cases,Case,oracle,SEEDS
from run_call_calibration import sha
w=Path('build/opt-after/round253');out=w/'native-proof';out.mkdir(exist_ok=True)
binding=json.load(open(w/'emission-proof.json'));rows=[];files=[Path(__file__),w/'native.cpp',w/'native',w/'emission-proof.json']
for r in binding['rows']:
 name=r['name'];inv=json.load(open(w/'inventory'/(name+'.json')));stack=inv['options']['stack'];base=stack['base'];capacity=stack['size'];fp=stack['zp']['fp'];sp=stack['zp']['sp'];plans=inv['plans'];root=next(i for i,p in enumerate(plans)if p['function_name']==r['owner']);helper=next(i for i,p in enumerate(plans)if p['function_name']==r['helper']);native=[]
 for phase,p in enumerate((r['before'],r['after'])):
  artifact=Path(p);lab=labels(Path(p+'.labels'));m=json.load(open(p+'.zpmap.json'));fn=[];code=[];allowed=[[2,256],[base,base+capacity]]
  for i,frame in enumerate(plans):
   section=next(s for s in m['sections']if s['owner']=='function:'+frame['function_name']and s['kind']=='code');stacked=frame['policy']=='stack';offset=inv['offsets'][i]if stacked else 0;assert offset is not None
   params=[[s['offset']if stacked else lab[frame['function_name']+'_'+s['name']],s['size']]for s in frame['slots']if s['kind']=='param']
   fn.append([i,section['start'],section['end'],int(stacked),frame['byte_size'],offset,len(params),*[v for pair in params for v in pair]])
  for s in m['sections']:
   if s['start']is None:continue
   if s['kind']=='code':code.append([s['start'],s['end']])
   elif s['kind']in('static_frame','scratch','data','bss','return_slot'):allowed.append([s['start'],s['end']])
  native.append([lab['main'],base,capacity,fp,sp,root,helper,lab[r['count']],lab['while_0_body']]);native.append([len(fn)]);native.extend(fn)
  for ranges in(allowed,code):native.append([len(ranges)]);native.extend(ranges)
  mapping=[[s['start'],s['end'],i+1]for i,s in enumerate(m['sections'])if s['start']is not None and s['kind']!='code'];native.append([len(mapping)]);native.extend(mapping)
  callsites=r['actual_calls'][phase];native.append([len(callsites)]);native.extend([c['pc'],c['id'],c['address']]for c in callsites)
  files.extend(Path(p+s)for s in('','.asm','.labels','.zpmap.json'))
 plan=out/(name+'.plan');plan.write_text('\n'.join(' '.join(map(str,v))for v in native)+'\n');samples=[]
 def add(seed,count,bits,index):
  flags=0x20|(bits&15)|((bits&16)<<2)|((bits&32)<<2);inputs=seed.to_bytes(2,'little')+bytes([count]);expected=b''if flags&8 else oracle('nested',seed,count).to_bytes(2,'little');samples.append([flags,(16,127,241,247)[index%4],len(inputs),*inputs,len(expected),*expected])
 # Original independent protocol inputs, four raw status/hardware-stack contexts.
 for j,c in enumerate(cases('nested')):
  seed=int.from_bytes(c.inputs[:2],'little')
  for bits in(0,7,48,55):add(seed,c.count,bits,j+bits)
 # All64 combinations N/V/D/I/Z/C, short/long and crossing count/word edges.
 for bits in range(64):
  for seed in SEEDS:
   for count in(0,1,2,3,4,5,7,8,15,16,17,127,128,254,255):add(seed,count,bits,seed+count+bits)
 if name=='zeropage-stack-nested':
  for seed in SEEDS:
   for count in range(256):add(seed,count,(seed^count)&55,count)
  # Exhaust all source u16 values in both odd/even active summary counts.
  for seed in range(65536):
   for count in(4,5):add(seed,count,(seed^(seed>>8))&55,seed+count)
 casefile=out/(name+'.cases');casefile.write_text(str(len(samples))+'\n'+'\n'.join(' '.join(map(str,v))for v in samples)+'\n')
 q=subprocess.run([str(w/'native'),r['before'],r['after'],str(plan),str(casefile)],capture_output=True,text=True);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();result=json.loads(q.stdout);assert result['pairs']==len(samples);rows.append(dict(name=name,source=r['source'],before=r['before'],after=r['after'],result=result));files.extend([plan,casefile,Path(str(casefile)+'.jsonl'),log,w/'inventory'/(name+'.json')]);print(name,result,flush=True)
assert len(rows)==3
(w/'native-proof.json').write_text(json.dumps(dict(status='green',rows=rows,pairs=sum(r['result']['pairs']for r in rows),method='Whole unchanged source execution, both phases already have same accepted prefix. Every actual boundary raw CPU/HWSP/FP/SP/full typed formals and actual calls compared with NO boundary projection. Ordinary writes/real hardware writes are ordered and equal, including SP/FP. Final mapped source objects, physical software arena/ZP/free RAM beyond union image extents compare; image code changes independently reconstructed. Each actual JSR return payload PC+2/SP validated then normalized ONLY by identical bound static site/SP/byte role; CPU reads always use raw own hardware RAM. Original full parameter widths, original count0..255/status/decimal grids and both retained helper levels; independent binary oracle for complete original loop result. All regressions retained.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
