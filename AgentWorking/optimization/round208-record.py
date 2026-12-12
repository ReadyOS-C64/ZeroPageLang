"""Freeze bounded private inline word transfer cancellation against R207 and original corpus."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,compare,TIMING_MODEL
from contracts import verify
w=Path('build/opt-after/round208');out=Path('AgentWorking/optimization');oldpath=out/'round207-fixed-pointer-locals.json';old=json.loads(oldpath.read_text());outputs={};files=[Path(__file__),w/'contracts.py',oldpath];compiler=[digest(w/('zp64c-'+s))for s in('before','after')];assert compiler==['f2995958fbea21b777b04a1d037126e5488b747b6024979e522b96625f56c2ce','8ad608ff08e270c34aa7638bd8c25263d7803082b34a17a0b6ff8798893fb69f'];files.extend(w/('zp64c-'+s)for s in('before','after','prototype'))
_,prior=load_snapshot(out/'round207-after.jsonl');before=json.loads((w/'production/corpus-before.json').read_text());after=json.loads((w/'production/corpus-after.json').read_text());changes=json.loads((w/'production/corpus-changes.json').read_text());assert before==prior and len(after)==345 and not changes;bindings=[];contracts={};probecorpus=json.loads((w/'probe/corpus-after.json').read_text())
def bind(source,a,b):
 for ext in('','.asm','.labels'):
  x,y=Path(a+ext),Path(b+ext);assert x.read_bytes()==y.read_bytes(),(source,ext);files.extend([x,y])
 maps=[]
 for path in(a,b):
  p=Path(path+'.zpmap.json');m=json.loads(p.read_text());m['prg'].pop('path');maps.append(m);files.append(p)
 assert maps[0]==maps[1];bindings.append(dict(source=source,prototype=a,production=b,prg_sha256=digest(b)))
for source,a in before.items():
 b=after[source];assert a['source_sha256']==b['source_sha256']==digest(source)and a['input_sha256']==b['input_sha256']==input_digest(source);assert a.get('cycles')==b.get('cycles')and a.get('instructions')==b.get('instructions')and a.get('intercepted_calls')==b.get('intercepted_calls');contracts[source]=verify(a['artifact'],b['artifact']);assert contracts[source]['exact'];assert a.get('software_stack_written')==b.get('software_stack_written')and a.get('software_stack_capacity')==b.get('software_stack_capacity')
 for r in(a,b):
  assert digest(r['artifact'])==r['prg_sha256'];files.extend(Path(r['artifact']+ext)for ext in('','.asm','.labels','.zpmap.json'))
 bind(source,probecorpus[source]['artifact'],b['artifact'])
profiles=json.loads((w/'production/profile-builds.json').read_text());measure=json.loads((w/'production/profile-measurements.json').read_text());metrics={(r['compiler'],r['workload']):r for r in measure['changed']};probes={(r['compiler'],r['workload']):r for r in json.loads((w/'probe/profile-builds.json').read_text())};assert len(profiles)==24 and len(metrics)==2 and measure['fresh_native_calls']==450 and measure['unchanged_exact_profiles']==22;matrices=[];cases=0
for matrix in old['matrices']:
 rows=[]
 for previous in matrix['rows']:
  key=previous['compiler'],previous['workload'];build=next(r for r in profiles if(r['compiler'],r['workload'])==key);assert build['compiler_sha256']==compiler[1]and build['source_sha256']==digest(build['source']);a,b=build['reference_artifact'],build['artifact'];contract=verify(a,b);bind(build['source'],probes[key]['artifact'],b);foot=previous['footprints'][1];hw=previous['hardware_peak'][1];cy=previous['cycles'][1];size=previous['prg_bytes'][1];ram=previous['working_ram'][1];cases+=previous['cases']
  if key in metrics:
   assert key[0]in('zeropage-static','zeropage-default-static')and key[1]=='leaf';current=metrics[key];assert current['cases']==previous['cases']==225 and current['prg_sha256']==digest(b);size2=current['footprint']['prg_bytes'];cy2=current['metrics']['cycles'];ram2=current['footprint']['linker']['resident_working_bytes'];foot2=current['footprint'];assert size-size2==3 and ram==ram2 and cy-cy2==64320;assert current['metrics']['peak_hardware_stack_additional_bytes']==hw and contract['typed_word_groups']==1
   # All resource/policy fields are equal except the shortened loaded image and
   # how many instruction bytes were actually fetched inside it.
   ignored={'load_end_exclusive','prg_bytes','loaded_ram_bytes','timed_loaded_bytes_touched'}
   assert {k:v for k,v in foot.items()if k not in ignored}=={k:v for k,v in foot2.items()if k not in ignored},key
  else:
   assert contract['exact'];size2,cy2,ram2,foot2=size,cy,ram,foot
  rows.append(dict(compiler=key[0],workload=key[1],cases=previous['cases'],prg_bytes=[size,size2],cycles=[cy,cy2],working_ram=[ram,ram2],hardware_peak=[hw,hw],footprints=[foot,foot2],contract=contract,timing_evidence='All5656 before cases transfer through exact R207 images;450 changed production after calls fresh,5206 unchanged calls transfer through22 exact images. Each changed loop iteration saves6cycles, count0 saves0.'))
 matrices.append(dict(profile=matrix['profile'],rows=rows))
assert cases==5656 and len(bindings)==369
proofpaths=['proof/inventory-proof.json','proof/source-proof.json','proof/negative-proof.json','primitive/proof.json','impact/proof.json','vice/proof.json'];proofs={}
for name in proofpaths:
 path=w/name;r=json.loads(path.read_text());assert r['status']=='green'
 for file,sha in r['sha256'].items():assert digest(file)==sha,file;files.append(Path(file))
 files.append(path);proofs[name]=r
sp=proofs['proof/source-proof.json'];assert sp['fresh_source_pairs']==139264 and len(sp['rows'])==2;assert proofs['proof/negative-proof.json']['static_negative_cases']==17 and proofs['proof/negative-proof.json']['runtime_negative_cases']==4;assert proofs['primitive/proof.json']['fresh_backend_pairs']==8912896 and proofs['primitive/proof.json']['negative_cases']==8;assert proofs['impact/proof.json']['paired_traces']==22 and proofs['impact/proof.json']['all_protocol_cases_checked']==450;assert proofs['vice/proof.json']['source_cases']==15 and proofs['vice/proof.json']['steps']==6
assert '1420/1420 tests passed'in(w/'gates.log').read_text()and'Ran 14 tests'in(w/'gates.log').read_text()and'Ran 4 tests'in(w/'gates.log').read_text();assert'TestExpectedEqual'in(w/'unit-red.log').read_text()and'All 2 tests passed'in(w/'unit-green.log').read_text();assert'74 fixtures'in(w/'sections-run.log').read_text()and not(w/'format.log').read_text();assert(w/'production/host.log').read_text().splitlines()[-1]=='host-emulated 230 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
control=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(control)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in control);base=Path('build/opt-after/round137/after-cwd/build/emu');sidecars=[]
for p in sorted(base.rglob('*')):
 if p.is_file()and('.zpmod'in p.name or p.suffix.lower()=='.d64'):
  current=Path('build/emu')/p.relative_to(base);assert p.read_bytes()==current.read_bytes();sidecars.append(str(p.relative_to(base)));files.extend([p,current])
assert len(sidecars)==818
sources=[]
for row in old['source_archive']:
 assert digest(row['source'])==row['sha256']and input_digest(row['source'])==row['input_sha256'];archive=out/('round208-source-'+row['name']+'.zp64');outputs[archive.name]=Path(row['source']).read_text();sources.append(dict(row,archived_source=str(archive)));files.append(Path(row['source']))
assert len(sources)==98
current=Path('src/codegen/tass64/pipeline.zig');baseline=w/'pipeline-before.zig';assert baseline.read_bytes()==(out/'round207-code-pipeline.zig').read_bytes();patch=''.join(difflib.unified_diff(baseline.read_text().splitlines(keepends=True),current.read_text().splitlines(keepends=True),fromfile='a/'+str(current),tofile='b/'+str(current)));outputs['round208-code-pipeline.zig']=current.read_text();files.extend([baseline,current]);module=Path('src/codegen/tass64/inline_word_transfers.zig');outputs['round208-code-inline_word_transfers.zig']=module.read_text();files.append(module);patch+=''.join(difflib.unified_diff([],module.read_text().splitlines(keepends=True),fromfile='/dev/null',tofile='b/'+str(module)))
for round_,name in[(207,'private_local_stores.zig'),(204,'readonly_parameter_alias.zig'),(205,'commutative_operands.zig'),(205,'register_values.zig')]:
 source=Path('src/codegen/tass64')/name;archive=out/('round'+str(round_)+'-code-'+name);assert source.read_bytes()==archive.read_bytes();files.extend([source,archive])
for directory,prefix in[(w,''),(w/'proof','proof-'),(w/'primitive','primitive-')]:
 for pattern in('*.py','*.cpp','*.zig'):
  for p in sorted(directory.glob(pattern)):outputs['round208-'+prefix+p.name]=p.read_text();files.append(p)
for directory in('build/opt-after/round198/native','build/opt-after/round200/bisim','build/opt-after/round201/proof'):files.extend(Path(directory).glob('*.py'))
files.extend(p for p in Path('third_party/peddle').rglob('*')if p.is_file()and p.suffix in('.cpp','.h','.hpp'));files.extend([Path('../sidetris-compiler-comparison/tools/oscar64/oscar64/NativeCodeGenerator.cpp'),Path('../sidetris-compiler-comparison/tools/prog8c-12.3.5-all.jar'),w/'oscar-transfer-reference.txt',Path('build/opt-after/round205/prog8-shuffle-reference.txt')])
for rel in('gates.log','cli.log','format.log','sections-run.log','sections.log','section-check.sh','unit.log','unit-red.log','unit-green.log','prototype-build.log','profile-probe.log','probe/profile-builds.json','probe/profile-measurements.json','probe/corpus-before.json','probe/corpus-after.json','probe/corpus-changes.json','production/host.log','production/profile-builds.json','production/profile-measurements.json','production/corpus-before.json','production/corpus-after.json','production/corpus-changes.json','production/measure.log','impact.log','vice.log','proof/run.log','proof/inventory-driver.log','proof/negative-driver.log','primitive/run.log','next-transfer-census.json','next-source-snapshot-census.json'):files.append(w/rel)
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and original.keys()<=after.keys()and all(a['input_sha256']==after[s]['input_sha256']for s,a in original.items());overall=dict(common_exact_input_artifacts=321,size_delta=sum(after[s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycles_delta=sum(after[s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert overall==old['combined_rounds137_207']
report=dict(status='green',compiler_before_sha256=compiler[0],compiler_after_sha256=compiler[1],paired_corpus=345,changed=changes,corpus_byte_delta=0,corpus_cycle_delta=0,corpus_data_bytes_reclaimed=0,matrices=matrices,profiles_total=24,profiles_changed=2,profiles_unchanged=22,fresh_profile_calls_after=450,reused_profile_calls_before=5656,reused_unchanged_profile_calls_after=5206,total_profile_protocol_cases_per_compiler=5656,fresh_source_pairs=139264,fresh_backend_pairs=8912896,independent_opcode_page_replays=22,vice_source_cases=15,vice_steps=6,prototype_production_bindings=bindings,module_placement_prgs_equal=103,module_sidecars_equal=818,source_archive=sources,combined_rounds137_208=overall,proofs=proofs,corpus_contracts=contracts,method='Bounded private pure inline complete-u16 argument packet keeps actual low/high in Y/A rather than moving through A/X and back. Drops exactly TAX/TYA/TXA, preserves all other instructions, full original types/allocations/arguments and logical identity. Raw CPU exact at certified packet entry/exit, every outside retained instruction, every real call/root and all other logical boundaries. Inside private inline entry complete source values are exact; it is not a physical exported ABI. No masks, narrowed words, shadow CPU inputs or public/stack convention changes. Primary static leaf202→199B/947425→883105cy;default-static197→194B/1029585→965265cy,workingRAM equal.22 other profiles and345 corpus exact.450 changed after calls fresh,5206 unchanged transferred.139264 fresh paired source runs and8912896 backend pairs with all word high/low x16C/D/I/V incl invalid BCD plus full-status permutation; not all-register/status/SP Cartesian theorem.17 static/four runtime/eight backend adverse controls include equal-valued source identity and actual extra PHA/PLA equal CPU.22 opcode/page traces/all450 deltas attribute exactly6cycles per iteration to three transfers,no page/HW delta.369 exact prototype-production bindings and normal-interrupt VICE15cases/sixsteps. Pinned Peddle PLA callback limit retained. Oscar64 register-transfer coalescing/liveness helpers inspected at pinned443e3232; existing pinned Prog8 multi-stage optimization reference retained, no reference code copied into compiler or new competitor ranking.98 unchanged first-class source/refactor archives and original/prior histories preserved.',sha256={str(p):digest(p)for p in files})
outputs.update({'round208-inline-word-transfers.json':json.dumps(report,indent=2)+'\n','round208-implementation.patch':patch,'round208-comparison.md':'# Round208 inline word transfers\n\n'+compare(before,after)})
for phase,rows in(('before',before),('after',after)):
 meta=dict(format='zeropage-optimization-v1',round=208,phase=phase,compiler_sha256=compiler[phase=='after'],timing_model=TIMING_MODEL);outputs['round208-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
if '--check'in sys.argv:
 for name,data in outputs.items():assert(out/name).read_text()==data,name
 print('R208 exact replay green',len(report['sha256']),'hashes',len(sources),'source archives',overall)
else:
 for name,data in outputs.items():(out/name).write_text(data)
 print('R208 frozen',len(report['sha256']),'hashes',len(sources),'source archives',overall)
