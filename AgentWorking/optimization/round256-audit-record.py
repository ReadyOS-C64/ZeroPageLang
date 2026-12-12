"""Freeze and audit current source, exact normal images, execution, resource costs and histories."""
import difflib,json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round256');out=Path('AgentWorking/optimization');target=out/'round256-store-value-scheduling.json';prior_path=out/'round255-loop-word-recurrence.json';prior=json.load(open(prior_path));before=sha(w/'zp64c-before');after=sha(w/'zp64c-after');assert before==prior['compiler_after_sha256']=='049c290fcec67fe7772e24bf7a78424719d9919e4ac6e89b057f2f20b106cdf3';assert after=='6c64c7b4b64d04da7ded2c5cbd2b2bbfb923d9bbef821d25522cb45772f8c820'and sha('zig-out/bin/zp64c')in(before,after)
files={Path(__file__),w/'install.py',prior_path};docs={};proofs={}
for name in ('compiler-build-evidence.json','source-inventory.json','binding-proof.json','native-proof.json','native-build-evidence.json','focused-proof.json','adverse.json','controls.json','benchmark-controls.json','vice/proof.json','host-runner-proof.json','application-builds.json','compile-time.json'):
 p=w/name;d=json.load(open(p));assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():assert sha(path)==h,(name,path);files.add(Path(path))
 docs[name]=d;proofs[name]=dict(path=str(p),sha256=sha(p));files.add(p)
build=docs['compiler-build-evidence.json'];assert build['binary_sha256']==after and build['host_build_mode']=='ReleaseSafe'and build['runtime_safety_checks'];assert 'All 1648 tests passed.'in(w/'unit-all-settled.log').read_text()and'All 15 tests passed.'in(w/'unit-emu-runner.log').read_text()and'All 6 tests passed.'in(w/'unit-targeted-settled.log').read_text()
for name,count in [('test_optimization_report.py',14),('test_byte_call_protocol.py',4),('test_real_call_calibration.py',4)]:assert re.search(r'Ran '+str(count)+r' tests.*\n\nOK', (w/(name+'.log')).read_text())
assert 'host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'in(w/'host-final.log').read_text()and'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text();assert docs['host-runner-proof.json']['host_metric_rows_changed']==0 and docs['host-runner-proof.json']['host_metric_rows_exact']==350
native=docs['native-proof.json'];assert native['total_pairs']==1492518 and native['actual_selected_calls_per_phase']==874638 and native['recurrence_groups']==97182 and native['selected_private_cache_writes']==[1749276,1749276]
assert native['per_phase_totals']==dict(source_boundaries=[7104448]*2,full_parameter_bytes=[21219456]*2,real_jsrs=[2683620]*2,validated_return_payload_bytes=[5367240]*2)
for r in native['rows']:
 for m in r['modes'].values():assert m['regressions']==0 and m['hardware_peak'][0]==m['hardware_peak'][1]
assert docs['focused-proof.json']['total_pairs']==786432 and sum(r['result']['regressions']for r in docs['focused-proof.json']['rows'])==0 and all(r['result']['cycles_saved_per_packet']==7 for r in docs['focused-proof.json']['rows']) and len(docs['adverse.json']['rows'])==3 and docs['vice/proof.json']['steps']==46 and [r['steps']for r in docs['vice/proof.json']['rows']]==[23,23]
assert len(docs['binding-proof.json']['rows'])==2 and all(r['entire_image_independently_reconstructed']and r['new_mutable_bytes']==0 and r['tail_fill_added']==8 and len(r['packets'])==4 and r['loaded_bytes_saved']==0 for r in docs['binding-proof.json']['rows'])
bench=docs['benchmark-controls.json'];assert len(bench['rows'])==34 and bench['current_native_measurements']==0 and bench['compiler_sha256']==after
for r in bench['rows']:
 assert sha(r['source'])==r['source_sha256']and input_digest(r['source'])==r['input_sha256']and sha(r['artifact'])==sha(r['reference'])==r['prg_sha256']
 for suffix in ('','.asm','.labels'):assert Path(r['artifact']+suffix).read_bytes()==Path(r['reference']+suffix).read_bytes()
 maps=[json.load(open(str(r[k])+'.zpmap.json'))for k in ('artifact','reference')]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in ('before','after')];assert len(corpus[0])==len(corpus[1])==356 and corpus[0].keys()==corpus[1].keys()
for source,row in corpus[1].items():
 old=corpus[0][source];assert row['source_sha256']==sha(source)==old['source_sha256']and row['input_sha256']==input_digest(source)==old['input_sha256'];assert row['prg_bytes']==old['prg_bytes']and row.get('cycles')==old.get('cycles')
 for item in (old,row):assert sha(item['artifact'])==item['prg_sha256'];files.update(Path(item['artifact']+s)for s in ('','.asm','.labels','.zpmap.json'))
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and all(corpus[1][s]['input_sha256']==r['input_sha256']for s,r in original.items());history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6662,cycle_delta=-124590);additive={s:dict(before=corpus[0][s],after=corpus[1][s])for s in corpus[1]if s not in original};assert len(additive)==35
control=docs['controls.json'];assert (control['source_archives_exact'],control['module_prgs_exact'],control['module_sidecars_exact'])==(117,103,818)and control['corpus_delta']==dict(prg_bytes=0,host_cycles=0)
archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256'];files.update((Path(r['source']),Path(r['archived_source'])))
oldbuild=json.load(open('build/opt-after/round255/compiler-build-evidence.json'));sources={p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm')};assert len(sources)==250 and sources=={Path(p)for p in build['sha256']}
paths=sorted(Path(p)for p,h in build['sha256'].items()if oldbuild['sha256'].get(p)!=h);assert set(map(str,paths))=={'src/codegen/tass64/store_value_scheduling.zig','src/codegen/tass64/pointer_add_forwarding.zig','src/codegen/tass64/loop_formal_invariants.zig','src/codegen/tass64/pipeline.zig','src/store_value_scheduling_tests.zig','src/loop_predicate_masks_tests.zig','src/root.zig'}
outputs={};patch=''
for p in paths:
 old=w/'pre-source'/p
 if str(p)in oldbuild['sha256']:assert sha(old)==oldbuild['sha256'][str(p)];oldtext=old.read_text()
 else:oldtext=''
 outputs['round256-code-'+p.name]=p.read_text();patch+=''.join(difflib.unified_diff(oldtext.splitlines(keepends=True),p.read_text().splitlines(keepends=True),fromfile='a/'+str(p),tofile='b/'+str(p)))
outputs['round256-implementation.patch']=patch
for name,p in [('design',Path('AgentWorking/STORE_VALUE_SCHEDULING_R256.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round256-'+name+'.md']=p.read_text();files.add(p)
for p in sorted(w.glob('*.py')):outputs['round256-audit-'+p.name]=p.read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=256,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL,execution_provenance='Fresh checked R256 normal CLI/full host/1492518complete native pairs/786432focused decimal-safe packet pairs/46stepfullinteractiveVICE; admission hardening rebinds exact same execution images; full application timings/resources separate. All34static-stack controls exactR255; accepted prior timings transfer by image identity, not fresh unchanged measurements.'if phase=='after'else'Accepted frozen R255 original/prior/additive corpus and full profile/application histories retained.');outputs['round256-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in [meta,*[rows[s]for s in sorted(rows)]])+'\n'
outputs['round256-additive-history.json']=json.dumps(additive,indent=2)+'\n';outputs['round256-benchmark-controls.json']=json.dumps(bench,indent=2)+'\n';outputs['round256-application-measurements.json']=json.dumps(native,indent=2)+'\n'
for p in w.rglob('*'):
 if p.is_file()and p.name not in ('installation.json','record.log','audit.log','install.log','final-installed-audit.json')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(sources);files.update(Path(p)for p in ('build.zig','docs/abi.md','docs/memory-model.md'));files.update(Path('AgentWorking')/p for p in ('LEARNINGS.md','SESSION_NOTES.md','OPTIMIZATION_FINDINGS.md','OPTIMIZATION_ROADMAP.md'))
check='--check'in sys.argv
for name,value in outputs.items():
 p=out/name
 if check:assert p.read_text()==value,p
 else:p.write_text(value)
 files.add(p)
record=dict(format='zeropage-optimization-round-v1',round=256,status='verified',goal_status='active',compiler_before_sha256=before,compiler_after_sha256=after,prior_record=str(prior_path),compiler_mode='ReleaseSafe',runtime_safety_checks=True,proofs=proofs,original_history=history,additive_inputs=35,source_archive=archives,source_deltas=list(map(str,paths)),zig_unit_tests=1663,root_unit_mode='ReleaseSafe checked',targeted_debug_tests=6,native_pairs=1492518,focused_pairs=786432,focused_decimal_regressions=0,prior_round_decimal_cost_retained=True,current_benchmark_emissions=34,fresh_unchanged_profile_timing_cases=0,corpus_round_delta=dict(prg_bytes=0,host_cycles=0),original_round_delta=dict(prg_bytes=0,host_cycles=0),additive_round_delta=dict(prg_bytes=0,host_cycles=0),applications=control['applications'],claims='Safe delayed store-value loads remove four real PHA/PLA pairs/app,7cycles per dynamic packet,1749276pairs across normal application matrix. Complete renderer4.8233/4.7794% fewer cycles, startup3.5536/3.5552%, keys3.4458/3.4475%, normal kernels exact. No normal/focused decimal regressions. Actual full raw CPU flags/source parameters/call PCs/targets/static storage/cache writes remain, only explicitly validated old push writes omitted from comparison HW shadow. PRGs/working/HWpeak/arena/ZP unchanged;8executable bytes become8fill. All34static-stack controls/350host metrics and original/prior/additive/module/archive histories retained. Previous R255 decimal fallback cost remains recorded. Next substantial residual stack or broader address loops by benefit versus proof effort. Goal active/main thread only.',sha256={str(p):sha(p)for p in sorted(files)})
if check:assert json.load(open(target))==record
else:target.write_text(json.dumps(record,indent=2)+'\n')
print('R256 frozen audit green',after,len(record['sha256']),'hashes;4.8233/4.7794%renderer gain, unchanged size/RAM/HWpeak, decimal-safe; goal active',flush=True)
