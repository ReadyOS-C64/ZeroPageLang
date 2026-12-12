"""Measure separate component pipelines against the exact same R210 profile inputs."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from call_calibration_measure import make_machine,run_workload
from parameter_alias_protocol import cases as parameter_cases,required_input_offsets as parameter_inputs
from byte_call_protocol import cases as byte_cases,required_input_offsets as byte_inputs
w=Path('build/opt-after/round211');tasks=json.loads(Path('build/opt-after/round210/production/profile-builds.json').read_text());library=Path('build/opt-after/round151/calibration-peddle-built.dylib');lib,machine=make_machine(library.resolve())
try:
 for stage in(sys.argv[1:]or['a','b']):
  builds=[];measured=[];compiler=w/('zp64c-'+stage);out=w/('stage-'+stage);out.mkdir(exist_ok=True)
  for old in tasks:
   artifact=out/'profiles'/old['compiler']/old['workload']/'workload.prg';artifact.parent.mkdir(parents=True,exist_ok=True);q=subprocess.run([str(compiler),'compile',old['source'],'-o',str(artifact)],capture_output=True,text=True);artifact.with_suffix('.compile.log').write_text(q.stdout+q.stderr);q.check_returncode();r=dict(old,artifact=str(artifact.resolve()),compiler_sha256=digest(compiler),reference_artifact=old['artifact'],files={'workload.prg':digest(artifact)});r['changed']=Path(old['artifact']).read_bytes()!=artifact.read_bytes();builds.append(r)
   if r['changed']:
    kw=dict(case_source=parameter_cases,required_inputs=parameter_inputs)if r['workload']=='xor'else dict(case_source=byte_cases,required_inputs=byte_inputs)if r['workload'].startswith('byte_')else{}
    result=run_workload(lib,machine,r,**kw);measured.append(result);print(stage,r['compiler'],r['workload'],Path(old['artifact']).stat().st_size,'->',artifact.stat().st_size,'cycles',result['metrics']['cycles'],'RAM',result['footprint']['linker']['resident_working_bytes'],flush=True)
   else:
    for ext in('.asm','.labels'):assert Path(old['artifact']+ext).read_bytes()==Path(str(artifact)+ext).read_bytes()
    maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in(old['artifact'],artifact)]
    for m in maps:m['prg'].pop('path')
    assert maps[0]==maps[1]
  (out/'profile-builds.json').write_text(json.dumps(builds,indent=2)+'\n');(out/'profile-measurements.json').write_text(json.dumps(dict(status='green',changed=measured,fresh_native_calls=sum(r['cases']for r in measured),unchanged_exact_profiles=len(tasks)-len(measured),runner_sha256=digest(library)),indent=2)+'\n');print(stage,len(measured),'changed;',len(tasks)-len(measured),'exact',flush=True)
finally:lib.calibration_destroy(machine)
