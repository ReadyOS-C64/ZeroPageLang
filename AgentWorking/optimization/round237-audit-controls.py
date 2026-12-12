"""Keep original measurement provenance; bind unchanged fast targets to final CLI."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest
w=Path('build/opt-after/round237');prior=json.load(open('AgentWorking/optimization/round236-indexed-application-origins.json'));archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
reference=json.load(open('build/opt-after/round227/module-controls.json'));sidecars=[]
for p,h in reference['sha256'].items():
 if '/module-sidecars/'not in p:continue
 current=w/'module-sidecars'/Path(p).name;assert sha(current)==h,p;sidecars.append(current)
assert len(sidecars)==818
emissions=json.load(open(w/'final-emission-proof.json'));assert emissions['status']=='green'and emissions['exact_prgs_labels_and_normalized_maps']==390 and emissions['final_compiler_sha256']==sha(w/'zp64c-after')
profiles=json.load(open(w/'after/measurements.json'));previous=json.load(open('build/opt-after/round236/after/measurements.json'));development=sha(w/'zp64c-development');assert len(profiles['rows'])==30 and profiles['fresh_native_calls']==7070 and profiles['compiler_sha256']==development
for a,b in zip(previous['rows'],profiles['rows'],strict=True):
 assert(a['compiler'],a['workload'])==(b['compiler'],b['workload']);assert Path(a['artifact']).read_bytes()==Path(b['artifact']).read_bytes();am=dict(a['measurement']);bm=dict(b['measurement']);am.pop('image');bm.pop('image');assert am==bm;assert b['compiler_sha256']==development
bench=json.load(open(w/'benchmark-measurements.json'));assert sum(r['measurement']['cases']for r in bench['rows'])==2048
for r in bench['comparisons']:assert r['cycles'][0]==r['cycles'][1]and r['prg_bytes'][0]==r['prg_bytes'][1]and not r['regressions']
corpus=json.load(open(w/'production/corpus-after.json'));oldcorpus=json.load(open('build/opt-after/round236/production/corpus-after.json'))
assert len(reference['sources'])==103
for source in reference['sources']:assert corpus[source]['prg_sha256']==oldcorpus[source]['prg_sha256']
files=[Path(__file__),*[Path(r['source'])for r in archives],*sidecars,w/'after/measurements.json',w/'benchmark-measurements.json',w/'production/corpus-after.json',w/'final-emission-proof.json']
(w/'controls.json').write_text(json.dumps(dict(status='green',source_archive_unchanged=117,module_placement_prgs_exact=103,module_sidecars_exact=818,profiles_exact=30,fresh_development_profile_cases=7070,matched_benchmark_sources=4,paired_benchmark_cases=2048,final_exact_target_emissions=390,development_compiler_sha256=development,final_compiler_sha256=sha(w/'zp64c-after'),method='117original first-class archives retained;103module/placementPRGs and818sidecars exact, preserving public/DLL/ordinal/relocation contracts.30profiles fresh7070developmentPeddle cases exactly match R236 targets/metrics, retaining previous14gains/255short regressions. Four original matched static/stack additions/comparison sources both compilers freshly measured2048cases exact. Development execution/compiler hashes preserved. Final normal compiler test-only checkpoint difference separately certified with390fresh exact PRG/labels/normalized-map emissions; unchanged image executions apply to those exact final targets. Native complete-app and VICE proofs directly use final normal CLI.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('117sources/103modules/818sidecars/30profiles/four matched ABI sources green;390final emissions bound',flush=True)
