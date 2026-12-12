"""Candidate measurements, both ABIs, without altering original twenty profiles."""
import json,sys,subprocess
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from byte_call_protocol import WORKLOADS,cases,required_input_offsets
from call_calibration_measure import make_machine,run_workload
w=Path('build/opt-after/round203');before=Path('build/opt-after/round202/zp64c-after');after=w/'zp64c-prototype'
for phase,compiler in [('before',before),('after',after)]:
 rows=[]
 for workload in WORKLOADS:
  for convention in('static','stack'):
   source=Path('examples/benchmarks/calls')/(workload+'_'+convention+'.zp64');image=w/'byte-profiles'/phase/convention/workload/'workload.prg';image.parent.mkdir(parents=True,exist_ok=True);q=subprocess.run([str(compiler),'compile',str(source),'-o',str(image)],capture_output=True,text=True);image.with_suffix('.compile.log').write_text(q.stdout+q.stderr);q.check_returncode();rows.append(dict(compiler='zeropage-'+convention,workload=workload,source=str(source.resolve()),source_sha256=digest(source),artifact=str(image.resolve()),compiler_sha256=digest(compiler),files={'workload.prg':digest(image)}))
 (w/('byte-builds-'+phase+'.json')).write_text(json.dumps(rows,indent=2)+'\n');library,machine=make_machine(Path('build/opt-after/round151/calibration-peddle-built.dylib').resolve())
 try:measured=[run_workload(library,machine,r,case_source=cases,required_inputs=required_input_offsets)for r in rows]
 finally:library.calibration_destroy(machine)
 (w/('byte-measurements-'+phase+'.json')).write_text(json.dumps(dict(status='green',rows=measured),indent=2)+'\n')
 for r in measured:print(phase,r['compiler'],r['workload'],r['footprint']['prg_bytes'],r['metrics']['cycles'],r['footprint']['linker']['resident_working_bytes'],flush=True)
