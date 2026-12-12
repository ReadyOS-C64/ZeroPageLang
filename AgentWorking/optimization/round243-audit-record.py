"""Freeze/re-audit measured R243; preserve original/prior/additive evidence."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round243');out=Path('AgentWorking/optimization');dest=out/'round243-loop-formal-bytes.json';prior_path=out/'round242-loop-formal-invariants.json';prior=json.load(open(prior_path));before=sha(w/'zp64c-before');after=sha(w/'zp64c-after')
assert before==prior['compiler_after_sha256']=='2af10bf791acd21c070425aa4826aaf18273866fbadb748323c2c9aeb0ad563a';assert after=='dad99cbf6e1e1576bf693b95ed8cebc91632a0690db0363a774a08b56efe2914';assert sha('zig-out/bin/zp64c')in(before,after)
names=['compiler-build-evidence.json','binding-proof.json','native-proof.json','adverse-proof.json','controls.json','vice/proof.json','benchmark-controls.json','application-builds.json','native-build-evidence.json'];docs={};proofs={};files={Path(__file__),w/'install.py',prior_path}
for name in names:
 p=w/name;d=json.load(open(p));assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():
  assert sha(path)==h,(name,path);files.add(Path(path))
 docs[name]=d;proofs[name]=dict(path=str(p),sha256=sha(p));files.add(p)
build=docs['compiler-build-evidence.json'];assert build['binary_sha256']==after
assert '1601/1601 tests passed'in(w/'unit-final.log').read_text()and'All 7 tests passed.'in(w/'targeted-byte-unit.log').read_text()
assert 'host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'in(w/'host-final.log').read_text();assert 'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text()
assert not list(Path('src').rglob('.*inventory*'))
binding=docs['binding-proof.json'];assert len(binding['rows'])==2
for r in binding['rows']:
 assert len(r['selected'])==1 and r['selected'][0]['widths']==[1,1] and r['selected'][0]['count']==9 and r['selected'][0]['code_bytes_saved']==3
 assert len(r['moved_call_sites'])==2 and len(r['private_formal_addresses'])==2 and r['full_formal_types']==[dict(name='cell',ty=dict(custom='Cell')),dict(name='selected',ty=dict(bool={}))]
 assert (r['fixed_padding_added'],r['live_instruction_bytes_delta'],r['reported_code_allocation_delta'])==(3,-3,0)
 assert len(r['full_ABI'])==31 and r['section_layouts_and_label_membership_exact']and r['ordered_source_memory_stack_calls_arithmetic_and_all_labels_exact']
native=docs['native-proof.json'];assert native['total_pairs']==1492518 and all(r['observed_source_functions']==31 for r in native['rows'])
assert native['per_phase_totals']==dict(source_boundaries=7104448,full_parameter_bytes=21219456,real_jsrs=3558258,validated_return_payload_bytes=7116516)
assert [r['modes']['renderer']['cycles']for r in native['rows']]==[[153707594,146906186],[154325918,147524510]]
assert [r['modes']['startup']['cycles_per_case']for r in native['rows']]==[[40532,39056],[40512,39036]]
assert native['private_formal_totals']==dict(private_formal_write_events=[1749276,194364],private_formal_value_changes=[47408,47408])
assert len(docs['adverse-proof.json']['source_controls'])==5 and len(docs['adverse-proof.json']['native_faults'])==3
assert docs['vice/proof.json']['steps']==46 and len(docs['vice/proof.json']['rows'])==2
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in('before','after')];assert len(corpus[0])==len(corpus[1])==356 and corpus[0].keys()==corpus[1].keys();changes=json.load(open(w/'production/corpus-changes.json'));assert set(changes)=={'sampleapps/tictactoe/tictactoe.zp64','sampleapps/tictactoe/tictactoe_idiomatic.zp64'}
for source,b in corpus[1].items():
 a=corpus[0][source];assert a['source_sha256']==b['source_sha256']==sha(source)and a['input_sha256']==b['input_sha256']==input_digest(source)
 assert a['prg_bytes']==b['prg_bytes']and a.get('cycles')==b.get('cycles')
 if source not in changes:assert a['prg_sha256']==b['prg_sha256']
 for r in(a,b):assert sha(r['artifact'])==r['prg_sha256'];files.update(Path(r['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and all(corpus[1][s]['input_sha256']==r['input_sha256']for s,r in original.items());history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6654,cycle_delta=-124290)
additive={s:dict(before=corpus[0][s],after=corpus[1][s])for s in corpus[1]if s not in original};assert len(additive)==35
controls=docs['controls.json'];assert (controls['source_archives_exact'],controls['module_prgs_exact'],controls['module_sidecars_exact'],controls['unchanged_benchmark_emissions'],controls['host_timings_exact'])==(117,103,818,34,350)
bench=docs['benchmark-controls.json'];assert len(bench['rows'])==34 and bench['fresh_timing_cases']==0 and bench['compiler_sha256']==after
for r in bench['rows']:assert sha(r['source'])==r['source_sha256']and sha(r['artifact'])==sha(r['reference'])==r['prg_sha256']
apps=docs['application-builds.json'];assert [r['prg_bytes']for r in apps['rows']]==[35058,7518,7677]and [r['changed']for r in apps['rows']]==[False,True,True]
for r in apps['rows']:assert sha(r['source'])==r['source_sha256']
archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256'];files.update((Path(r['source']),Path(r['archived_source'])))
oldbuild=json.load(open('build/opt-after/round242/compiler-build-evidence.json'));paths=[Path(p)for p,h in build['sha256'].items()if oldbuild['sha256'].get(p)!=h];assert set(map(str,paths))=={'src/codegen/tass64/pipeline.zig','src/root.zig','src/codegen/tass64/loop_formal_invariants.zig','src/loop_formal_byte_tests.zig','src/codegen/tass64/loop_formal_bytes.zig'}
sourcefiles={p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm')};assert len(sourcefiles)==219 and sourcefiles=={Path(p)for p in build['sha256']}
outputs={};patch=''
for source in paths:
 if str(source)in oldbuild['sha256']:
  baseline=w/'pre-source'/source;assert sha(baseline)==oldbuild['sha256'][str(source)];oldtext=baseline.read_text()
 else:oldtext=''
 outputs['round243-code-'+source.name]=source.read_text();patch+=''.join(difflib.unified_diff(oldtext.splitlines(keepends=True),source.read_text().splitlines(keepends=True),fromfile='a/'+str(source),tofile='b/'+str(source)))
outputs['round243-implementation.patch']=patch
for name,p in [('design',Path('AgentWorking/LOOP_FORMAL_BYTES_R243.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round243-'+name+'.md']=p.read_text();files.add(p)
for name in('record.py','install.py','inventory.py','bind.py','native.cpp','native-record.py','adverse.py','vice.py','controls.py','build-compiler.py','unchanged-benchmarks.py','native-run.py','targeted.py'):outputs['round243-audit-'+name]=(w/name).read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=243,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL,execution_provenance='All350host timing rows, six extras and complete app native/VICE samples emitted final normal CLI dad99cbf.34fresh unchanged benchmark controls bind R242 accepted7070/2048timings by exact PRG/asm/labels/full maps; not fresh profile measurements.'if phase=='after'else'Accepted saved R242 corpus baseline; actual before app images compiled saved normal R242 CLI.');outputs['round243-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
outputs['round243-additive-history.json']=json.dumps(additive,indent=2)+'\n';outputs['round243-unchanged-benchmark-controls.json']=json.dumps(bench,indent=2)+'\n';outputs['round243-profile-builds.json']=json.dumps(bench['rows'][:30],indent=2)+'\n'
for p in w.rglob('*'):
 if p.is_file()and p.name not in('installation.json','record.log','audit.log','install.log')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(sourcefiles);files.update(Path(p)for p in('AgentWorking/LEARNINGS.md','AgentWorking/SESSION_NOTES.md','AgentWorking/OPTIMIZATION_FINDINGS.md','docs/abi.md','docs/language.md','docs/memory-model.md','build/optimization-research/zero-page/NativeCodeGenerator.cpp','../zeropage-tooling/bin/zig','../zeropage-tooling/bin/64tass','build/opt-after/round151/calibration-peddle-built.dylib'))
checking='--check'in sys.argv
for name,data in outputs.items():
 p=out/name
 if checking:assert p.read_text()==data,p
 else:p.write_text(data)
 files.add(p)
record=dict(format='zeropage-optimization-round-v1',round=243,status='verified',compiler_before_sha256=before,compiler_after_sha256=after,prior_record=str(prior_path),design='AgentWorking/LOOP_FORMAL_BYTES_R243.md',proofs=proofs,source_archive=archives,original_corpus_history=history,current_corpus=dict(inputs=356,changed=2,size_delta=0,host_timing_rows=350,cycle_delta=0),additive_inputs=35,application_measurements=native['rows'],private_formal_totals=native['private_formal_totals'],application_history=dict(original_main_cycles=[49211,47235,46245,43329,42530,41846,41846,40532,39056],idiomatic_main_recent=[43314,42513,41829,41826,40512,39036],scope='Historical accepted checkpoints retained, fresh finalR243 startup and renderer samples; no whole-game timing claim.'),memory=dict(prg_bytes_original=[7518,7518],prg_bytes_idiomatic=[7677,7677],loaded_mutable_original=[260,260],live_code_bytes_to_padding=[3,3],loaded_mutable_idiomatic=[248,248],new_allocations=0,source_Board_bytes=9,arena_and_zero_page_reservations_unchanged=True,renderer_hardware_peak=[7,7]),hardware_contract=dict(actual_own_return_payloads_checked=True,real_jsr_high_low_role_correspondence=True,raw_hardware_page_identity=False,raw_source_CPU_formals_PHA_PHP_exact=True,private_formal_ordered_value_changes_exact=True,private_formal_idempotent_write_counts_may_differ=True),checks=dict(zig_tests=1601,host_language_pass=241,host_compile_fail=571,host_runtime_fail=9,host_smoke=109,section_fixtures=74,native_pairs=1492518,source_boundaries_per_phase=7104448,full_parameter_bytes_per_phase=21219456,actual_JSRs_per_phase=3558258,return_payload_bytes_per_phase=7116516,observed_source_functions_per_app=31,source_fallbacks=5,native_faults=3,vice_steps=46,fresh_profile_timing_cases=0,prior_profile_timing_cases_reused=7070,prior_matched_static_stack_benchmark_cases_reused=2048,fresh_unchanged_benchmark_emissions=34,prior_R235_regressions_retained=255,prior_R240_protocol_regressions_retained=192,module_prgs_exact=103,module_sidecars_exact=818,source_archives_exact=117),next='Evaluate private configured-static application admission using actual retained Program/options and native frame certificates; compare residual scratch/stack/recurrence work by dynamic savings and proof effort. Prefix reads include indexed dummy-read disjointness. Preserve full types/real calls/public/module/IRQ contracts and honest padding accounting.',goal_status='active',sha256={str(p):sha(p)for p in sorted(files)})
text=json.dumps(record,indent=2)+'\n'
if checking:assert dest.read_text()==text,'frozen metadata mismatch'
else:dest.write_text(text)
print('R243 frozen audit green',after,len(files),'hashes; both renderers4.425/4.407%fewer cycles, noPRG/RAMsaving; goal active',flush=True)
