"""Freeze balanced parameter coalescing with exact prior/pre-source baselines."""
import difflib,json,re,sys
from pathlib import Path
if not __debug__:raise SystemExit('assertions required')
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,compare,TIMING_MODEL
from call_calibration_protocol import cases as original_cases
from parameter_alias_protocol import cases as xor_cases
sys.path.insert(0,'build/opt-after/round189');from contracts import verify
w=Path('build/opt-after/round189');out=Path('AgentWorking/optimization');compiler=[digest(w/('zp64c-'+phase))for phase in('before','after')]
assert compiler==['ed58f08ea4943971175111c60ed6b562b516a4d6b7f34453ab048e82f87f23fc','c37189e5674500165ce23afbf432eb440397fddbdd46b4254679cc6c188430cc']and compiler[1]==digest(Path('zig-out/bin/zp64c'))
meta,prior=load_snapshot(out/'round188-after.jsonl');before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());contracts=json.loads((w/'corpus-contracts.json').read_text());changes=json.loads((w/'corpus-changes.json').read_text());assert before==prior and len(after)==len(before)==345
expected={'tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_static.zp64':dict(bytes=-8,cycles=-512),'tests/fixtures/emu/lang/pass/optimization_reference/readonly_inline_word_parameters.zp64':dict(bytes=-8,cycles=-5184)};assert changes==expected
files=[Path(__file__),w/'zp64c-before',w/'zp64c-after'];matrices=[];source_rows=[];source_inputs=[];outputs={}
for source,a in before.items():
 b=after[source];assert a['source_sha256']==b['source_sha256']==digest(Path(source))and a['input_sha256']==b['input_sha256']==input_digest(source)
 for row in(a,b):assert digest(Path(row['artifact']))==row['prg_sha256'];files.extend(Path(row['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
 assert a.get('intercepted_calls')==b.get('intercepted_calls')
 actual=verify(a['artifact'],b['artifact'],source=Path(source));assert json.loads(json.dumps(actual))==contracts[source]
 delta=dict(bytes=b['prg_bytes']-a['prg_bytes'],cycles=b.get('cycles',0)-a.get('cycles',0));assert delta==expected.get(source,dict(bytes=0,cycles=0))
 if source not in expected:assert a['prg_sha256']==b['prg_sha256']
 else:assert actual['removed_stores']==2 and actual['allocation_proof']['reclaimed_bytes']==2 and actual['entry_certificate']['readonly_aliases']['coalesced_parameters']==1
 for field in('hardware_stack_peak','software_stack_written','software_stack_capacity'):assert a.get(field)==b.get(field)
 assert json.loads(Path(a['artifact']+'.zpmap.json').read_text()).get('zero_page')==json.loads(Path(b['artifact']+'.zpmap.json').read_text()).get('zero_page')
for profile,left,right,lb,rb in(
 ('primary','build/opt-after/round188/calls/zeropage-measurements.json',str(w/'calls/zeropage-measurements.json'),'build/opt-after/round188/calls/zeropage-builds.json',str(w/'calls/zeropage-builds.json')),
 ('default-entry','build/opt-after/round188/controls-measurements.json',str(w/'controls-measurements.json'),str(w/'controls-before-builds.json'),str(w/'controls-after-builds.json')),
 ('expression-chain','build/opt-after/round188/expressions-after/expression-measurements.json',str(w/'expressions-after/expression-measurements.json'),'build/opt-after/round188/expressions-after/expression-builds.json',str(w/'expressions-after/expression-builds.json')),
 ('parameter-profiles',str(w/'xor-before/xor-measurements.json'),str(w/'xor-after/xor-measurements.json'),str(w/'xor-before/xor-builds.json'),str(w/'xor-after/xor-builds.json'))):
 metrics=[json.loads(Path(p).read_text())for p in(left,right)];builds=[json.loads(Path(p).read_text())for p in(lb,rb)];files.extend(map(Path,(left,right,lb,rb)));rows=[]
 assert all(m['status']=='green'for m in metrics)and metrics[0]['runner_sha256']==metrics[1]['runner_sha256']==digest(Path('build/opt-after/round151/calibration-peddle-built.dylib'))
 assert metrics[1]['manifest_sha256']==digest(Path(rb))
 for a,b,x,y in zip(metrics[0]['rows'],metrics[1]['rows'],*builds,strict=True):
  assert(a['compiler'],a['workload'],a['cases'])==(b['compiler'],b['workload'],b['cases'])and x['source_sha256']==y['source_sha256']==digest(Path(x['source']))
  for ph,build,row in zip((0,1),(x,y),(a,b),strict=True):
   assert build['compiler_sha256']==compiler[ph]and row['prg_sha256']==build['files']['workload.prg']==digest(Path(build['artifact']));files.extend(Path(build['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
  target=profile=='parameter-profiles'and a['compiler'].endswith('static');contract=verify(x['artifact'],y['artifact'],source=Path(x['source']))
  assert contract['removed_stores']==2*target and contract['allocation_proof']['reclaimed_bytes']==2*target and contract['entry_certificate']['readonly_aliases']['coalesced_parameters']==target
  assert a['footprint']['prg_bytes']-b['footprint']['prg_bytes']==8*target and a['footprint']['linker']['resident_working_bytes']-b['footprint']['linker']['resident_working_bytes']==2*target
  for field in('software_stack','total_distinct_zp_bytes','timed_zp_bytes','software_stack_written_high_water'):assert a['footprint'][field]==b['footprint'][field]
  assert a['metrics']['peak_hardware_stack_additional_bytes']==b['metrics']['peak_hardware_stack_additional_bytes']
  expected_cases={v.name:v for v in(xor_cases(a['workload'])if a['workload']=='xor'else original_cases(a['workload']))}
  assert len(expected_cases)==a['cases']
  for l,r in zip(a['cases_detail'],b['cases_detail'],strict=True):assert l['name']==r['name']and l['cycles']-r['cycles']==8*expected_cases[l['name']].count*target
  if not target:assert x['files']['workload.prg']==y['files']['workload.prg']and a['metrics']==b['metrics']and a['footprint']==b['footprint']
  rows.append(dict(compiler=a['compiler'],workload=a['workload'],cases=a['cases'],prg_bytes=[r['footprint']['prg_bytes']for r in(a,b)],cycles=[r['metrics']['cycles']for r in(a,b)],working_ram=[r['footprint']['linker']['resident_working_bytes']for r in(a,b)],footprints=[r['footprint']for r in(a,b)],hardware_peak=[r['metrics']['peak_hardware_stack_additional_bytes']for r in(a,b)],contract=contract));source_inputs.append((profile+'-'+y['compiler']+'-'+y['workload'],Path(y['source'])))
 matrices.append(dict(profile=profile,rows=rows))
proof_paths={'native':'native/proof.json','placements':'native/placements-proof.json','words':'native/words-proof.json','locals':'native/locals-proof.json','contexts':'native/contexts-proof.json','overflow':'native/overflow-proof.json','actual_main':'native/main-contexts-proof.json','public':'public/proof.json','parameter_profiles':'native/xor-proof.json','alias_mutations':'native/alias-mutations/proof.json','stack_windows':'native/stack-window-tests/proof.json','hardware_mutations':'native/hardware-mutations/proof.json','protocol_mutations':'native/protocol-mutations/proof.json','impact':'impact/proof.json','corpus_impact':'corpus-impact/proof.json','old_layout':'benchmark-layout-proof.json','calibration':'calibration/proof.json','vice_shared':'vice/shared/results.json','vice_direct':'vice/direct/results.json','host_cost':'host-cost.json'}
proofs={name:json.loads((w/rel).read_text())for name,rel in proof_paths.items()}
for name,r in proofs.items():
 if name!='host_cost':assert r['status']=='green'
 for filename,sha in r['sha256'].items():assert digest(Path(filename))==sha,(name,filename)
 files.append(w/proof_paths[name])
legacy=('native','placements','words','locals','contexts');fresh=sum(r['observed']['freshly_executed_pairs']for key in legacy for r in proofs[key]['rows']);identity=sum(r['observed']['identity_proved_pairs']for key in legacy for r in proofs[key]['rows']);assert fresh==0 and identity==6397952
assert proofs['public']['paired_cases']==1597440 and sum(r['observed']['identity_proved_pairs']for r in proofs['public']['rows'])==1597440
assert proofs['parameter_profiles']['paired_cases']==278528 and len(proofs['parameter_profiles']['rows'])==4
assert all(r['observed']['cases']==69632 and r['observed']['binary_oracles']==69632 for r in proofs['parameter_profiles']['rows'])
assert proofs['alias_mutations']['premise_cases']==22 and proofs['alias_mutations']['runtime_cases']==4 and proofs['alias_mutations']['positive_controls']==1
assert proofs['stack_windows']['negative_cases']==27 and proofs['stack_windows']['positive_cases']==4
assert proofs['hardware_mutations']['mutation_cases']==1 and proofs['hardware_mutations']['hardware_protocol_checks']==8 and proofs['protocol_mutations']['mutation_cases']==6
assert proofs['impact']['paired_traces']==12 and proofs['corpus_impact']['paired_cases']==2 and proofs['old_layout']['paired_cases']==36
assert proofs['actual_main']['paired_cases']==16 and proofs['overflow']['paired_cases']==12 and proofs['vice_shared']['steps']==proofs['vice_direct']['steps']==2
assert'1328/1328 tests passed'in(w/'unit-final.log').read_text()and'Ran 14 tests'in(w/'unit-final.log').read_text()
assert(w/'host-final.log').read_text().splitlines()[-1]=='host-emulated 230 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
assert'74 fixtures'in(w/'sections-final.log').read_text()and not(w/'format-final.log').read_text()
assert(w/'native/final-suite.log').read_text().splitlines()==[name+' passed'for name in('run','placements','words','locals','contexts','overflow','main-contexts')]
cal=json.loads((w/'calibration/measurements.json').read_text())
for a,b in zip(cal['rows'][:3],cal['rows'][3:],strict=True):assert a['workload']==b['workload']and a['prg_sha256']==b['prg_sha256']and a['metrics']['cycles']==b['metrics']['cycles']
control_sources=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(control_sources)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in control_sources)
base=Path('build/opt-after/round137/after-cwd/build/emu');sidecars=[]
for path in sorted(base.rglob('*')):
 if path.is_file()and('.zpmod'in path.name or path.suffix.lower()=='.d64'):
  assert path.read_bytes()==(Path('build/emu')/path.relative_to(base)).read_bytes();sidecars.append(str(path.relative_to(base)))
assert len(sidecars)==818
for profile in('public','bounded','word_bounded'):
 for abi in('static','stack'):source_inputs.append((profile+'-'+abi,Path('examples/benchmarks/calls')/(profile+'_shift_'+abi+'.zp64')))
source_inputs.extend([('corpus-xor',Path('tests/fixtures/emu/lang/pass/optimization_reference/readonly_inline_word_parameters.zp64')),('corpus-static-leaf',Path('tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_static.zp64')),('corpus-static-leaf-import',Path('tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/_leaf.zp64'))]);assert len(source_inputs)==27
for name,path in source_inputs:
 target=out/('round189-source-'+name+'.zp64');outputs[target.name]=path.read_text();source_rows.append(dict(name=name,source=str(path),sha256=digest(path),input_sha256=input_digest(path),archived_source=str(target)));files.append(path)
code_changes=[(w/'readonly_parameter_alias-before.zig',Path('src/codegen/tass64/readonly_parameter_alias.zig')),(w/'call_calibration_measure-before.py',Path('scripts/call_calibration_measure.py')),(None,Path('scripts/parameter_alias_protocol.py')),(None,Path('scripts/run_parameter_alias_calibration.py'))]+[(None,path)for name,path in source_inputs if name.startswith('parameter-profiles-')]
patch=''.join(''.join(difflib.unified_diff(old.read_text().splitlines(keepends=True)if old else[],new.read_text().splitlines(keepends=True),fromfile='a/'+str(new)if old else'/dev/null',tofile='b/'+str(new)))for old,new in code_changes)
for old,new in code_changes:
 files.append(new)
 if old:files.append(old)
 outputs['round189-code-'+new.name]=new.read_text()
for path in sorted(w.glob('*.py'))+sorted((w/'native').glob('*.py'))+sorted((w/'native').glob('*.cpp')):
 files.append(path);outputs['round189-'+('native-'if path.parent.name=='native'else'')+path.name]=path.read_text()
for rel in('unit-final.log','host-final.log','sections-final.log','format-final.log','targeted.log','targeted-test-shim.zig','corpus-before.json','corpus-after.json','corpus-contracts.json','corpus-changes.json','native/final-suite.log','native/build-provenance.json','native/build-public-provenance.json','native/build-xor-provenance.json','public/run.py','vice/balanced.py','impact.log','corpus-impact.log'):files.append(w/rel)
_,start=load_snapshot(out/'round137-before.jsonl');assert len(start)==321 and start.keys()<=after.keys()and all(r['input_sha256']==after[source]['input_sha256']for source,r in start.items())
report=dict(status='green',compiler_before_sha256=compiler[0],compiler_after_sha256=compiler[1],paired_corpus=345,changed=changes,corpus_byte_delta=-16,corpus_cycle_delta=-5696,corpus_data_bytes_reclaimed=4,original_profiles_unchanged=14,public_sources_unchanged=6,new_parameter_profiles=4,new_sampled_calls_per_compiler=900,new_profile_code_bytes_removed=18,new_profile_data_bytes_reclaimed=6,matrices=matrices,fresh_full_hardware_source_pairs=278528,legacy_private_identity_pairs=identity,public_identity_pairs=1597440,identity_oracle_pairs=identity+1597440,paired_instruction_traces=50,vice_steps=4,module_placement_prgs_equal=103,module_sidecars_equal=818,combined_rounds137_189=dict(common_exact_input_artifacts=321,size_delta=sum(after[source]['prg_bytes']-r['prg_bytes']for source,r in start.items()),cycles_delta=sum(after[source].get('cycles',0)-r.get('cycles',0)for source,r in start.items())),method='Extend readonly parameter stability to retained plain balanced PHA/PLA windows: relative depth0..255, no underflow/leak/control/SP/flag-stack/unknown-alias/source mutation. Preserve every actual hardware instruction, raw producer/CPU/source snapshot and exact allocation proof. Independent certificates keep existing R188 read points and normalize source identity across incidental table indices. The unchanged R188 strong engine checks actual snapshot bytes, ordered read events, RAM and every hardware byte/bus event. Test-only XOR engine adds only an independent low/high/carry oracle; real stack-to-static saved-FP link points bind source policies/JSR PCs and retain exact runtime FP/SP/link/bounds checks. Original14/public6 are unchanged; four new identical-source R188/R189 parameter profiles are separate baselines. Three static profiles save6 code+2 data bytes each, stack stays equal. Two older corpus fixtures save16 B/5696cy with exact opcode/count/page attribution. No new source language or competitor ranking.',source_archive=source_rows,proofs=proofs,sha256={str(path):digest(path)for path in files})
outputs.update({'round189-balanced-parameter-alias.json':json.dumps(report,indent=2)+'\n','round189-implementation.patch':patch,'round189-comparison.md':'# Round189 balanced readonly parameter snapshots\n\n'+compare(before,after),'round189-store-contracts.json':(w/'corpus-contracts.json').read_text()})
for phase,rows in(('before',before),('after',after)):
 metadata=dict(format='zeropage-optimization-v1',label='round189-balanced-parameter-alias-'+phase,compiler_sha256=compiler[phase=='after'],timing_model=TIMING_MODEL);outputs['round189-'+phase+'.jsonl']=''.join(json.dumps(row,sort_keys=True)+'\n'for row in[metadata,*(rows[source]for source in sorted(rows))])
for name,text in outputs.items():
 if(out/name).exists():assert(out/name).read_text()==text,name
for name,text in outputs.items():
 if not(out/name).exists():
  with(out/name).open('x')as f:f.write(text)
(w/'summary.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({key:value for key,value in report.items()if key not in('matrices','proofs','sha256','source_archive')},indent=2))
