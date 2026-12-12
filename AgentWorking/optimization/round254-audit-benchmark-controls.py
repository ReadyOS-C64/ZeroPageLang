"""Fresh current emissions of all original ABI profiles/pairs, retaining measured histories by image identity."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest
w=Path('build/opt-after/round254');prior=json.load(open('build/opt-after/round253/benchmark-controls.json'));rows=[]
for index,old in enumerate(prior['rows']):
 source=Path(old['source']);assert sha(source)==old['source_sha256'];folder=w/'benchmark-controls'/str(index);folder.mkdir(parents=True,exist_ok=True);artifact=folder/'workload.prg';q=subprocess.run([str(w/'zp64c-after'),'compile',str(source),'-o',str(artifact)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));(folder/'compile.log').write_text(q.stdout+q.stderr);q.check_returncode()
 for suffix in ('','.asm','.labels'):assert Path(old['artifact']+suffix).read_bytes()==Path(str(artifact)+suffix).read_bytes(),old['name']
 maps=[json.load(open(str(p)+'.zpmap.json'))for p in(old['artifact'],artifact)]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
 row=dict(old,reference=old['artifact'],artifact=str(artifact),prg_sha256=sha(artifact),input_sha256=input_digest(source),changed=False,measurement_origin='Saved accepted R253 same-input Peddle result, transferred by exact current PRG/ASM/labels/normalized maps; no fresh timings claimed.');rows.append(row);print(old['name'],'exact',flush=True)
assert len(rows)==34
(w/'benchmark-controls.json').write_text(json.dumps(dict(status='green',rows=rows,compiler_sha256=sha(w/'zp64c-after'),current_native_measurements=0,original_measured_cases_per_compiler=7070,paired_original_cases_total=2048,method='Fresh source-bound normal CLI emissions for all30original profiles and4first-class static/stack paired benchmark examples; every loaded byte/ASM/label/full normalized map exact R253, preserving previous Peddle timing/RAM/reservation/HW/ZP evidence by image identity. All prior round records/regressions retained. Both ABIs remain analysis controls; changed complete applications measured separately.'),indent=2)+'\n')
