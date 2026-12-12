"""Independently step selected changed profile cases and account store removals/pages."""
import collections,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round198');from impact_common import trace,LIBRARY
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import labels
from call_calibration_protocol import cases as primary
from parameter_alias_protocol import cases as parameter
w=Path('build/opt-after/round202');out=w/'impact';out.mkdir(exist_ok=True);rows=[];files=[Path(__file__),LIBRARY,Path('build/opt-after/round198/impact_common.py')]
for group,profile in [('calls/zeropage-measurements.json','zeropage-static'),('xor-after/xor-measurements.json','zeropage-xor-direct-static'),('xor-after/xor-measurements.json','zeropage-xor-addition-static'),('masked-after/masked-measurements.json','zeropage-masked-static')]:
 ms=[next(r for r in json.loads((d/group).read_text())['rows']if r['compiler']==profile and (profile!='zeropage-static' or r['workload']=='nested'))for d in(Path('build/opt-after/round201'),w)];folder=w/'proof'/profile;cp=folder/'certificate.json';cert=json.loads(cp.read_text());images=list(map(Path,cert['images']));lab=labels(folder/'phase-0.prg');data=images[0].read_bytes();origin=int.from_bytes(data[:2],'little');decoded={}
 for alias in cert['edit']['fresh'].values():
  for i,j,byte in alias['stores']:
   pc=lab['zeropage_r201_line_'+str(i)];opcode=data[pc-origin+2];assert opcode==(0x8d if byte==0 else 0x8e);decoded[i]=dict(pc=pc,opcode=opcode,width=3,cycles=4)
 assert images[0].stat().st_size-images[1].stat().st_size==8*len(cert['edit']['fresh'])
 info=dict(decoded=[decoded,{}],snapshots=[{},{}],labels=[labels(p)for p in images]);inputs={c.name:c for c in(parameter('xor')if ms[0]['workload']=='xor'else primary(ms[0]['workload']))};details=[{r['name']:r for r in m['cases_detail']}for m in ms];names=list(inputs);chosen=sorted({names[i]for i in(0,1,2,14,15,31,63,127,len(names)-1)if i<len(names)})
 for name in chosen:
  observed=[trace(p,info,ph,details[ph][name],case=inputs[name])for ph,p in enumerate(images)];expected=collections.Counter();saved=0
  for i,x in decoded.items():hits=observed[0]['site_hits'][i];expected[x['opcode']]-=hits;saved+=4*hits
  actual={op:observed[1]['opcodes'].get(op,0)-observed[0]['opcodes'].get(op,0)for op in set(observed[0]['opcodes'])|set(observed[1]['opcodes'])};assert all(v==expected[k]for k,v in actual.items()),(profile,name,actual,expected)
  delta={key:observed[1]['categories'].get(key,0)-observed[0]['categories'].get(key,0)for key in set(observed[0]['categories'])|set(observed[1]['categories'])};assert delta.get('other',0)==-saved and all(delta.get(k,0)==0 for k in('branch_base','branch_page','indexed_base','indexed_page'));assert observed[0]['cycles']-observed[1]['cycles']==saved
  rows.append(dict(profile=profile,case=name,instruction_cycles_removed=saved,cycle_deltas=delta,observed=observed))
 files.extend([cp,*[Path(str(p)+ext)for p in images for ext in('','.asm','.labels')],*[d/group for d in(Path('build/opt-after/round201'),w)]]);print(profile,len(chosen),'golden/cycle/opcode/page traces green',flush=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',paired_cases=len(rows),rows=rows,method='Selected edge and interior cases reproduce saved native Peddle metrics and independent protocol oracles. Counts of every retained opcode agree; the only missing instructions are independently decoded absolute STA/STX snapshots, four cycles and three bytes each. Branch/indexed page and base costs remain equal. Data additionally shrinks two bytes per formal. All4628 sampled native profile calls remain separately verified.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
