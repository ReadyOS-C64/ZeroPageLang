"""Freeze/re-audit R239 with unchanged inputs and original/prior/additive histories."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round239');out=Path('AgentWorking/optimization');dest=out/'round239-transient-stack-stores.json';prior_path=out/'round238-call-availability.json';prior=json.load(open(prior_path));before=sha(w/'zp64c-before');after=sha(w/'zp64c-after');development=sha(w/'zp64c-development')
assert before==prior['compiler_after_sha256']=='c39482c26618ce808a963e482114c131e94acbfa2c7cdc1c129b0eccbb53008b';assert after=='8c6a67efb11da398a95bf67410d5771c5c9e8687338fe1088cdb0043b22f68fe';assert development=='231cab7dfad52e12e29bcbf87b5c8561d28b121ecb5d644ca20456f8995a2887';assert sha('zig-out/bin/zp64c')in(before,after)
referents={'compiler-development-evidence.json':{p:str(w/'pre-source'/p)for p in('src/affine_reduction_tests.zig','src/codegen/tass64/backend_tests.zig')},'benchmark-builds.json':{str(w/'zp64c-after'):str(w/'zp64c-development'),str(w/'compiler-build-evidence.json'):str(w/'compiler-development-evidence.json')}}
names=['compiler-build-evidence.json','compiler-development-evidence.json','binding-proof.json','emission-proof.json','native-proof.json','adverse-proof.json','controls.json','vice/proof.json','benchmark-builds.json','benchmark-measurements.json','application-builds.json','final-emission-proof.json'];docs={};proofs={};files={Path(__file__),w/'install.py',prior_path}
for name in names:
 p=w/name;d=json.load(open(p));assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():
  target=referents.get(name,{}).get(path,path);assert sha(target)==h,(name,path,target);files.add(Path(target))
 docs[name]=d;proofs[name]=dict(path=str(p),sha256=sha(p));files.add(p)
assert '1584/1584 tests passed'in(w/'unit.log').read_text()and'All 7 tests passed.'in(w/'targeted-unit.log').read_text()
assert 'host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'in(w/'host-final.log').read_text();assert 'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text()
assert not list(Path('src').rglob('.*inventory*'))
binding=docs['binding-proof.json'];assert len(binding['rows'])==34 and sum(r['changed']for r in binding['rows'])==6
for r in binding['rows']:assert r['pre_pass_equals_saved_compiler']and sha(r['source'])==r['source_sha256'];files.update((Path(r['source']),Path(r['before_artifact']),Path(r['artifact'])))
emission=docs['emission-proof.json'];assert len(emission['rows'])==6 and [r['bytes_saved']for r in emission['rows']]==[4,4,4,4,40,24]
assert sum(r['configured_pointer_stores_removed']for r in emission['rows'])==sum(r['dead_immediate_loads_removed']for r in emission['rows'])==20
native=docs['native-proof.json'];assert len(native['rows'])==6 and native['pairs']==75408
totals={k:[sum(r['result'][k][i]for r in native['rows'])for i in(0,1)]for k in('source_boundaries','full_stack_parameter_bytes','real_jsrs','ordinary_write_events','park_state_checks','physical_sp_stores')}
assert totals['source_boundaries']==[3530128]*2 and totals['full_stack_parameter_bytes']==[11815624]*2 and totals['real_jsrs']==[1765064]*2 and totals['ordinary_write_events']==[12361964]*2 and totals['park_state_checks']==[985404]*2
for r in native['rows']:
 q=r['result'];assert q['regressions']==q['worst_positive_delta']==0 and q['hardware_peak'][0]==q['hardware_peak'][1]
 details=Path(str(w/'native-proof'/(r['name']+'.cases'))+'.jsonl');cases=[json.loads(s)for s in details.read_text().splitlines()];assert len(cases)==q['pairs']and sum(c['before']for c in cases)==q['cycles'][0]and sum(c['after']for c in cases)==q['cycles'][1]and all(c['delta']==c['after']-c['before']<=0 for c in cases)
assert len(docs['adverse-proof.json']['source_controls'])==5 and len(docs['adverse-proof.json']['native_faults'])==3
assert docs['vice/proof.json']['source_cases']==45 and docs['vice/proof.json']['steps']==10 and len(docs['vice/proof.json']['rows'])==5
final=docs['final-emission-proof.json'];assert final['exact_prgs_labels_and_normalized_maps']==390 and final['final_compiler_sha256']==after and final['only_source_difference']==['src/affine_reduction_tests.zig','src/codegen/tass64/backend_tests.zig']
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in('before','after')];changes=json.load(open(w/'production/corpus-changes.json'));assert len(corpus[0])==len(corpus[1])==356 and corpus[0].keys()==corpus[1].keys()and len(changes)==25
for source,b in corpus[1].items():
 a=corpus[0][source];assert a['source_sha256']==b['source_sha256']==sha(source)and a['input_sha256']==b['input_sha256']==input_digest(source)
 assert b['prg_bytes']<=a['prg_bytes']and b.get('cycles',0)<=a.get('cycles',0)
 if source not in changes:assert a['prg_sha256']==b['prg_sha256']and a.get('cycles')==b.get('cycles')
 for r in(a,b):assert sha(r['artifact'])==r['prg_sha256'];files.update(Path(r['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
delta=dict(size=sum(b['prg_bytes']-corpus[0][s]['prg_bytes']for s,b in corpus[1].items()),cycles=sum(b.get('cycles',0)-corpus[0][s].get('cycles',0)for s,b in corpus[1].items()));assert delta==dict(size=-222,cycles=-2073)
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and all(corpus[1][s]['input_sha256']==r['input_sha256']for s,r in original.items());history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6654,cycle_delta=-124290)
additive={s:dict(before=corpus[0][s],after=corpus[1][s])for s in corpus[1]if s not in original};assert len(additive)==35
controls=docs['controls.json'];assert (controls['source_archive_unchanged'],controls['module_placement_prgs_exact'],controls['module_sidecars_exact'],controls['profiles_exact'],controls['profiles_improved'],controls['fresh_development_profile_cases'])==(117,103,818,26,4,7070)
profiles=json.load(open(w/'after/measurements.json'));assert profiles['compiler_sha256']==development and profiles['fresh_native_calls']==7070 and len(profiles['rows'])==30
for r in profiles['rows']:assert r['compiler_sha256']==development and sha(r['source'])==r['source_sha256']
bench=docs['benchmark-measurements.json'];assert sum(r['measurement']['cases']for r in bench['rows'])==2048
assert [(r['prg_bytes'],r['cycles'])for r in bench['comparisons']]==[([1049,1049],[685056,685056]),([1063,1023],[714912,702112]),([637,637],[254294,254294]),([693,669],[276184,268504])]
for r in bench['rows']:assert r['compiler_sha256']==(before if r['phase']=='before'else development)
apps=docs['application-builds.json'];assert [r['prg_bytes']for r in apps['rows']]==[35058,7518,7677]and not any(r['changed']for r in apps['rows'])
archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256'];files.update((Path(r['source']),Path(r['archived_source'])))
build=docs['compiler-build-evidence.json'];assert build['binary_sha256']==after;oldbuild=json.load(open('build/opt-after/round238/compiler-build-evidence.json'));paths=[Path(p)for p,h in build['sha256'].items()if oldbuild['sha256'].get(p)!=h]
assert set(map(str,paths))=={'src/codegen/tass64/pipeline.zig','src/codegen/tass64/loop_stack_reservation.zig','src/codegen/tass64/transient_stack_stores.zig','src/transient_stack_store_tests.zig','src/root.zig','src/affine_reduction_tests.zig','src/codegen/tass64/backend_tests.zig'}
sourcefiles={p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm')};assert len(sourcefiles)==212 and sourcefiles=={Path(p)for p in build['sha256']}
outputs={};patch=''
for source in paths:
 if str(source)in oldbuild['sha256']:
  baseline=w/'pre-source'/source;assert sha(baseline)==oldbuild['sha256'][str(source)];oldtext=baseline.read_text()
 else:oldtext=''
 outputs['round239-code-'+source.name]=source.read_text();patch+=''.join(difflib.unified_diff(oldtext.splitlines(keepends=True),source.read_text().splitlines(keepends=True),fromfile='a/'+str(source),tofile='b/'+str(source)))
outputs['round239-implementation.patch']=patch
for name,p in [('design',Path('AgentWorking/TRANSIENT_STACK_STORES_R239.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round239-'+name+'.md']=p.read_text();files.add(p)
for name in('record.py','install.py','inventory.py','bind-native.py','native.cpp','native-run.py','adverse.py','vice.py','controls.py','build-compiler.py','final-emit.py'):outputs['round239-audit-'+name]=(w/name).read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=239,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL,execution_provenance='350host timings/six extras/30profiles/four pairs executed development231cab7d; exact final390PRG/label/map byte binding. VICE after images fresh final normal CLI.'if phase=='after'else'Accepted saved R238 baseline, not claimed fresh R239 executions.');outputs['round239-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
outputs['round239-additive-history.json']=json.dumps(additive,indent=2)+'\n';outputs['round239-paired-benchmark-measurements.json']=json.dumps(bench,indent=2)+'\n';outputs['round239-profile-builds.json']=(w/'after/measurements.json').read_text()
for p in w.rglob('*'):
 if p.is_file()and p.name not in('installation.json','record.log','audit.log','install.log')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(sourcefiles);files.update(Path(p)for p in('AgentWorking/LEARNINGS.md','AgentWorking/SESSION_NOTES.md','AgentWorking/OPTIMIZATION_FINDINGS.md','docs/abi.md','docs/language.md','docs/memory-model.md','build/optimization-research/oscar64-InterCode.cpp','../zeropage-tooling/bin/zig','../zeropage-tooling/bin/64tass','build/opt-after/round151/calibration-peddle-built.dylib'))
checking='--check'in sys.argv
for name,data in outputs.items():
 p=out/name
 if checking:assert p.read_text()==data,p
 else:p.write_text(data)
 files.add(p)
record=dict(format='zeropage-optimization-round-v1',round=239,status='verified',compiler_before_sha256=before,compiler_after_sha256=after,development_compiler_sha256=development,prior_record=str(prior_path),design='AgentWorking/TRANSIENT_STACK_STORES_R239.md',proofs=proofs,historical_measurement_referents=referents,source_archive=archives,original_corpus_history=history,current_corpus=dict(inputs=356,changed=25,size_delta=-222,host_timing_rows=350,cycle_delta=-2073),additive_inputs=35,profile_comparisons=controls['profile_comparisons'],paired_abi_comparisons=bench['comparisons'],native_totals_per_phase=totals,memory=dict(loaded_size_saving_equals_PRG_saving=True,new_allocations=0,complete_frames_and_arena_capacities_unchanged=True,arena_highwater_nested=17,arena_highwater_byte=8,arena_highwater_paired=[7,4],paired_working_bytes=[2,2],paired_timed_hardware_peak=[4,4],configured_ZP_unchanged=True),application_history=dict(images_exact_R238=True,original_main_recent=[42530,41846],idiomatic_main_recent=[42513,41829],fresh_app_timing_claim=False),checks=dict(zig_tests=1584,host_language_pass=241,host_compile_fail=571,host_runtime_fail=9,host_smoke=109,section_fixtures=74,native_pairs=75408,complete_CLI_inventories=34,independent_native_edit_certificates=6,source_boundaries_per_phase=3530128,full_stack_parameter_bytes_per_phase=11815624,ordinary_write_events_per_phase=12361964,source_fallbacks=5,native_faults=3,vice_cases=45,vice_steps=10,development_profile_cases_per_phase=7070,matched_static_stack_benchmark_cases=2048,final_exact_target_emissions=390,module_prgs_exact=103,module_sidecars_exact=818,source_archives_exact=117),next='Bounded source/native design for closed pure recurrence prefix across actual full software-stack call, retaining original final call/frame/latch; compare broader address/row induction by measured savings/proof effort.',goal_status='active',sha256={str(p):sha(p)for p in sorted(files)})
text=json.dumps(record,indent=2)+'\n'
if checking:assert dest.read_text()==text,'frozen metadata mismatch'
else:dest.write_text(text)
print('R239 frozen audit green',after,len(files),'hashes; four stack profiles/two original stack pairs/25corpus inputs improve; goal active',flush=True)
