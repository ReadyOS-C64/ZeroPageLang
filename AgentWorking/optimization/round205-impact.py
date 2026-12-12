"""Independent golden assertion and opcode/page-cost replays for changed fixtures."""
import collections,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from impact_common_r205 import trace,LIBRARY,account
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import labels
w=Path('build/opt-after/round205');out=w/'impact';out.mkdir(exist_ok=True);before=json.loads((w/'production/corpus-before.json').read_text());after=json.loads((w/'production/corpus-after.json').read_text());rows=[];files=[Path(__file__),LIBRARY,w/'impact_common_r205.py']
for row in json.loads((w/'corpus-proof/proof.json').read_text())['rows']:
 cert=Path(row['certificate']);p=json.loads(cert.read_text());folder=cert.parent;images=[Path(m[row['source']]['artifact'])for m in(before,after)];data=images[0].read_bytes();origin=int.from_bytes(data[:2],'little');labs=labels(folder/'phase-0.prg');decoded={};drops=[]
 for g in p['groups']:
  assert all('literal'not in b for b in g['right_bytes'])
  for i in g['loads']:
   pc=labs['zeropage_r201_line_'+str(i)];opcode=data[pc-origin+2];assert opcode in(0xad,0xae);decoded[i]=dict(pc=pc,opcode=opcode,width=3,cycles=4);drops.append(dict(old_line=i))
 info=dict(decoded=[decoded,{}],snapshots=[{},{}],labels=[labels(p)for p in images],plan=dict(drops=drops,replacements=[],folds=[]));assert images[0].stat().st_size-images[1].stat().st_size==3*len(drops);observed=[trace(im,info,ph,m[row['source']],host=True)for ph,(im,m)in enumerate(zip(images,(before,after)))];proof=account(info,observed);rows.append(dict(source=row['source'],observed=observed,accounting=proof));files.append(cert)
 print(row['source'],proof['instruction_cycles_removed'],proof['cycle_deltas'],flush=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',paired_cases=len(rows),rows=rows,method='Separate native single-step profiler executes every changed full fixture and independently checks all test6502 equality/memory/hit assertions through the established host interception protocol. Saved host cycles/instruction/interception counts reproduce exactly. Decode every removed absolute LDA/LDX from independently anchored images; every retained opcode count remains equal, each removed hit saves4cycles, and branch/indexed base/page deltas reconcile actual timings. The separate64-context source-bisimulation checks actual assertion-call arguments under the same host contract; this single-step replay additionally binds exact harness termination, saved metrics and opcode/page costs.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
