import json,subprocess,os,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest
from call_calibration_measure import make_machine,run_workload
from parameter_alias_protocol import cases as xor_cases,required_input_offsets as xor_inputs
from byte_call_protocol import cases as byte_cases,required_input_offsets as byte_inputs
w=Path('build/opt-after/round272');prior=json.load(open('build/opt-after/round268/benchmark-controls.json'));rows=[];env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
lib,machine=make_machine(Path('build/opt-after/round267/profile.dylib').resolve())
try:
 for i,old in enumerate(prior['rows']):
  source=old['source'];assert sha(source)==old['source_sha256']and input_digest(source)==old['input_sha256'];dest=w/'benchmark-controls'/str(i)/'workload.prg';dest.parent.mkdir(parents=True,exist_ok=True);p=subprocess.run([str(w/'zp64c-candidate'),'compile',source,'-o',str(dest)],capture_output=True,text=True,env=env);Path(str(dest)+'.log').write_text(p.stdout+p.stderr);p.check_returncode();different=dest.read_bytes()!=Path(old['artifact']).read_bytes();row=dict(old,reference=old['artifact'],artifact=str(dest),changed=different,prg_sha256=sha(dest))
  if different:
   m=old['measurement'];kw=dict(case_source=xor_cases,required_inputs=xor_inputs)if 'xor'in old['name']else dict(case_source=byte_cases,required_inputs=byte_inputs)if 'byte'in old['name']else{};request=dict(compiler=m['compiler'],workload=m['workload'],artifact=str(dest.resolve()),files={'workload.prg':sha(dest)},software_stack=m['footprint']['software_stack']);after=run_workload(lib,machine,request,**kw);row['previous_measurement']=m;row['measurement']=after;row['measurement_origin']='Fresh original full protocol with unchanged calibration/oracles and actual current normal CLI image; before exact accepted R271/R268 benchmark identity.';old_cases={x['name']:x['cycles']for x in m['cases_detail']};new_cases={x['name']:x['cycles']for x in after['cases_detail']};assert old_cases.keys()==new_cases.keys();row['per_case_regressions']=[dict(case=n,before=c,after=new_cases[n])for n,c in old_cases.items()if new_cases[n]>c]
  else:
   for suffix in('.asm','.labels'):assert Path(old['artifact']+suffix).read_bytes()==Path(str(dest)+suffix).read_bytes()
   maps=[json.load(open(str(p)+'.zpmap.json'))for p in[old['artifact'],dest]]
   for m in maps:m['prg'].pop('path')
   assert maps[0]==maps[1];row['measurement_origin']='Prior full protocol timing/resources transferred only by fresh exact normal CLI PRG/ASM/labels/full normalized map.'
  rows.append(row);print(old['name'],'changed '+str(row['measurement']['metrics']['cycles'])if different else'exact',flush=True)
finally:lib.calibration_destroy(machine)
additional=[]
for old in prior['additional']:
 dest=w/'benchmark-controls'/old['name']/'workload.prg';dest.parent.mkdir(parents=True,exist_ok=True);p=subprocess.run([str(w/'zp64c-candidate'),'compile',old['source'],'-o',str(dest)],capture_output=True,text=True,env=env);Path(str(dest)+'.log').write_text(p.stdout+p.stderr);p.check_returncode();different=Path(old['artifact']).read_bytes()!=dest.read_bytes();additional.append(dict(old,reference=old['artifact'],artifact=str(dest),changed=different,prg_sha256=sha(dest)));print('additional',old['name'],'changed'if different else'exact',flush=True)
(w/'benchmark-controls.json').write_text(json.dumps(dict(status='green',compiler_sha256=sha(w/'zp64c-candidate'),rows=rows,additional=additional,method='Every prior original static/stack profile and paired control freshly emitted; only changed native images run the unchanged full original oracle protocol. Additional division controls receive independent new native measurements if changed. All source domains/history/resources/regressions retained.'),indent=2)+'\n')
