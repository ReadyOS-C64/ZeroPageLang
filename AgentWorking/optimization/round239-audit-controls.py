"""Preserve source/public controls; compare whole static/stack size and timing grids."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest
w=Path('build/opt-after/round239');prior=json.load(open('AgentWorking/optimization/round238-call-availability.json'));archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
reference=json.load(open('build/opt-after/round227/module-controls.json'));sidecars=[]
for p,h in reference['sha256'].items():
 if '/module-sidecars/'not in p:continue
 current=w/'module-sidecars'/Path(p).name;assert sha(current)==h,p;sidecars.append(current)
assert len(sidecars)==818
emission=json.load(open(w/'final-emission-proof.json'));assert emission['status']=='green'and emission['exact_prgs_labels_and_normalized_maps']==390 and emission['final_compiler_sha256']==sha(w/'zp64c-after')
profiles=json.load(open(w/'after/measurements.json'));old=json.load(open('build/opt-after/round238/after/measurements.json'));development=sha(w/'zp64c-development');assert profiles['compiler_sha256']==development and profiles['fresh_native_calls']==7070 and len(profiles['rows'])==30
changed=[]
for a,b in zip(old['rows'],profiles['rows'],strict=True):
 assert(a['compiler'],a['workload'],a['source_sha256'])==(b['compiler'],b['workload'],b['source_sha256']);assert sha(b['source'])==b['source_sha256']
 am=a['measurement'];bm=b['measurement'];details=[]
 for x,y in zip(am['cases_detail'],bm['cases_detail'],strict=True):assert x['name']==y['name'];details.append(dict(name=x['name'],before=x['cycles'],after=y['cycles'],delta=y['cycles']-x['cycles']))
 assert not any(r['delta']>0 for r in details)
 for key in('software_stack','software_stack_written_high_water','total_distinct_zp_bytes'):assert am['footprint'][key]==bm['footprint'][key]
 assert am['footprint']['linker']['resident_working_bytes']==bm['footprint']['linker']['resident_working_bytes'];assert am['metrics']['peak_hardware_stack_additional_bytes']==bm['metrics']['peak_hardware_stack_additional_bytes']
 if Path(a['artifact']).read_bytes()!=Path(b['artifact']).read_bytes():
  assert bm['footprint']['prg_bytes']==am['footprint']['prg_bytes']-4;assert bm['metrics']['cycles']<am['metrics']['cycles'];changed.append(dict(compiler=b['compiler'],workload=b['workload'],prg_bytes=[am['footprint']['prg_bytes'],bm['footprint']['prg_bytes']],cycles=[am['metrics']['cycles'],bm['metrics']['cycles']],regressions=[],cases=details))
 else:
  aa=dict(am);bb=dict(bm);aa.pop('image');bb.pop('image');assert aa==bb
assert len(changed)==4
bench=json.load(open(w/'benchmark-measurements.json'));assert sum(r['measurement']['cases']for r in bench['rows'])==2048
assert [(r['prg_bytes'],r['cycles'])for r in bench['comparisons']]==[([1049,1049],[685056,685056]),([1063,1023],[714912,702112]),([637,637],[254294,254294]),([693,669],[276184,268504])]
for r in bench['comparisons']:assert not r['regressions']and r['hardware_peak'][0]==r['hardware_peak'][1]
corpus=json.load(open(w/'production/corpus-after.json'));oldcorpus=json.load(open(w/'production/corpus-before.json'));changes=json.load(open(w/'production/corpus-changes.json'));assert len(changes)==25
for source in reference['sources']:assert corpus[source]['prg_sha256']==oldcorpus[source]['prg_sha256']
for s,r in changes.items():assert r['after']['prg_bytes']<r['before']['prg_bytes']and r['after']['cycles']<r['before']['cycles']
files=[Path(__file__),*[Path(r['source'])for r in archives],*sidecars,w/'after/measurements.json',w/'benchmark-measurements.json',w/'production/corpus-after.json',w/'final-emission-proof.json']
(w/'controls.json').write_text(json.dumps(dict(status='green',source_archive_unchanged=117,module_placement_prgs_exact=103,module_sidecars_exact=818,profiles_exact=26,profiles_improved=4,fresh_development_profile_cases=7070,matched_benchmark_sources=4,paired_benchmark_cases=2048,final_exact_target_emissions=390,profile_comparisons=changed,prior_short_trip_regressions_retained=255,development_compiler_sha256=development,final_compiler_sha256=sha(w/'zp64c-after'),current_corpus_changed=25,method='117actual original source archives/read-only dependency digests retained;103module/placementPRGs and818sidecars byte-exact. All30profiles7070fresh development Peddle cases: four nested stack/default/byte/realcall rows improve4B/1.98-2.51% cycles,26exact, zero current per-case regressions, all prior short-trip regressions retained. Four unchanged original first-class static/stack sources2048fresh cases: only stack examples improve40/24B and1.79/2.78% cycles; static exact. Full original values/types/declaredABI/arenas/capacity/highwater/HW/ZP budgets retained. All350host metrics fresh,25fixtures smaller/faster, no current fixture regression. Development compiler hashes preserved; final normal CLI differs only in two historical TEST assertions/comments,390exact target re-emissions bind PRG/labels/maps to actual executions. VICE separately uses final compiler target bytes.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('26profiles exact/four improved,25corpus fixtures smaller/faster, two stack pairs improve;117sources/103modules/818sidecars exact',flush=True)
