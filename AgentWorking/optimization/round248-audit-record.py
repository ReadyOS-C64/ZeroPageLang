"""Freeze/re-audit R248 with complete original/prior/additive/static-stack history."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round248');out=Path('AgentWorking/optimization');dest=out/'round248-static-retained-prefix.json';prior_path=out/'round247-nested-stack-prefix.json';prior=json.load(open(prior_path));before=sha(w/'zp64c-before');after=sha(w/'zp64c-after');assert before==prior['compiler_after_sha256']=='3f71768ce3cb109d54d8d29d14d7e05248ea066dba3275ea5fe031af454dbf75';assert after=='027708cfe5616e4db84ff1cbd867b272479f4ce3073f0c5d9c04dbaa22c60ac9';assert sha('zig-out/bin/zp64c')in(before,after)
proofs={};docs={};files={Path(__file__),w/'install.py',prior_path}
for name in('compiler-build-evidence.json','binding-proof.json','emission-proof.json','native-proof.json','native-build-evidence.json','decimal-probe-build-evidence.json','adverse-proof.json','final-binding-proof.json','controls.json','benchmark-controls.json','benchmark-builds.json','benchmark-measurements.json','host-runner-proof.json','application-builds.json','vice/proof.json'):
 p=w/name;d=json.load(open(p));assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():assert sha(path)==h,(name,path);files.add(Path(path))
 docs[name]=d;proofs[name]=dict(path=str(p),sha256=sha(p));files.add(p)
build=docs['compiler-build-evidence.json'];assert build['binary_sha256']==after and build['host_build_mode']=='ReleaseSafe'and build['runtime_safety_checks']
assert '1618/1618 tests passed'in(w/'unit-final.log').read_text()and'All 6 tests passed.'in(w/'unit-static-final.log').read_text()and'All 9 tests passed.'in(w/'unit-shared-tree-final.log').read_text()
assert 'host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'in(w/'host-final.log').read_text()and'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text()
assert not list(Path('src').rglob('.*inventory*'));assert docs['host-runner-proof.json']['host_metric_rows_exact']==350 and docs['host-runner-proof.json']['runtime_safety_checks']
assert len(docs['binding-proof.json']['rows'])==len(docs['emission-proof.json']['rows'])==2
assert all(r['changed']and r['pre_pass_equals_saved_compiler']for r in docs['binding-proof.json']['rows'])
assert all(r['prg_growth']in(128,152) and r['full_helper_code_unchanged']and r['data_extents_exact']for r in docs['emission-proof.json']['rows'])
final=docs['final-binding-proof.json'];assert final['exact_final_emissions']==len(final['rows'])==34 and final['compiler_sha256']==after
for r in final['rows']:assert sha(r['source'])==r['source_sha256']and sha(r['measurement_artifact'])==sha(r['final_artifact'])==r['prg_sha256']
native=docs['native-proof.json'];assert native['pairs']==sum(r['result']['pairs']for r in native['rows'])==302856 and len(native['rows'])==2
assert [r['result']['pairs']for r in native['rows']]==[151428,151428]
assert [r['result']['regressions']for r in native['rows']]==[8944,8944]and all(r['result']['worst_positive_delta']==30 for r in native['rows'])
assert [r['result']['hardware_peak']for r in native['rows']]==[[8,8],[11,11]]
assert sum(r['result']['matched_boundaries']for r in native['rows'])==5273352
for key,expected in [('source_boundaries',[13919792,5273352]),('parameter_bytes',[50227760,15642000]),('real_jsrs',[6959896,2636676]),('own_return_bytes',[13919792,5273352])]:assert [sum(r['result'][key][i]for r in native['rows'])for i in(0,1)]==expected
assert len(docs['adverse-proof.json']['source_controls'])==7 and len(docs['adverse-proof.json']['native_faults'])==4
assert docs['vice/proof.json']['source_cases']==72 and len(docs['vice/proof.json']['rows'])==4 and all(r['original_code_data_exact']for r in docs['vice/proof.json']['rows'])
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in('before','after')];assert len(corpus[0])==len(corpus[1])==356 and corpus[0].keys()==corpus[1].keys()and not json.load(open(w/'production/corpus-changes.json'))
for source,b in corpus[1].items():
 a=corpus[0][source];assert a['source_sha256']==b['source_sha256']==sha(source)and a['input_sha256']==b['input_sha256']==input_digest(source);assert a['prg_sha256']==b['prg_sha256']and a['prg_bytes']==b['prg_bytes']and a.get('cycles')==b.get('cycles')
 for r in(a,b):assert sha(r['artifact'])==r['prg_sha256'];files.update(Path(r['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and all(corpus[1][s]['input_sha256']==r['input_sha256']for s,r in original.items());history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6654,cycle_delta=-124290)
additive={s:dict(before=corpus[0][s],after=corpus[1][s])for s in corpus[1]if s not in original};assert len(additive)==35
controls=docs['controls.json'];assert(controls['source_archives_exact'],controls['module_prgs_exact'],controls['module_sidecars_exact'],controls['host_timings_exact'])==(117,103,818,350)
assert controls['changed_profile_images']==2 and controls['unchanged_profile_images']==28 and controls['new_profile_regressions']==96 and controls['new_profile_worst_positive_delta']==9 and controls['fresh_profile_cases_per_compiler']==7070 and controls['fresh_paired_cases_total']==2048
assert len(docs['benchmark-controls.json']['rows'])==34 and docs['benchmark-controls.json']['compiler_sha256']==after
for r in controls['comparisons']:
 if r['changed']:assert r['prg_bytes']in([250,378],[332,484])and r['cycles']in([1604077,130663],[2973917,151029])and len(r['regressions'])==48
pairs=docs['benchmark-measurements.json'];assert len(pairs['comparisons'])==4 and all(r['cycles'][0]==r['cycles'][1]and r['prg_bytes'][0]==r['prg_bytes'][1]for r in pairs['comparisons'])
apps=docs['application-builds.json'];assert[r['prg_bytes']for r in apps['rows']]==[35058,7518,7677]and all(not r['changed']for r in apps['rows'])
archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256'];files.update((Path(r['source']),Path(r['archived_source'])))
oldbuild=json.load(open('build/opt-after/round247/compiler-build-evidence.json'));paths=[Path(p)for p,h in build['sha256'].items()if oldbuild['sha256'].get(p)!=h];assert set(map(str,paths))=={'src/codegen/tass64/pipeline.zig','src/root.zig','src/codegen/tass64/stack_recurrence_closure.zig','src/codegen/tass64/fresh_call_tree.zig','src/codegen/tass64/static_recurrence_prefix.zig','src/static_recurrence_prefix_tests.zig'}
sourcefiles={p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm')};assert len(sourcefiles)==230 and sourcefiles=={Path(p)for p in build['sha256']}
outputs={};patch=''
for source in paths:
 if str(source)in oldbuild['sha256']:
  baseline=w/'pre-source'/source;assert sha(baseline)==oldbuild['sha256'][str(source)];oldtext=baseline.read_text()
 else:oldtext=''
 outputs['round248-code-'+source.name]=source.read_text();patch+=''.join(difflib.unified_diff(oldtext.splitlines(keepends=True),source.read_text().splitlines(keepends=True),fromfile='a/'+str(source),tofile='b/'+str(source)))
outputs['round248-implementation.patch']=patch
for name,p in [('design',Path('AgentWorking/STATIC_RETAINED_PREFIX_R248.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round248-'+name+'.md']=p.read_text();files.add(p)
for name in('record.py','install.py','inventory.py','bind-native.py','native.cpp','native-build.py','native-run.py','adverse.py','vice.py','controls.py','build-compiler.py','profiles.py','benchmarks.py','benchmark_measure.py','final-bind.py','host-runner.py','applications.py','corpus.py','sections.py'):outputs['round248-audit-'+name]=(w/name).read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=248,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL,execution_provenance='Fresh final normal checked CLI full350host metrics/six extras; all356images exact.30original profiles7070cases per compiler and fourpaired sources2048cases total; all measured profile images supplied directly by final checked normal CLI.'if phase=='after'else'Accepted R247 corpus and source digests, freshly measured original R247 profile and paired CLI images.');outputs['round248-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
outputs['round248-additive-history.json']=json.dumps(additive,indent=2)+'\n';outputs['round248-profile-builds.json']=json.dumps(docs['benchmark-controls.json']['rows'][:30],indent=2)+'\n'
for p in w.rglob('*'):
 if p.is_file()and p.name not in('installation.json','record.log','audit.log','install.log')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(sourcefiles);files.add(Path('build.zig'));files.update(Path(p)for p in('AgentWorking/LEARNINGS.md','AgentWorking/SESSION_NOTES.md','AgentWorking/OPTIMIZATION_FINDINGS.md','docs/abi.md','docs/language.md','docs/memory-model.md','build/optimization-research/zero-page/NativeCodeGenerator.cpp','../zeropage-tooling/bin/zig','../zeropage-tooling/bin/64tass','build/opt-after/round151/calibration-peddle-built.dylib'))
checking='--check'in sys.argv
for name,data in outputs.items():
 p=out/name
 if checking:assert p.read_text()==data,p
 else:p.write_text(data)
 files.add(p)
record=dict(format='zeropage-optimization-round-v1',round=248,status='verified',compiler_before_sha256=before,compiler_after_sha256=after,prior_record=str(prior_path),design='AgentWorking/STATIC_RETAINED_PREFIX_R248.md',proofs=proofs,source_archive=archives,original_corpus_history=history,current_corpus=dict(inputs=356,changed=0,size_delta=0,host_timing_rows=350,cycle_delta=0),additive_inputs=35,profile_measurements=controls['comparisons'],paired_measurements=pairs['comparisons'],native_measurements=native['rows'],host_build_profile='ReleaseSafe with runtime safety checks; defaults unchanged; unit log5G runtime/2G compiler RSS, distinct test set not controlled memory comparison',native_contract='Only retained LAST complete actual top/descendant call tree aligned; every retained raw CPU/full typed formal/FP/SP and ownreturn payload checked. All other source boundaries ordered, final full source data/ZP/outside RAM/HW roles exact. Static ABI has no software FP/SP or arena; metadata0 denotes absence and does not substitute CPU/memory values. Skipped pure intermediate trees unavailable. Decimal/small counts must retain all actual calls. No source or CPU/value substitution.',memory=dict(leaf_PRG=[250,378],nested_PRG=[332,484],leaf_loaded=[248,376],nested_loaded=[330,482],leaf_working=[17,17],nested_working=[23,23],software_arena=None,distinct_ZP_bytes=[2,2],full_main_hardware_peak_leaf=[8,8],full_main_hardware_peak_nested=[11,11],all_source_frames_and_interfaces_retained=True),checks=dict(zig_tests=1618,targeted_Debug_static_prefix_tests=6,targeted_Debug_shared_stack_tests=9,host_language_pass=241,host_compile_fail=571,host_runtime_fail=9,host_smoke=109,sections=74,native_pairs=302856,retained_matched_raw_source_boundaries=5273352,source_fallbacks=7,native_faults=4,vice_cases=72,vice_steps=docs['vice/proof.json']['steps'],fresh_profile_cases_per_compiler=7070,fresh_paired_cases_total=2048,final_exact_reemissions=34,current_profile_short_regressions=96,current_native_mixed_mode_regressions=17888,native_worst_positive_delta=30,prior_R235_regressions_retained=255,prior_R240_protocol_regressions_retained=192,module_prgs_exact=103,module_sidecars_exact=818,source_archives_exact=117),next='Actual complete-application pure helper costs inside renderer loops versus fixed-extent padding reclamation. Measure call/staging frequency, caller-live flags/registers and invariant cell/selection data before choosing shared leaf recipes, specialization or inlining. Preserve actual screen/color writes, typed ABI/public/module semantics, old/new size/memory/short cases; main thread only.',goal_status='active',sha256={str(p):sha(p)for p in sorted(files)})
text=json.dumps(record,indent=2)+'\n'
if checking:assert dest.read_text()==text,'frozen metadata mismatch'
else:dest.write_text(text)
print('R248 frozen audit green',after,len(files),'hashes; static leaf/nested91.85/94.92%fewer cycles,+128/152B;96short regressions retained; goal active',flush=True)
