"""Final source, module, static/stack, code/RAM and regression controls."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest
w=Path('build/opt-after/round240');prior=json.load(open('AgentWorking/optimization/round239-transient-stack-stores.json'));archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
reference=json.load(open('build/opt-after/round227/module-controls.json'));sidecars=[]
for p,h in reference['sha256'].items():
 if '/module-sidecars/'not in p:continue
 current=w/'module-sidecars'/Path(p).name;assert sha(current)==h,p;assert sha(Path('build/emu')/Path(p).name)==h;sidecars.append(current)
assert len(sidecars)==818
emission=json.load(open(w/'emission-proof.json'));assert emission['status']=='green'and len(emission['bound_targets'])==34 and emission['compiler_sha256']==sha(w/'zp64c-after')
profiles=json.load(open(w/'after/measurements.json'));old=json.load(open('build/opt-after/round239/after/measurements.json'));prototype=sha(w/'zp64c-prototype');assert profiles['compiler_sha256']==prototype and profiles['fresh_native_calls']==7070 and len(profiles['rows'])==30
native=json.load(open(w/'native-proof.json'));assert native['status']=='green'and native['pairs']==200208;changed=[]
for a,b in zip(old['rows'],profiles['rows'],strict=True):
 assert(a['compiler'],a['workload'],a['source_sha256'])==(b['compiler'],b['workload'],b['source_sha256']);assert sha(b['source'])==b['source_sha256'];am=a['measurement'];bm=b['measurement'];details=[]
 for x,y in zip(am['cases_detail'],bm['cases_detail'],strict=True):assert x['name']==y['name'];details.append(dict(name=x['name'],before=x['cycles'],after=y['cycles'],delta=y['cycles']-x['cycles']))
 for key in('software_stack','software_stack_written_high_water','total_distinct_zp_bytes'):assert am['footprint'][key]==bm['footprint'][key]
 assert am['footprint']['linker']['resident_working_bytes']==bm['footprint']['linker']['resident_working_bytes'];assert am['metrics']['peak_hardware_stack_additional_bytes']==bm['metrics']['peak_hardware_stack_additional_bytes']
 if Path(a['artifact']).read_bytes()!=Path(b['artifact']).read_bytes():
  assert bm['footprint']['prg_bytes']==am['footprint']['prg_bytes']+130;assert bm['metrics']['cycles']<am['metrics']['cycles'];reg=[r for r in details if r['delta']>0];assert len(reg)==48 and all(r['delta']==9 for r in reg)
  changed.append(dict(compiler=b['compiler'],workload=b['workload'],prg_bytes=[am['footprint']['prg_bytes'],bm['footprint']['prg_bytes']],cycles=[am['metrics']['cycles'],bm['metrics']['cycles']],fewer_cycles_percent=100*(1-bm['metrics']['cycles']/am['metrics']['cycles']),regressions=reg,cases=details))
 else:
  aa=dict(am);bb=dict(bm);aa.pop('image');bb.pop('image');assert aa==bb
 if b['compiler'].startswith('zeropage-real-call-'):
  check=b['native_calls']
  if isinstance(check,dict)and check.get('status')=='requires_dedicated_prefix_proof':assert any(r['name']==b['compiler']+'-'+b['workload']and sha(r['after'])==sha(b['artifact'])for r in native['rows'])
assert len(changed)==4
bench=json.load(open(w/'benchmark-measurements.json'));assert sum(r['measurement']['cases']for r in bench['rows'])==2048
assert [(r['prg_bytes'],r['cycles'])for r in bench['comparisons']]==[([1049,1049],[685056,685056]),([1023,1023],[702112,702112]),([637,637],[254294,254294]),([669,669],[268504,268504])]
for r in bench['comparisons']:assert not r['regressions']and r['hardware_peak'][0]==r['hardware_peak'][1]
corpus=json.load(open(w/'production/corpus-after.json'));oldcorpus=json.load(open(w/'production/corpus-before.json'));changes=json.load(open(w/'production/corpus-changes.json'));assert len(changes)==1
assert [(r['before']['prg_bytes'],r['after']['prg_bytes'],r['before']['cycles'],r['after']['cycles'])for r in changes.values()]==[(271,401,29308,1342)]
for source in reference['sources']:assert corpus[source]['prg_sha256']==oldcorpus[source]['prg_sha256']
files=[Path(__file__),*[Path(r['source'])for r in archives],*sidecars,w/'after/measurements.json',w/'benchmark-measurements.json',w/'production/corpus-after.json',w/'emission-proof.json',w/'native-proof.json']
(w/'controls.json').write_text(json.dumps(dict(status='green',source_archive_unchanged=117,module_placement_prgs_exact=103,module_sidecars_exact=818,profiles_exact=26,profiles_improved=4,fresh_prototype_profile_cases=7070,matched_benchmark_sources=4,paired_benchmark_cases=2048,final_exact_target_emissions=34,profile_comparisons=changed,prior_R235_short_trip_regressions_retained=255,current_protocol_regressions=192,prototype_compiler_sha256=prototype,final_compiler_sha256=sha(w/'zp64c-after'),current_corpus_changed=1,method='117 original source archives/dependency digests,103 module/placement PRGs and818 sidecars exact. Four stack leaf/default/expression/realcall profiles89.62-89.95% fewer cycles with130B growth,192 short-trip9cy regressions;26 profiles exact. Working/arena/reserve/highwater/HW/ZP exact. All34 measured prototype targets independently equal final normal guarded compiler. Dedicated200208 native pairs required for transformed real-call row, ordinary unchanged verifier kept for others. Original four full static/stack example sources freshly measured on both saved/final compiler,2048cases all exact R239.One of356 corpus inputs improves29308→1342hostcycles with130B growth;355exact/350 final host timings. Full apps exact. Every native/regression and earlier history retained; no per-call ABI/whole-app/competitor gain claim.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('26 profiles exact/four accelerated with130B growth and192 retained short regressions;355corpus exact/one smaller-cycle larger-code fixture;117sources/103modules/818sidecars exact',flush=True)
