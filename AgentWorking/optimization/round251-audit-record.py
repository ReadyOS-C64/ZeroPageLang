"""Freeze/re-audit R251 source, actual inline proof, complete histories and controls."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round251');out=Path('AgentWorking/optimization');dest=out/'round251-regional-leaf-inline.json';prior_path=out/'round250-regional-return-tails.json';prior=json.load(open(prior_path));before=sha(w/'zp64c-before');after=sha(w/'zp64c-after')
assert before==prior['compiler_after_sha256']=='41751af4bcff73fa0d06fcaa5379bd16e413a46bfdba44b579156b773d5b36ed';assert after=='422350ee890b327388c853192d677039050f865777a0a402b248f4446d66ee73'and sha('zig-out/bin/zp64c')in(before,after)
names=['compiler-build-evidence.json','binding-proof.json','native-proof.json','native-build-evidence.json','adverse-proof.json','controls.json','vice/proof.json','benchmark-controls.json','application-builds.json','host-runner-proof.json'];docs={};proofs={};files={Path(__file__),w/'install.py',prior_path}
for name in names:
 p=w/name;d=json.load(open(p));assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():assert sha(path)==h,(name,path);files.add(Path(path))
 docs[name]=d;proofs[name]=dict(path=str(p),sha256=sha(p));files.add(p)
build=docs['compiler-build-evidence.json'];assert build['binary_sha256']==after and build['host_build_mode']=='ReleaseSafe'and build['runtime_safety_checks']
assert docs['host-runner-proof.json']['host_metric_rows_exact']==350 and docs['host-runner-proof.json']['runtime_safety_checks'];assert '1631/1631 tests passed'in(w/'unit-all.log').read_text()and'All 7 tests passed.'in(w/'unit-targeted.log').read_text()
assert 'host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'in(w/'host-final.log').read_text()and'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text();assert not list(Path('src').rglob('.*inventory*'))
binding=docs['binding-proof.json'];assert len(binding['rows'])==2
for r in binding['rows']:
 assert len(r['full_ABI'])==31 and r['callee']=='glyphFilled'and r['cloned_bytes']==61 and r['retired_padding_consumed']==58 and r['remaining_caller_padding']==21
 assert r['all_source_frames_and_function_entries_exact']and r['all_remaining_actual_call_PCs_exact']and r['all_other_loaded_bytes_exact']and r['full_maps_exact_except_added_inline_labels']and r['independent_byte_CFG_and_entire_PRG_reconstruction']
native=docs['native-proof.json'];assert native['total_pairs']==1492518 and all(r['observed_source_functions']==31 for r in native['rows'])
assert native['per_phase_totals']==dict(source_boundaries=[7104448,7104448],full_parameter_bytes=[21219456,21219456],real_jsrs=[3558258,2683620],validated_return_payload_bytes=[7116516,5367240])
assert native['actual_inline_entries']==native['actual_inline_exits']==874638 and native['physical_source_boundaries']==[7104448,5355172]and native['removed_validated_return_write_events']==1749276
assert [r['modes']['renderer']['cycles']for r in native['rows']]==[[137971182,133408346],[138663452,134713742]];assert [r['modes']['startup']['cycles_per_case']for r in native['rows']]==[[37286,36557],[37335,36534]]
assert all(m['regressions']==0 for r in native['rows']for m in r['modes'].values())
assert [r['modes']['renderer']['valid_game_samples']['cycles']for r in native['rows']]==[[1599174,1554300],[1610838,1568394]]
assert len(docs['adverse-proof.json']['source_controls'])==5 and len(docs['adverse-proof.json']['native_faults'])==3;assert docs['vice/proof.json']['steps']==46 and len(docs['vice/proof.json']['rows'])==2
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in('before','after')];assert len(corpus[0])==len(corpus[1])==356 and corpus[0].keys()==corpus[1].keys();changes=json.load(open(w/'production/corpus-changes.json'));assert set(changes)=={'sampleapps/tictactoe/tictactoe.zp64','sampleapps/tictactoe/tictactoe_idiomatic.zp64'}
for source,b in corpus[1].items():
 a=corpus[0][source];assert a['source_sha256']==b['source_sha256']==sha(source)and a['input_sha256']==b['input_sha256']==input_digest(source);assert a['prg_bytes']==b['prg_bytes']and a.get('cycles')==b.get('cycles')
 if source not in changes:assert a['prg_sha256']==b['prg_sha256']
 for r in(a,b):assert sha(r['artifact'])==r['prg_sha256'];files.update(Path(r['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and all(corpus[1][s]['input_sha256']==r['input_sha256']for s,r in original.items());history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6654,cycle_delta=-124290)
additive={s:dict(before=corpus[0][s],after=corpus[1][s])for s in corpus[1]if s not in original};assert len(additive)==35
controls=docs['controls.json'];assert (controls['source_archives_exact'],controls['module_prgs_exact'],controls['module_sidecars_exact'],controls['unchanged_benchmark_emissions'],controls['host_timings_exact'])==(117,103,818,34,350)
bench=docs['benchmark-controls.json'];assert len(bench['rows'])==34 and bench['fresh_timing_cases']==0 and bench['compiler_sha256']==after
for r in bench['rows']:
 assert sha(r['source'])==r['source_sha256']and sha(r['artifact'])==sha(r['reference'])==r['prg_sha256']
 for suffix in('','.asm','.labels'):assert Path(r['artifact']+suffix).read_bytes()==Path(r['reference']+suffix).read_bytes();files.update([Path(r['artifact']+suffix),Path(r['reference']+suffix)])
 maps=[json.load(open(r[k]+'.zpmap.json'))for k in('artifact','reference')]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1];files.update(Path(r[k]+'.zpmap.json')for k in('artifact','reference'))
apps=docs['application-builds.json'];assert [r['prg_bytes']for r in apps['rows']]==[35058,7518,7677]and[r['changed']for r in apps['rows']]==[False,True,True]
archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256'];files.update((Path(r['source']),Path(r['archived_source'])))
oldbuild=json.load(open('build/opt-after/round250/compiler-build-evidence.json'));paths=[Path(p)for p,h in build['sha256'].items()if oldbuild['sha256'].get(p)!=h];expected={'src/codegen/tass64/pipeline.zig','src/root.zig','src/codegen/tass64/single_call_leaf.zig','src/codegen/tass64/regional_leaf_inline.zig','src/regional_leaf_inline_tests.zig',*['src/'+n+'_tests.zig'for n in('regional_control','regional_boolean','loop_formal_invariant','loop_formal_byte','parity_membership','loop_capture_high','regional_ram_availability')]};assert set(map(str,paths))==expected
sourcefiles={p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm')};assert len(sourcefiles)==237 and sourcefiles=={Path(p)for p in build['sha256']}
outputs={};patch=''
for source in paths:
 if str(source)in oldbuild['sha256']:
  baseline=w/'pre-source'/source;assert sha(baseline)==oldbuild['sha256'][str(source)];oldtext=baseline.read_text()
 else:oldtext=''
 outputs['round251-code-'+source.name]=source.read_text();patch+=''.join(difflib.unified_diff(oldtext.splitlines(keepends=True),source.read_text().splitlines(keepends=True),fromfile='a/'+str(source),tofile='b/'+str(source)))
outputs['round251-implementation.patch']=patch
for name,p in [('design',Path('AgentWorking/REGIONAL_LEAF_INLINE_R251.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round251-'+name+'.md']=p.read_text();files.add(p)
for p in sorted(w.glob('*.py')):outputs['round251-audit-'+p.name]=p.read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=251,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL,execution_provenance='Final checked normal CLI422350ee.350fresh host metrics/six extras;1492518fresh complete actual final normal-CLI source/native pairs with explicit actual inline/SP/HW relation. Profitability/earlier strong prototype runs and fault images separate.34fresh unchanged static-stack controls bind accepted7070/2048timings by complete image identity, zero fresh unchanged-profile timing claims.'if phase=='after'else'Saved accepted R250 exact-source corpus/Tic images; Spreadsheet current-source baseline freshly compiled saved R250 CLI.');outputs['round251-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
outputs['round251-additive-history.json']=json.dumps(additive,indent=2)+'\n';outputs['round251-unchanged-benchmark-controls.json']=json.dumps(bench,indent=2)+'\n';outputs['round251-profile-builds.json']=json.dumps(bench['rows'][:30],indent=2)+'\n'
for p in w.rglob('*'):
 if p.is_file()and p.name not in('installation.json','record.log','audit.log','install.log')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(sourcefiles);files.add(Path('build.zig'));files.update(Path('AgentWorking')/p for p in('LEARNINGS.md','SESSION_NOTES.md','OPTIMIZATION_FINDINGS.md'))
check='--check'in sys.argv
for name,value in outputs.items():
 p=out/name
 if check:assert p.read_text()==value,p
 else:p.write_text(value)
 files.add(p)
record=dict(format='zeropage-optimization-round-v1',round=251,status='verified',goal_status='active',compiler_before_sha256=before,compiler_after_sha256=after,prior_record=str(prior_path),compiler_mode='ReleaseSafe',runtime_safety_checks=True,proofs=proofs,original_history=history,additive_inputs=35,source_archive=archives,source_deltas=list(map(str,paths)),native_pairs=1492518,actual_inline_entries=874638,removed_validated_return_write_events=1749276,unchanged_benchmark_fresh_timings=0,profile_cases_reused=7070,paired_cases_reused=2048,loaded_size_delta=0,mutable_RAM_delta=0,claims='3.3071/2.8484%fewer actual renderer cycles at fixed PRG/RAM/stack peak; padding-backed private source/native inlining with full actual AXYP/formals/explicit per-elided-call SP relation/typed reads/all remaining raw writes/finalRAM/precise removed-HW-write provenance. No fabricated physical source entries/JSRs/CPU snapshots, no PRG/RAMsaving or competitor parity. Original static/stack/firstclass/source/module/history domains retained. Next substantial complete-app loop/helper/stack transformations and actual private symbol loaded-size reclamation by measured gain/proof effort.',sha256={str(p):sha(p)for p in sorted(files)})
if check:assert json.loads(dest.read_text())==record
else:dest.write_text(json.dumps(record,indent=2)+'\n')
print('R251 frozen audit green',after,len(record['sha256']),'hashes;3.31/2.85%renderer/noPRGgrowth/noRAMsaving; goal active',flush=True)
