"""Freeze measured byte constants and dead producers against exact R192/R137 inputs."""
import difflib,json,re,sys
from pathlib import Path
if not __debug__:raise SystemExit('assertions required')
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,compare,TIMING_MODEL
sys.path.insert(0,'build/opt-after/round194');from contracts import verify
w=Path('build/opt-after/round194');out=Path('AgentWorking/optimization')
compiler=[digest(w/('zp64c-'+p))for p in ('before','after')]
assert compiler==['b68a3b410ee95944deae6a8cd1487c71bc2372d9c8677619815e64ccd84f984a','28e91d6d80e5bfb490c59723c0c2a55726ac6394be4a8560386363533ce8a2a6']
_,prior=load_snapshot(out/'round193-after.jsonl');before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());contracts=json.loads((w/'corpus-contracts.json').read_text());changes=json.loads((w/'corpus-changes.json').read_text())
assert before==prior and len(before)==len(after)==345 and len(changes)==6
assert {k:sum(r[k]for r in changes.values())for k in ('bytes','cycles')}==dict(bytes=-24,cycles=-147)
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
 ('primary','build/opt-after/round193/calls/zeropage-measurements.json',str(w/'calls/zeropage-measurements.json'),'build/opt-after/round193/calls/zeropage-builds.json',str(w/'calls/zeropage-builds.json')),
 ('default-entry','build/opt-after/round193/controls-measurements.json',str(w/'controls-measurements.json'),'build/opt-after/round193/controls-after-builds.json',str(w/'controls-after-builds.json')),
 ('expression-chain','build/opt-after/round193/expressions-after/expression-measurements.json',str(w/'expressions-after/expression-measurements.json'),'build/opt-after/round193/expressions-after/expression-builds.json',str(w/'expressions-after/expression-builds.json')),
 ('parameter-profiles',str(w/'xor-before/xor-measurements.json'),str(w/'xor-after/xor-measurements.json'),str(w/'xor-before/xor-builds.json'),str(w/'xor-after/xor-builds.json')),
 ('masked-profiles',str(w/'masked-before/masked-measurements.json'),str(w/'masked-after/masked-measurements.json'),str(w/'masked-before/masked-builds.json'),str(w/'masked-after/masked-builds.json'))):
 metrics=[json.loads(Path(p).read_text())for p in (left,right)];builds=[json.loads(Path(p).read_text())for p in (lb,rb)];files.extend(map(Path,(left,right,lb,rb)));rows=[]
 assert all(m['status']=='green'for m in metrics)and metrics[0]['runner_sha256']==metrics[1]['runner_sha256']==digest('build/opt-after/round151/calibration-peddle-built.dylib')
 assert metrics[1]['manifest_sha256']==digest(rb)
 for a,b,x,y in zip(metrics[0]['rows'],metrics[1]['rows'],*builds,strict=True):
  assert (a['compiler'],a['workload'],a['cases'])==(b['compiler'],b['workload'],b['cases']) and x['source_sha256']==y['source_sha256']==digest(x['source'])
  for ph,build,row in zip((0,1),(x,y),(a,b),strict=True):
   assert build['compiler_sha256']==compiler[ph] and row['prg_sha256']==build['files']['workload.prg']==digest(build['artifact']);files.extend(Path(build['artifact']+s)for s in ('','.asm','.labels','.zpmap.json'))
  expected=(10,-289440)if profile=='masked-profiles'else (0,0)
  assert (a['footprint']['prg_bytes']-b['footprint']['prg_bytes'],b['metrics']['cycles']-a['metrics']['cycles'])==expected
  c=verify(x['artifact'],y['artifact'],source=Path(x['source']));assert c['removed_stores']==c['allocation_proof']['reclaimed_bytes']==0
  for field in ('software_stack','total_distinct_zp_bytes','timed_zp_bytes','software_stack_written_high_water'):assert a['footprint'][field]==b['footprint'][field]
  assert a['footprint']['linker']['resident_working_bytes']==b['footprint']['linker']['resident_working_bytes']
  assert a['metrics']['peak_hardware_stack_additional_bytes']==b['metrics']['peak_hardware_stack_additional_bytes']
  if expected==(0,0):assert x['files']['workload.prg']==y['files']['workload.prg'] and a['metrics']==b['metrics'] and a['footprint']==b['footprint']
  rows.append(dict(compiler=a['compiler'],workload=a['workload'],cases=a['cases'],prg_bytes=[r['footprint']['prg_bytes']for r in (a,b)],cycles=[r['metrics']['cycles']for r in (a,b)],working_ram=[r['footprint']['linker']['resident_working_bytes']for r in (a,b)],footprints=[r['footprint']for r in (a,b)],hardware_peak=[r['metrics']['peak_hardware_stack_additional_bytes']for r in (a,b)],contract=c))
 matrices.append(dict(profile=profile,rows=rows))
proof_paths={'masked':'native/masked-proof.json','lifetimes':'lifetime-sources/proof.json','lifetime_negatives':'lifetime-negatives/proof.json','audit_negatives':'audit-tests/proof.json','primitive':'primitive/proof.json','impact':'impact/proof.json','corpus_impact':'corpus-impact/proof.json','vice_static':'vice/masked-static/results.json','vice_stack':'vice/masked-stack/results.json','final_rebuild':'final-rebuild/proof.json'}
proofs={name:json.loads((w/rel).read_text())for name,rel in proof_paths.items()}
for name,r in proofs.items():
 assert r['status']=='green'
 for p,sha in r['sha256'].items():assert digest(p)==sha,(name,p)
 files.append(w/proof_paths[name])
assert proofs['masked']['paired_cases']==proofs['lifetimes']['paired_cases']==139264
assert proofs['lifetime_negatives']['negative_cases']==9 and proofs['audit_negatives']['negative_cases']==23
assert proofs['primitive']['paired_cases']==2621440 and proofs['impact']['paired_traces']==60 and proofs['corpus_impact']['paired_cases']==6
assert proofs['corpus_impact']['instruction_cycles_removed']==147 and proofs['corpus_impact']['branch_page_delta']==0
assert proofs['vice_static']['steps']==proofs['vice_stack']['steps']==2
assert proofs['final_rebuild']['final_compiler_sha256']==digest('zig-out/bin/zp64c')==digest(w/'zp64c-final') and proofs['final_rebuild']['measured_compiler_sha256']==compiler[1]
assert '1351/1351 tests passed'in (w/'unit-final.log').read_text()and 'Ran 14 tests'in (w/'unit-final.log').read_text()
assert (w/'host.log').read_text().splitlines()[-1]=='host-emulated 230 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
assert '74 fixtures'in (w/'sections.log').read_text() and not (w/'format.log').read_text()
control_sources=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(control_sources)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in control_sources)
base=Path('build/opt-after/round137/after-cwd/build/emu');sidecars=[]
for p in sorted(base.rglob('*')):
 if p.is_file()and ('.zpmod'in p.name or p.suffix.lower()=='.d64'):
  assert p.read_bytes()==(Path('build/emu')/p.relative_to(base)).read_bytes();sidecars.append(str(p.relative_to(base)))
assert len(sidecars)==818
prior_record=out/'round193-byte-constant-masks.json';previous=json.loads(prior_record.read_text())['source_archive'];assert len(previous)==65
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
 target=out/('round194-source-'+name+'.zp64');outputs[target.name]=path.read_text();source_rows.append(dict(name=name,source=str(path),sha256=digest(path),input_sha256=input_digest(path),archived_source=str(target)));files.append(path)
code_changes=[(None,Path('src/codegen/tass64/dead_hardware_temporaries.zig')),(w/'pipeline-before.zig',Path('src/codegen/tass64/pipeline.zig'))]
patch=''.join(''.join(difflib.unified_diff(old.read_text().splitlines(keepends=True)if old else [],new.read_text().splitlines(keepends=True),fromfile='a/'+str(new)if old else '/dev/null',tofile='b/'+str(new)))for old,new in code_changes)
for old,new in code_changes:
 files.append(new)
 if old:files.append(old)
 outputs['round194-code-'+new.name]=new.read_text()
for path in sorted(w.glob('*.py'))+sorted(w.glob('*.cpp'))+sorted((w/'native').glob('*.py'))+sorted((w/'native').glob('*.cpp')):
 files.append(path);outputs['round194-'+('native-'if path.parent.name=='native'else '')+path.name]=path.read_text()
for rel in ('unit-final.log','host.log','sections.log','format.log','targeted2.log','targeted-test-shim.zig','corpus-before.json','corpus-after.json','corpus-contracts.json','corpus-changes.json','native/build-lifetimes.log','vice/temporary.py','impact.log','corpus-impact.log'):files.append(w/rel)
_,start=load_snapshot(out/'round137-before.jsonl');assert len(start)==321 and start.keys()<=after.keys()and all(r['input_sha256']==after[s]['input_sha256']for s,r in start.items())
report=dict(status='green',compiler_before_sha256=compiler[0],compiler_after_sha256=compiler[1],final_rebuilt_compiler_sha256=digest('zig-out/bin/zp64c'),paired_corpus=345,changed=changes,corpus_byte_delta=-24,corpus_cycle_delta=-147,corpus_data_bytes_reclaimed=0,original_profiles_changed=0,original_profiles_unchanged=14,retained_parameter_profiles_unchanged=4,masked_profiles=2,sampled_masked_calls_per_compiler=450,matrices=matrices,fresh_masked_source_pairs=139264,full_hardware_repeated_pairs=139264,all_status_primitive_pairs=2621440,paired_instruction_traces=66,vice_steps=4,module_placement_prgs_equal=103,module_sidecars_equal=818,combined_rounds137_194=dict(common_exact_input_artifacts=321,size_delta=sum(after[s]['prg_bytes']-r['prg_bytes']for s,r in start.items()),cycles_delta=sum(after[s].get('cycles',0)-r.get('cycles',0)for s,r in start.items())),method='Remove closed straight-line balanced compiler hardware temporaries and neutral X/Y high-byte round trips. Preserve every source event/store/allocation; retain exact NZ with ORA0 when live. Close all removed flag kills before reverse liveness queries, including consecutive-pop regression. Same-source masked static292 to282 B/1617545 to1328105 cycles; stack327 to317 B/1860135 to1570695, resident RAM26/24 unchanged. Other18 private profiles identical; six corpus sources save24B/147cy, no data/RAM/frame/ZP/peak change. New strict hardware checker permits only independently bound exact old push/pop and new end PCs, saved A/SP and inactive-byte lifetimes; all active bytes, other events, source/raw ABI/ports/ordinary RAM remain exact. Specific free-SP idle JSR/RTS/PLP reads normalize values; writes clear lifetime. Extra PHP/PLP and missing/wrong lifetime plans reject. Peddle PLA dummy read coverage gap explicitly recorded. Primitive grids/source pairs/strong repeats/samples are separate. Final compiler fix has exact assembly equality on all365 saved inputs; measurements retain real initial checkpoint ID. No competitor ranking claim.',source_archive=source_rows,proofs=proofs,sha256={str(p):digest(p)for p in files})
outputs.update({'round194-dead-hardware-temporaries.json':json.dumps(report,indent=2)+'\n','round194-implementation.patch':patch,'round194-comparison.md':'# Round194 dead hardware temporaries\n\n'+compare(before,after),'round194-store-contracts.json':(w/'corpus-contracts.json').read_text()})
for phase,rows in (('before',before),('after',after)):
 metadata=dict(format='zeropage-optimization-v1',label='round194-dead-hardware-temporaries-'+phase,compiler_sha256=compiler[phase=='after'],timing_model=TIMING_MODEL);outputs['round194-'+phase+'.jsonl']=''.join(json.dumps(row,sort_keys=True)+'\n'for row in [metadata,*(rows[s]for s in sorted(rows))])
for name,text in outputs.items():
 if (out/name).exists():assert (out/name).read_text()==text,name
for name,text in outputs.items():
 if not (out/name).exists():
  with (out/name).open('x')as f:f.write(text)
(w/'summary.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({k:v for k,v in report.items()if k not in ('matrices','proofs','sha256','source_archive','changed')},indent=2))
