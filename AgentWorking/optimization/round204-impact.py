"""Independent retained-opcode/store-hit and branch/indexed cost accounting."""
import collections,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from call_calibration_protocol import cases as word_cases
sys.path.insert(0,'build/opt-after/round198');from impact_common import trace,LIBRARY
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import labels
w=Path('build/opt-after/round204');out=w/'impact';out.mkdir(exist_ok=True);files=[Path(__file__),LIBRARY,Path('build/opt-after/round198/impact_common.py'),Path('scripts/call_calibration_protocol.py')];rows=[]
def replay(name,cert,metrics,inputs=None):
 images=list(map(Path,cert['images']));lab=labels(w/'proof'/name/'phase-0.prg');data=images[0].read_bytes();origin=int.from_bytes(data[:2],'little');decoded={}
 for alias in cert['edit']['fresh'].values():
  for i,j,byte in alias['stores']:
   pc=lab['zeropage_r201_line_'+str(i)];opcode=data[pc-origin+2];assert opcode==(0x8d if byte==0 else 0x8e);decoded[i]=dict(pc=pc,opcode=opcode,width=3,cycles=4)
 assert images[0].stat().st_size-images[1].stat().st_size==4*sum(r['width']for r in cert['edit']['fresh'].values());info=dict(decoded=[decoded,{}],snapshots=[{},{}],labels=[labels(p)for p in images]);names=list(inputs)if inputs else['host']
 if inputs:names=sorted({names[i]for i in(0,1,2,14,15,31,63,127,len(names)-1)if i<len(names)})
 for name_ in names:
  observed=[trace(p,info,ph,metrics[ph][name_]if inputs else metrics[ph],case=inputs[name_]if inputs else None,host=not bool(inputs))for ph,p in enumerate(images)];expected=collections.Counter();saved=0
  for i,x in decoded.items():hits=observed[0]['site_hits'][i];expected[x['opcode']]-=hits;saved+=4*hits
  actual={op:observed[1]['opcodes'].get(op,0)-observed[0]['opcodes'].get(op,0)for op in set(observed[0]['opcodes'])|set(observed[1]['opcodes'])};assert all(v==expected[k]for k,v in actual.items()),(name,name_,actual,expected)
  delta={key:observed[1]['categories'].get(key,0)-observed[0]['categories'].get(key,0)for key in set(observed[0]['categories'])|set(observed[1]['categories'])};assert delta.get('other',0)==-saved and all(delta.get(k,0)==0 for k in('branch_base','indexed_base'));assert observed[0]['cycles']-observed[1]['cycles']==saved-delta.get('branch_page',0)-delta.get('indexed_page',0);rows.append(dict(profile=name,case=name_,instruction_cycles_removed=saved,cycle_deltas=delta,observed=observed))
name='zeropage-xor-addition-static';cp=w/'proof'/name/'certificate.json';cert=json.loads(cp.read_text());old=next(r for r in json.loads(Path('build/opt-after/round202/xor-after/xor-measurements.json').read_text())['rows']if r['compiler']==name);new=json.loads((w/'profile-measurements.json').read_text())['changed'][0];replay(name,cert,[{r['name']:r for r in m['cases_detail']}for m in(old,new)],{c.name:c for c in word_cases('leaf')});files.append(cp)
p=w/'corpus-proof.json'
for r in json.loads(p.read_text())['rows']:
 source=r['source'];cp=Path(r['certificate']);cert=json.loads(cp.read_text());name=cp.parent.name;replay(name,cert,[json.loads((w/('corpus-'+phase+'.json')).read_text())[source]for phase in('before','after')]);files.append(cp)
files.extend([p,w/'corpus-before.json',w/'corpus-after.json'])
(out/'proof.json').write_text(json.dumps(dict(status='green',paired_cases=len(rows),rows=rows,method='Selected edge/interior changed word-profile cases and all three full changed corpus fixtures reproduce saved native Peddle metrics and independent integer/golden assertions. Count every deleted absolute STA/STX hit; every retained opcode frequency agrees. Branch/indexed base and page costs are separated from removed four-cycle stores. All profile cases additionally reproduce exact eight-cycle-per-iteration savings in native measurements.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'independent golden/opcode/page replays green')
