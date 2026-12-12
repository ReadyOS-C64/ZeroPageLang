"""Freeze/re-audit accepted R236 with original, prior and additive baselines."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round236');out=Path('AgentWorking/optimization');dest=out/'round236-indexed-application-origins.json';prior_path=out/'round235-loop-stack-reservation.json';prior=json.load(open(prior_path));before=sha(w/'zp64c-before');after=sha(w/'zp64c-after')
assert before==prior['compiler_after_sha256']=='dcce3238a9fc1efc7a7af6392473234b56546fe1ad2c2cb01cf5ff7b6a95fb83';assert after=='30e8e539a9f8a5a8d5eb17f251de779d13531a527c267bf943c9dd1d6a33112c';assert sha('zig-out/bin/zp64c')in(before,after)
names=['compiler-build-evidence.json','binding-proof.json','native-proof.json','adverse-proof.json','controls.json','vice/proof.json','benchmark-builds.json','benchmark-measurements.json','application-builds.json'];docs={};proofs={};files={Path(__file__),w/'install.py',prior_path}
for name in names:
 p=w/name;d=json.load(open(p));assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():assert sha(path)==h,path;files.add(Path(path))
 docs[name]=d;proofs[name]=dict(path=str(p),sha256=sha(p));files.add(p)
build=docs['compiler-build-evidence.json'];assert build['binary_sha256']==after
assert '1571/1571 tests passed'in(w/'unit.log').read_text()
assert 'All 5 tests passed.'in(w/'indexed-unit.log').read_text()and'All 5 tests passed.'in(w/'regional-unit.log').read_text()
assert 'host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'in(w/'host-final.log').read_text();assert 'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text()
assert not list(Path('src').rglob('.*inventory*'))
binding=docs['binding-proof.json'];assert binding['original_by_value_admitted']and len(binding['indexed_refinements'])==2 and binding['section_maps_exact']and binding['all_actual_JSR_addresses_and_bytes_exact']and binding['live_instruction_bytes_to_unreachable_padding']==52
assert len(binding['all_source_ABI'])==31 and all(len(r)==4 for r in binding['packet_sites'])
native=docs['native-proof.json'];assert native['total_pairs']==37408 and len(native['observed_source_functions'])==13
assert native['application']['source_boundaries_per_phase']==[1763616,1763616]and native['application']['full_parameter_bytes_per_phase']==[5439360,5439360]
assert native['application']['paired_packet_cuts']==1503360 and native['application']['board_body_cycles']==[181835329,168398401]and native['application']['main_startup_body_cycles']==[1479840,1386528]and native['application']['regressions']==0
assert native['indexed']['pairs']==32768 and native['indexed']['changed_ignored_ordinary_dummy_values']==6400
assert len(docs['adverse-proof.json']['source_controls'])==6 and len(docs['adverse-proof.json']['native_faults'])==3
assert docs['vice/proof.json']['steps']==23 and len(docs['vice/proof.json']['rows'])==1
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in('before','after')];assert len(corpus[0])==len(corpus[1])==356 and corpus[0].keys()==corpus[1].keys();changes=json.load(open(w/'production/corpus-changes.json'));assert set(changes)=={'sampleapps/tictactoe/tictactoe.zp64'}
for source,b in corpus[1].items():
 a=corpus[0][source];assert a['source_sha256']==b['source_sha256']==sha(source)and a['input_sha256']==b['input_sha256']==input_digest(source)
 assert a['prg_bytes']==b['prg_bytes']and a.get('cycles')==b.get('cycles')
 if source not in changes:assert a['prg_sha256']==b['prg_sha256']
 for r in(a,b):assert sha(r['artifact'])==r['prg_sha256'];files.update(Path(r['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and all(corpus[1][s]['input_sha256']==r['input_sha256']for s,r in original.items());history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6526,cycle_delta=-123881)
additive={s:dict(before=corpus[0][s],after=corpus[1][s])for s in corpus[1]if s not in original};assert len(additive)==35
controls=docs['controls.json'];assert (controls['source_archive_unchanged'],controls['module_placement_prgs_exact'],controls['module_sidecars_exact'],controls['profiles_exact'],controls['fresh_profile_cases'])==(117,103,818,30,7070)
for phase,binary in(('before',before),('after',after)):
 p=json.load(open(w/phase/'measurements.json'));assert p['compiler_sha256']==binary and p['fresh_native_calls']==7070 and len(p['rows'])==30
 for r in p['rows']:assert r['compiler_sha256']==binary and sha(r['source'])==r['source_sha256']
bench=docs['benchmark-measurements.json'];assert sum(r['measurement']['cases']for r in bench['rows'])==2048
assert [(r['prg_bytes'],r['cycles'])for r in bench['comparisons']]==[([1049,1049],[685056,685056]),([1063,1063],[714912,714912]),([637,637],[254294,254294]),([693,693],[276184,276184])]
for r in bench['rows']:assert r['compiler_sha256']==(before if r['phase']=='before'else after)
apps=docs['application-builds.json'];assert [r['prg_bytes']for r in apps['rows']]==[35058,7518,7677]and [r['changed']for r in apps['rows']]==[False,True,False]
for r in apps['rows']:assert sha(r['source'])==r['source_sha256']
archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256'];files.update((Path(r['source']),Path(r['archived_source'])))
oldbuild=json.load(open('build/opt-after/round235/compiler-build-evidence.json'));paths=[Path(p)for p,h in build['sha256'].items()if oldbuild['sha256'].get(p)!=h];assert set(map(str,paths))=={'src/codegen/tass64/leaf_region_layout.zig','src/codegen/tass64/pointer_add_forwarding.zig','src/codegen/tass64/pointer_add_backend_tests.zig','src/root.zig'}
sourcefiles={p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm')};assert len(sourcefiles)==206 and sourcefiles=={Path(p)for p in build['sha256']}
outputs={};patch=''
for source in paths:
 baseline=w/'pre-source'/source;assert sha(baseline)==oldbuild['sha256'][str(source)];oldtext=baseline.read_text();outputs['round236-code-'+source.name]=source.read_text();patch+=''.join(difflib.unified_diff(oldtext.splitlines(keepends=True),source.read_text().splitlines(keepends=True),fromfile='a/'+str(source),tofile='b/'+str(source)))
outputs['round236-implementation.patch']=patch
for name,p in [('design',Path('AgentWorking/INDEXED_ORIGINS_R236.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round236-'+name+'.md']=p.read_text();files.add(p)
for name in('record.py','install.py','inventory.py','bind.py','native.cpp','native-record.py','indexed.cpp','adverse.py','vice.py','controls.py'):outputs['round236-audit-'+name]=(w/name).read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=236,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL);outputs['round236-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
outputs['round236-additive-history.json']=json.dumps(additive,indent=2)+'\n';outputs['round236-paired-benchmark-measurements.json']=json.dumps(bench,indent=2)+'\n';outputs['round236-profile-builds.json']=(w/'after/measurements.json').read_text()
for p in w.rglob('*'):
 if p.is_file()and p.name not in('installation.json','record.log','audit.log','install.log')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(sourcefiles);files.update(Path(p)for p in('AgentWorking/LEARNINGS.md','AgentWorking/SESSION_NOTES.md','AgentWorking/OPTIMIZATION_FINDINGS.md','docs/abi.md','docs/language.md','docs/memory-model.md','../zeropage-tooling/bin/zig','../zeropage-tooling/bin/64tass','build/opt-after/round151/calibration-peddle-built.dylib'))
checking='--check'in sys.argv
for name,data in outputs.items():
 p=out/name
 if checking:assert p.read_text()==data,p
 else:p.write_text(data)
 files.add(p)
record=dict(format='zeropage-optimization-round-v1',round=236,status='verified',compiler_before_sha256=before,compiler_after_sha256=after,prior_record=str(prior_path),design='AgentWorking/INDEXED_ORIGINS_R236.md',proofs=proofs,source_archive=archives,original_corpus_history=history,current_corpus=dict(inputs=356,changed=1,size_delta=0,host_timing_rows=350,cycle_delta=0),additive_inputs=35,renderer=native['renderer'],startup=native['startup'],application_history=dict(original_main_cycles=[49211,47235,46245,43329],scope='Historical preR228,R228,R233/R235 and freshR236 original by-value startup. Idiomatic R234 renderer169362929/startup43314 remains historical/current image exact.'),memory=dict(prg_bytes=[7518,7518],loaded_ram=[7516,7516],loaded_mutable=[260,260],live_code_bytes_to_padding=52,private_transient_writes_removed_per_board=324,new_allocations=0,source_Board_bytes=9,arena_and_zero_page_reservations_unchanged=True,renderer_hardware_peak=[7,7]),bus_contract=dict(real_data_and_writes_exact=True,indexed_actual_read_addresses_exact=True,ignored_ordinary_dummy_values_may_differ=True,full_bus_value_journal_identity=False),checks=dict(zig_tests=1571,host_language_pass=241,host_compile_fail=571,host_runtime_fail=9,host_smoke=109,section_fixtures=74,native_pairs=37408,actual_full_app_renderer_and_main_pairs=4640,indexed_instruction_pairs=32768,observed_source_boundaries_per_phase=1763616,full_physical_parameter_bytes_per_phase=5439360,instrumented_source_functions=31,observed_source_functions=13,source_fallbacks=6,native_faults=3,vice_steps=23,profile_cases_per_phase=7070,matched_static_stack_benchmark_cases=2048,module_prgs_exact=103,module_sidecars_exact=818,source_archives_exact=117),next='Measured broader recurrence/reduction/induction and row/address loops versus remaining nested software-frame setup; reuse current proofs with selected hot consumers, explicit intermediate-write/flag obligations.',goal_status='active',sha256={str(p):sha(p)for p in sorted(files)})
text=json.dumps(record,indent=2)+'\n'
if checking:assert dest.read_text()==text,'frozen metadata mismatch'
else:dest.write_text(text)
print('R236 frozen audit green',after,len(files),'hashes;by-value renderer7.389613%/startup6.305547%fewer cycles, noPRG/RAMsaving; goal active',flush=True)
