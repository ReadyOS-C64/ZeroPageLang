"""Fresh 30-profile Peddle matrix against the frozen installed compiler."""
import argparse,json,os,shutil,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from run_call_calibration import sha
from call_calibration_measure import make_machine,run_workload
from parameter_alias_protocol import cases as parameter_cases,required_input_offsets as parameter_inputs
from byte_call_protocol import cases as byte_cases,required_input_offsets as byte_inputs
from run_real_call_calibration import verify_native_calls
ap=argparse.ArgumentParser();ap.add_argument('phase',choices=('before','after'));args=ap.parse_args()
w=Path('build/opt-after/round253');out=w/('before'if args.phase=='before'else'after-final');out.mkdir(exist_ok=True);compiler=w/('zp64c-'+args.phase);tasks=json.loads(Path('AgentWorking/optimization/round221-profile-builds.json').read_text());assert len(tasks)==30
library=Path('build/opt-after/round151/calibration-peddle-built.dylib');lib,machine=make_machine(library.resolve());rows=[]
try:
 for old in tasks:
  source=Path(old['source']);assert sha(source)==old['source_sha256'];folder=out/'profiles'/old['compiler']/old['workload'];folder.mkdir(parents=True,exist_ok=True);artifact=folder/'workload.prg';shutil.copy2(source,folder/'source.zp64')
  command=[str(compiler),'compile',str(source),'-o',str(artifact)];q=subprocess.run(command,capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));(folder/'compile.log').write_text(q.stdout+q.stderr);q.check_returncode()
  row=dict(old,artifact=str(artifact.resolve()),compiler_sha256=sha(compiler),files={'workload.prg':sha(artifact)},command=command)
  kw=dict(case_source=parameter_cases,required_inputs=parameter_inputs)if row['workload']=='xor'else dict(case_source=byte_cases,required_inputs=byte_inputs)if row['workload'].startswith('byte_')else{}
  row['measurement']=run_workload(lib,machine,row,**kw)
  if row['compiler'].startswith('zeropage-real-call-'):
   if any(marker in Path(str(artifact)+'.asm').read_text()for marker in('; stack recurrence prefix ','; static recurrence prefix ')):
    row['native_calls']=dict(status='requires_dedicated_prefix_proof',proof='build/opt-after/round253/native-proof.json',method='Original all-iterations verifier remains unchanged; dedicated full-source native proof must align original last logical call and enforce complete formal/raw state plus unchanged small/decimal paths. Not a per-call ABI overhead comparison.')
   else:row['native_calls']=verify_native_calls(lib,row,row['compiler'].rsplit('-',1)[1])
  row['files'].update({suffix:sha(str(artifact)+suffix)for suffix in('.asm','.labels','.zpmap.json')});rows.append(row)
  m=row['measurement'];print(args.phase,row['compiler'],row['workload'],m['footprint']['prg_bytes'],m['metrics']['cycles'],m['footprint']['linker']['resident_working_bytes'],flush=True)
finally:lib.calibration_destroy(machine)
assert sum(r['measurement']['cases']for r in rows)==7070
(out/'measurements.json').write_text(json.dumps(dict(status='green',rows=rows,fresh_native_calls=7070,compiler_sha256=sha(compiler),runner_sha256=sha(library),script_sha256=sha(__file__)),indent=2)+'\n')
