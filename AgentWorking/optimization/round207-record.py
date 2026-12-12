"""Freeze typed private fixed-pointer local reclamation and complete production bindings."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,compare,TIMING_MODEL
from contracts import verify
w=Path('build/opt-after/round207');out=Path('AgentWorking/optimization');oldpath=out/'round206-post-commute-parameters.json';old=json.loads(oldpath.read_text());outputs={};files=[Path(__file__),w/'contracts.py',oldpath];compiler=[digest(w/('zp64c-'+s))for s in('before','after')];assert compiler==['33e02b3b9cc8426247879205c5f025c3d00547c3869bb0245dbc2f07d9cff78d','f2995958fbea21b777b04a1d037126e5488b747b6024979e522b96625f56c2ce'];files.extend(w/('zp64c-'+s)for s in('before','after','prototype'))
_,prior=load_snapshot(out/'round206-after.jsonl');before=json.loads((w/'production/corpus-before.json').read_text());after=json.loads((w/'production/corpus-after.json').read_text());changes=json.loads((w/'production/corpus-changes.json').read_text());assert before==prior and len(after)==345 and not changes;bindings=[];contracts={};probecorpus=json.loads((w/'probe/corpus-after.json').read_text())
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
profiles=json.loads((w/'production/profile-builds.json').read_text());measure=json.loads((w/'production/profile-measurements.json').read_text());metrics={(r['compiler'],r['workload']):r for r in measure['changed']};probes={(r['compiler'],r['workload']):r for r in json.loads((w/'probe/profile-builds.json').read_text())};assert len(profiles)==24 and len(metrics)==21 and measure['fresh_native_calls']==4949 and measure['unchanged_exact_profiles']==3;matrices=[];cases=slots=0
for matrix in old['matrices']:
 rows=[]
 for previous in matrix['rows']:
  key=previous['compiler'],previous['workload'];build=next(r for r in profiles if(r['compiler'],r['workload'])==key);assert build['compiler_sha256']==compiler[1]and build['source_sha256']==digest(build['source']);a,b=build['reference_artifact'],build['artifact'];contract=verify(a,b);bind(build['source'],probes[key]['artifact'],b);foot=previous['footprints'][1];hw=previous['hardware_peak'][1];cy=previous['cycles'][1];size=previous['prg_bytes'][1];ram=previous['working_ram'][1];cases+=previous['cases']
  if key in metrics:
   current=metrics[key];assert current['cases']==previous['cases']and current['prg_sha256']==digest(b);size2=current['footprint']['prg_bytes'];cy2=current['metrics']['cycles'];ram2=current['footprint']['linker']['resident_working_bytes'];foot2=current['footprint'];n=contract['pointer_slots_reclaimed'];slots+=n;assert size-size2==8*n and ram-ram2==2*n and cy-cy2==8*n*previous['cases'];assert n in(3,4);assert current['metrics']['peak_hardware_stack_additional_bytes']==hw
   for field in('software_stack','software_stack_written_high_water','timed_zp_bytes','total_distinct_zp_bytes'):assert foot[field]==foot2[field],(key,field)
  else:
   assert key[0]=='zeropage-default-static'and contract['exact'];size2,cy2,ram2,foot2=size,cy,ram,foot
  rows.append(dict(compiler=key[0],workload=key[1],cases=previous['cases'],prg_bytes=[size,size2],cycles=[cy,cy2],working_ram=[ram,ram2],hardware_peak=[hw,hw],footprints=[foot,foot2],contract=contract,timing_evidence='Before timings transfer through exact R206 images;4949 changed production after calls fresh,707 unchanged calls transfer through three exact images. Each changed invocation saves24 or32 cycles independent of count.'))
 matrices.append(dict(profile=matrix['profile'],rows=rows))
assert cases==5656 and slots==70 and len(bindings)==369
proofpaths=['proof/inventory-proof.json','proof/static-proof.json','proof/source-proof.json','proof/negative-proof.json','primitive/proof.json','impact/proof.json','vice/proof.json'];proofs={}
for name in proofpaths:
 path=w/name;r=json.loads(path.read_text());assert r['status']=='green'
 for file,sha in r['sha256'].items():assert digest(file)==sha,file;files.append(Path(file))
 files.append(path);proofs[name]=r
assert proofs['proof/static-proof.json']['pointer_slots']==70 and proofs['proof/static-proof.json']['profiles']==21
sp=proofs['proof/source-proof.json'];assert sp['source_pairs']==1462272 and len(sp['rows'])==21 and sum(r['observed']['raw_retained_instruction_checks']for r in sp['rows'])==650490112 and sum(r['observed']['ordered_actual_events']for r in sp['rows'])==1143717632
assert proofs['proof/negative-proof.json']['static_negative_cases']==17 and proofs['proof/negative-proof.json']['runtime_negative_cases']==4;assert proofs['primitive/proof.json']['fresh_backend_pairs']==196608 and proofs['primitive/proof.json']['negative_cases']==3;assert proofs['impact/proof.json']['paired_traces']==224 and proofs['impact/proof.json']['all_protocol_cases_checked']==4949;assert proofs['vice/proof.json']['source_cases']==20 and proofs['vice/proof.json']['steps']==8
assert '1415/1415 tests passed'in(w/'gates.log').read_text()and'Ran 14 tests'in(w/'gates.log').read_text()and'Ran 4 tests'in(w/'gates.log').read_text();assert'All 212 tests passed'in(w/'unit-probe-final.log').read_text();assert'74 fixtures'in(w/'sections-run.log').read_text()and not(w/'format.log').read_text();assert(w/'production/host.log').read_text().splitlines()[-1]=='host-emulated 230 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
control=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(control)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in control);base=Path('build/opt-after/round137/after-cwd/build/emu');sidecars=[]
for p in sorted(base.rglob('*')):
 if p.is_file()and('.zpmod'in p.name or p.suffix.lower()=='.d64'):
  current=Path('build/emu')/p.relative_to(base);assert p.read_bytes()==current.read_bytes();sidecars.append(str(p.relative_to(base)));files.extend([p,current])
assert len(sidecars)==818
sources=[]
for row in old['source_archive']:
 assert digest(row['source'])==row['sha256']and input_digest(row['source'])==row['input_sha256'];archive=out/('round207-source-'+row['name']+'.zp64');outputs[archive.name]=Path(row['source']).read_text();sources.append(dict(row,archived_source=str(archive)));files.append(Path(row['source']))
assert len(sources)==98
patch=''
for name,round_ in[('pipeline.zig',206),('private_local_stores.zig',204)]:
 current=Path('src/codegen/tass64')/name;baseline=w/(name[:-4]+'-before.zig');assert baseline.read_bytes()==(out/('round'+str(round_)+'-code-'+name)).read_bytes();patch+=''.join(difflib.unified_diff(baseline.read_text().splitlines(keepends=True),current.read_text().splitlines(keepends=True),fromfile='a/'+str(current),tofile='b/'+str(current)));outputs['round207-code-'+name]=current.read_text();files.extend([baseline,current])
for round_,name in[(204,'readonly_parameter_alias.zig'),(205,'commutative_operands.zig'),(205,'register_values.zig')]:
 source=Path('src/codegen/tass64')/name;archive=out/('round'+str(round_)+'-code-'+name);assert source.read_bytes()==archive.read_bytes();files.extend([source,archive])
for directory,prefix in[(w,''),(w/'proof','proof-'),(w/'primitive','primitive-')]:
 for pattern in('*.py','*.cpp','*.zig'):
  for p in sorted(directory.glob(pattern)):outputs['round207-'+prefix+p.name]=p.read_text();files.append(p)
for directory in('build/opt-after/round198/native','build/opt-after/round200/bisim','build/opt-after/round201/proof'):files.extend(Path(directory).glob('*.py'))
files.extend(p for p in Path('third_party/peddle').rglob('*')if p.is_file()and p.suffix in('.cpp','.h','.hpp'))
for rel in('gates.log','cli.log','format.log','sections-run.log','sections.log','section-check.sh','unit-probe-final.log','prototype-build.log','profile-probe.log','probe/profile-builds.json','probe/profile-measurements.json','probe/corpus-before.json','probe/corpus-after.json','probe/corpus-changes.json','production/host.log','production/profile-builds.json','production/profile-measurements.json','production/corpus-before.json','production/corpus-after.json','production/corpus-changes.json','production/measure.log','impact.log','vice.log','proof/run.log','proof/bind.log','proof/inventory-driver.log','proof/negative-driver.log','primitive/run.log'):files.append(w/rel)
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and original.keys()<=after.keys()and all(a['input_sha256']==after[s]['input_sha256']for s,a in original.items());overall=dict(common_exact_input_artifacts=321,size_delta=sum(after[s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycles_delta=sum(after[s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert overall==old['combined_rounds137_206']
report=dict(status='green',compiler_before_sha256=compiler[0],compiler_after_sha256=compiler[1],paired_corpus=345,changed=changes,corpus_byte_delta=0,corpus_cycle_delta=0,corpus_data_bytes_reclaimed=0,matrices=matrices,profiles_total=24,profiles_changed=21,profiles_unchanged=3,profile_pointer_slots_reclaimed=70,aggregate_separate_profile_prg_bytes_saved=560,aggregate_separate_profile_working_bytes_saved=140,fresh_profile_calls_after=4949,reused_profile_calls_before=5656,reused_unchanged_profile_calls_after=707,total_profile_protocol_cases_per_compiler=5656,fresh_source_pairs=1462272,raw_retained_instruction_checks=650490112,ordered_actual_events=1143717632,fresh_backend_pairs=196608,independent_opcode_page_replays=224,vice_source_cases=20,vice_steps=8,prototype_production_bindings=bindings,module_placement_prgs_equal=103,module_sidecars_equal=818,source_archive=sources,combined_rounds137_207=overall,proofs=proofs,corpus_contracts=contracts,method='Dedicated fixed-pointer-local mode, retaining existing complete image/reference/numeric/arena/interface guards; general/real/late parameter eligibility unchanged. Explicitly typed immutable source pointer with literal initialization, matching full qualifiers/child and complete private static two-byte allocation only. Exactly one adjacent STA/STX initialization packet becomes real A/X publications; all actual producers and pointee operations remain.21 profiles save24/32B PRG,6/8B ordinary working data,24/32cycles per invocation.70 slots and560B/140B are totals across separate images, not one app. Three default-static controls and345 corpus programs exact. Static and stack source conventions/pointee/ZP/arena/HW reservations unchanged. Independent raw AST+frame inventory, exact same-line edit/literal producer/static certificates,1462272 fresh paired native source cases,196608 fresh arbitrary-payload backend pairs,17 static+4 runtime adverse cases and3 backend negative controls.224 opcode/page traces and all4949 changed protocol deltas attribute every saved cycle to deleted initialization stores with no page delta.369 exact prototype/production PRG/ASM/label/map bindings; normal-interrupt VICE20sourcecases/8steps. Source domain D-clear/four rotating SPs; backend all A/status with invertible AX grid, not a Cartesian all-register/status/SP theorem. Existing conservative numeric/arena guards retained, not independently generalized indirect static range proof; pinned Peddle PLA callback coverage limit remains. Public/root CPU and complete pointer source types/values preserved; no integer retyping or register/hardware masks.98 source/refactor archives and original/prior histories retained.',sha256={str(p):digest(p)for p in files})
outputs.update({'round207-fixed-pointer-locals.json':json.dumps(report,indent=2)+'\n','round207-implementation.patch':patch,'round207-comparison.md':'# Round207 fixed pointer locals\n\n'+compare(before,after)})
for phase,rows in(('before',before),('after',after)):
 meta=dict(format='zeropage-optimization-v1',round=207,phase=phase,compiler_sha256=compiler[phase=='after'],timing_model=TIMING_MODEL);outputs['round207-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
if '--check'in sys.argv:
 for name,data in outputs.items():assert(out/name).read_text()==data,name
 print('R207 exact replay green',len(report['sha256']),'hashes',len(sources),'source archives',overall)
else:
 for name,data in outputs.items():(out/name).write_text(data)
 print('R207 frozen',len(report['sha256']),'hashes',len(sources),'source archives',overall)
