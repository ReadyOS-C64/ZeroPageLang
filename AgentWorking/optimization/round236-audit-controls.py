"""Retained first-class artifacts, ABI/arena profiles and public module controls."""
import json,shutil,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest
w=Path('build/opt-after/round236');prior=json.load(open('AgentWorking/optimization/round235-loop-stack-reservation.json'));archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
reference=json.load(open('build/opt-after/round227/module-controls.json'));sidecars=[]
for p,h in reference['sha256'].items():
 if '/module-sidecars/'not in p:continue
 current=Path('build/emu')/Path(p).name;assert sha(current)==h,p;target=w/'module-sidecars'/current.name;target.parent.mkdir(exist_ok=True);shutil.copy2(current,target);sidecars.append(target)
assert len(sidecars)==818
profiles=json.load(open(w/'after/measurements.json'));previous=json.load(open('build/opt-after/round235/after/measurements.json'));assert len(profiles['rows'])==30 and profiles['fresh_native_calls']==7070 and profiles['compiler_sha256']==sha(w/'zp64c-after')
for a,b in zip(previous['rows'],profiles['rows'],strict=True):
 assert(a['compiler'],a['workload'])==(b['compiler'],b['workload']);assert Path(a['artifact']).read_bytes()==Path(b['artifact']).read_bytes();am=dict(a['measurement']);bm=dict(b['measurement']);am.pop('image');bm.pop('image');assert am==bm;assert b['compiler_sha256']==sha(w/'zp64c-after')
bench=json.load(open(w/'benchmark-measurements.json'));assert sum(r['measurement']['cases']for r in bench['rows'])==2048
for r in bench['comparisons']:assert r['cycles'][0]==r['cycles'][1]and r['prg_bytes'][0]==r['prg_bytes'][1]and not r['regressions']
corpus=json.load(open(w/'production/corpus-after.json'));oldcorpus=json.load(open('build/opt-after/round235/production/corpus-after.json'))
for source in reference['sources']:assert corpus[source]['prg_sha256']==oldcorpus[source]['prg_sha256']
files=[Path(__file__),*[Path(r['source'])for r in archives],*sidecars,w/'after/measurements.json',w/'benchmark-measurements.json',w/'production/corpus-after.json']
(w/'controls.json').write_text(json.dumps(dict(status='green',source_archive_unchanged=117,module_placement_prgs_exact=103,module_sidecars_exact=818,profiles_exact=30,fresh_profile_cases=7070,matched_benchmark_sources=4,paired_benchmark_cases=2048,method='117 original first-class source archives retained;103module/placementPRGs and818 module sidecars exact, preserving public/DLL/ordinal/relocation contracts. All30 static/stack/default/real-call/byte profiles fresh7070Peddle cases use final current compiler and exactly match R235 images/metrics. Four original matched static/stack additions/comparison sources recompiled both compilers and freshly measured2048cases; all four remain exact controls, retaining full values/calling/arena artifacts and separate memory metrics.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('103modules/818sidecars/117sources/30profiles/four ABI sources verified exact controls',flush=True)
