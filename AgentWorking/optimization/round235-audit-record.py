"""Freeze/re-audit R235 original, prior-round and additive source histories."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round235');out=Path('AgentWorking/optimization');dest=out/'round235-loop-stack-reservation.json';prior_path=out/'round234-regional-pointer-forwarding.json';prior=json.load(open(prior_path));before=sha(w/'zp64c-before');after=sha(w/'zp64c-after')
assert before==prior['compiler_after_sha256']=='4478f60f9dc353390daa62544f7c007cc8537aee1437baa3133caf1aef5aabec';assert after=='dcce3238a9fc1efc7a7af6392473234b56546fe1ad2c2cb01cf5ff7b6a95fb83';assert sha('zig-out/bin/zp64c')in(before,after)
names=['compiler-build-evidence.json','binding-proof.json','native-proof.json','adverse/proof.json','controls.json','vice/proof.json','benchmark-builds.json','benchmark-measurements.json','application-builds.json','profile-comparisons.json'];docs={};proofs={};files={Path(__file__),w/'install.py',prior_path}
for name in names:
 p=w/name;d=json.load(open(p));assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():assert sha(path)==h,path;files.add(Path(path))
 docs[name]=d;proofs[name]=dict(path=str(p),sha256=sha(p));files.add(p)
build=docs['compiler-build-evidence.json'];assert build['binary_sha256']==after
assert '1569/1569 tests passed'in(w/'unit.log').read_text();assert 'All 8 tests passed.'in(w/'targeted-unit.log').read_text()
assert 'host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'in(w/'host-final.log').read_text()
assert 'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text();assert not list(Path('src').rglob('*r235*'))
assert len(docs['binding-proof.json']['rows'])==33 and all(r['pre_loop_equals_saved_compiler']for r in docs['binding-proof.json']['rows'])
native=docs['native-proof.json'];assert native['pairs']==97860 and len(native['rows'])==17
assert [sum(r['result'][k][0]for r in native['rows'])for k in('source_boundaries','full_stack_parameter_bytes','real_jsrs')]==[6859200,23806760,3429600]
assert len(docs['adverse/proof.json']['source_controls'])==7 and len(docs['adverse/proof.json']['native_faults'])==3
assert docs['vice/proof.json']['source_cases']==54 and docs['vice/proof.json']['steps']==12
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in('before','after')];assert len(corpus[0])==len(corpus[1])==356 and corpus[0].keys()==corpus[1].keys();changes=json.load(open(w/'production/corpus-changes.json'));assert len(changes)==6
for source,b in corpus[1].items():
 a=corpus[0][source];assert a['source_sha256']==b['source_sha256']==sha(source)and a['input_sha256']==b['input_sha256']==input_digest(source)
 if source not in changes:assert a['prg_sha256']==b['prg_sha256']and a.get('cycles')==b.get('cycles')
 for r in(a,b):assert sha(r['artifact'])==r['prg_sha256'];files.update(Path(r['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
current=dict(inputs=356,changed=6,size_delta=sum(b['prg_bytes']-corpus[0][s]['prg_bytes']for s,b in corpus[1].items()),cycle_delta=sum(b.get('cycles',0)-corpus[0][s].get('cycles',0)for s,b in corpus[1].items()),host_timing_rows=sum('cycles'in b for b in corpus[1].values()))
assert current['size_delta']==2 and current['cycle_delta']==-12848 and current['host_timing_rows']==350
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and all(corpus[1][s]['input_sha256']==r['input_sha256']for s,r in original.items());history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6526,cycle_delta=-123881)
additive={s:dict(before=corpus[0][s],after=corpus[1][s])for s in corpus[1]if s not in original};assert len(additive)==35
controls=docs['controls.json'];assert (controls['source_archive_unchanged'],controls['module_placement_prgs_exact'],controls['module_sidecars_exact'],controls['profiles_changed'],controls['profiles_exact'],controls['regression_cases'])==(117,103,818,14,16,255)
for phase,binary in(('before',before),('after',after)):
 p=json.load(open(w/phase/'measurements.json'));assert p['compiler_sha256']==binary and p['fresh_native_calls']==7070
 for r in p['rows']:assert r['compiler_sha256']==binary and sha(r['source'])==r['source_sha256']
bench=docs['benchmark-measurements.json'];assert sum(r['measurement']['cases']for r in bench['rows'])==2048
assert [(r['prg_bytes'],r['cycles'])for r in bench['comparisons']]==[([1049,1049],[685056,685056]),([1063,1063],[714912,714912]),([637,637],[254294,254294]),([693,693],[276184,276184])]
for r in bench['rows']:assert r['compiler_sha256']==(before if r['phase']=='before'else after)
apps=docs['application-builds.json'];assert [r['prg_bytes']for r in apps['rows']]==[35058,7518,7677]and not any(r['changed']for r in apps['rows'])
for r in apps['rows']:assert Path(r['before']).read_bytes()==Path(r['after']).read_bytes()and sha(r['source'])==r['source_sha256']
archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256'];files.update((Path(r['source']),Path(r['archived_source'])))
oldbuild=json.load(open('build/opt-after/round234/compiler-build-evidence.json'));paths=[Path(p)for p,h in build['sha256'].items()if oldbuild['sha256'].get(p)!=h];assert set(map(str,paths))=={'src/codegen/tass64/pipeline.zig','src/codegen/tass64/cfg_dead_values.zig','src/codegen/tass64/loop_stack_reservation.zig','src/loop_stack_reservation_tests.zig','src/root.zig'}
sourcefiles={p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm')};assert len(sourcefiles)==206 and sourcefiles=={Path(p)for p in build['sha256']}
outputs={};patch=''
for source in paths:
 if str(source)in oldbuild['sha256']:
  baseline=w/'pre-source'/source;assert sha(baseline)==oldbuild['sha256'][str(source)];oldtext=baseline.read_text()
 else:oldtext=''
 outputs['round235-code-'+source.name]=source.read_text();patch+=''.join(difflib.unified_diff(oldtext.splitlines(keepends=True),source.read_text().splitlines(keepends=True),fromfile='a/'+str(source),tofile='b/'+str(source)))
outputs['round235-implementation.patch']=patch
for name,p in [('design',Path('AgentWorking/LOOP_STACK_RESERVATION_R235.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round235-'+name+'.md']=p.read_text();files.add(p)
for name in('record.py','install.py','inventory.py','native.cpp','native-run.py','adverse.py','vice.py','controls.py'):outputs['round235-audit-'+name]=(w/name).read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=235,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL);outputs['round235-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
outputs['round235-additive-history.json']=json.dumps(additive,indent=2)+'\n';outputs['round235-profile-comparisons.json']=json.dumps(docs['profile-comparisons.json'],indent=2)+'\n';outputs['round235-paired-benchmark-measurements.json']=json.dumps(bench,indent=2)+'\n'
for p in w.rglob('*'):
 if p.is_file()and p.name not in('installation.json','record.log','audit.log','install.log')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(sourcefiles);files.update(Path(p)for p in('AgentWorking/LEARNINGS.md','AgentWorking/SESSION_NOTES.md','AgentWorking/OPTIMIZATION_FINDINGS.md','docs/abi.md','docs/language.md','docs/memory-model.md','../zeropage-tooling/bin/zig','../zeropage-tooling/bin/64tass','build/opt-after/round151/calibration-peddle-built.dylib'))
checking='--check'in sys.argv
for name,data in outputs.items():
 p=out/name
 if checking:assert p.read_text()==data,p
 else:p.write_text(data)
 files.add(p)
record=dict(format='zeropage-optimization-round-v1',round=235,status='verified',compiler_before_sha256=before,compiler_after_sha256=after,prior_record=str(prior_path),design='AgentWorking/LOOP_STACK_RESERVATION_R235.md',proofs=proofs,source_archive=archives,original_corpus_history=history,current_corpus=current,additive_inputs=35,profiles=dict(changed=14,exact=16,fewer_cycles_percent_range=[min(r['fewer_percent']for r in docs['profile-comparisons.json']['rows']if r['changed']),max(r['fewer_percent']for r in docs['profile-comparisons.json']['rows']if r['changed'])],regressions=255,zero_trip_regressions=dict(cases=239,cycles_each=10),masked_one_trip_regressions=dict(cases=16,cycles_each=2),masked_prg_bytes=[291,293]),memory=dict(loaded_mutable_unchanged=True,full_frames_and_capacity_unchanged=True,arena_reservation_unchanged=256,observed_written_high_water_unchanged=True,zero_page_bytes_unchanged=6,hardware_peak_unchanged=True,caller_reservation_lifetime='Longer through loop; actual callee entry/return FP/SP exact, transient caller SP parks at top, restored on common exit.'),applications=dict(changed=0,prg_bytes=[35058,7518,7677],previous_renderer_and_startup_proof='Historical R234, no new app speedup.'),checks=dict(zig_tests=1569,targeted_tests_including_imports=8,host_language_pass=241,host_compile_fail=571,host_runtime_fail=9,host_smoke=109,section_fixtures=74,actual_normal_source_native_pairs=97860,source_boundaries_per_phase=6859200,full_stack_parameter_bytes_per_phase=23806760,real_jsrs_per_phase=3429600,source_fallbacks=7,native_faults=3,vice_cases=54,vice_steps=12,profile_cases_per_phase=7070,matched_static_stack_benchmark_cases=2048,module_prgs_exact=103,module_sidecars_exact=818,source_archives_exact=117),next='Measured repeated nested frame/producer/link traffic, broader recurrences/reductions/induction-address loops and per-access app copy/index admission ranked by dynamic savings and coverage versus proof effort.',goal_status='active',sha256={str(p):sha(p)for p in sorted(files)})
text=json.dumps(record,indent=2)+'\n'
if checking:assert dest.read_text()==text,'frozen metadata mismatch'
else:dest.write_text(text)
print('R235 frozen audit green',after,len(files),'hashes;14stack profiles3.7–8.1%fewer cycles, all255short regressions retained; goal active',flush=True)
