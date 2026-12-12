"""Retain all prior profiles/pairs; freshly measure both actually changed profiles."""
import json,os,subprocess,sys,shutil
from pathlib import Path
sys.path.insert(0,'scripts')
from run_call_calibration import sha
from optimization_report import input_digest
from call_calibration_measure import make_machine,run_workload
from byte_call_protocol import cases as byte_cases,required_input_offsets as byte_inputs
from parameter_alias_protocol import cases as xor_cases,required_input_offsets as xor_inputs
w=Path('build/opt-after/round264');prior=json.load(open('build/opt-after/round263/benchmark-controls.json'));rows=[]
cpp=['tests/perf/call_calibration_peddle.cpp',*[str(p)for p in sorted(Path('third_party/peddle/Peddle').glob('*.cpp'))]];library=w/'calibration-peddle.dylib';cmd=['/usr/bin/clang++','-std=c++20','-O2','-dynamiclib','-fPIC',*cpp,'-o',str(library)];q=subprocess.run(cmd,capture_output=True,text=True);(w/'calibration-build.log').write_text(q.stdout+q.stderr);q.check_returncode();lib,machine=make_machine(library.resolve());changed=[];fresh=0
try:
 for index,old in enumerate(prior['rows']):
  source=Path(old['source']);assert sha(source)==old['source_sha256']and input_digest(source)==old['input_sha256'];folder=w/'benchmark-controls'/str(index);folder.mkdir(parents=True,exist_ok=True);artifact=folder/'workload.prg';q=subprocess.run([str(w/'zp64c-after'),'compile',str(source),'-o',str(artifact)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));(folder/'compile.log').write_text(q.stdout+q.stderr);q.check_returncode()
  maps=[json.load(open(str(p)+'.zpmap.json'))for p in(old['artifact'],artifact)]
  for m in maps:m['prg'].pop('path')
  assert maps[0]==maps[1]
  different=Path(old['artifact']).read_bytes()!=artifact.read_bytes();row=dict(old,reference=old['artifact'],artifact=str(artifact),prg_sha256=sha(artifact),input_sha256=input_digest(source),changed=different)
  if different:
   assert old['name']in('zeropage-xor-stack-xor','zeropage-byte-stack-byte_nested');m=old['measurement'];results=[]
   for stage,image in [('before',Path(old['artifact']).resolve()),('after',artifact.resolve())]:
    request=dict(compiler=m['compiler'],workload=m['workload'],artifact=str(image),files={'workload.prg':sha(image)},software_stack=m['footprint']['software_stack']);kw=dict(case_source=byte_cases,required_inputs=byte_inputs)if m['workload'].startswith('byte_')else dict(case_source=xor_cases,required_inputs=xor_inputs);result=run_workload(lib,machine,request,**kw);results.append(result)
   assert results[0]['metrics']==m['metrics'];assert results[1]['metrics']['cycles']<results[0]['metrics']['cycles'];row['previous_measurement']=m;row['measurement']=results[1];row['measurement_origin']='Fresh current-source Peddle library, original same-input protocol on exact saved/current normal CLI images; before metrics exact prior result. Independently cross-checked by new whole-program full-state guard/caller proof.';row['fresh_before_measurement']=results[0];fresh+=m['cases'];changed.append(old['name'])
  else:
   for suffix in('.asm','.labels'):assert Path(old['artifact']+suffix).read_bytes()==Path(str(artifact)+suffix).read_bytes()
   row['measurement_origin']='Prior accepted Peddle measurement transferred by exact current PRG/ASM/labels/full normalized map, no fresh timing claim.'
  rows.append(row);print(old['name'],'changed'if different else'exact',flush=True)
finally:lib.calibration_destroy(machine)
assert len(rows)==34 and len(changed)==2 and fresh==482
(w/'benchmark-controls.json').write_text(json.dumps(dict(status='green',rows=rows,compiler_sha256=sha(w/'zp64c-after'),current_native_measurements=2,changed_profiles=changed,fresh_profile_timing_cases_per_compiler=fresh,original_measured_cases_per_compiler=7070,prior_profile_timing_cases_reused=7070-fresh,paired_original_cases_total=2048,method='All34original profiles and paired examples freshly emitted, fullmaps unchanged.32PRG/ASM/labels exact R263; their timing/resources transfer explicitly. Two actually changed stack profiles measured with original protocols and independent current-source Peddle library; original482cases each compiler preserved and cross-checked by complete state/call/guard native proof. All original benchmark domains and historical/regression rows retained.',sha256={str(p):sha(p)for p in[Path(__file__),library,Path('tests/perf/call_calibration_peddle.cpp'),Path('third_party/peddle/zeropage_peddle.cpp'),*[Path(s)for s in cpp]]}),indent=2)+'\n')
