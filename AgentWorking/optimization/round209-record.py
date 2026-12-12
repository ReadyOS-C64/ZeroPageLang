"""Freeze source-complete actual-RAM argument producer elimination against R208 and original corpus."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,compare,TIMING_MODEL
from contracts import verify
w=Path('build/opt-after/round209');out=Path('AgentWorking/optimization');oldpath=out/'round208-inline-word-transfers.json';old=json.loads(oldpath.read_text());outputs={};files=[Path(__file__),w/'contracts.py',oldpath];compiler=[digest(w/('zp64c-'+s))for s in('before','after')];assert compiler==['8ad608ff08e270c34aa7638bd8c25263d7803082b34a17a0b6ff8798893fb69f','14d4fa2500dd6982abf733dd6f18ffd25278c85487e5ca89bf0d4e717d66e7c9'];files.extend(w/('zp64c-'+s)for s in('before','after','prototype'))
_,prior=load_snapshot(out/'round208-after.jsonl');before=json.loads((w/'production/corpus-before.json').read_text());after=json.loads((w/'production/corpus-after.json').read_text());changes=json.loads((w/'production/corpus-changes.json').read_text());assert before==prior and len(after)==345 and not changes;bindings=[];contracts={};probecorpus=json.loads((w/'probe/corpus-after.json').read_text())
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
profiles=json.loads((w/'production/profile-builds.json').read_text());measure=json.loads((w/'production/profile-measurements.json').read_text());metrics={(r['compiler'],r['workload']):r for r in measure['changed']};probes={(r['compiler'],r['workload']):r for r in json.loads((w/'probe/profile-builds.json').read_text())};assert len(profiles)==24 and len(metrics)==5 and measure['fresh_native_calls']==1125 and measure['unchanged_exact_profiles']==19;matrices=[];cases=0
for matrix in old['matrices']:
 rows=[]
 for previous in matrix['rows']:
  key=previous['compiler'],previous['workload'];build=next(r for r in profiles if(r['compiler'],r['workload'])==key);assert build['compiler_sha256']==compiler[1]and build['source_sha256']==digest(build['source']);a,b=build['reference_artifact'],build['artifact'];contract=verify(a,b);bind(build['source'],probes[key]['artifact'],b);foot=previous['footprints'][1];hw=previous['hardware_peak'][1];cy=previous['cycles'][1];size=previous['prg_bytes'][1];ram=previous['working_ram'][1];cases+=previous['cases']
  if key in metrics:
   assert key in {('zeropage-static','leaf'),('zeropage-static','nested'),('zeropage-expression-static','leaf'),('zeropage-xor-direct-static','xor'),('zeropage-xor-addition-static','leaf')};current=metrics[key];assert current['cases']==previous['cases']==225 and current['prg_sha256']==digest(b);size2=current['footprint']['prg_bytes'];cy2=current['metrics']['cycles'];ram2=current['footprint']['linker']['resident_working_bytes'];foot2=current['footprint'];assert size-size2==6 and ram==ram2;assert current['metrics']['peak_hardware_stack_additional_bytes']==hw and contract['typed_word_groups']==1
   from call_calibration_protocol import cases as word_cases
   from parameter_alias_protocol import cases as xor_cases
   assert cy-cy2==8*sum(c.count for c in (xor_cases if key[1]=='xor'else word_cases)(key[1]))
   # All resource/policy fields are equal except the shortened loaded image and
   # how many instruction bytes were actually fetched inside it.
   ignored={'load_end_exclusive','prg_bytes','loaded_ram_bytes','timed_loaded_bytes_touched'}
   assert {k:v for k,v in foot.items()if k not in ignored}=={k:v for k,v in foot2.items()if k not in ignored},key
  else:
   assert contract['exact'];size2,cy2,ram2,foot2=size,cy,ram,foot
  rows.append(dict(compiler=key[0],workload=key[1],cases=previous['cases'],prg_bytes=[size,size2],cycles=[cy,cy2],working_ram=[ram,ram2],hardware_peak=[hw,hw],footprints=[foot,foot2],contract=contract,timing_evidence='All5656 before cases transfer through exact R208 images;1125 changed production after calls fresh,4531 unchanged calls transfer through19 exact images. Each changed loop iteration saves8cycles, count0 saves0.'))
 matrices.append(dict(profile=matrix['profile'],rows=rows))
assert cases==5656 and len(bindings)==369
proofpaths=['proof/inventory-proof.json','proof/source-proof.json','proof/negative-proof.json','primitive/proof.json','impact/proof.json','vice/proof.json'];proofs={}
for name in proofpaths:
 path=w/name;r=json.loads(path.read_text());assert r['status']=='green'
 for file,sha in r['sha256'].items():assert digest(file)==sha,file;files.append(Path(file))
 files.append(path);proofs[name]=r
sp=proofs['proof/source-proof.json'];assert sp['fresh_source_pairs']==348160 and len(sp['rows'])==5;assert proofs['proof/negative-proof.json']['static_negative_cases']==18 and proofs['proof/negative-proof.json']['runtime_negative_cases']==5;assert proofs['primitive/proof.json']['fresh_backend_pairs']==4456448 and proofs['primitive/proof.json']['negative_cases']==8;assert proofs['impact/proof.json']['paired_traces']==54 and proofs['impact/proof.json']['all_protocol_cases_checked']==1125;assert proofs['vice/proof.json']['source_cases']==35 and proofs['vice/proof.json']['steps']==14
assert '1425/1425 tests passed'in(w/'gates.log').read_text()and'Ran 14 tests'in(w/'gates.log').read_text()and'Ran 4 tests'in(w/'gates.log').read_text();assert'TestExpectedEqual'in(w/'unit-red.log').read_text()and'All 2 tests passed'in(w/'unit-green.log').read_text();assert'74 fixtures'in(w/'sections-run.log').read_text()and not(w/'format.log').read_text();assert(w/'production/host.log').read_text().splitlines()[-1]=='host-emulated 230 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
control=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(control)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in control);base=Path('build/opt-after/round137/after-cwd/build/emu');sidecars=[]
for p in sorted(base.rglob('*')):
 if p.is_file()and('.zpmod'in p.name or p.suffix.lower()=='.d64'):
  current=Path('build/emu')/p.relative_to(base);assert p.read_bytes()==current.read_bytes();sidecars.append(str(p.relative_to(base)));files.extend([p,current])
assert len(sidecars)==818
sources=[]
for row in old['source_archive']:
 assert digest(row['source'])==row['sha256']and input_digest(row['source'])==row['input_sha256'];archive=out/('round209-source-'+row['name']+'.zp64');outputs[archive.name]=Path(row['source']).read_text();sources.append(dict(row,archived_source=str(archive)));files.append(Path(row['source']))
assert len(sources)==98
current=Path('src/codegen/tass64/pipeline.zig');baseline=w/'pipeline-before.zig';assert baseline.read_bytes()==(out/'round208-code-pipeline.zig').read_bytes();patch=''.join(difflib.unified_diff(baseline.read_text().splitlines(keepends=True),current.read_text().splitlines(keepends=True),fromfile='a/'+str(current),tofile='b/'+str(current)));outputs['round209-code-pipeline.zig']=current.read_text();files.extend([baseline,current]);module=Path('src/codegen/tass64/readonly_argument_loads.zig');outputs['round209-code-readonly_argument_loads.zig']=module.read_text();files.append(module);patch+=''.join(difflib.unified_diff([],module.read_text().splitlines(keepends=True),fromfile='/dev/null',tofile='b/'+str(module)))
for round_,name in[(208,'inline_word_transfers.zig'),(207,'private_local_stores.zig'),(204,'readonly_parameter_alias.zig'),(205,'commutative_operands.zig'),(205,'register_values.zig')]:
 source=Path('src/codegen/tass64')/name;archive=out/('round'+str(round_)+'-code-'+name);assert source.read_bytes()==archive.read_bytes();files.extend([source,archive])
cfg=Path('src/codegen/tass64/cfg_dead_values.zig');cfg_before=w/'cfg_dead_values-before.zig';assert cfg.read_text().split('\ntest "source-aware CFG closes at RAM parameter publications')[0].rstrip()==cfg_before.read_text().rstrip();outputs['round209-code-cfg_dead_values.zig']=cfg.read_text();patch+=''.join(difflib.unified_diff(cfg_before.read_text().splitlines(keepends=True),cfg.read_text().splitlines(keepends=True),fromfile='a/'+str(cfg),tofile='b/'+str(cfg)));files.extend([cfg,cfg_before])
for directory,prefix in[(w,''),(w/'proof','proof-'),(w/'primitive','primitive-')]:
 for pattern in('*.py','*.cpp','*.zig'):
  for p in sorted(directory.glob(pattern)):outputs['round209-'+prefix+p.name]=p.read_text();files.append(p)
for directory in('build/opt-after/round198/native','build/opt-after/round200/bisim','build/opt-after/round201/proof'):files.extend(Path(directory).glob('*.py'))
files.extend(p for p in Path('third_party/peddle').rglob('*')if p.is_file()and p.suffix in('.cpp','.h','.hpp'));files.extend([Path('../sidetris-compiler-comparison/tools/oscar64/oscar64/NativeCodeGenerator.cpp'),Path('../sidetris-compiler-comparison/tools/prog8c-12.3.5-all.jar'),Path('build/opt-after/round208/oscar-transfer-reference.txt'),Path('build/opt-after/round205/prog8-shuffle-reference.txt')])
for rel in('gates.log','cli.log','format.log','sections-run.log','sections.log','section-check.sh','unit.log','unit-red.log','unit-green.log','prototype-build.log','profile-probe.log','probe/profile-builds.json','probe/profile-measurements.json','probe/corpus-before.json','probe/corpus-after.json','probe/corpus-changes.json','production/host.log','production/profile-builds.json','production/profile-measurements.json','production/corpus-before.json','production/corpus-after.json','production/corpus-changes.json','production/measure.log','impact.log','vice.log','proof/run.log','proof/inventory-driver.log','proof/negative-driver.log','primitive/run.log','next-carry-census.json'):files.append(w/rel)
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and original.keys()<=after.keys()and all(a['input_sha256']==after[s]['input_sha256']for s,a in original.items());overall=dict(common_exact_input_artifacts=321,size_delta=sum(after[s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycles_delta=sum(after[s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert overall==old['combined_rounds137_208']
report=dict(status='green',compiler_before_sha256=compiler[0],compiler_after_sha256=compiler[1],paired_corpus=345,changed=changes,corpus_byte_delta=0,corpus_cycle_delta=0,corpus_data_bytes_reclaimed=0,matrices=matrices,profiles_total=24,profiles_changed=5,profiles_unchanged=19,fresh_profile_calls_after=1125,reused_profile_calls_before=5656,reused_unchanged_profile_calls_after=4531,total_profile_protocol_cases_per_compiler=5656,fresh_source_pairs=348160,fresh_backend_pairs=4456448,independent_opcode_page_replays=54,vice_source_cases=35,vice_steps=14,prototype_production_bindings=bindings,module_placement_prgs_equal=103,module_sidecars_equal=818,source_archive=sources,combined_rounds137_209=overall,proofs=proofs,corpus_contracts=contracts,method='Final dedicated readonly argument producer cleanup: complete raw AST u16 formal and actual canonical ordinary caller object, full-width readonly alias, private pure closed owner/caller and exact LDX/LDA-publications-LDX/LDA packet. Two source-only loads become complete actual RAM word publications with original formal/actual byte identity; no CPU supplied from shadows. Existing register-only source-aware CFG closes at the new memory carrier; its implementation is unchanged with a new regression. Pass runs last. Exact raw packet entry/exit, every outside retained instruction and all physical/root/logical boundaries; every removed old effective read matches ordered actual new RAM address/byte/value witnesses, all other memory/HW journals and allocations preserved, no masks or word narrowing. Five profiles each save6B/eightcycles per loop iteration; primary staticleaf199→193B/883105→797345cy.19 profiles including all stack counterparts and345 corpus exact.1125 changed after calls fresh/4531 unchanged transferred/5656 cases per compiler.348160 fresh paired source runs and4456448 fresh backend pairs with all RAM words times16 C/D/I/V plus full-status permutation, derived incoming registers/next byte and four rotating SPs; not a full Cartesian theorem.18 static/five runtime/eight backend adverse controls include equal-valued wrong actual RAM byte/formal/read-role and actual extra PHA/PLA equal CPU.54 opcode/page traces/all1125 deltas attribute eightcycles per iteration with no page/HW-opcode change; different workloads have distinct sums of protocol loop counts.369 exact prototype-production bindings, normal-interrupt VICE35cases/14steps,1425Zig/fullhost/74sections.98 first-class source/refactor archives and original/prior histories retained; existing pinned Oscar64/Prog8 reference/liveness context unchanged. Pinned Peddle PLA callback limit and D-clear source/four rotating SP scope remain. Public/module/ZP/stack policies and all working allocations unchanged.',sha256={str(p):digest(p)for p in files})
outputs.update({'round209-readonly-argument-loads.json':json.dumps(report,indent=2)+'\n','round209-implementation.patch':patch,'round209-comparison.md':'# Round209 readonly argument loads\n\n'+compare(before,after)})
for phase,rows in(('before',before),('after',after)):
 meta=dict(format='zeropage-optimization-v1',round=209,phase=phase,compiler_sha256=compiler[phase=='after'],timing_model=TIMING_MODEL);outputs['round209-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
if '--check'in sys.argv:
 for name,data in outputs.items():assert(out/name).read_text()==data,name
 print('R209 exact replay green',len(report['sha256']),'hashes',len(sources),'source archives',overall)
else:
 for name,data in outputs.items():(out/name).write_text(data)
 print('R209 frozen',len(report['sha256']),'hashes',len(sources),'source archives',overall)
