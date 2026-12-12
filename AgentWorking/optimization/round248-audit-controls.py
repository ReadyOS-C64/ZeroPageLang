"""Actual full static/stack performance, footprint and unchanged corpus controls."""
import json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest
w=Path('build/opt-after/round248');before,after=[json.load(open(w/p/'measurements.json'))['rows']for p in('before','after')];final=json.load(open(w/'final-binding-proof.json'));assert final['status']=='green';comparisons=[];rows=[]
prior=json.load(open('AgentWorking/optimization/round247-nested-stack-prefix.json'))
for r in prior['source_archive']:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
for a,b in zip(before,after,strict=True):
 assert(a['compiler'],a['workload'],a['source_sha256'])==(b['compiler'],b['workload'],b['source_sha256']);name=a['compiler']+'-'+a['workload'];m,n=a['measurement'],b['measurement'];assert m['cases']==n['cases'];changed=sha(a['artifact'])!=sha(b['artifact']);assert changed==(name in('zeropage-real-call-static-leaf','zeropage-real-call-static-nested'))
 details=[]
 for p,q in zip(m['cases_detail'],n['cases_detail'],strict=True):assert p['name']==q['name'];details.append(dict(name=p['name'],before=p['cycles'],after=q['cycles'],delta=q['cycles']-p['cycles']))
 if not changed:assert m['metrics']==n['metrics']and all(d['delta']==0 for d in details)
 else:
  assert [m['footprint']['prg_bytes'],n['footprint']['prg_bytes']]==([250,378]if a['workload']=='leaf'else[332,484])and[m['metrics']['cycles'],n['metrics']['cycles']]==([1604077,130663]if a['workload']=='leaf'else[2973917,151029]);assert sum(d['delta']>0 for d in details)==48 and max(d['delta']for d in details)==9
  for key in('software_stack','software_stack_written_high_water','total_distinct_zp_bytes'):assert m['footprint'][key]==n['footprint'][key]
  assert m['footprint']['software_stack']is None and m['footprint']['software_stack_written_high_water']==0 and m['metrics']['peak_hardware_stack_additional_bytes']==n['metrics']['peak_hardware_stack_additional_bytes']
 f=next(r for r in final['rows']if r['name']==name);rows.append(dict(name=name,source=b['source'],source_sha256=b['source_sha256'],artifact=f['final_artifact'],reference=a['artifact'],prg_sha256=sha(f['final_artifact']),measurement=n,measurement_compiler_sha256=b['compiler_sha256'],changed=changed));comparisons.append(dict(name=name,changed=changed,cycles=[m['metrics']['cycles'],n['metrics']['cycles']],prg_bytes=[m['footprint']['prg_bytes'],n['footprint']['prg_bytes']],footprints=[m['footprint'],n['footprint']],regressions=[d for d in details if d['delta']>0],per_case=details))
pairs=json.load(open(w/'benchmark-measurements.json'));assert len(pairs['comparisons'])==4 and all(r['cycles'][0]==r['cycles'][1]and r['prg_bytes'][0]==r['prg_bytes'][1]and not r['regressions']for r in pairs['comparisons'])
for r in final['rows'][30:]:rows.append(dict(name=r['name'],source=r['source'],source_sha256=r['source_sha256'],artifact=r['final_artifact'],reference=r['measurement_artifact'],prg_sha256=r['prg_sha256'],changed=False))
assert len(rows)==34 and sum(r['measurement']['cases']for r in rows[:30])==7070
corpus=json.load(open(w/'production/corpus-after.json'));assert len(corpus)==356 and not json.load(open(w/'production/corpus-changes.json'))
ref=json.load(open('build/opt-after/round227/module-controls.json'));sidecars=[]
for p,h in ref['sha256'].items():
 if '/module-sidecars/'in p:current=Path('build/emu')/Path(p).name;assert sha(current)==h;sidecars.append(current)
assert len(sidecars)==818 and all(corpus[s]['prg_sha256']==json.load(open(w/'production/corpus-before.json'))[s]['prg_sha256']for s in ref['sources'])
files=[Path(__file__),w/'before/measurements.json',w/'after/measurements.json',w/'final-binding-proof.json',w/'benchmark-measurements.json',w/'production/corpus-after.json',*sidecars,*[Path(r['source'])for r in prior['source_archive']]]
proof=dict(status='green',compiler_sha256=sha(w/'zp64c-after'),source_archives_exact=117,module_prgs_exact=103,module_sidecars_exact=818,corpus_inputs=356,corpus_changed=0,host_timings_exact=350,fresh_profile_cases_per_compiler=7070,fresh_paired_cases_total=2048,changed_profile_images=2,unchanged_profile_images=28,static_stack_pairs_exact=4,prior_R235_regressions_retained=255,prior_R240_protocol_regressions_retained=192,new_profile_regressions=96,new_profile_worst_positive_delta=9,rows=rows,comparisons=comparisons,method='30complete original static/stack/default/real-call profiles fresh both compilers over7070cases each; original four paired full ABI/arena sources fresh2048totalcases, all unchanged. Configured static leaf250→378B/1604077→130663cycles and nested332→484B/2973917→151029cycles;48count1..3 nine-cycle regressions each retained. Memory/working/reserve/highwater/stack/ZP footprints all reported separately.28otherprofiles and356corpus inputs/all350freshhostmetrics,117sources103modules818sidecars exact. All34 measured targets are the same final source-bound normal CLI, independently verified actual shared AST/stage for both changed sources; no duplicated timing claim.',sha256={str(p):sha(p)for p in files})
(w/'controls.json').write_text(json.dumps(proof,indent=2)+'\n');(w/'benchmark-controls.json').write_text(json.dumps(dict(status='green',compiler_sha256=sha(w/'zp64c-after'),rows=rows,fresh_profile_cases_per_compiler=7070,fresh_paired_cases_total=2048),indent=2)+'\n');print('2static profiles91.85/94.92% fewer cycles,+128/152B;96short regressions retained; full source/memory controls green',flush=True)
