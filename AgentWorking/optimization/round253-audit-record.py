"""Freeze/audit complete current source, target execution and fixed histories."""
from pathlib import Path
import json,difflib,sys
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round253');out=Path('AgentWorking/optimization');target=out/'round253-stack-register-values.json';prior_path=out/'round252-native-spills.json';prior=json.loads(prior_path.read_text());before=sha(w/'zp64c-before');after=sha(w/'zp64c-after');assert before==prior['compiler_after_sha256']=='b7da5bcc7fd08e390a789cae315e4affdae217bb098b11c14a9ba7f46e25c5d9';assert after=='c8bed47e1419d0b85bff524880e57dad78654c032f1b3fa1627553f2e892d32c'and sha('zig-out/bin/zp64c')in(before,after)
docs={};proofs={};files={Path(__file__),w/'install.py',prior_path}
for name in ['compiler-build-evidence.json','source-inventory.json','emission-proof.json','native-proof.json','native-build-evidence.json','opcode-proof.json','adverse-proof.json','controls.json','profile-comparisons.json','benchmark-controls.json','benchmark-builds.json','benchmark-measurements.json','vice/proof.json','host-runner-proof.json','application-builds.json']:
 p=w/name;d=json.loads(p.read_text());assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():assert sha(path)==h,(name,path);files.add(Path(path))
 docs[name]=d;proofs[name]=dict(path=str(p),sha256=sha(p));files.add(p)
build=docs['compiler-build-evidence.json'];assert build['binary_sha256']==after and build['host_build_mode']=='ReleaseSafe'and build['runtime_safety_checks'];assert '1644/1644 tests passed'in(w/'unit-all.log').read_text()and'All 28 tests passed.'in(w/'unit-targeted.log').read_text();assert docs['opcode-proof.json']['pairs']==458752 and docs['native-proof.json']['pairs']==183948 and docs['vice/proof.json']['source_cases']==36 and docs['vice/proof.json']['steps']==4
assert 'host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'in(w/'host-final.log').read_text()and'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text();assert docs['host-runner-proof.json']['host_metric_rows_changed']==3 and docs['host-runner-proof.json']['host_metric_rows_exact']==347
for row in docs['native-proof.json']['rows']:
 r=row['result'];assert r['regressions']==0 and r['source_boundaries'][0]==r['source_boundaries'][1]and r['parameter_bytes'][0]==r['parameter_bytes'][1]and r['real_jsrs'][0]==r['real_jsrs'][1]and r['own_return_bytes']==[2*x for x in r['real_jsrs']]
assert sum(r['result']['source_boundaries'][0]for r in docs['native-proof.json']['rows'])==6934520 and sum(r['result']['parameter_bytes'][0]for r in docs['native-proof.json']['rows'])==24427016
assert len(docs['adverse-proof.json']['rows'])==2 and len(docs['emission-proof.json']['rows'])==3
for r in docs['emission-proof.json']['rows']:assert r['loaded_bytes_saved']==5 and r['entire_final_PRG_reconstructed']and r['all_source_data_object_sizes_and_labels_preserved']
for name in ('before','after-final'):
 p=w/name/'measurements.json';r=json.loads(p.read_text());assert r['status']=='green'and len(r['rows'])==30 and r['fresh_native_calls']==7070 and r['compiler_sha256']==(before if name=='before'else after);files.add(p)
 for row in r['rows']:
  assert sha(row['source'])==row['source_sha256'];assert sha(row['artifact'])==row['files']['workload.prg'];files.update(Path(row['artifact']+s)for s in ('','.asm','.labels','.zpmap.json'))
comparisons=docs['profile-comparisons.json'];assert len(comparisons['rows'])==30 and sum(r['changed']for r in comparisons['rows'])==3
for r in comparisons['rows']:
 assert r['regressions']==0 and all(c['delta']<=0 for c in r['per_case'])
 if r['changed']:assert r['prg_bytes']==[499,494]and r['cycles']==[151484,149942]
bench=docs['benchmark-controls.json'];assert len(bench['rows'])==34 and sum(r['changed']for r in bench['rows'])==3
for r in bench['rows']:assert sha(r['source'])==r['source_sha256']and sha(r['artifact'])==r['prg_sha256'];files.update(Path(r[k]+s)for k in ('artifact','reference')for s in ('','.asm','.labels','.zpmap.json'))
corpus=[json.loads((w/'production'/('corpus-'+p+'.json')).read_text())for p in ('before','after')];assert len(corpus[0])==len(corpus[1])==356 and corpus[0].keys()==corpus[1].keys();changes=json.loads((w/'production/corpus-changes.json').read_text());assert len(changes)==3
for source,row in corpus[1].items():
 old=corpus[0][source];assert old['source_sha256']==row['source_sha256']==sha(source)and old['input_sha256']==row['input_sha256']==input_digest(source)
 if source not in changes:assert old['prg_sha256']==row['prg_sha256']and old.get('cycles')==row.get('cycles')
 assert row['prg_bytes']<=old['prg_bytes']and row.get('cycles',0)<=old.get('cycles',0)
 for item in (old,row):assert sha(item['artifact'])==item['prg_sha256'];files.update(Path(item['artifact']+s)for s in ('','.asm','.labels','.zpmap.json'))
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and all(corpus[1][s]['input_sha256']==r['input_sha256']for s,r in original.items());history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6662,cycle_delta=-124590);additive={s:dict(before=corpus[0][s],after=corpus[1][s])for s in corpus[1]if s not in original};assert len(additive)==35
control=docs['controls.json'];assert (control['source_archives_exact'],control['module_prgs_exact'],control['module_sidecars_exact'])==(117,103,818);assert control['corpus_delta']==dict(prg_bytes=-14,host_cycles=-2756)
archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256'];files.update((Path(r['source']),Path(r['archived_source'])))
for row in docs['application-builds.json']['rows']:
 for suffix in ('','.asm','.labels'):assert Path(row['before']+suffix).read_bytes()==Path(row['after']+suffix).read_bytes()
 maps=[json.loads(Path(row[k]+'.zpmap.json').read_text())for k in ('before','after')]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
oldbuild=json.loads(Path('build/opt-after/round252/compiler-build-evidence.json').read_text());sources={p for p in Path('src').rglob('*')if p.is_file()and p.suffix in ('.zig','.asm')};assert len(sources)==241 and sources=={Path(p)for p in build['sha256']};paths=[Path(p)for p,h in build['sha256'].items()if oldbuild['sha256'].get(p)!=h];assert set(map(str,paths))=={'src/root.zig','src/codegen/tass64/pipeline.zig','src/codegen/tass64/stack_available_loads.zig'}
outputs={};patch=''
for p in paths:
 old=w/'pre-source'/p;assert sha(old)==oldbuild['sha256'][str(p)];outputs['round253-code-'+p.name]=p.read_text();patch+=''.join(difflib.unified_diff(old.read_text().splitlines(keepends=True),p.read_text().splitlines(keepends=True),fromfile='a/'+str(p),tofile='b/'+str(p)))
outputs['round253-implementation.patch']=patch
for name,p in [('design',Path('AgentWorking/STACK_REGISTER_VALUES_R253.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round253-'+name+'.md']=p.read_text();files.add(p)
for p in sorted(w.glob('*.py')):outputs['round253-audit-'+p.name]=p.read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=253,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL,execution_provenance='Fresh checked R253 normalCLI target/host metrics/full30profile7070percompiler and2048paired measurements.183948actual same-source native pairs/full unprojected boundaries/writes/RAM.458752conditional opcode tests separate. Prior complete-app actualnative/VICE proofs reused by exact image identity, no new app timing claim.'if phase=='after'else'Accepted R252 fixed-source corpus and current fresh before benchmarks. All original/prior/additive histories retained.');outputs['round253-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in [meta,*[rows[s]for s in sorted(rows)]])+'\n'
outputs['round253-additive-history.json']=json.dumps(additive,indent=2)+'\n';outputs['round253-benchmark-controls.json']=json.dumps(bench,indent=2)+'\n';outputs['round253-profile-builds.json']=json.dumps(bench['rows'][:30],indent=2)+'\n'
for p in w.rglob('*'):
 if p.is_file()and p.name not in ('installation.json','record.log','audit.log','install.log','final-installed-audit.json')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(sources);files.add(Path('build.zig'));files.update(Path('AgentWorking')/p for p in ('LEARNINGS.md','SESSION_NOTES.md','OPTIMIZATION_FINDINGS.md','OPTIMIZATION_ROADMAP.md'))
check='--check'in sys.argv
for name,value in outputs.items():
 p=out/name
 if check:assert p.read_text()==value,p
 else:p.write_text(value)
 files.add(p)
record=dict(format='zeropage-optimization-round-v1',round=253,status='verified',goal_status='active',compiler_before_sha256=before,compiler_after_sha256=after,prior_record=str(prior_path),compiler_mode='ReleaseSafe',runtime_safety_checks=True,proofs=proofs,original_history=history,additive_inputs=35,source_archive=archives,source_deltas=list(map(str,paths)),native_pairs=183948,opcode_pairs=458752,fresh_profile_cases_per_compiler=7070,fresh_paired_cases_total=2048,corpus_round_delta=dict(prg_bytes=-14,host_cycles=-2756),original_round_delta=dict(prg_bytes=-8,host_cycles=-300),additive_round_delta=dict(prg_bytes=-6,host_cycles=-2456),changed_nested_profile=dict(prg_bytes=[499,494],cycles=[151484,149942],working_bytes=[13,13],software_arena_reserved=[256,256],software_written_high=[17,17],timed_hardware_peak=[8,8],zp_touched=[6,6]),claims='Shared actual register/byte availability reduces genuine nested-stack handoff5loaded bytes/6cycles per call; three contexts1.0179%fewer sampled cycles, no sampled regression. Full formal/call/FP/SP/arena/capacity state and raw boundaries/orderedwrites/actualownreturns preserved. LiveNZexactlyrefreshed viaORA0/TXA/TYA includingdecimal. No working/reserved/HW/ZPsaving or new whole-app/competitor claim. Fixed original/prior/additive/static-stack/module histories retained. Next substantial finite-predicate/bitmask loop transformation or measured per-origin application proof consumer; main thread only.',sha256={str(p):sha(p)for p in sorted(files)})
if check:assert json.loads(target.read_text())==record
else:target.write_text(json.dumps(record,indent=2)+'\n')
print('R253 frozen audit green',after,len(record['sha256']),'hashes;5B/6cy genuine nested handoff; goal active',flush=True)
