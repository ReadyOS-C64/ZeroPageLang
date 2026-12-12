"""Replay changed static profiles with exact private values at call boundaries."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from optimization_report import digest
w=Path('build/opt-after/round171');n=w/'native';base=json.loads((n/'proof.json').read_text());files=[Path(__file__),n/'proof.json',n/'edge/proof.json',n/'compare-static.cpp',n/'compare-static',n/'build-static.log'];rows=[]
for r in base['rows']:
 if not r['observed']['virtual_assignment_events']:continue
 profile=r['profile'];left=Path('build/opt-after/round170/calls/zeropage-builds.json')if profile=='primary'else w/'controls-before-builds.json';right=w/'calls/zeropage-builds.json'if profile=='primary'else w/'controls-after-builds.json';files.extend((left,right));images=[Path(next(x for x in json.loads(p.read_text())if(x['compiler'],x['workload'])==(r['compiler'],r['workload']))['artifact'])for p in(left,right)];rows.append((profile+'-'+r['compiler']+'-'+r['workload'],images,r['observed']))
assert len(rows)==3
edge=json.loads((n/'edge/proof.json').read_text());rows.append(('edge-enter-after-low',[n/'edge/before.prg',n/'edge/after.prg'],edge['observed']))
results=[]
for name,images,old in rows:
 plan=n/(name+'.txt');q=subprocess.run([str(n/'compare-static'),*map(str,images),str(plan)],capture_output=True,text=True);log=n/(name+'-static-values.log');log.write_text(q.stdout+q.stderr);assert q.returncode==0,(name,q.returncode,q.stderr);data=json.loads(q.stdout)
 for k in ('cases','binary_oracles','cycles','gain_range','peak','software_peak','virtual_assignment_events'):assert data[k]==old[k],(name,k,data[k],old[k])
 assert data['static_boundary_value_checks']>0;files.extend((*images,plan,log));results.append(dict(name=name,observed=data));print(name,data,flush=True)
(n/'static-values-proof.json').write_text(json.dumps(dict(status='green',paired_replays=sum(r['observed']['cases']for r in results),rows=results,method='Strengthen only the three profiles with elided static source writes and the supplementary branch-edge probe. Replay every original native seed/count using a separate retained comparator that also rejects actual reads of selected cells and compares every selected logical byte at every JSR and RTS. Virtual assignments execute before a return snapshot. Exact generic CPU call/return states, all existing stack/source roles, ordered source assignment values and ordinary RAM checks remain. Base full suite and its comparator are retained independently; these are additional replays of existing cases, not new unique inputs.',sha256={str(p):digest(p)for p in sorted(set(files))}),indent=2)+'\n')
