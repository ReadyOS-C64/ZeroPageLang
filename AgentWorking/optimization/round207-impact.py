"""Independent old/new opcode and page-cost replay of changed parameter profiles."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from call_calibration_protocol import cases as word_cases
from byte_call_protocol import cases as byte_cases
from parameter_alias_protocol import cases as xor_cases
sys.path.insert(0,'build/opt-after/round198');from impact_common import trace,LIBRARY,account
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import labels
w=Path('build/opt-after/round207');out=w/'impact';out.mkdir(exist_ok=True);files=[Path(__file__),LIBRARY,Path('build/opt-after/round198/impact_common.py')];index={}
def collect(data,path):
 if isinstance(data,list):
  for d in data:collect(d,path)
 elif isinstance(data,dict):
  if data.get('prg_sha256')and'cases_detail'in data and'metrics'in data:index[data['prg_sha256']]=(data,path)
  else:
   for d in data.values():
    if isinstance(d,(dict,list)):collect(d,path)
for round_ in(151,200,201,202,203,204,205,206):
 for path in sorted((Path('build/opt-after')/f'round{round_}').rglob('*measurements.json')):
  try:collect(json.loads(path.read_text()),path)
  except (UnicodeDecodeError,json.JSONDecodeError):pass
rows=[];all_deltas=[];after={(r['compiler'],r['workload']):r for r in json.loads((w/'production/profile-measurements.json').read_text())['changed']}
for row in json.loads((w/'proof/static-proof.json').read_text())['rows']:
 cert_path=Path(row['certificate']);cert=json.loads(cert_path.read_text());images=list(map(Path,cert['images']));old,mp=index[digest(images[0])];new=after[row['profile'],row['workload']];assert new['prg_sha256']==digest(images[1]);input_cases={c.name:c for c in (byte_cases if row['workload'].startswith('byte_')else xor_cases if row['workload']=='xor'else word_cases)(row['workload'])};details=[{c['name']:c for c in r['cases_detail']}for r in(old,new)];assert details[0].keys()==details[1].keys()==input_cases.keys();expected=8*row['pointer_slots']
 for name in input_cases:assert details[0][name]['cycles']-details[1][name]['cycles']==expected,(row['profile'],name);all_deltas.append(expected)
 source_labels=labels(cert_path.parent/'phase-0.prg');data=images[0].read_bytes();origin=int.from_bytes(data[:2],'little');decoded={};drops=[]
 for c in cert['fresh'].values():
  for line,byte,reg in c['stores']:
   pc=source_labels['zeropage_r201_line_'+str(line)];opcode=data[pc-origin+2];assert opcode==(0x8d if byte==0 else 0x8e);decoded[line]=dict(pc=pc,opcode=opcode,width=3,cycles=4);drops.append(dict(old_line=line))
 info=dict(decoded=[decoded,{}],snapshots=[{},{}],labels=[labels(p)for p in images],plan=dict(drops=drops,replacements=[],folds=[]));names=list(input_cases);selected={names[i]for i in(0,1,2,14,15,31,63,127,len(names)-1)if i<len(names)};max_count=[n for n,c in input_cases.items()if c.count==255];selected.update((max_count[0],max_count[-1]))
 for name in sorted(selected):
  observed=[trace(image,info,ph,details[ph][name],case=input_cases[name])for ph,image in enumerate(images)];proof=account(info,observed);assert proof['instruction_cycles_removed']==expected and all(proof['cycle_deltas'].get(k,0)==0 for k in('branch_page','indexed_page'));assert all(hit==1 for hit in observed[0]['site_hits'].values());rows.append(dict(profile=row['profile'],workload=row['workload'],case=name,observed=observed,accounting=proof))
 files.extend([cert_path,mp]);print(row['profile'],row['workload'],len(selected),'opcode/page cases; all protocol deltas',expected,flush=True)
assert len(after)==21 and len(all_deltas)==4949
(out/'proof.json').write_text(json.dumps(dict(status='green',paired_traces=len(rows),all_protocol_cases_checked=len(all_deltas),rows=rows,method='Before per-case timing details found by exact frozen R206 PRG hash in prior native records; after4949 cases freshly timed. Every changed case saves exactly8cycles per reclaimed pointer (24/32), independent of loop count. Separate selected zero/edge/interior/canonical/count255 single-step traces check integer outputs, saved real cycles, each removed STA/STX hit once, every retained opcode count and branch/indexed base/page deltas. All savings are4cycles per removed store, with no page change or hidden hardware-opcode change.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
