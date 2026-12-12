"""Measure only changed candidate profiles; bind unchanged timings to exact bytes."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from call_calibration_measure import make_machine,run_workload
from parameter_alias_protocol import cases as parameter_cases,required_input_offsets as parameter_inputs
from byte_call_protocol import cases as byte_cases,required_input_offsets as byte_inputs
w=Path('build/opt-after/round204');base=Path('build/opt-after/round203');tasks=[]
for r in json.loads((base/'production-profile-emissions.json').read_text())['rows']:
 # Resolve source compiler/workload identities from the original R202 manifests.
 for name in('calls/zeropage-builds.json','controls-after-builds.json','expressions-after/expression-builds.json','xor-after/xor-builds.json','masked-after/masked-builds.json'):
  for old in json.loads((Path('build/opt-after/round202')/name).read_text()):
   if Path(old['artifact']).resolve()==Path(r['before']).resolve():tasks.append(dict(old,artifact=r['after'],reference_group=name))
for r in json.loads((base/'byte-production/byte-builds.json').read_text()):tasks.append(dict(r,reference_group='byte-production/byte-builds.json'))
assert len(tasks)==24
builds=[];measured=[];files=[Path(__file__),w/'zp64c-prototype'];library=Path('build/opt-after/round151/calibration-peddle-built.dylib');lib,machine=make_machine(library.resolve())
try:
 for old in tasks:
  artifact=w/'probe/profiles'/old['compiler']/old['workload']/'workload.prg';artifact.parent.mkdir(parents=True,exist_ok=True);q=subprocess.run([str(w/'zp64c-prototype'),'compile',old['source'],'-o',str(artifact)],capture_output=True,text=True);artifact.with_suffix('.compile.log').write_text(q.stdout+q.stderr);q.check_returncode();r=dict(old,artifact=str(artifact.resolve()),compiler_sha256=digest(w/'zp64c-prototype'),files={'workload.prg':digest(artifact)});changed=Path(old['artifact']).read_bytes()!=artifact.read_bytes();r['reference_artifact']=old['artifact'];r['changed']=changed;builds.append(r)
  if changed:
   kw=dict(case_source=parameter_cases,required_inputs=parameter_inputs)if r['workload']=='xor'else dict(case_source=byte_cases,required_inputs=byte_inputs)if r['workload'].startswith('byte_')else{}
   result=run_workload(lib,machine,r,**kw);measured.append(result);print('CHANGED',r['compiler'],r['workload'],Path(old['artifact']).stat().st_size,'->',artifact.stat().st_size,'cycles',result['metrics']['cycles'],flush=True)
  else:
   for ext in('.asm','.labels'):assert Path(old['artifact']+ext).read_bytes()==Path(str(artifact)+ext).read_bytes()
   maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in(old['artifact'],artifact)]
   for m in maps:m['prg'].pop('path')
   assert maps[0]==maps[1]
finally:lib.calibration_destroy(machine)
(w/'probe/profile-builds.json').write_text(json.dumps(builds,indent=2)+'\n');(w/'probe/profile-measurements.json').write_text(json.dumps(dict(status='green',changed=measured,fresh_native_calls=sum(r['cases']for r in measured),unchanged_exact_profiles=len(tasks)-len(measured),runner_sha256=digest(library)),indent=2)+'\n');print(len(measured),'changed;',len(tasks)-len(measured),'exact profiles',flush=True)
