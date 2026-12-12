"""Freeze late owned reload removal against exact R196/R137 inputs."""
import difflib,json,re,sys
from pathlib import Path
if not __debug__:raise SystemExit('assertions required')
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,compare,TIMING_MODEL
from call_calibration_protocol import cases as original_cases
from parameter_alias_protocol import cases as xor_cases
sys.path.insert(0,'build/opt-after/round197');from contracts import verify
w=Path('build/opt-after/round197');out=Path('AgentWorking/optimization')
compiler=[digest(w/('zp64c-'+p))for p in ('before','after')]
assert compiler==['8ba54e4f54414e81b195621ab5ce8ec8683c7d58b8622f27a623af7ead6732ae','ea3386c6f7827e4f2c87c67c8670aede73cf7fed42fc45cdcba957fe6741b8b9']
_,prior=load_snapshot(out/'round196-after.jsonl');before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());contracts=json.loads((w/'corpus-contracts.json').read_text());changes=json.loads((w/'corpus-changes.json').read_text())
assert before==prior and len(before)==len(after)==345 and len(changes)==2
assert {k:sum(r[k]for r in changes.values())for k in ('bytes','cycles')}==dict(bytes=-6,cycles=-8)
files=[Path(__file__),w/'zp64c-before',w/'zp64c-after'];outputs={};matrices=[]
for source,a in before.items():
 b=after[source];assert a['source_sha256']==b['source_sha256']==digest(source) and a['input_sha256']==b['input_sha256']==input_digest(source)
 for r in (a,b):assert digest(r['artifact'])==r['prg_sha256'];files.extend(Path(r['artifact']+s)for s in ('','.asm','.labels','.zpmap.json'))
 assert a.get('intercepted_calls')==b.get('intercepted_calls')
 c=verify(a['artifact'],b['artifact'],source=Path(source));assert json.loads(json.dumps(c))==contracts[source]
 assert c['removed_stores']==c['allocation_proof']['reclaimed_bytes']==0
 assert dict(bytes=b['prg_bytes']-a['prg_bytes'],cycles=b.get('cycles',0)-a.get('cycles',0))==changes.get(source,dict(bytes=0,cycles=0))
 if source not in changes:assert a['prg_sha256']==b['prg_sha256']
 for field in ('hardware_stack_peak','software_stack_written','software_stack_capacity'):assert a.get(field)==b.get(field)
 assert json.loads(Path(a['artifact']+'.zpmap.json').read_text()).get('zero_page')==json.loads(Path(b['artifact']+'.zpmap.json').read_text()).get('zero_page')
for profile,left,right,lb,rb in (
 ('primary','build/opt-after/round196/calls/zeropage-measurements.json',str(w/'calls/zeropage-measurements.json'),'build/opt-after/round196/calls/zeropage-builds.json',str(w/'calls/zeropage-builds.json')),
 ('default-entry','build/opt-after/round196/controls-measurements.json',str(w/'controls-measurements.json'),'build/opt-after/round196/controls-after-builds.json',str(w/'controls-after-builds.json')),
 ('expression-chain','build/opt-after/round196/expressions-after/expression-measurements.json',str(w/'expressions-after/expression-measurements.json'),'build/opt-after/round196/expressions-after/expression-builds.json',str(w/'expressions-after/expression-builds.json')),
 ('parameter-profiles',str(w/'xor-before/xor-measurements.json'),str(w/'xor-after/xor-measurements.json'),str(w/'xor-before/xor-builds.json'),str(w/'xor-after/xor-builds.json')),
 ('masked-profiles',str(w/'masked-before/masked-measurements.json'),str(w/'masked-after/masked-measurements.json'),str(w/'masked-before/masked-builds.json'),str(w/'masked-after/masked-builds.json'))):
 metrics=[json.loads(Path(p).read_text())for p in (left,right)];builds=[json.loads(Path(p).read_text())for p in (lb,rb)];files.extend(map(Path,(left,right,lb,rb)));rows=[]
 assert all(m['status']=='green'for m in metrics)and metrics[0]['runner_sha256']==metrics[1]['runner_sha256']==digest('build/opt-after/round151/calibration-peddle-built.dylib')
 assert metrics[1]['manifest_sha256']==digest(rb)
 for a,b,x,y in zip(metrics[0]['rows'],metrics[1]['rows'],*builds,strict=True):
  assert (a['compiler'],a['workload'],a['cases'])==(b['compiler'],b['workload'],b['cases']) and x['source_sha256']==y['source_sha256']==digest(x['source'])
  for ph,build,row in zip((0,1),(x,y),(a,b),strict=True):
   assert build['compiler_sha256']==compiler[ph] and row['prg_sha256']==build['files']['workload.prg']==digest(build['artifact']);files.extend(Path(build['artifact']+s)for s in ('','.asm','.labels','.zpmap.json'))
  changed=a['compiler']in ('zeropage-xor-static','zeropage-xor-addition-static','zeropage-masked-static')or(a['compiler']=='zeropage-static'and a['workload']=='nested')
  expected=(-3,-{'zeropage-static':42816,'zeropage-xor-static':43644,'zeropage-xor-addition-static':42880,'zeropage-masked-static':42880}[a['compiler']])if changed else(0,0)
  assert (b['footprint']['prg_bytes']-a['footprint']['prg_bytes'],b['metrics']['cycles']-a['metrics']['cycles'])==expected
  c=verify(x['artifact'],y['artifact'],source=Path(x['source']));assert c['removed_stores']==c['allocation_proof']['reclaimed_bytes']==0
  for field in ('software_stack','total_distinct_zp_bytes','timed_zp_bytes','software_stack_written_high_water'):assert a['footprint'][field]==b['footprint'][field]
  assert a['footprint']['linker']['resident_working_bytes']==b['footprint']['linker']['resident_working_bytes']
  assert a['metrics']['peak_hardware_stack_additional_bytes']==b['metrics']['peak_hardware_stack_additional_bytes']
  cases={c.name:c for c in (xor_cases(a['workload'])if a['workload']=='xor'else original_cases(a['workload']))}
  for l,r in zip(a['cases_detail'],b['cases_detail'],strict=True):assert l['name']==r['name'] and l['cycles']-r['cycles']==(4 if changed else 0)*cases[l['name']].count
  if expected==(0,0):assert x['files']['workload.prg']==y['files']['workload.prg'] and a['metrics']==b['metrics'] and a['footprint']==b['footprint']
  rows.append(dict(compiler=a['compiler'],workload=a['workload'],cases=a['cases'],prg_bytes=[r['footprint']['prg_bytes']for r in (a,b)],cycles=[r['metrics']['cycles']for r in (a,b)],working_ram=[r['footprint']['linker']['resident_working_bytes']for r in (a,b)],footprints=[r['footprint']for r in (a,b)],hardware_peak=[r['metrics']['peak_hardware_stack_additional_bytes']for r in (a,b)],contract=c))
 matrices.append(dict(profile=profile,rows=rows))
proof_paths={'sources':'source-proof.json','audit_negatives':'audit-tests/proof.json','runtime_negatives':'runtime-negatives/proof.json','primitive':'primitive/proof.json','impact':'impact/proof.json','corpus_impact':'corpus-impact/proof.json','vice_static':'vice/masked-static/results.json','vice_stack':'vice/masked-stack/results.json'}
proofs={name:json.loads((w/rel).read_text())for name,rel in proof_paths.items()}
for name,r in proofs.items():
 assert r['status']=='green'
 for p,sha in r['sha256'].items():assert digest(p)==sha,(name,p)
 files.append(w/proof_paths[name])
assert proofs['sources']['paired_cases']==487424 and len(proofs['sources']['rows'])==7
assert all(r['observed']['cases']==r['observed']['binary_oracles']==69632 for r in proofs['sources']['rows'])
assert proofs['audit_negatives']['negative_cases']==16 and proofs['audit_negatives']['positive_cases']==5 and proofs['runtime_negatives']['negative_cases']==6
assert proofs['primitive']['paired_cases']==720896 and len(proofs['primitive']['families'])==11
assert proofs['impact']['paired_traces']==60 and proofs['corpus_impact']['paired_cases']==2
assert proofs['corpus_impact']['instruction_cycles_removed']==8 and proofs['corpus_impact']['branch_page_delta']==0 and proofs['corpus_impact']['indexed_page_delta']==0
assert proofs['vice_static']['steps']==proofs['vice_stack']['steps']==2
engine_provenance=dict(origin='build/opt-after/round196/native/compare-constants.cpp',extension='Individually anchored actual register-read checks against owned memory and full logical word. Raw A/X/Y/P/SP and all hardware bytes/events remain exact. No Y or lifetime relaxation.',source=str(w/'native/compare-reloads.cpp'))
files.extend([Path(engine_provenance['origin']),w/'native/compare-reloads.cpp',w/'native/compare-reloads'])
assert sum(r['observed']['register_read_checks']for r in proofs['sources']['rows'])==2351104
assert digest('zig-out/bin/zp64c')==compiler[1]
assert '1370/1370 tests passed'in (w/'unit.log').read_text()and 'Ran 14 tests'in (w/'unit.log').read_text()
assert 'All 187 tests passed.'in (w/'targeted-final.log').read_text()
assert (w/'host.log').read_text().splitlines()[-1]=='host-emulated 230 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
assert '74 fixtures'in (w/'sections.log').read_text() and not (w/'format.log').read_text()
control_sources=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(control_sources)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in control_sources)
base=Path('build/opt-after/round137/after-cwd/build/emu');sidecars=[]
for p in sorted(base.rglob('*')):
 if p.is_file()and ('.zpmod'in p.name or p.suffix.lower()=='.d64'):
  assert p.read_bytes()==(Path('build/emu')/p.relative_to(base)).read_bytes();sidecars.append(str(p.relative_to(base)))
assert len(sidecars)==818
prior_record=out/'round196-known-byte-values.json';previous=json.loads(prior_record.read_text())['source_archive'];assert len(previous)==73
sources={Path(r['source']).resolve():(r['name'],Path(r['source']))for r in previous}
for r in previous:assert r['sha256']==digest(r['source']) and r['input_sha256']==input_digest(r['source'])
def add(path,name):
 path=Path(path)
 if path.resolve()in sources:return
 sources[path.resolve()]=(name,path)
 for imported in re.findall(r'@import\s*\(\s*"([^"\n]+)"\s*\)',path.read_text()):
  child=path.parent/imported
  if child.suffix=='.zp64'and child.is_file():add(child,'import-'+str(child).replace('/','-'))
for source in sorted(changes):add(Path(source),'corpus-'+str(Path(source).with_suffix('')).replace('/','-'))
source_rows=[];files.append(prior_record)
for name,path in sources.values():
 target=out/('round197-source-'+name+'.zp64');outputs[target.name]=path.read_text();source_rows.append(dict(name=name,source=str(path),sha256=digest(path),input_sha256=input_digest(path),archived_source=str(target)));files.append(path)
code_changes=[(w/(name+'-before.zig'),Path('src/codegen/tass64')/(name+'.zig'))for name in ('register_values','pipeline')]
patch=''.join(''.join(difflib.unified_diff(old.read_text().splitlines(keepends=True)if old else [],new.read_text().splitlines(keepends=True),fromfile='a/'+str(new)if old else '/dev/null',tofile='b/'+str(new)))for old,new in code_changes)
for old,new in code_changes:
 files.append(new)
 if old:files.append(old)
 outputs['round197-code-'+new.name]=new.read_text()
for path in sorted(w.glob('*.py'))+sorted(w.glob('*.cpp'))+sorted((w/'native').glob('*.py'))+sorted((w/'native').glob('*.cpp')):
 files.append(path);outputs['round197-'+('native-'if path.parent.name=='native'else '')+path.name]=path.read_text()
for rel in ('unit.log','host.log','sections.log','format.log','targeted-final.log','final-unit-test-shim.zig','corpus-before.json','corpus-after.json','corpus-contracts.json','corpus-changes.json','vice/owned-reloads.py','impact.log','corpus-impact.log','source-proof.log','primitive-final.log','probe.zig','probe.log','benchmarks.json','pure-probe.json','native/build-reloads.log','audit-tests.log','runtime-negatives.log'):files.append(w/rel)
_,start=load_snapshot(out/'round137-before.jsonl');assert len(start)==321 and start.keys()<=after.keys()and all(r['input_sha256']==after[s]['input_sha256']for s,r in start.items())
report=dict(status='green',compiler_before_sha256=compiler[0],compiler_after_sha256=compiler[1],paired_corpus=345,changed=changes,corpus_byte_delta=-6,corpus_cycle_delta=-8,corpus_instruction_cycle_delta=-8,corpus_branch_page_delta=0,corpus_data_bytes_reclaimed=0,original_profiles_changed=1,original_profiles_unchanged=13,parameter_profiles_changed=2,parameter_profiles_unchanged=2,masked_profiles_changed=1,masked_profiles_unchanged=1,sampled_masked_calls_per_compiler=450,matrices=matrices,fresh_source_pairs=487424,fresh_changed_source_pairs=278528,fresh_unchanged_source_pairs=208896,actual_register_read_checks=2351104,all_status_primitive_pairs=720896,paired_instruction_traces=62,vice_steps=4,benchmark_hardware_peaks_reduced_one_byte=0,module_placement_prgs_equal=103,module_sidecars_equal=818,combined_rounds137_197=dict(common_exact_input_artifacts=321,size_delta=sum(after[s]['prg_bytes']-r['prg_bytes']for s,r in start.items()),cycles_delta=sum(after[s].get('cycles',0)-r.get('cycles',0)for s,r in start.items())),strong_engine_provenance=engine_provenance,method='Late stable owned-byte reload removal revisits post-inlining/alias output. Same destination byte must already be present; source-aware simultaneous NZ liveness protects removed refreshes. Independent actual-address byte value numbers and individually anchored CPU register-read points preserve every logical alias read against real memory and full source words. No shadow-supplied CPU value, source suppression, ABI narrowing or register/hardware mask. Four of20 profiles shrink3 bytes/save4 cycles per call; original nested static gains2.17%, retained static XOR2.84%, addition static3.34%, masked static3.45%. Other16 profiles, including the unchanged stack counterparts, remain visible. Two of345 corpus programs save6 bytes/8 cycles; RAM/ZP/software/hardware peaks stay equal. Full host, seven fresh source domains,11 all-status primitive families, static/runtime negatives, exact traces and focused VICE pass. No host compilation latency or competitor ranking claim.',source_archive=source_rows,proofs=proofs,sha256={str(p):digest(p)for p in files})
outputs.update({'round197-owned-reloads.json':json.dumps(report,indent=2)+'\n','round197-implementation.patch':patch,'round197-comparison.md':'# Round195 register temporaries\n\n'+compare(before,after),'round197-store-contracts.json':(w/'corpus-contracts.json').read_text()})
for phase,rows in (('before',before),('after',after)):
 metadata=dict(format='zeropage-optimization-v1',label='round197-owned-reloads-'+phase,compiler_sha256=compiler[phase=='after'],timing_model=TIMING_MODEL);outputs['round197-'+phase+'.jsonl']=''.join(json.dumps(row,sort_keys=True)+'\n'for row in [metadata,*(rows[s]for s in sorted(rows))])
for name,text in outputs.items():
 if (out/name).exists():assert (out/name).read_text()==text,name
for name,text in outputs.items():
 if not (out/name).exists():
  with (out/name).open('x')as f:f.write(text)
(w/'summary.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({k:v for k,v in report.items()if k not in ('matrices','proofs','sha256','source_archive','changed')},indent=2))
