"""Freeze R188 after checking the actual compiler, inputs, protocols and storage."""
import difflib,json,re,sys
from pathlib import Path
if not __debug__:raise SystemExit('assertions required')
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,compare,TIMING_MODEL
sys.path.insert(0,'build/opt-after/round188');from contracts import verify
w=Path('build/opt-after/round188');out=Path('AgentWorking/optimization')
compiler=[digest(w/('zp64c-'+p))for p in('before','after')];assert compiler==['48f62451cfff88f6571212ade242e854beec2762d0731b030b4f610f3751a55a','ed58f08ea4943971175111c60ed6b562b516a4d6b7f34453ab048e82f87f23fc']and compiler[1]==digest(Path('zig-out/bin/zp64c'))
before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());contracts=json.loads((w/'corpus-contracts.json').read_text());meta,prior=load_snapshot(out/'round187-after.jsonl');assert len(prior)==344 and len(before)==len(after)==345 and prior.keys()<before.keys()
for source,row in prior.items():assert before[source]==row
files=[Path(__file__),w/'zp64c-before',w/'zp64c-after'];sources=[];matrices=[];outputs={}
for source,a in before.items():
 b=after[source];assert a['source_sha256']==b['source_sha256']==digest(Path(source))and a['input_sha256']==b['input_sha256']==input_digest(source)
 for row in(a,b):assert digest(Path(row['artifact']))==row['prg_sha256'];files.extend(Path(row['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
 assert a['prg_sha256']==b['prg_sha256']and a.get('cycles')==b.get('cycles')and a.get('instructions')==b.get('instructions')and a.get('intercepted_calls')==b.get('intercepted_calls')
 assert json.loads(json.dumps(verify(a['artifact'],b['artifact'],source=Path(source))))==contracts[source]
assert json.loads((w/'corpus-changes.json').read_text())=={}
for profile,left,right,lb,rb in(
 ('primary','build/opt-after/round187/calls/zeropage-measurements.json',str(w/'calls/zeropage-measurements.json'),'build/opt-after/round187/calls/zeropage-builds.json',str(w/'calls/zeropage-builds.json')),
 ('default-entry','build/opt-after/round187/controls-measurements.json',str(w/'controls-measurements.json'),str(w/'controls-before-builds.json'),str(w/'controls-after-builds.json')),
 ('expression-chain','build/opt-after/round187/expressions-after/expression-measurements.json',str(w/'expressions-after/expression-measurements.json'),'build/opt-after/round187/expressions-after/expression-builds.json',str(w/'expressions-after/expression-builds.json'))):
 metrics=[json.loads(Path(p).read_text())for p in(left,right)];builds=[json.loads(Path(p).read_text())for p in(lb,rb)];files.extend(map(Path,(left,right,lb,rb)));rows=[]
 assert all(m['status']=='green'for m in metrics)
 assert metrics[0]['runner_sha256']==metrics[1]['runner_sha256']==digest(Path('build/opt-after/round151/calibration-peddle-built.dylib'))and metrics[1]['manifest_sha256']==digest(Path(rb))
 for a,b,x,y in zip(metrics[0]['rows'],metrics[1]['rows'],*builds,strict=True):
  assert(a['compiler'],a['workload'],a['cases'])==(b['compiler'],b['workload'],b['cases'])and x['source_sha256']==y['source_sha256']==digest(Path(x['source']))
  for phase,build,row in zip((0,1),(x,y),(a,b),strict=True):
   assert build['compiler_sha256']==compiler[phase]and row['prg_sha256']==build['files']['workload.prg']==digest(Path(build['artifact']));files.extend(Path(build['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
  target=a['compiler'].endswith('static')and a['workload']=='leaf';c=verify(x['artifact'],y['artifact'],source=Path(x['source']));alias=c['entry_certificate']['readonly_aliases']
  assert alias['coalesced_parameters']==int(target)and c['removed_stores']==2*int(target)and c['allocation_proof']['reclaimed_bytes']==2*int(target)
  assert a['footprint']['prg_bytes']-b['footprint']['prg_bytes']==8*int(target)
  assert a['metrics']['cycles']-b['metrics']['cycles']==85760*int(target)
  assert a['footprint']['linker']['resident_working_bytes']-b['footprint']['linker']['resident_working_bytes']==2*int(target)
  for key in('software_stack','total_distinct_zp_bytes','timed_zp_bytes','software_stack_written_high_water'):assert a['footprint'][key]==b['footprint'][key]
  assert a['metrics']['peak_hardware_stack_additional_bytes']==b['metrics']['peak_hardware_stack_additional_bytes']
  for l,r in zip(a['cases_detail'],b['cases_detail'],strict=True):
   assert l['name']==r['name'];from call_calibration_protocol import cases
   chosen=next(v for v in cases(a['workload'])if v.name==l['name']);assert l['cycles']-r['cycles']==8*chosen.count*int(target)
  if not target:assert x['files']['workload.prg']==y['files']['workload.prg']
  rows.append(dict(compiler=a['compiler'],workload=a['workload'],cases=a['cases'],prg_bytes=[r['footprint']['prg_bytes']for r in(a,b)],cycles=[r['metrics']['cycles']for r in(a,b)],working_ram=[r['footprint']['linker']['resident_working_bytes']for r in(a,b)],hardware_peak=[r['metrics']['peak_hardware_stack_additional_bytes']for r in(a,b)],footprints=[r['footprint']for r in(a,b)],contract=c))
  sources.append((profile+'-'+y['compiler']+'-'+y['workload'],Path(y['source'])))
 matrices.append(dict(profile=profile,rows=rows))
proof_paths={'native':'native/proof.json','placements':'native/placements-proof.json','words':'native/words-proof.json','locals':'native/locals-proof.json','contexts':'native/contexts-proof.json','overflow':'native/overflow-proof.json','actual_main':'native/main-contexts-proof.json','strong_hardware':'native/strong-private/proof.json','public':'public/proof.json','alias_mutations':'native/alias-mutations/proof.json','protocol_mutations':'native/protocol-mutations/proof.json','hardware_mutations':'native/hardware-mutations/proof.json','benchmark_layout':'benchmark-layout-proof.json','vice':'vice/results.json','calibration':'calibration/proof.json','host_cost':'host-cost.json'}
proofs={name:json.loads((w/rel).read_text())for name,rel in proof_paths.items()}
for name,p in proofs.items():
 if name!='host_cost':assert p['status']=='green'
 for file,sha in p['sha256'].items():assert digest(Path(file))==sha,(name,file)
 files.append(w/proof_paths[name])
legacy=('native','placements','words','locals','contexts');fresh=sum(r['observed']['freshly_executed_pairs']for k in legacy for r in proofs[k]['rows']);identity=sum(r['observed']['identity_proved_pairs']for k in legacy for r in proofs[k]['rows']);assert fresh==208896
assert proofs['strong_hardware']['paired_cases']==fresh and len(proofs['strong_hardware']['rows'])==3
assert proofs['public']['paired_cases']==1597440 and sum(r['observed']['identity_proved_pairs']for r in proofs['public']['rows'])==1597440
assert proofs['alias_mutations']['premise_cases']==22 and proofs['alias_mutations']['runtime_cases']==8 and proofs['alias_mutations']['positive_controls']==1
assert proofs['protocol_mutations']['mutation_cases']==6 and proofs['hardware_mutations']['mutation_cases']==1 and proofs['hardware_mutations']['hardware_protocol_checks']==8
assert proofs['benchmark_layout']['paired_cases']==36 and proofs['vice']['steps']==2 and proofs['actual_main']['paired_cases']==16 and proofs['overflow']['paired_cases']==12
assert '1325/1325 tests passed'in(w/'unit-final.log').read_text()and'Ran 14 tests'in(w/'unit-final.log').read_text()
assert(w/'host-final.log').read_text().splitlines()[-1]=='host-emulated 229 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
assert(w/'native/final-suite.log').read_text().splitlines()==[k+' passed'for k in('run','placements','words','locals','contexts','overflow','main-contexts')]
assert'74 fixtures'in(w/'sections-final.log').read_text()and not(w/'format-final.log').read_text()
cal=json.loads((w/'calibration/measurements.json').read_text())
for a,b in zip(cal['rows'][:3],cal['rows'][3:],strict=True):assert a['workload']==b['workload']and a['prg_sha256']==b['prg_sha256']and a['metrics']['cycles']==b['metrics']['cycles']
controls=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(controls)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in controls)
sidecars=[];base=Path('build/opt-after/round137/after-cwd/build/emu')
for p in sorted(base.rglob('*')):
 if p.is_file()and('.zpmod'in p.name or p.suffix.lower()=='.d64'):
  assert p.read_bytes()==(Path('build/emu')/p.relative_to(base)).read_bytes();sidecars.append(str(p.relative_to(base)))
assert len(sidecars)==818
for profile in('public','bounded','word_bounded'):
 for abi in('static','stack'):sources.append((profile+'-'+abi,Path('examples/benchmarks/calls')/(profile+'_shift_'+abi+'.zp64')))
sources.append(('readonly-stack-guard',Path('tests/fixtures/emu/lang/pass/optimization_reference/readonly_inline_word_parameters.zp64')));assert len(sources)==21
source_rows=[]
for name,path in sources:
 target=out/('round188-source-'+name+'.zp64');outputs[target.name]=path.read_text();source_rows.append(dict(name=name,source=str(path),sha256=digest(path),archived_source=str(target)));files.append(path)
changes=[(w/'pipeline-before.zig',Path('src/codegen/tass64/pipeline.zig')),(w/'word_zero_compare_backend_tests-before.zig',Path('src/codegen/tass64/word_zero_compare_backend_tests.zig')),(None,Path('src/codegen/tass64/readonly_parameter_alias.zig')),(None,sources[-1][1])]
patch=''.join(''.join(difflib.unified_diff(old.read_text().splitlines(keepends=True)if old else[],new.read_text().splitlines(keepends=True),fromfile='a/'+str(new)if old else'/dev/null',tofile='b/'+str(new)))for old,new in changes)
for old,new in changes:
 files.append(new)
 if old:files.append(old)
 outputs['round188-compiler-source-'+new.name]=new.read_text()
for path in sorted(w.glob('*.py'))+sorted((w/'native').glob('*.py'))+sorted((w/'native').glob('*.cpp')):
 outputs['round188-'+('native-'if path.parent.name=='native'else'')+path.name]=path.read_text();files.append(path)
for rel in('unit-final.log','host-final.log','sections-final.log','format-final.log','readonly-fixture-before.log','readonly-fixture-after.log','targeted-test-shim.zig','targeted3.log','corpus-before.json','corpus-after.json','corpus-contracts.json','corpus-changes.json','native/final-suite.log','native/build-provenance.json','native/build-public-provenance.json','native/run-first-read-guard.log','public/run.py','vice/private-entry.py'):files.append(w/rel)
_,start=load_snapshot(out/'round137-before.jsonl');assert len(start)==321 and start.keys()<=after.keys()
report=dict(status='green',compiler_before_sha256=compiler[0],compiler_after_sha256=compiler[1],common_prior_corpus=344,new_guard_control=1,paired_corpus=345,changed_corpus=0,corpus_byte_delta=0,corpus_cycle_delta=0,matrices=matrices,fresh_source_pairs=fresh,additional_full_hardware_replays=fresh,identity_oracle_pairs=identity+1597440,public_identity_oracle_pairs=1597440,benchmark_code_bytes_removed=18,benchmark_data_bytes_reclaimed=6,benchmark_protocol_instruction_cycles_saved=257280,new_guard_unchanged=True,module_placement_prgs_equal=103,module_sidecars_equal=818,combined_rounds137_188=dict(common_artifacts=321,size_delta=sum(after[s]['prg_bytes']-a['prg_bytes']for s,a in start.items()),cycles_delta=sum(after[s].get('cycles',0)-a.get('cycles',0)for s,a in start.items())),method='Readonly word-parameter coalescing in uniquely inlined private all-static arithmetic leaves. Preserve actual LDX/LDA and every raw producer, register, flag, source event and hardware operation; remove only two proved snapshot stores and exact two-byte formal storage, redirect only actual direct reads to the typed caller word stable from snapshot through all later arguments and reads. Global reference/alias/address closure, ordinary-RAM bounds and public/module/placement/image/hardware guards remain. Stack and balanced PHA/PLA windows decline this increment. Independent actual-address/type/read/store/allocation proofs precede comparison; both native engines validate each actual absolute read against the most recent source snapshot and compare ordered read events. Unregistered selected-cell reads still reject. Original 14 profiles and six public sources preserved; no new competitor comparison.',source_archive=source_rows,proofs=proofs,sha256={str(p):digest(p)for p in files})
outputs.update({'round188-readonly-parameter-alias.json':json.dumps(report,indent=2)+'\n','round188-implementation.patch':patch,'round188-comparison.md':'# Round 188: readonly parameter storage coalescing\n\n'+compare(before,after),'round188-store-contracts.json':(w/'corpus-contracts.json').read_text()})
for phase,rows in(('before',before),('after',after)):
 metadata=dict(format='zeropage-optimization-v1',label='round188-readonly-parameter-alias-'+phase,compiler_sha256=compiler[phase=='after'],timing_model=TIMING_MODEL);outputs['round188-'+phase+'.jsonl']=''.join(json.dumps(r,sort_keys=True)+'\n'for r in[metadata,*(rows[s]for s in sorted(rows))])
for name,text in outputs.items():
 if(out/name).exists():assert(out/name).read_text()==text,name
for name,text in outputs.items():
 if not(out/name).exists():
  with(out/name).open('x')as f:f.write(text)
(w/'summary.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({k:v for k,v in report.items()if k not in('matrices','proofs','sha256','source_archive')},indent=2))
