"""Fresh normal CLI byte/resource identity; no unnecessary timing reruns."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest
w=Path('build/opt-after/round266');prior=json.load(open('build/opt-after/round264/benchmark-controls.json'));rows=[];env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
def emit(source,reference,dest):
 dest.parent.mkdir(parents=True,exist_ok=True);p=subprocess.run([str(w/'zp64c-after'),'compile',str(source),'-o',str(dest)],capture_output=True,text=True,env=env);Path(str(dest)+'.log').write_text(p.stdout+p.stderr);p.check_returncode()
 for suffix in ('','.asm','.labels'):assert Path(str(reference)+suffix).read_bytes()==Path(str(dest)+suffix).read_bytes(),(source,suffix)
 maps=[json.load(open(str(p)+'.zpmap.json'))for p in [reference,dest]]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1],source
for i,old in enumerate(prior['rows']):
 source=Path(old['source']);assert sha(source)==old['source_sha256']and input_digest(source)==old['input_sha256'];dest=w/'benchmark-controls'/str(i)/'workload.prg';emit(source,old['artifact'],dest);rows.append(dict(old,reference=old['artifact'],artifact=str(dest),changed=False,prg_sha256=sha(dest),measurement_origin='Accepted prior complete protocol timings/resources transferred only by fresh exact normal CLI PRG/ASM/labels/full normalized map identity. No new timing run.'));print(old['name'],'exact',flush=True)
assert len(rows)==34
extra=[]
for r in json.load(open('build/opt-after/round264/targeted/measurements.json'))['rows']:
 dest=w/'benchmark-controls'/r['name']/'workload.prg';emit(r['source'],r['after'],dest);extra.append(dict(name=r['name'],source=r['source'],artifact=str(dest),reference=r['after'],prg_sha256=sha(dest)))
# The static engine is an independent original full-width ABI control.
source='examples/benchmarks/arithmetic/divide_static.zp64';reference='build/opt-after/round264/paired-division/static-after.prg';dest=w/'benchmark-controls/divide-static/workload.prg';emit(source,reference,dest);extra.append(dict(name='divide-static',source=source,artifact=str(dest),reference=reference,prg_sha256=sha(dest)))
(w/'benchmark-controls.json').write_text(json.dumps(dict(status='green',compiler_sha256=sha(w/'zp64c-after'),rows=rows,additional=extra,exact_original_emissions=34,prior_profile_cases_reused=7070,prior_paired_cases_reused=2048,fresh_timing_cases=0,method='Every original static/stack profile and pair retains its exact source/image/assembly/labels/full normalized resource map. Both newer division conventions also freshly emitted and exact prior accepted outputs. All full domains, footprints and regressions retained by explicit image identity; no competitor rerun.'),indent=2)+'\n')
