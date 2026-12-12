import json,sys,re
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import load_snapshot
from call_calibration_measure import labels
w=Path('build/opt-after/round272');corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in['before','after']];_,original=load_snapshot(Path('AgentWorking/optimization/round137-before.jsonl'));assert len(original)==321
for s,r in original.items():assert corpus[1][s]['input_sha256']==corpus[0][s]['input_sha256']==r['input_sha256']
def delta(keys):return dict(prg_bytes=sum(corpus[1][s]['prg_bytes']-corpus[0][s]['prg_bytes']for s in keys),host_cycles=sum(corpus[1][s].get('cycles',0)-corpus[0][s].get('cycles',0)for s in keys))
history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));rows=[]
for r in json.load(open(w/'binding-proof.json'))['rows']:
 maps=[json.load(open(r[p]+'.zpmap.json'))for p in['before','after']];lab=labels(Path(r['before']+'.labels'));cond={'bcc','bcs','beq','bne','bmi','bpl','bvc','bvs'};anchors=[]
 for section in maps[0]['sections']:
  if section['kind']!='code' or section['start']is None:continue
  instructions=[i for i in r['instructions']if section['start']<=i[1]<section['end']];hascond=False;backward=False
  for ins in instructions:
   op,*operand=ins[5].split(None,1);hascond|=op in cond
   if op in cond|{'jmp'}and operand and operand[0]in lab:
    target=lab[operand[0]];backward|=section['start']<=target<ins[1]
  if hascond and backward:
   after=next(s for s in maps[1]['sections']if s['owner']==section['owner']and s['kind']=='code');assert section['start']==after['start'];anchors.append(dict(owner=section['owner'],entry=section['start']))
 rows.append(dict(name=r['name'],anchors=anchors,padding=r['loop_layout_padding']))
record=dict(status='green',original_history=history,corpus_round_delta=delta(corpus[1]),original_round_delta=delta(original),additive_round_delta=delta(set(corpus[1])-set(original)),loop_layout=rows,method='Original321 exactly matches saved pre-optimization input digests; additive35 separate. Independent actual before/after label/map/instruction scan verifies unchanged entry addresses for each source/runtime code section containing conditional control and a backward edge.')
(w/'history-layout-proof.json').write_text(json.dumps(record,indent=2)+'\n');print({k:v for k,v in record.items()if k not in ['loop_layout','method']})
