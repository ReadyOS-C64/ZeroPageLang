"""Rebuild/measure all20 original profiles with the exact R201 candidate."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from call_calibration_measure import make_machine,run_workload
from parameter_alias_protocol import cases,required_input_offsets
w=Path('build/opt-after/round202/probe');base=Path('build/opt-after/round201');library=Path('build/opt-after/round151/calibration-peddle-built.dylib');compiler=Path('build/opt-after/round202/zp64c-prototype')
for buildname,measurename in [('calls/zeropage-builds.json','calls/zeropage-measurements.json'),('controls-after-builds.json','controls-measurements.json'),('expressions-after/expression-builds.json','expressions-after/expression-measurements.json'),('xor-after/xor-builds.json','xor-after/xor-measurements.json'),('masked-after/masked-builds.json','masked-after/masked-measurements.json')]:
 rows=[]
 for r in json.loads((base/buildname).read_text()):
  assert r['source_sha256']==digest(r['source']);artifact=w/'profiles'/r['compiler']/r['workload']/'workload.prg';artifact.parent.mkdir(parents=True,exist_ok=True);command=[str(compiler),'compile',r['source'],'-o',str(artifact)];q=subprocess.run(command,capture_output=True,text=True);log=artifact.with_suffix('.compile.log');log.write_text(q.stdout+q.stderr);q.check_returncode();rows.append(dict(r,artifact=str(artifact.resolve()),compiler_sha256=digest(compiler),command=command,files={'workload.prg':digest(artifact)}))
 manifest=w/buildname;manifest.parent.mkdir(parents=True,exist_ok=True);manifest.write_text(json.dumps(rows,indent=2)+'\n');lib,machine=make_machine(library.resolve())
 try:measured=[run_workload(lib,machine,r,case_source=cases,required_inputs=required_input_offsets)if r['workload']=='xor'else run_workload(lib,machine,r)for r in rows]
 finally:lib.calibration_destroy(machine)
 (w/measurename).write_text(json.dumps(dict(status='green',runner_sha256=digest(library),manifest_sha256=digest(manifest),rows=measured),indent=2)+'\n')
 for r in measured:print(r['compiler'],r['workload'],r['footprint']['prg_bytes'],r['metrics']['cycles'],flush=True)
