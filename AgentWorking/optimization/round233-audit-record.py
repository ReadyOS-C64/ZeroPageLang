"""Freeze and re-audit R233 against immutable R232/original source baselines."""
import csv,difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round233');out=Path('AgentWorking/optimization');dest=out/'round233-selector-word-add.json';prior_path=out/'round232-stack-affine.json';prior=json.load(open(prior_path));before=sha(w/'zp64c-before');after=sha(w/'zp64c-after')
assert before==prior['compiler_after_sha256']=='94a791050fde2942e412f775adb989491dc03a81b0f57b8998eb1aed10e2c76a';assert after=='c5998553b7d9f867089dc48cac7936d42970c5c5eef3fb19d1ce870ddc773c8f';assert sha('zig-out/bin/zp64c')in(before,after)
names=['compiler-build-evidence.json','binding-proof.json','native-proof.json','renderer-proof.json','adverse-proof.json','controls.json','vice/proof.json','benchmark-builds.json','benchmark-measurements.json'];docs={};proofs={};files={Path(__file__),w/'install.py',prior_path}
for name in names:
 p=w/name;d=json.load(open(p));assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():assert sha(path)==h,path;files.add(Path(path))
 docs[name]=d;proofs[name]=dict(path=str(p),sha256=sha(p));files.add(p)
assert docs['compiler-build-evidence.json']['binary_sha256']==after
assert '1562/1562 tests passed'in(w/'unit.log').read_text();assert 'All 6 tests passed.'in(w/'targeted-unit.log').read_text()
assert 'host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'in(w/'host-final.log').read_text()
assert 'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text()
assert not list(Path('src').rglob('*r233*'))
corpus=[json.load(open(w/'production'/('corpus-'+phase+'.json')))for phase in('before','after')];assert len(corpus[0])==len(corpus[1])==356 and corpus[0].keys()==corpus[1].keys();changes=json.load(open(w/'production/corpus-changes.json'));assert set(changes)=={'sampleapps/tictactoe/tictactoe.zp64','sampleapps/tictactoe/tictactoe_idiomatic.zp64'}
for source,b in corpus[1].items():
 a=corpus[0][source];assert a['source_sha256']==b['source_sha256']==sha(source)and a['input_sha256']==b['input_sha256']==input_digest(source);assert a['prg_bytes']==b['prg_bytes']and a.get('cycles')==b.get('cycles')
 if source not in changes:assert a['prg_sha256']==b['prg_sha256']
 for row in(a,b):assert sha(row['artifact'])==row['prg_sha256'];files.update(Path(row['artifact']+suffix)for suffix in('','.asm','.labels','.zpmap.json'))
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and all(corpus[1][s]['input_sha256']==r['input_sha256']for s,r in original.items());history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6526,cycle_delta=-121991)
controls=docs['controls.json'];assert controls['source_archive_unchanged']==117 and controls['module_placement_prgs_exact']==103 and controls['module_sidecars_exact']==818 and controls['profiles_exact']==30 and controls['fresh_profile_cases']==7070
profile=json.load(open(w/'after/measurements.json'));assert profile['compiler_sha256']==after and profile['fresh_native_calls']==7070
for r in profile['rows']:
 assert r['compiler_sha256']==after and sha(r['artifact'])==r['files']['workload.prg'];files.update(Path(r['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
bench=docs['benchmark-measurements.json'];assert len(bench['comparisons'])==4 and sum(r['measurement']['cases']for r in bench['rows'])==2048
assert [(r['prg_bytes'],r['cycles'])for r in bench['comparisons']]==[([1049,1049],[685056,685056]),([1063,1063],[714912,714912]),([637,637],[254294,254294]),([693,693],[276184,276184])]
for r in bench['rows']:assert r['compiler_sha256']==(before if r['phase']=='before'else after)
assert len(docs['binding-proof.json']['rows'])==2
for r in docs['binding-proof.json']['rows']:assert(r['table_bytes'],r['live_instruction_bytes_removed'],r['new_padding_bytes'],r['prior_padding_bytes'])==(9,51,42,30)
native=docs['native-proof.json'];assert len(native['rows'])==2
startup=[];curves={}
for r in native['rows']:
 n=r['name'];result=r['result'];assert result['pairs']==1376288 and result['main_startup_cases']==32 and result['regressions']==66560
 a=result['main_startup_cycles_before']//32-6;b=result['main_startup_cycles_after']//32-6;assert [a,b]==([47148,46230]if n=='idiomatic'else[47235,46245]);startup.append(dict(name=n,body_cycles=[a,b],fewer_percent=(a-b)/a*100,scope='Actual complete main through first GETIN entry; excludes external JSR6cycles;32binary contexts/app.'))
 curve=[{k:int(v)for k,v in row.items()}for row in csv.DictReader((w/('kernel-cycles-'+n+'.csv')).open())];assert len(curve)==256 and all(x['selector']==i and x['before_min']==x['before_max']and x['after_min']==x['after_max']for i,x in enumerate(curve));assert [x['selector']for x in curve if x['after_max']>x['before_min']]==[1];assert curve[1]['after_max']-curve[1]['before_min']==(4 if n=='idiomatic'else 3);curves[n]=curve
renderer=docs['renderer-proof.json'];assert renderer['cases']==4608 and renderer['cycles_before']==187030001 and renderer['cycles_after']==182799857 and renderer['regressions']==0 and renderer['minimum_case_delta']==renderer['maximum_case_delta']==-918
assert len(docs['adverse-proof.json']['source_controls'])==7 and len(docs['adverse-proof.json']['native_faults'])==3
assert docs['vice/proof.json']['steps']==46 and len(docs['vice/proof.json']['rows'])==2
archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256'];files.update((Path(r['source']),Path(r['archived_source'])))
old_build=json.load(open('build/opt-after/round232/compiler-build-evidence.json'));paths=[Path('src/codegen/tass64/selector_word_add.zig'),Path('src/selector_word_add_tests.zig'),Path('src/codegen/tass64/pipeline.zig'),Path('src/root.zig')]
assert {p for p,h in docs['compiler-build-evidence.json']['sha256'].items()if old_build['sha256'].get(p)!=h}==set(map(str,paths))
outputs={};patch=''
for source in paths:
 if str(source)in old_build['sha256']:
  baseline=w/'pre-source'/source;assert sha(baseline)==old_build['sha256'][str(source)];oldtext=baseline.read_text()
 else:oldtext=''
 outputs['round233-code-'+source.name]=source.read_text();patch+=''.join(difflib.unified_diff(oldtext.splitlines(keepends=True),source.read_text().splitlines(keepends=True),fromfile='a/'+str(source),tofile='b/'+str(source)));files.add(source)
outputs['round233-implementation.patch']=patch
for name,p in [('design',Path('AgentWorking/SELECTOR_WORD_ADD_DESIGN_R233.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round233-'+name+'.md']=p.read_text();files.add(p)
for name in('record.py','install.py','inventory.py','bind.py','native.cpp','native-run.py','renderer.py','adverse.py','vice.py','controls.py'):
 outputs['round233-audit-'+name]=(w/name).read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=233,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL);outputs['round233-'+phase+'.jsonl']='\n'.join(json.dumps(row,sort_keys=True)for row in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
outputs['round233-paired-benchmark-measurements.json']=json.dumps(bench,indent=2)+'\n';outputs['round233-profile-builds.json']=json.dumps(profile['rows'],indent=2)+'\n'
for n in curves:outputs['round233-kernel-cycles-'+n+'.csv']=(w/('kernel-cycles-'+n+'.csv')).read_text()
for p in w.rglob('*'):
 if p.is_file()and p.name not in('installation.json','record.log','audit.log','install.log')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm'));files.update(Path(p)for p in('AgentWorking/LEARNINGS.md','AgentWorking/SESSION_NOTES.md','AgentWorking/OPTIMIZATION_FINDINGS.md','docs/abi.md','docs/language.md','docs/memory-model.md','../zeropage-tooling/bin/zig','../zeropage-tooling/bin/64tass','build/opt-after/round151/calibration-peddle-built.dylib'))
checking='--check'in sys.argv
for name,data in outputs.items():
 p=out/name
 if checking:assert p.read_text()==data,p
 else:p.write_text(data)
 files.add(p)
record=dict(format='zeropage-optimization-round-v1',round=233,status='verified',compiler_before_sha256=before,compiler_after_sha256=after,prior_record=str(prior_path),design='AgentWorking/SELECTOR_WORD_ADD_DESIGN_R233.md',proofs=proofs,source_archive=archives,original_corpus_history=history,current_corpus=dict(inputs=356,changed=2,size_delta=0,host_timing_rows=350,cycle_delta=0),renderer=dict(cases=4608,cycles=[187030001,182799857],fewer_percent=4230144/187030001*100,per_case_delta=-918,prg_bytes=[7677,7677],loaded_working_bytes=[248,248],hardware_additional_bytes=[7,7]),startup=startup,application_history=dict(scope='Historical pre-R228 actual whole-app regional baseline, R228/R232 saved current and fresh R233; no claim all interactive execution timed.',idiomatic_renderer_cycles=[197529301,187030001,182799857],idiomatic_main_cycles=[49124,47148,46230],original_main_cycles=[49211,47235,46245]),memory=dict(prg_bytes_unchanged=[7677,7518],loaded_mutable_bytes_unchanged=[248,260],live_code_bytes_removed_per_app=51,new_readonly_bytes_per_app=9,new_padding_per_app=42,retained_prior_padding_per_app=30,software_arenas_unchanged=0,zero_page_reservations_unchanged=True),tradeoffs=dict(selector_one_cycle_regression=dict(idiomatic=4,original=3),image_size_saving=0,bus_read_journal_equality=False),checks=dict(zig_tests=1562,targeted_tests_including_imports=6,host_language_pass=241,host_compile_fail=571,host_runtime_fail=9,host_smoke=109,section_fixtures=74,isolated_leaf_and_actual_startup_pairs=2752576,renderer_cases=4608,full_app_fallbacks=7,native_faults=3,normal_irq_vice_apps=2,vice_steps=46,profile_cases=7070,matched_static_stack_benchmark_cases=2048,module_prgs_exact=103,module_sidecars_exact=818),next='Measured remaining row/address work with regional effect/liveness/flag proof, broader recurrence/loop and relative-stack work ranked by reusable benefit for proof effort; no source narrowing or features.',goal_status='active',sha256={str(p):sha(p)for p in sorted(files)})
text=json.dumps(record,indent=2)+'\n'
if checking:assert dest.read_text()==text,'frozen metadata mismatch'
else:dest.write_text(text)
print('R233 frozen audit green',after,len(files),'hashes; renderer2.261746% fewer cycles, exact original ABI controls; goal active',flush=True)
