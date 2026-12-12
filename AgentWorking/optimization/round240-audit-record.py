"""Freeze and independently re-audit all R240 evidence and separate histories."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round240');out=Path('AgentWorking/optimization');dest=out/'round240-stack-recurrence-prefix.json';prior_path=out/'round239-transient-stack-stores.json';prior=json.load(open(prior_path));before=sha(w/'zp64c-before');after=sha(w/'zp64c-after');prototype=sha(w/'zp64c-prototype')
assert before==prior['compiler_after_sha256']=='8c6a67efb11da398a95bf67410d5771c5c9e8687338fe1088cdb0043b22f68fe';assert after=='907cb87406851f251e4effb2cd322e9af0e90ca04984f02e595ab6c7e4d9dc13';assert prototype=='395f473c94f635958ea173d64baf7ad2349656d1fab3218c6451736ffd5b1db2';assert sha('zig-out/bin/zp64c')in(before,after)
referents={'compiler-prototype-evidence.json':{'src/codegen/tass64/stack_recurrence_prefix.zig':str(w/'prototype-source/src/codegen/tass64/stack_recurrence_prefix.zig')},'prototype-benchmark-builds.json':{str(w/'zp64c-after'):str(w/'zp64c-prototype'),str(w/'compiler-build-evidence.json'):str(w/'compiler-prototype-evidence.json')},'prototype-benchmark-measurements.json':{str((w/'benchmark_measure.py').resolve()):str(w/'prototype-benchmark_measure.py'),str(w/'benchmark-builds.json'):str(w/'prototype-benchmark-builds.json')}}
names=['compiler-build-evidence.json','compiler-prototype-evidence.json','binding-proof.json','emission-proof.json','native-proof.json','adverse-proof.json','controls.json','vice/proof.json','benchmark-builds.json','benchmark-measurements.json','application-builds.json','prototype-benchmark-builds.json','prototype-benchmark-measurements.json'];docs={};proofs={};files={Path(__file__),w/'install.py',prior_path}
for name in names:
 p=w/name;d=json.load(open(p));assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():
  target=referents.get(name,{}).get(path,path);assert sha(target)==h,(name,path,target);files.add(Path(target))
 docs[name]=d;proofs[name]=dict(path=str(p),sha256=sha(p));files.add(p)
assert '1588/1588 tests passed'in(w/'unit.log').read_text()and'All 7 tests passed.'in(w/'targeted-final-unit.log').read_text()
assert 'host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'in(w/'host-final.log').read_text();assert 'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text();assert not list(Path('src').rglob('.*inventory*'))
binding=docs['binding-proof.json'];assert len(binding['rows'])==34 and sum(r['changed']for r in binding['rows'])==4
for r in binding['rows']:assert r['pre_pass_equals_saved_compiler']and sha(r['source'])==r['source_sha256'];files.update((Path(r['source']),Path(r['before_artifact']),Path(r['artifact'])))
emission=docs['emission-proof.json'];assert len(emission['bound_targets'])==34 and len(emission['rows'])==4 and emission['compiler_sha256']==after
for r in emission['bound_targets']:assert sha(r['final'])==sha(r['prototype'])==r['sha256']
for r in emission['rows']:assert r['prg_growth']==130 and r['full_helper_code_unchanged']and r['data_extents_exact'];assert [s['target']for s in r['actual_calls'][0]]==[s['target']for s in r['actual_calls'][1]]
native=docs['native-proof.json'];assert len(native['rows'])==4 and native['pairs']==200208
totals={k:[sum(r['result'][k][i]for r in native['rows'])for i in(0,1)]for k in('source_boundaries','parameter_bytes','real_jsrs','cycles','php_pushes','own_return_bytes')}
assert totals['source_boundaries']==[10666080,4998336]and totals['parameter_bytes']==[39060576,16389600]and totals['real_jsrs']==[5333040,2499168]
for r in native['rows']:
 q=r['result'];assert q['hardware_peak']==[8,8]and q['worst_positive_delta']==30 and q['decimal_fallback_invocations']==7168
 details=Path(str(w/'native-proof'/(r['name']+'.cases'))+'.jsonl');cases=[json.loads(s)for s in details.read_text().splitlines()];assert len(cases)==q['pairs']and sum(c['before']for c in cases)==q['cycles'][0]and sum(c['after']for c in cases)==q['cycles'][1]and sum(c['delta']>0 for c in cases)==q['regressions']and all(c['delta']==c['after']-c['before']for c in cases)
assert len(docs['adverse-proof.json']['source_controls'])==7 and len(docs['adverse-proof.json']['native_faults'])==4
assert docs['vice/proof.json']['source_cases']==72 and docs['vice/proof.json']['steps']==8 and len(docs['vice/proof.json']['rows'])==4
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in('before','after')];changes=json.load(open(w/'production/corpus-changes.json'));assert len(corpus[0])==len(corpus[1])==356 and corpus[0].keys()==corpus[1].keys()and len(changes)==1
for source,b in corpus[1].items():
 a=corpus[0][source];assert a['source_sha256']==b['source_sha256']==sha(source)and a['input_sha256']==b['input_sha256']==input_digest(source)
 if source not in changes:assert a['prg_sha256']==b['prg_sha256']and a.get('cycles')==b.get('cycles')
 for r in(a,b):assert sha(r['artifact'])==r['prg_sha256'];files.update(Path(r['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
delta=dict(size=sum(b['prg_bytes']-corpus[0][s]['prg_bytes']for s,b in corpus[1].items()),cycles=sum(b.get('cycles',0)-corpus[0][s].get('cycles',0)for s,b in corpus[1].items()));assert delta==dict(size=130,cycles=-27966)
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and all(corpus[1][s]['input_sha256']==r['input_sha256']for s,r in original.items());history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6654,cycle_delta=-124290)
additive={s:dict(before=corpus[0][s],after=corpus[1][s])for s in corpus[1]if s not in original};assert len(additive)==35 and all(s not in original for s in changes)
controls=docs['controls.json'];assert (controls['source_archive_unchanged'],controls['module_placement_prgs_exact'],controls['module_sidecars_exact'],controls['profiles_exact'],controls['profiles_improved'],controls['fresh_prototype_profile_cases'],controls['current_protocol_regressions'])==(117,103,818,26,4,7070,192)
profiles=json.load(open(w/'after/measurements.json'));assert profiles['compiler_sha256']==prototype and profiles['fresh_native_calls']==7070 and len(profiles['rows'])==30 and profiles['script_sha256']==sha(w/'profiles.py')
for r in profiles['rows']:assert r['compiler_sha256']==prototype and sha(r['source'])==r['source_sha256']
bench=docs['benchmark-measurements.json'];assert sum(r['measurement']['cases']for r in bench['rows'])==2048
assert [(r['prg_bytes'],r['cycles'])for r in bench['comparisons']]==[([1049,1049],[685056,685056]),([1023,1023],[702112,702112]),([637,637],[254294,254294]),([669,669],[268504,268504])]
for r in bench['rows']:assert r['compiler_sha256']==(before if r['phase']=='before'else after)
apps=docs['application-builds.json'];assert [r['prg_bytes']for r in apps['rows']]==[35058,7518,7677]and not any(r['changed']for r in apps['rows'])
archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256'];files.update((Path(r['source']),Path(r['archived_source'])))
build=docs['compiler-build-evidence.json'];assert build['binary_sha256']==after;oldbuild=json.load(open('build/opt-after/round239/compiler-build-evidence.json'));paths=[Path(p)for p,h in build['sha256'].items()if oldbuild['sha256'].get(p)!=h]
assert set(map(str,paths))=={'src/codegen/tass64/pipeline.zig','src/codegen/tass64/closed_word_recurrence.zig','src/codegen/tass64/loop_recurrence.zig','src/codegen/tass64/stack_recurrence_prefix.zig','src/stack_recurrence_prefix_tests.zig','src/root.zig'}
sourcefiles={p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm')};assert len(sourcefiles)==214 and sourcefiles=={Path(p)for p in build['sha256']}
assert [p for p,h in build['sha256'].items()if docs['compiler-prototype-evidence.json']['sha256'].get(p)!=h]==['src/codegen/tass64/stack_recurrence_prefix.zig']
outputs={};patch=''
for source in paths:
 if str(source)in oldbuild['sha256']:
  baseline=w/'pre-source'/source;assert sha(baseline)==oldbuild['sha256'][str(source)];oldtext=baseline.read_text()
 else:oldtext=''
 outputs['round240-code-'+source.name]=source.read_text();patch+=''.join(difflib.unified_diff(oldtext.splitlines(keepends=True),source.read_text().splitlines(keepends=True),fromfile='a/'+str(source),tofile='b/'+str(source)))
outputs['round240-implementation.patch']=patch
for name,p in [('design',Path('AgentWorking/STACK_RECURRENCE_PREFIX_R240.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round240-'+name+'.md']=p.read_text();files.add(p)
for name in('record.py','install.py','inventory.py','bind-native.py','native.cpp','native-run.py','adverse.py','vice.py','controls.py','build-compiler.py','decimal-probe.cpp'):outputs['round240-audit-'+name]=(w/name).read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=240,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL,execution_provenance='350 host timings/six extras/full apps/four matched example pairs execute final normal CLI;30 profile timings execute saved prototype, all34 target images/labels/full normalized maps bound to final CLI.'if phase=='after'else'Accepted R239 corpus baseline, not claimed fresh R240 corpus executions.');outputs['round240-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
outputs['round240-additive-history.json']=json.dumps(additive,indent=2)+'\n';outputs['round240-paired-benchmark-measurements.json']=json.dumps(bench,indent=2)+'\n';outputs['round240-profile-builds.json']=(w/'after/measurements.json').read_text()
for p in w.rglob('*'):
 if p.is_file()and p.name not in('installation.json','record.log','audit.log','install.log')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(sourcefiles);files.update(Path(p)for p in('AgentWorking/LEARNINGS.md','AgentWorking/SESSION_NOTES.md','AgentWorking/OPTIMIZATION_FINDINGS.md','docs/abi.md','docs/language.md','docs/memory-model.md','build/optimization-research/oscar64-InterCode.cpp','../zeropage-tooling/bin/zig','../zeropage-tooling/bin/64tass','build/opt-after/round151/calibration-peddle-built.dylib'))
checking='--check'in sys.argv
for name,data in outputs.items():
 p=out/name
 if checking:assert p.read_text()==data,p
 else:p.write_text(data)
 files.add(p)
record=dict(format='zeropage-optimization-round-v1',round=240,status='verified',compiler_before_sha256=before,compiler_after_sha256=after,prototype_compiler_sha256=prototype,prior_record=str(prior_path),design='AgentWorking/STACK_RECURRENCE_PREFIX_R240.md',proofs=proofs,historical_measurement_referents=referents,prototype_metadata_erratum='Initial prototype paired report method text inherited R236; actual command/compiler hashes bind saved R239. Both pairs freshly rebuilt/remeasured using final normal CLI with corrected R239 provenance. Originals retained.',source_archive=archives,original_corpus_history=history,current_corpus=dict(inputs=356,changed=1,size_delta=130,host_timing_rows=350,cycle_delta=-27966),additive_inputs=35,profile_comparisons=controls['profile_comparisons'],paired_abi_comparisons=bench['comparisons'],native_totals_per_phase=totals,memory=dict(loaded_code_growth_per_changed_image=130,new_allocations=0,complete_frames_and_arena_capacities_unchanged=True,profile_arena_highwater=4,profile_working_bytes=13,profile_timed_hardware_peak=6,full_main_hardware_peak=8,configured_ZP_bytes=6),application_history=dict(images_exact_R239=True,fresh_app_timing_claim=False),checks=dict(zig_tests=1588,host_language_pass=241,host_compile_fail=571,host_runtime_fail=9,host_smoke=109,section_fixtures=74,native_pairs=200208,complete_CLI_inventories=34,retained_source_native_call_bindings=4,source_fallbacks=7,native_faults=4,vice_cases=72,vice_steps=8,prototype_profile_cases=7070,matched_static_stack_benchmark_cases=2048,final_exact_target_emissions=34,module_prgs_exact=103,module_sidecars_exact=818,source_archives_exact=117,current_protocol_regressions=192,prior_R235_regressions_retained=255),next='Select a measured regional application loop/address induction/reduction consumer versus broader retained-prefix nested/doubling source frame reconstruction by expected savings and proof effort; keep original complete applications and ABI pairs.',goal_status='active',sha256={str(p):sha(p)for p in sorted(files)})
text=json.dumps(record,indent=2)+'\n'
if checking:assert dest.read_text()==text,'frozen metadata mismatch'
else:dest.write_text(text)
print('R240 frozen audit green',after,len(files),'hashes; four stack leaf profiles accelerated with130B growth; one additive fixture−27966hostcycles/+130B; goal active',flush=True)
