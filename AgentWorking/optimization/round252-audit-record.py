"""Freeze/audit current source, complete execution proof and original/prior/additive histories."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round252');out=Path('AgentWorking/optimization');dest=out/'round252-native-spills.json';prior_path=out/'round251-regional-leaf-inline.json';prior=json.loads(prior_path.read_text());before=sha(w/'zp64c-before');after=sha(w/'zp64c-after');assert before==prior['compiler_after_sha256']=='422350ee890b327388c853192d677039050f865777a0a402b248f4446d66ee73';assert after=='b7da5bcc7fd08e390a789cae315e4affdae217bb098b11c14a9ba7f46e25c5d9'and sha('zig-out/bin/zp64c')in(before,after)
proofs={};docs={};files={Path(__file__),w/'install.py',prior_path}
for name in ['compiler-build-evidence.json','binding-proof.json','native-proof.json','native-build-evidence.json','adverse-proof.json','controls.json','vice/proof.json','benchmark-controls.json','application-builds.json','host-runner-proof.json']:
 p=w/name;d=json.loads(p.read_text());assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():assert sha(path)==h,(name,path);files.add(Path(path))
 docs[name]=d;proofs[name]=dict(path=str(p),sha256=sha(p));files.add(p)
build=docs['compiler-build-evidence.json'];assert build['binary_sha256']==after and build['host_build_mode']=='ReleaseSafe'and build['runtime_safety_checks'];assert '1640/1640 tests passed'in(w/'unit-all.log').read_text()and'All 12 tests passed.'in(w/'unit-spills-targeted.log').read_text();assert docs['host-runner-proof.json']['host_metric_rows_exact']==350
assert 'host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'in(w/'host-final.log').read_text()and'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text();assert docs['vice/proof.json']['steps']==46 and len(docs['adverse-proof.json']['rows'])==3
for r in docs['binding-proof.json']['rows']:assert len(r['pairs'])==3 and len(r['full_ABI'])==31 and r['bytes_to_padding']==6 and r['all_original_function_entries_frames_remaining_JSR_PCs_fixed']and r['all_other_loaded_bytes_exact']and r['full_maps_exact']and r['entire_PRG_independently_reconstructed']
native=docs['native-proof.json'];assert native['total_pairs']==1492518 and native['removed_actual_hardware_pushes']==3286594 and native['actual_inline_entries_per_phase']==874638 and native['physical_source_boundaries_per_phase']==5355172;assert native['per_phase_totals']==dict(source_boundaries=[7104448,7104448],full_parameter_bytes=[21219456,21219456],real_jsrs=[2683620,2683620],validated_return_payload_bytes=[5367240,5367240]);assert [r['modes']['renderer']['cycles']for r in native['rows']]==[[133408346,129053786],[134713742,130359182]];assert all(m['regressions']==0 for r in native['rows']for m in r['modes'].values())
controls=docs['controls.json'];assert [controls[k]for k in ('source_archives_exact','module_prgs_exact','module_sidecars_exact','unchanged_benchmark_emissions','host_timings_exact')]==[117,103,818,34,350]
corpus=[json.loads((w/'production'/('corpus-'+p+'.json')).read_text())for p in ('before','after')];assert len(corpus[0])==len(corpus[1])==356 and corpus[0].keys()==corpus[1].keys();changes=json.loads((w/'production/corpus-changes.json').read_text());assert set(changes)=={'sampleapps/tictactoe/tictactoe.zp64','sampleapps/tictactoe/tictactoe_idiomatic.zp64'}
for source,row in corpus[1].items():
 old=corpus[0][source];assert old['source_sha256']==row['source_sha256']==sha(source)and old['input_sha256']==row['input_sha256']==input_digest(source)and old['prg_bytes']==row['prg_bytes']and old.get('cycles')==row.get('cycles')
 if source not in changes:assert old['prg_sha256']==row['prg_sha256']
 for item in (old,row):assert sha(item['artifact'])==item['prg_sha256'];files.update(Path(item['artifact']+s)for s in ('','.asm','.labels','.zpmap.json'))
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and all(corpus[1][s]['input_sha256']==r['input_sha256']for s,r in original.items());history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6654,cycle_delta=-124290);additive={s:dict(before=corpus[0][s],after=corpus[1][s])for s in corpus[1]if s not in original};assert len(additive)==35
bench=docs['benchmark-controls.json'];assert len(bench['rows'])==34 and bench['fresh_timing_cases']==0 and bench['compiler_sha256']==after
for r in bench['rows']:
 assert sha(r['source'])==r['source_sha256']and sha(r['artifact'])==sha(r['reference'])==r['prg_sha256']
 for suffix in ('','.asm','.labels'):assert Path(r['artifact']+suffix).read_bytes()==Path(r['reference']+suffix).read_bytes();files.update([Path(r['artifact']+suffix),Path(r['reference']+suffix)])
 maps=[json.loads(Path(r[k]+'.zpmap.json').read_text())for k in ('artifact','reference')]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1];files.update(Path(r[k]+'.zpmap.json')for k in ('artifact','reference'))
archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256'];files.update((Path(r['source']),Path(r['archived_source'])))
oldbuild=json.loads(Path('build/opt-after/round251/compiler-build-evidence.json').read_text());sources={p for p in Path('src').rglob('*')if p.is_file()and p.suffix in ('.zig','.asm')};assert len(sources)==241 and sources=={Path(p)for p in build['sha256']};paths=[Path(p)for p,h in build['sha256'].items()if oldbuild['sha256'].get(p)!=h];assert set(map(str,paths))=={'src/root.zig','src/codegen/tass64/pipeline.zig','src/regional_leaf_inline_tests.zig','src/codegen/tass64/native_spill_forwarding.zig','src/native_spill_forwarding_tests.zig','src/codegen/tass64/byte_ranges.zig','src/byte_range_tests.zig'}
for name in ('storage_model.zig','leaf_region_layout.zig'):assert sha('src/codegen/tass64/'+name)==oldbuild['sha256']['src/codegen/tass64/'+name]
outputs={};patch=''
for p in paths:
 if str(p)in oldbuild['sha256']:
  baseline=w/'pre-source'/p;assert sha(baseline)==oldbuild['sha256'][str(p)];old=baseline.read_text()
 else:old=''
 outputs['round252-code-'+p.name]=p.read_text();patch+=''.join(difflib.unified_diff(old.splitlines(keepends=True),p.read_text().splitlines(keepends=True),fromfile='a/'+str(p),tofile='b/'+str(p)))
outputs['round252-implementation.patch']=patch
for name,p in [('design',Path('AgentWorking/NATIVE_SPILLS_R252.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round252-'+name+'.md']=p.read_text();files.add(p)
for p in sorted(w.glob('*.py')):outputs['round252-audit-'+p.name]=p.read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=252,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL,execution_provenance='Fresh checked ReleaseSafe normal CLI b7da5bcc;350fresh host metrics/six extras;1492518fresh actual source/native pairs.34fresh unchanged static-stack emissions bind prior7070/2048timings honestly. Explicit assembly packing probe and altered fault images excluded.'if phase=='after'else'Saved accepted R251 exact-input normal CLI corpus/app images; source/dependency hashes retained.');outputs['round252-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in [meta,*[rows[s]for s in sorted(rows)]])+'\n'
outputs['round252-additive-history.json']=json.dumps(additive,indent=2)+'\n';outputs['round252-unchanged-benchmark-controls.json']=json.dumps(bench,indent=2)+'\n';outputs['round252-profile-builds.json']=json.dumps(bench['rows'][:30],indent=2)+'\n'
for p in w.rglob('*'):
 if p.is_file()and p.name not in ('installation.json','record.log','audit.log','install.log','final-installed-audit.json')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(sources);files.add(Path('build.zig'));files.update(Path('AgentWorking')/p for p in ('LEARNINGS.md','SESSION_NOTES.md','OPTIMIZATION_FINDINGS.md','OPTIMIZATION_ROADMAP.md','NATIVE_RANGES_R252_CHECKPOINT.md'))
check='--check'in sys.argv
for name,value in outputs.items():
 p=out/name
 if check:assert p.read_text()==value,p
 else:p.write_text(value)
 files.add(p)
record=dict(format='zeropage-optimization-round-v1',round=252,status='verified',goal_status='active',compiler_before_sha256=before,compiler_after_sha256=after,prior_record=str(prior_path),compiler_mode='ReleaseSafe',runtime_safety_checks=True,proofs=proofs,original_history=history,additive_inputs=35,source_archive=archives,source_deltas=list(map(str,paths)),native_pairs=1492518,removed_actual_hardware_pushes=3286594,unchanged_benchmark_fresh_timings=0,profile_cases_reused=7070,paired_cases_reused=2048,loaded_size_delta=0,mutable_RAM_delta=0,hardware_peak=dict(renderer=[7,6],startup=[11,10],keys=[16,16],kernels=[3,2]),parked_experiments='Aligned packing16B explicit-assembly-only and incidental51Bkey cleanup not accepted or bundled; production storage/layout restored exactlyR251. Historical development manifest belongs to preserved snapshot, not current source.',claims='3.2641/3.2325%fewer full renderer cycles,945/board,no measured regression. Three private native hardware spills forwarded to exact existing local writes, all arithmetic/decimal/CV/fullactualsourceCPU/SP/formals/reads/remainingrawwrites/ownreturns/finalRAM checked. Hardware high-water decreases1B in renderer/startup/kernels; no software-stack/PRG/mutable/reserved/ZP/arena saving. Six live bytes become padding. Original static/stack/module/source/original/prior/additive histories retained. No competitor parity claim. Next substantial loop/recurrence or residual software-stack transformations by total measured benefit/proof effort.',sha256={str(p):sha(p)for p in sorted(files)})
if check:assert json.loads(dest.read_text())==record
else:dest.write_text(json.dumps(record,indent=2)+'\n')
print('R252 frozen audit green',after,len(record['sha256']),'hashes;945cy/board/hardwarepeak-1/noPRGgrowth; goal active',flush=True)
