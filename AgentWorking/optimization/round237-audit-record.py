"""Freeze/re-audit measured R237; preserve original/prior/additive evidence."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round237');out=Path('AgentWorking/optimization');dest=out/'round237-regional-control.json';prior_path=out/'round236-indexed-application-origins.json';prior=json.load(open(prior_path));before=sha(w/'zp64c-before');after=sha(w/'zp64c-after')
assert before==prior['compiler_after_sha256']=='30e8e539a9f8a5a8d5eb17f251de779d13531a527c267bf943c9dd1d6a33112c';assert after=='4220881ea2119df2176b037d8d97d08e0a31a1b2e7b6ca1104fa204a6364c5e1';assert sha('zig-out/bin/zp64c')in(before,after)
historical_referents={'compiler-development-evidence.json':{'src/selector_word_add_tests.zig':str(w/'pre-source/src/selector_word_add_tests.zig')},'benchmark-builds.json':{str(w/'zp64c-after'):str(w/'zp64c-development'),str(w/'compiler-build-evidence.json'):str(w/'compiler-development-evidence.json')}}
names=['compiler-build-evidence.json','compiler-development-evidence.json','binding-proof.json','native-proof.json','adverse-proof.json','controls.json','vice/proof.json','benchmark-builds.json','benchmark-measurements.json','application-builds.json','final-emission-proof.json'];docs={};proofs={};files={Path(__file__),w/'install.py',prior_path}
for name in names:
 p=w/name;d=json.load(open(p));assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():
  referent=historical_referents.get(name,{}).get(path,path);assert sha(referent)==h,(name,path,referent);files.add(Path(referent))
 docs[name]=d;proofs[name]=dict(path=str(p),sha256=sha(p));files.add(p)
build=docs['compiler-build-evidence.json'];assert build['binary_sha256']==after
assert '1575/1575 tests passed'in(w/'unit.log').read_text()and'All 6 tests passed.'in(w/'targeted-unit.log').read_text()
assert 'host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'in(w/'host-final.log').read_text();assert 'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text()
assert not list(Path('src').rglob('.*inventory*'))
binding=docs['binding-proof.json'];assert len(binding['rows'])==2
for r,functions,jumps,moved in zip(binding['rows'],[13,14],[62,73],[9,20],strict=True):
 assert len(r['selected'])==functions and sum(f['jumps']for f in r['selected'])==jumps and sum(f['bytes']for f in r['selected'])==3*jumps and len(r['moved_call_sites'])==moved
 assert len(r['full_ABI'])==31 and r['section_layouts_and_label_membership_exact']and r['all_noncontrol_instructions_labels_and_source_objects_exact']
native=docs['native-proof.json'];assert native['total_pairs']==1492518 and all(r['observed_source_functions']==31 for r in native['rows'])
assert native['per_phase_totals']==dict(source_boundaries=7104448,full_parameter_bytes=21219456,real_jsrs=3558258,validated_return_payload_bytes=7116516)
assert [r['modes']['renderer']['cycles']for r in native['rows']]==[[168398401,164434502],[169362929,165383022]]
assert [r['modes']['startup']['cycles_per_case']for r in native['rows']]==[[43329,42530],[43314,42513]]
assert len(docs['adverse-proof.json']['source_controls'])==5 and len(docs['adverse-proof.json']['native_faults'])==3
assert docs['vice/proof.json']['steps']==46 and len(docs['vice/proof.json']['rows'])==2
emission=docs['final-emission-proof.json'];assert emission['exact_prgs_labels_and_normalized_maps']==390 and emission['final_compiler_sha256']==after and emission['only_source_difference']==['src/selector_word_add_tests.zig']
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in('before','after')];assert len(corpus[0])==len(corpus[1])==356 and corpus[0].keys()==corpus[1].keys();changes=json.load(open(w/'production/corpus-changes.json'));assert set(changes)=={'sampleapps/tictactoe/tictactoe.zp64','sampleapps/tictactoe/tictactoe_idiomatic.zp64'}
for source,b in corpus[1].items():
 a=corpus[0][source];assert a['source_sha256']==b['source_sha256']==sha(source)and a['input_sha256']==b['input_sha256']==input_digest(source)
 assert a['prg_bytes']==b['prg_bytes']and a.get('cycles')==b.get('cycles')
 if source not in changes:assert a['prg_sha256']==b['prg_sha256']
 for r in(a,b):assert sha(r['artifact'])==r['prg_sha256'];files.update(Path(r['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and all(corpus[1][s]['input_sha256']==r['input_sha256']for s,r in original.items());history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6526,cycle_delta=-123881)
additive={s:dict(before=corpus[0][s],after=corpus[1][s])for s in corpus[1]if s not in original};assert len(additive)==35
controls=docs['controls.json'];assert (controls['source_archive_unchanged'],controls['module_placement_prgs_exact'],controls['module_sidecars_exact'],controls['profiles_exact'],controls['fresh_development_profile_cases'])==(117,103,818,30,7070)
profiles=json.load(open(w/'after/measurements.json'));development=sha(w/'zp64c-development');assert profiles['compiler_sha256']==development and profiles['fresh_native_calls']==7070 and len(profiles['rows'])==30
for r in profiles['rows']:assert r['compiler_sha256']==development and sha(r['source'])==r['source_sha256']
bench=docs['benchmark-measurements.json'];assert sum(r['measurement']['cases']for r in bench['rows'])==2048
assert [(r['prg_bytes'],r['cycles'])for r in bench['comparisons']]==[([1049,1049],[685056,685056]),([1063,1063],[714912,714912]),([637,637],[254294,254294]),([693,693],[276184,276184])]
for r in bench['rows']:assert r['compiler_sha256']==(before if r['phase']=='before'else development)
apps=docs['application-builds.json'];assert [r['prg_bytes']for r in apps['rows']]==[35058,7518,7677]and [r['changed']for r in apps['rows']]==[False,True,True]
for r in apps['rows']:assert sha(r['source'])==r['source_sha256']
archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256'];files.update((Path(r['source']),Path(r['archived_source'])))
oldbuild=json.load(open('build/opt-after/round236/compiler-build-evidence.json'));paths=[Path(p)for p,h in build['sha256'].items()if oldbuild['sha256'].get(p)!=h];assert set(map(str,paths))=={'src/codegen/tass64/cfg_dead_values.zig','src/codegen/tass64/pipeline.zig','src/codegen/tass64/pointer_add_forwarding.zig','src/codegen/tass64/regional_control.zig','src/codegen/tass64/selector_word_add.zig','src/codegen/tass64/short_branches.zig','src/regional_control_tests.zig','src/root.zig','src/selector_word_add_tests.zig'}
sourcefiles={p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm')};assert len(sourcefiles)==208 and sourcefiles=={Path(p)for p in build['sha256']}
outputs={};patch=''
for source in paths:
 if str(source)in oldbuild['sha256']:
  baseline=w/'pre-source'/source;assert sha(baseline)==oldbuild['sha256'][str(source)];oldtext=baseline.read_text()
 else:oldtext=''
 outputs['round237-code-'+source.name]=source.read_text();patch+=''.join(difflib.unified_diff(oldtext.splitlines(keepends=True),source.read_text().splitlines(keepends=True),fromfile='a/'+str(source),tofile='b/'+str(source)))
outputs['round237-implementation.patch']=patch
for name,p in [('design',Path('AgentWorking/REGIONAL_CONTROL_R237.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round237-'+name+'.md']=p.read_text();files.add(p)
for name in('record.py','install.py','inventory.py','bind.py','native.cpp','native-record.py','adverse.py','vice.py','controls.py','final-emit.py'):outputs['round237-audit-'+name]=(w/name).read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=237,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL,execution_provenance='350host timing rows executed development compiler a3c10572; exact final390target byte/label/map re-emission binding. Six extras and full-app native/VICE emitted final compiler directly.'if phase=='after'else'Accepted saved R236 baseline, not claimed as fresh R237 executions.');outputs['round237-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
outputs['round237-additive-history.json']=json.dumps(additive,indent=2)+'\n';outputs['round237-paired-benchmark-measurements.json']=json.dumps(bench,indent=2)+'\n';outputs['round237-profile-builds.json']=(w/'after/measurements.json').read_text()
for p in w.rglob('*'):
 if p.is_file()and p.name not in('installation.json','record.log','audit.log','install.log')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(sourcefiles);files.update(Path(p)for p in('AgentWorking/LEARNINGS.md','AgentWorking/SESSION_NOTES.md','AgentWorking/OPTIMIZATION_FINDINGS.md','docs/abi.md','docs/language.md','docs/memory-model.md','../zeropage-tooling/bin/zig','../zeropage-tooling/bin/64tass','build/opt-after/round151/calibration-peddle-built.dylib'))
checking='--check'in sys.argv
for name,data in outputs.items():
 p=out/name
 if checking:assert p.read_text()==data,p
 else:p.write_text(data)
 files.add(p)
record=dict(format='zeropage-optimization-round-v1',round=237,status='verified',compiler_before_sha256=before,compiler_after_sha256=after,prior_record=str(prior_path),design='AgentWorking/REGIONAL_CONTROL_R237.md',proofs=proofs,historical_measurement_referents=historical_referents,source_archive=archives,original_corpus_history=history,current_corpus=dict(inputs=356,changed=2,size_delta=0,host_timing_rows=350,cycle_delta=0),additive_inputs=35,application_measurements=native['rows'],application_history=dict(original_main_cycles=[49211,47235,46245,43329,42530],idiomatic_main_recent=[43314,42513],scope='Historical accepted checkpoints retained, fresh finalR237 startup and renderer samples; no whole-game timing claim.'),memory=dict(prg_bytes_original=[7518,7518],prg_bytes_idiomatic=[7677,7677],loaded_mutable_original=[260,260],live_code_bytes_to_padding=[186,219],new_allocations=0,source_Board_bytes=9,arena_and_zero_page_reservations_unchanged=True,renderer_hardware_peak=[7,7]),hardware_contract=dict(actual_own_return_payloads_checked=True,real_jsr_high_low_role_correspondence=True,raw_hardware_page_identity=False,raw_source_CPU_formals_PHA_PHP_exact=True),checks=dict(zig_tests=1575,host_language_pass=241,host_compile_fail=571,host_runtime_fail=9,host_smoke=109,section_fixtures=74,native_pairs=1492518,source_boundaries_per_phase=7104448,full_parameter_bytes_per_phase=21219456,actual_JSRs_per_phase=3558258,return_payload_bytes_per_phase=7116516,observed_source_functions_per_app=31,source_fallbacks=5,native_faults=3,vice_steps=46,development_profile_cases_per_phase=7070,matched_static_stack_benchmark_cases=2048,final_exact_target_emissions=390,module_prgs_exact=103,module_sidecars_exact=818,source_archives_exact=117),next='Bounded measured selection: broader recurrence/induction/address loops versus residual software-frame/FP/link traffic and safely reusable private native call effect facts for existing RAM/register optimizers.',goal_status='active',sha256={str(p):sha(p)for p in sorted(files)})
text=json.dumps(record,indent=2)+'\n'
if checking:assert dest.read_text()==text,'frozen metadata mismatch'
else:dest.write_text(text)
print('R237 frozen audit green',after,len(files),'hashes; both renderers~2.35%fewer cycles, noPRG/RAMsaving; goal active',flush=True)
