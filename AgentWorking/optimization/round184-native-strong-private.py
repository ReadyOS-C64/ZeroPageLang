"""Repeat every fresh private domain with full hardware byte/bus checks."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round184');n=w/'native';p=n/'strong-private';p.mkdir(exist_ok=True)
files=[Path(__file__),n/'compare-public.cpp',n/'compare-public'];rows=[]
for family in ('proof','placements-proof','words-proof','locals-proof','contexts-proof'):
 proof=n/(family+'.json');files.append(proof)
 for row in json.loads(proof.read_text())['rows']:
  old=row['observed']
  if old['verification_kind']!='fresh_peddle':continue
  manifest=Path(old['fresh_execution_manifest']);run=json.loads(manifest.read_text());name=run['name'];images=list(map(Path,run['images']));plan=Path(run['plan'])
  strong_plan=p/(name+'.txt');strong_plan.write_text(plan.read_text()+'0\n');files.extend((strong_plan,manifest,plan,*images))
  q=subprocess.run([str(n/'compare-public'),*map(str,images),str(strong_plan)],capture_output=True,text=True);log=p/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==0,(name,q.returncode,q.stderr)
  observed=json.loads(q.stdout)
  for key in ('cases','binary_oracles','cycles','gain_range','peak','software_peak','dead_frame_byte_differences','virtual_assignment_events','source_boundary_value_checks'):assert observed[key]==old[key],(name,key,observed[key],old[key])
  files.append(log);rows.append(dict(family=family,name=name,observed=observed));print(name,observed['cases'],'full hardware byte/bus proof passed',flush=True)
assert len(rows)>=7
(p/'proof.json').write_text(json.dumps(dict(status='green',paired_cases=sum(r['observed']['cases']for r in rows),rows=rows,method='Additional executions of every freshly executed private domain using the unchanged strong public engine, with identical typed parameter, source assignment and call protocols. All 256 hardware bytes and ordered stack-bus events match modulo only validated real JSR return-byte identities; non-JSR writes clear identity. All oracle, source event and timing counts reproduce the core native engine. These repeat the same distinct input domains.',sha256={str(f):digest(f)for f in files}),indent=2)+'\n')
