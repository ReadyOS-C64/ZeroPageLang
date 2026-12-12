"""Freeze current source-bound results, unchanged controls and every baseline tier."""
import difflib,json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import TIMING_MODEL
w=Path('build/opt-after/round258');out=Path('AgentWorking/optimization');target=out/'round258-pure-application-regions.json';prior_path=out/'round257-loop-scratch-sinking.json';prior=json.load(open(prior_path));before=sha(w/'zp64c-before');after=sha(w/'zp64c-after');assert before==prior['compiler_after_sha256']=='210aec4a483d86e62235561bdf7f66330eddb24e71a9048c694825296ac29eb1';assert sha('zig-out/bin/zp64c')in(before,after)
files={Path(__file__),w/'install.py',prior_path};proofs={};docs={}
for name in('compiler-build-evidence.json','host-runner-proof.json','focused-proof.json','adverse.json','benchmark-controls.json','application-builds.json','controls.json','compile-time.json','vice/proof.json'):
 p=w/name;d=json.load(open(p));assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():assert sha(path)==h,(name,path);files.add(Path(path))
 files.add(p);docs[name]=d;proofs[name]=dict(path=str(p),sha256=sha(p))
build=docs['compiler-build-evidence.json'];assert build['binary_sha256']==after and build['host_build_mode']=='ReleaseSafe'and build['runtime_safety_checks'];assert 'All 1656 tests passed.'in(w/'unit-all.log').read_text()and'All 15 tests passed.'in(w/'unit-emu-runner.log').read_text()and'All 7 tests passed.'in(w/'unit-pure-debug.log').read_text()
for name,count in [('test_optimization_report.py',14),('test_byte_call_protocol.py',4),('test_real_call_calibration.py',4)]:assert re.search(r'Ran '+str(count)+r' tests.*\n\nOK',(w/(name+'.log')).read_text())
assert 'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text();host=docs['host-runner-proof.json'];assert host['host_metric_rows']==350 and host['host_metric_rows_changed']==10 and host['host_metric_rows_exact']==340
focused=docs['focused-proof.json'];assert focused['total_pairs']==4217008 and focused['functions']==25 and all(r['result']['regressions']==0 for r in focused['rows'])and sum(r['result']['improved']for r in focused['rows'])==2366928
assert len(docs['adverse.json']['rows'])==2 and docs['vice/proof.json']['steps']==8
bench=docs['benchmark-controls.json'];assert len(bench['rows'])==34 and bench['current_native_measurements']==0 and bench['compiler_sha256']==after
for r in bench['rows']:
 for suffix in('','.asm','.labels'):assert Path(r['artifact']+suffix).read_bytes()==Path(r['reference']+suffix).read_bytes()
 maps=[json.load(open(r[k]+'.zpmap.json'))for k in('artifact','reference')]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
control=docs['controls.json'];assert control['compiler_sha256']==after and(control['source_archives_exact'],control['module_prgs_exact'],control['module_sidecars_exact'])==(117,103,818)and control['corpus_changed']==12 and control['corpus_delta']==dict(prg_bytes=0,host_cycles=-171)
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in('before','after')];assert len(corpus[1])==356
for rows in corpus:
 for source,row in rows.items():
  assert sha(row['artifact'])==row['prg_sha256'];files.update(Path(row['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
for r in prior['source_archive']:
 assert sha(r['source'])==sha(r['archived_source'])==r['sha256'];files.update((Path(r['source']),Path(r['archived_source'])))
oldbuild=json.load(open('build/opt-after/round257/compiler-build-evidence.json'));sources={p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm')};assert sources=={Path(p)for p in build['sha256']}and len(sources)==253
paths=sorted(Path(p)for p,h in build['sha256'].items()if oldbuild['sha256'].get(p)!=h);assert set(map(str,paths))=={'src/codegen/tass64/regional_control.zig','src/codegen/tass64/regional_return_tails.zig','src/codegen/tass64/store_value_scheduling.zig','src/regional_control_tests.zig'}
outputs={};patch=''
for p in paths:
 old=w/'pre-source'/p;assert sha(old)==oldbuild['sha256'][str(p)];outputs['round258-code-'+p.name]=p.read_text();patch+=''.join(difflib.unified_diff(old.read_text().splitlines(keepends=True),p.read_text().splitlines(keepends=True),fromfile='a/'+str(p),tofile='b/'+str(p)))
outputs['round258-implementation.patch']=patch
for name,p in [('design',Path('AgentWorking/PURE_APPLICATION_REGIONS_R258.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round258-'+name+'.md']=p.read_text();files.add(p)
for p in sorted(w.glob('*.py')):outputs['round258-audit-'+p.name]=p.read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=258,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL,execution_provenance='Checked normal CLI/full350host/74assembler/4217008exact-native-function-pairs/eight normalIRQVICEsteps. Final restricted admission images equal tested broad-prototype images by frozen hashes; CPU/write evidence transfers by exact native identity.34ABIprofiles/3completeapps exactR257, prior timing/resources/completeappVICE transferred explicitly, no fresh unchanged timing claim.'if phase=='after'else'Accepted R257 corpus and original/prior/additive/profile/app histories retained.');outputs['round258-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
outputs['round258-benchmark-controls.json']=json.dumps(bench,indent=2)+'\n';outputs['round258-costs-and-controls.json']=json.dumps(control,indent=2)+'\n';outputs['round258-native-measurements.json']=json.dumps(focused,indent=2)+'\n'
for p in w.rglob('*'):
 if p.is_file()and p.name not in('installation.json','record.log','audit.log','install.log','final-installed-audit.json')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(sources);files.update(Path(p)for p in('build.zig','docs/abi.md','docs/memory-model.md'));files.update(Path('AgentWorking')/p for p in('LEARNINGS.md','SESSION_NOTES.md','OPTIMIZATION_FINDINGS.md','OPTIMIZATION_ROADMAP.md'))
check='--check'in sys.argv
for name,value in outputs.items():
 p=out/name
 if check:assert p.read_text()==value,p
 else:p.write_text(value)
 files.add(p)
record=dict(format='zeropage-optimization-round-v1',round=258,status='verified',goal_status='active',compiler_before_sha256=before,compiler_after_sha256=after,compiler_mode='ReleaseSafe',runtime_safety_checks=True,prior_record=str(prior_path),source_deltas=list(map(str,paths)),proofs=proofs,original_history=control['original_history'],source_archive=prior['source_archive'],additive_inputs=35,root_unit_tests=1656,runner_unit_tests=15,targeted_debug_tests=7,substantive_new_tests=4,native_pairs=4217008,focused_native_functions=25,corpus_inputs=356,changed_images=12,improved_host_inputs=10,corpus_round_delta=control['corpus_delta'],original_round_delta=control['original_round_delta'],additive_round_delta=control['additive_round_delta'],vice_steps=8,current_benchmark_emissions=34,fresh_unchanged_profile_timing_cases=0,claims='Three existing consumers now accept certified pure source applications, retaining complete ownership/control/alias/physical/public checks; other consumers retain original scope after measured host-cost probe.12changedimages/10faster savedinputs/171totalcycles as separate-input inventory sum, no loaded or allocated memory saving.25declared scalar/optional functions4217008pairs,2366928faster,otherssame,rawCPU/flags/orderedwrites/dirtyRAM/HWpeak/actualJSR/RTS,2realnativefaults reject. Pointer-store consumers retain full fixture/unit coverage; not claimed exhaustive scalar coverage. Final images exactly match native/VICE tested broadprototype; explicit identity transfer. All34static-stack/3fullapps unchanged, prior timings/resources/fullappVICE preserved byidentity, no newappgain/parity claim. Original/prior/additive/archive/module/sidecar and regression history retained. Local compilecosts separate. Next substantial loop/formal invariance or residual stack by dynamic benefit/proof effort; no census campaign. Goal active/mainthread/no git mutation.',sha256={str(p):sha(p)for p in sorted(files)})
if check:assert json.load(open(target))==record
else:target.write_text(json.dumps(record,indent=2)+'\n')
print('R258 frozen audit green',len(record['sha256']),'hashes',control['original_history'],flush=True)
