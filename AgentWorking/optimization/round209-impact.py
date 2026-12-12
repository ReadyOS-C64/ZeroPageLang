"""Independent old/new actual load-hit, retained-opcode and page cost attribution."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from call_calibration_protocol import cases as word_cases
from parameter_alias_protocol import cases as xor_cases
sys.path.insert(0,'build/opt-after/round198');from impact_common import trace,LIBRARY,account
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import labels
w=Path('build/opt-after/round209');out=w/'impact';out.mkdir(exist_ok=True);files=[Path(__file__),LIBRARY,Path('build/opt-after/round198/impact_common.py'),Path('scripts/call_calibration_protocol.py'),Path('scripts/parameter_alias_protocol.py')];index={}
def collect(data,path):
 if isinstance(data,list):
  for d in data:collect(d,path)
 elif isinstance(data,dict):
  if data.get('prg_sha256')and'cases_detail'in data and'metrics'in data:index[data['prg_sha256']]=(data,path)
  else:
   for d in data.values():
    if isinstance(d,(dict,list)):collect(d,path)
for round_ in(151,199,200,201,202,203,204,205,206,207,208):
 for path in sorted((Path('build/opt-after')/f'round{round_}').rglob('*measurements.json')):
  try:collect(json.loads(path.read_text()),path)
  except(UnicodeDecodeError,json.JSONDecodeError):pass
metricpath=w/('production/profile-measurements.json'if(w/'production/profile-measurements.json').exists()else'probe/profile-measurements.json');files.append(metricpath);new={(r['compiler'],r['workload']):r for r in json.loads(metricpath.read_text())['changed']};rows=[];deltas=0
for row in json.loads((w/'proof/source-proof.json').read_text())['rows']:
 cp=Path(row['certificate']);cert=json.loads(cp.read_text());images=list(map(Path,cert['images']));old,mp=index[digest(images[0])];after=new[row['profile'],row['workload']];assert after['prg_sha256']==digest(images[1]);inputs={c.name:c for c in(xor_cases if row['workload']=='xor'else word_cases)(row['workload'])};details=[{c['name']:c for c in r['cases_detail']}for r in(old,after)];assert details[0].keys()==details[1].keys()==inputs.keys()
 for name,c in inputs.items():assert details[0][name]['cycles']-details[1][name]['cycles']==8*c.count;deltas+=1
 lab=labels(cp.parent/'phase-0.prg');data=images[0].read_bytes();origin=int.from_bytes(data[:2],'little');decoded={}
 for g in cert['groups']:
  for line,opcode in zip(g['drops'],(0xae,0xad),strict=True):
   pc=lab['zeropage_r201_line_'+str(line)];assert data[pc-origin+2]==opcode;decoded[line]=dict(pc=pc,opcode=opcode,width=3,cycles=4)
 info=dict(decoded=[decoded,{}],snapshots=[{},{}],labels=[labels(p)for p in images],plan=dict(drops=[dict(old_line=i)for i in decoded],replacements=[],folds=[]));names=list(inputs);selected={names[i]for i in(0,1,2,14,15,31,63,127,len(names)-1)};max_count=[n for n,c in inputs.items()if c.count==255];selected.update((max_count[0],max_count[-1]))
 for name in sorted(selected):
  observed=[trace(p,info,ph,details[ph][name],case=inputs[name])for ph,p in enumerate(images)];proof=account(info,observed);assert proof['instruction_cycles_removed']==8*inputs[name].count and all(proof['cycle_deltas'].get(k,0)==0 for k in('branch_page','indexed_page'));assert all(v==inputs[name].count for v in observed[0]['site_hits'].values());rows.append(dict(profile=row['profile'],workload=row['workload'],case=name,observed=observed,accounting=proof))
 files.extend([cp,mp]);print(row['profile'],row['workload'],len(selected),'traces;225 case deltas green',flush=True)
assert deltas==1125
(out/'proof.json').write_text(json.dumps(dict(status='green',paired_traces=len(rows),all_protocol_cases_checked=deltas,rows=rows,method='Before per-case details found by exact R208 PRG hash,1125 changed after calls freshly timed. Every case saves8cycles per loop iteration. Selected count0/edge/interior/canonical/count255 single-step traces reproduce oracle outputs/native metrics, count each removed absolute LDX/LDA once per iteration, and retain every other opcode frequency, branch/indexed page cost and hardware-opcode count. Distinct workloads have distinct sums of protocol loop counts, so aggregate cycle deltas differ without a page effect.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
