"""Retain complete source/interface/memory history and every short-loop regression."""
import csv,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest
w=Path('build/opt-after/round235');prior=json.load(open('AgentWorking/optimization/round234-regional-pointer-forwarding.json'));archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
reference=json.load(open('build/opt-after/round227/module-controls.json'));sidecars=[]
for p,h in reference['sha256'].items():
 if '/module-sidecars/'not in p:continue
 current=w/'module-sidecars'/Path(p).name;assert sha(current)==h;sidecars.append(current)
assert len(sidecars)==818
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in ('before','after')]
for source in reference['sources']:assert corpus[0][source]['prg_sha256']==corpus[1][source]['prg_sha256']
assert len(reference['sources'])==103
profiles=[json.load(open(w/p/'measurements.json'))for p in ('before','after')];comparisons=[];files=[Path(__file__),*sidecars,*[Path(r['source'])for r in archives],w/'before/measurements.json',w/'after/measurements.json',w/'benchmark-measurements.json',w/'production/corpus-after.json']
for p,data in zip(('before','after'),profiles):assert data['fresh_native_calls']==7070 and data['compiler_sha256']==sha(w/('zp64c-'+p))and len(data['rows'])==30
for x,y in zip(profiles[0]['rows'],profiles[1]['rows'],strict=True):
 assert(x['compiler'],x['workload'],x['source_sha256'])==(y['compiler'],y['workload'],y['source_sha256']);old,new=x['measurement'],y['measurement'];details=[]
 for s,t in zip(old['cases_detail'],new['cases_detail'],strict=True):
  assert s['name']==t['name'];details.append(dict(name=s['name'],before=s['cycles'],after=t['cycles'],delta=t['cycles']-s['cycles']))
 f,g=old['footprint'],new['footprint']
 for field in ('software_stack','software_stack_written_high_water','total_distinct_zp_bytes','mmio_bytes_touched','cpu_port_bytes_touched'):assert f[field]==g[field],field
 assert f['linker']['resident_working_bytes']==g['linker']['resident_working_bytes']and old['metrics']['peak_hardware_stack_additional_bytes']==new['metrics']['peak_hardware_stack_additional_bytes']
 changed=Path(x['artifact']).read_bytes()!=Path(y['artifact']).read_bytes();assert changed==any(d['delta']for d in details)
 comparisons.append(dict(compiler=y['compiler'],workload=y['workload'],source=y['source'],prg_bytes=[f['prg_bytes'],g['prg_bytes']],cycles=[old['metrics']['cycles'],new['metrics']['cycles']],fewer_percent=100*(old['metrics']['cycles']-new['metrics']['cycles'])/old['metrics']['cycles'],changed=changed,footprints=[f,g],hardware_peak=[old['metrics']['peak_hardware_stack_additional_bytes'],new['metrics']['peak_hardware_stack_additional_bytes']],per_case=details,regressions=[d for d in details if d['delta']>0]))
 for r in(x,y):
  assert sha(r['artifact'])==r['files']['workload.prg'];files.extend(Path(r['artifact']+s)for s in('','.asm','.labels','.zpmap.json'));assert sha(r['source'])==r['source_sha256']
changed=[r for r in comparisons if r['changed']];assert len(changed)==14;regressions=sum(len(r['regressions'])for r in changed)
bench=json.load(open(w/'benchmark-measurements.json'));assert sum(r['measurement']['cases']for r in bench['rows'])==2048
for r in bench['comparisons']:assert r['prg_bytes'][0]==r['prg_bytes'][1]and r['cycles'][0]==r['cycles'][1]and not r['regressions']
(w/'profile-comparisons.json').write_text(json.dumps(dict(status='green',rows=comparisons,changed=14,unchanged=16,regression_cases=regressions),indent=2)+'\n');files.append(w/'profile-comparisons.json')
with(w/'profile-comparisons.csv').open('w')as f:
 writer=csv.writer(f);writer.writerow(['profile','workload','before_bytes','after_bytes','before_cycles','after_cycles','fewer_percent','regression_cases'])
 for r in comparisons:writer.writerow([r['compiler'],r['workload'],*r['prg_bytes'],*r['cycles'],r['fewer_percent'],len(r['regressions'])])
files.append(w/'profile-comparisons.csv')
(w/'controls.json').write_text(json.dumps(dict(status='green',source_archive_unchanged=117,module_placement_prgs_exact=103,module_sidecars_exact=818,profiles_changed=14,profiles_exact=16,fresh_profile_cases_per_compiler=7070,matched_benchmark_sources=4,paired_benchmark_cases=2048,regression_cases=regressions,method='117 original first-class source archives/digests remain,103 module/placement PRGs and818 public/DLL/ordinal/relocation sidecars exact. All30 retained source profiles rebuilt/7070 cases freshly verified per normal compiler. All full footprint/HW/arena/working/ZP measures retained;14 improve cycles,16 exact. Every short-count regression retained and one+2B profile explicit. Four original matched static/stack arithmetic/comparison sources freshly compiled both/2048cases exact, separate from changed caller-loop suite. No competitor or complete-app gain this round.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('103modules/818sidecars/117sources/30profiles/four matched ABI sources green; short-case regressions',regressions,flush=True)
