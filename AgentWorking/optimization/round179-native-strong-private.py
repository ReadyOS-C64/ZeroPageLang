"""Replay changed primary domains with the full hardware-stack comparator."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round179');n=w/'native';p=n/'strong-private';p.mkdir(exist_ok=True)
proof=n/'proof.json';data=json.loads(proof.read_text());files=[Path(__file__),proof,n/'compare-public.cpp',n/'compare-public'];rows=[]
paths={'primary':[Path('build/opt-after/round178/calls/zeropage-builds.json'),w/'calls/zeropage-builds.json'],'default':[w/'controls-before-builds.json',w/'controls-after-builds.json']}
for row in data['rows']:
 if row['observed']['verification_kind']!='fresh_peddle':continue
 name=row['profile']+'-'+row['compiler']+'-'+row['workload'];plan=n/(name+'.txt');manifests=paths[row['profile']];images=[Path(next(r for r in json.loads(m.read_text())if r['compiler']==row['compiler']and r['workload']==row['workload'])['artifact'])for m in manifests]
 strong_plan=p/(name+'.txt');strong_plan.write_text(plan.read_text()+'0\n');files.append(strong_plan)
 q=subprocess.run([str(n/'compare-public'),*map(str,images),str(strong_plan)],capture_output=True,text=True);log=p/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==0,(name,q.returncode,q.stderr)
 observed=json.loads(q.stdout);old=row['observed']
 for key in('cases','binary_oracles','cycles','gain_range','peak','software_peak','dead_frame_byte_differences','virtual_assignment_events','source_boundary_value_checks'):assert observed[key]==old[key],(name,key,observed[key],old[key])
 files.extend([log,plan,*manifests,*images]);rows.append(dict(profile=row['profile'],compiler=row['compiler'],workload=row['workload'],observed=observed));print(name,observed['cases'],'full hardware byte/bus proof passed',flush=True)
assert len(rows)==3
(p/'proof.json').write_text(json.dumps(dict(status='green',paired_cases=sum(r['observed']['cases']for r in rows),rows=rows,method='Independent rerun of the three changed original source domains using the unchanged strong public engine with the same typed parameter/source assignment and call protocols. All 256 hardware bytes and complete ordered stack-bus events match modulo only validated real JSR return-byte identities; non-JSR writes clear identity. No inactive hardware memory exemption. Every oracle, source event and timing count reproduces the primary native engine. These are additional executions of the same unique domains, not extra distinct inputs.',sha256={str(f):digest(f)for f in files}),indent=2)+'\n')
