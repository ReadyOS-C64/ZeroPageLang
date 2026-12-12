"""Freeze readonly byte footprints with complete word snapshots against exact prior/pre baselines."""
import difflib,json,re,sys
from pathlib import Path
if not __debug__:raise SystemExit('assertions required')
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,compare,TIMING_MODEL
from call_calibration_protocol import cases as original_cases
from parameter_alias_protocol import cases as xor_cases
sys.path.insert(0,'build/opt-after/round192');from contracts import verify
w=Path('build/opt-after/round192');out=Path('AgentWorking/optimization');compiler=[digest(w/('zp64c-'+phase))for phase in('before','after')]
assert compiler==['767f08277dbc51315e4d4255047b94093f32f7c81094375411cc634257e9b3f0','526d774ac314b0498c62ec7926fb1e52b93b92cd84149cf380766bf2378a00dc']and compiler[1]==digest(Path('zig-out/bin/zp64c'))
meta,prior=load_snapshot(out/'round191-after.jsonl');before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());contracts=json.loads((w/'corpus-contracts.json').read_text());changes=json.loads((w/'corpus-changes.json').read_text());assert before==prior and len(after)==len(before)==345
expected={};assert changes==expected
files=[Path(__file__),w/'zp64c-before',w/'zp64c-after'];matrices=[];source_rows=[];source_inputs=[];outputs={}
for source,a in before.items():
 b=after[source];assert a['source_sha256']==b['source_sha256']==digest(Path(source))and a['input_sha256']==b['input_sha256']==input_digest(source)
 for row in(a,b):assert digest(Path(row['artifact']))==row['prg_sha256'];files.extend(Path(row['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
 assert a.get('intercepted_calls')==b.get('intercepted_calls')
 actual=verify(a['artifact'],b['artifact'],source=Path(source));assert json.loads(json.dumps(actual))==contracts[source]
 delta=dict(bytes=b['prg_bytes']-a['prg_bytes'],cycles=b.get('cycles',0)-a.get('cycles',0));assert delta==expected.get(source,dict(bytes=0,cycles=0))
 if source not in expected:assert a['prg_sha256']==b['prg_sha256']
 else:
  count=-expected[source]['bytes']//4;assert actual['removed_stores']==count and actual['allocation_proof']['reclaimed_bytes']==count and actual['allocation_proof']['parameters']['real_call_parameters']==count and actual['entry_certificate']['readonly_aliases']['coalesced_parameters']==0
 for field in('hardware_stack_peak','software_stack_written','software_stack_capacity'):assert a.get(field)==b.get(field)
 assert json.loads(Path(a['artifact']+'.zpmap.json').read_text()).get('zero_page')==json.loads(Path(b['artifact']+'.zpmap.json').read_text()).get('zero_page')
for profile,left,right,lb,rb in(
 ('primary','build/opt-after/round191/calls/zeropage-measurements.json',str(w/'calls/zeropage-measurements.json'),'build/opt-after/round191/calls/zeropage-builds.json',str(w/'calls/zeropage-builds.json')),
 ('default-entry','build/opt-after/round191/controls-measurements.json',str(w/'controls-measurements.json'),str(w/'controls-before-builds.json'),str(w/'controls-after-builds.json')),
 ('expression-chain','build/opt-after/round191/expressions-after/expression-measurements.json',str(w/'expressions-after/expression-measurements.json'),'build/opt-after/round191/expressions-after/expression-builds.json',str(w/'expressions-after/expression-builds.json')),
 ('parameter-profiles',str(w/'xor-before/xor-measurements.json'),str(w/'xor-after/xor-measurements.json'),str(w/'xor-before/xor-builds.json'),str(w/'xor-after/xor-builds.json')),
 ('masked-profiles',str(w/'masked-before/masked-measurements.json'),str(w/'masked-after/masked-measurements.json'),str(w/'masked-before/masked-builds.json'),str(w/'masked-after/masked-builds.json'))):
 metrics=[json.loads(Path(p).read_text())for p in(left,right)];builds=[json.loads(Path(p).read_text())for p in(lb,rb)];files.extend(map(Path,(left,right,lb,rb)));rows=[]
 assert all(m['status']=='green'for m in metrics)and metrics[0]['runner_sha256']==metrics[1]['runner_sha256']==digest(Path('build/opt-after/round151/calibration-peddle-built.dylib'))
 assert metrics[1]['manifest_sha256']==digest(Path(rb))
 for a,b,x,y in zip(metrics[0]['rows'],metrics[1]['rows'],*builds,strict=True):
  assert(a['compiler'],a['workload'],a['cases'])==(b['compiler'],b['workload'],b['cases'])and x['source_sha256']==y['source_sha256']==digest(Path(x['source']))
  for ph,build,row in zip((0,1),(x,y),(a,b),strict=True):
   assert build['compiler_sha256']==compiler[ph]and row['prg_sha256']==build['files']['workload.prg']==digest(Path(build['artifact']));files.extend(Path(build['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
  target=(profile=='primary'and a['compiler'].endswith('static')and a['workload']=='nested')or(profile=='masked-profiles'and a['compiler'].endswith('static'));contract=verify(x['artifact'],y['artifact'],source=Path(x['source']))
  assert contract['removed_stores']==2*target and contract['allocation_proof']['reclaimed_bytes']==2*target and contract['entry_certificate']['readonly_aliases']['coalesced_parameters']==target and contract['entry_certificate']['readonly_aliases'].get('coalesced_low_parameters',0)==target
  assert a['footprint']['prg_bytes']-b['footprint']['prg_bytes']==8*target and a['footprint']['linker']['resident_working_bytes']-b['footprint']['linker']['resident_working_bytes']==2*target
  for field in('software_stack','total_distinct_zp_bytes','timed_zp_bytes','software_stack_written_high_water'):assert a['footprint'][field]==b['footprint'][field]
  assert a['metrics']['peak_hardware_stack_additional_bytes']==b['metrics']['peak_hardware_stack_additional_bytes']
  expected_cases={v.name:v for v in(xor_cases(a['workload'])if a['workload']=='xor'else original_cases(a['workload']))}
  assert len(expected_cases)==a['cases']
  for l,r in zip(a['cases_detail'],b['cases_detail'],strict=True):assert l['name']==r['name']and l['cycles']-r['cycles']==8*expected_cases[l['name']].count*target
  if not target:assert x['files']['workload.prg']==y['files']['workload.prg']and a['metrics']==b['metrics']and a['footprint']==b['footprint']
  rows.append(dict(compiler=a['compiler'],workload=a['workload'],cases=a['cases'],prg_bytes=[r['footprint']['prg_bytes']for r in(a,b)],cycles=[r['metrics']['cycles']for r in(a,b)],working_ram=[r['footprint']['linker']['resident_working_bytes']for r in(a,b)],footprints=[r['footprint']for r in(a,b)],hardware_peak=[r['metrics']['peak_hardware_stack_additional_bytes']for r in(a,b)],contract=contract));source_inputs.append((profile+'-'+y['compiler']+'-'+y['workload'],Path(y['source'])))
 matrices.append(dict(profile=profile,rows=rows))
proof_paths={'native':'native/proof.json','placements':'native/placements-proof.json','words':'native/words-proof.json','locals':'native/locals-proof.json','contexts':'native/contexts-proof.json','overflow':'native/overflow-proof.json','actual_main':'native/main-contexts-proof.json','public':'public/proof.json','parameter_profiles':'native/xor-proof.json','byte_masks':'native/byte-mask-tests/proof.json','masked':'native/masked-proof.json','strong_private':'native/strong-private/proof.json','stack_windows':'native/stack-window-tests/proof.json','hardware_mutations':'native/hardware-mutations/proof.json','protocol_mutations':'native/protocol-mutations/proof.json','impact':'impact/proof.json','corpus_impact':'corpus-impact/proof.json','old_layout':'benchmark-layout-proof.json','calibration':'calibration/proof.json','vice_primary':'vice/primary/results.json','vice_masked':'vice/masked/results.json','host_cost':'host-cost.json'}
proofs={name:json.loads((w/rel).read_text())for name,rel in proof_paths.items()}
for name,r in proofs.items():
 if name!='host_cost':assert r['status']=='green'
 for filename,sha in r['sha256'].items():assert digest(Path(filename))==sha,(name,filename)
 files.append(w/proof_paths[name])
legacy=('native','placements','words','locals','contexts');fresh=sum(r['observed']['freshly_executed_pairs']for key in legacy for r in proofs[key]['rows']);identity=sum(r['observed']['identity_proved_pairs']for key in legacy for r in proofs[key]['rows']);assert fresh==69632 and identity==6328320
assert proofs['strong_private']['paired_cases']==fresh
assert proofs['public']['paired_cases']==1597440 and sum(r['observed']['identity_proved_pairs']for r in proofs['public']['rows'])==1597440
assert proofs['parameter_profiles']['paired_cases']==278528 and len(proofs['parameter_profiles']['rows'])==4
assert all(r['observed']['cases']==69632 and r['observed']['binary_oracles']==0 and r['observed']['identity_proved_pairs']==69632 for r in proofs['parameter_profiles']['rows'])
assert proofs['parameter_profiles']['freshly_executed_pairs']==0
assert proofs['byte_masks']['negative_cases']==44 and proofs['byte_masks']['runtime_negative_cases']==20 and proofs['byte_masks']['positive_cases']==2
assert proofs['masked']['paired_cases']==proofs['masked']['strong_repeated_pairs']==139264 and all(r['observed']['binary_oracles']==r['observed']['freshly_executed_pairs']==69632 for r in proofs['masked']['rows'])
assert proofs['stack_windows']['negative_cases']==27 and proofs['stack_windows']['positive_cases']==4
assert proofs['hardware_mutations']['mutation_cases']==1 and proofs['hardware_mutations']['hardware_protocol_checks']==8 and proofs['protocol_mutations']['mutation_cases']==6
assert proofs['impact']['paired_traces']==54 and proofs['corpus_impact']['paired_cases']==0 and proofs['old_layout']['paired_cases']==36
assert proofs['actual_main']['paired_cases']==16 and proofs['overflow']['paired_cases']==12 and proofs['vice_primary']['steps']==proofs['vice_masked']['steps']==2
assert'1340/1340 tests passed'in(w/'unit-final.log').read_text()and'Ran 14 tests'in(w/'unit-final.log').read_text()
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
prior_record=out/'round191-unread-real-parameters.json';previous_sources=json.loads(prior_record.read_text())['source_archive'];assert len(previous_sources)==38
for row in previous_sources:assert row['sha256']==digest(Path(row['source']))and row['input_sha256']==input_digest(row['source'])
source_inputs=[(row['name'],Path(row['source']))for row in previous_sources]+[(name,path)for name,path in source_inputs if name.startswith('masked-profiles-')];assert len(source_inputs)==40;files.append(prior_record)
for name,path in source_inputs:
 target=out/('round192-source-'+name+'.zp64');outputs[target.name]=path.read_text();source_rows.append(dict(name=name,source=str(path),sha256=digest(path),input_sha256=input_digest(path),archived_source=str(target)));files.append(path)
code_changes=[(w/'readonly_parameter_alias-before.zig',Path('src/codegen/tass64/readonly_parameter_alias.zig')),(None,Path('scripts/run_masked_parameter_calibration.py'))]+[(None,path)for name,path in source_inputs if name.startswith('masked-profiles-')]
patch=''.join(''.join(difflib.unified_diff(old.read_text().splitlines(keepends=True)if old else[],new.read_text().splitlines(keepends=True),fromfile='a/'+str(new)if old else'/dev/null',tofile='b/'+str(new)))for old,new in code_changes)
for old,new in code_changes:
 files.append(new)
 if old:files.append(old)
 outputs['round192-code-'+new.name]=new.read_text()
for path in sorted(w.glob('*.py'))+sorted((w/'native').glob('*.py'))+sorted((w/'native').glob('*.cpp')):
 files.append(path);outputs['round192-'+('native-'if path.parent.name=='native'else'')+path.name]=path.read_text()
for rel in('unit-final.log','host-final.log','sections-final.log','format-final.log','targeted-final.log','targeted-test-shim.zig','corpus-before.json','corpus-after.json','corpus-contracts.json','corpus-changes.json','native/final-suite.log','native/build-provenance.json','native/build-public-provenance.json','native/build-xor-provenance.json','public/run.py','vice/low-byte.py','impact.log','corpus-impact.log'):files.append(w/rel)
_,start=load_snapshot(out/'round137-before.jsonl');assert len(start)==321 and start.keys()<=after.keys()and all(r['input_sha256']==after[source]['input_sha256']for source,r in start.items())
report=dict(status='green',compiler_before_sha256=compiler[0],compiler_after_sha256=compiler[1],paired_corpus=345,changed=changes,corpus_byte_delta=0,corpus_cycle_delta=0,corpus_data_bytes_reclaimed=0,original_profiles_changed=1,original_profiles_unchanged=13,public_sources_unchanged=6,retained_parameter_profiles=4,new_masked_profiles=2,new_sampled_masked_calls_per_compiler=450,matrices=matrices,fresh_original_source_pairs=fresh,fresh_masked_source_pairs=139264,fresh_source_pairs=fresh+139264,full_hardware_repeated_pairs=proofs['strong_private']['paired_cases']+proofs['masked']['strong_repeated_pairs'],legacy_private_identity_pairs=identity,public_identity_pairs=1597440,parameter_identity_pairs=278528,identity_oracle_pairs=identity+1597440+278528,paired_instruction_traces=90,vice_steps=4,module_placement_prgs_equal=103,module_sidecars_equal=818,combined_rounds137_192=dict(common_exact_input_artifacts=321,size_delta=sum(after[source]['prg_bytes']-r['prg_bytes']for source,r in start.items()),cycles_delta=sum(after[source].get('cycles',0)-r.get('cycles',0)for source,r in start.items())),method='Read-footprint mask1 permits a private inline word formal to borrow only a proved equal stable caller low byte, while preserving the entire logical A/X formal snapshot including a possibly distinct high byte. Require exact literal-high/load or retained full word-mask hardware packet producers, complete formal publication, whole-image high/reference/alias/escape closure and canonical word storage. Existing full-word markers retain mask3 and full equality proof. Keep all producers, flags, physical PHA/PLA, source/private/static/root/module/placement/image gates. Primary static nested saves6 code+2 data bytes and85632 aggregate cycles, working RAM27 to25. Other13 original/default/expression rows,6 public and4 retained parameter profiles are identical; all345 corpus images are identical and common321 R137 baseline totals remain unchanged. Two new identical-source R191/R192 matched static/stack profiles add450 sampled calls per compiler: masked static309 to301 B/1853385 to1767625 cycles/RAM28 to26; stack336 B/2010215 cycles/RAM24 stays equal. New masked source formally publishes high0 from caller highFF and proves its complete snapshot survives. Fresh original69632 plus new139264 domains each repeat with full hardware/bus checks in unchanged engines; new stack source is freshly verified despite image equality. Identity transfers remain separate.44 premise and20 runtime read/full-high-snapshot corruptions reject. Actual opcode/count/page/high-value traces explain gains. No language/calling convention or competitor ranking change.',source_archive=source_rows,proofs=proofs,sha256={str(path):digest(path)for path in files})
outputs.update({'round192-byte-read-parameters.json':json.dumps(report,indent=2)+'\n','round192-implementation.patch':patch,'round192-comparison.md':'# Round189 balanced readonly parameter snapshots\n\n'+compare(before,after),'round192-store-contracts.json':(w/'corpus-contracts.json').read_text()})
for phase,rows in(('before',before),('after',after)):
 metadata=dict(format='zeropage-optimization-v1',label='round192-byte-read-parameters-'+phase,compiler_sha256=compiler[phase=='after'],timing_model=TIMING_MODEL);outputs['round192-'+phase+'.jsonl']=''.join(json.dumps(row,sort_keys=True)+'\n'for row in[metadata,*(rows[source]for source in sorted(rows))])
for name,text in outputs.items():
 if(out/name).exists():assert(out/name).read_text()==text,name
for name,text in outputs.items():
 if not(out/name).exists():
  with(out/name).open('x')as f:f.write(text)
(w/'summary.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({key:value for key,value in report.items()if key not in('matrices','proofs','sha256','source_archive')},indent=2))
