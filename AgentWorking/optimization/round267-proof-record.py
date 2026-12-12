"""Freeze the installed R267 compiler, independent proof and original histories."""
import hashlib,json,shutil,sys
from pathlib import Path
w=Path('build/opt-after/round267');dest=Path('AgentWorking/optimization');sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
build=json.load(open(w/'initial-build-proof.json'));old=json.load(open(dest/'round266-loop-argument-hoisting.json'));native=json.load(open(w/'native-proof.json'));installed=json.load(open(w/'installation.json'));controls=json.load(open(w/'controls.json'));bench=json.load(open(w/'benchmark-controls.json'))
assert len(build['production_sha256'])==265 and all(sha(p)==h for p,h in build['production_sha256'].items())
assert sha('zig-out/bin/zp64c')==sha(w/'zp64c-after')==sha(w/'zp64c-candidate')==installed['installed_sha256']==build['compiler_sha256']==bench['compiler_sha256'];assert sha(w/'zp64c-before')==old['compiler_after_sha256']
assert installed['exact_installed_cli_emissions']==41 and installed['fresh_vice_steps']==8
for row in installed['rows']:
 for suffix in('','.asm','.labels'):assert Path(row['reference']+suffix).read_bytes()==Path(row['installed_artifact']+suffix).read_bytes()
 maps=[json.load(open(row[k]+'.zpmap.json'))for k in ['reference','installed_artifact']]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
assert sum(r['metrics']['pairs']for r in native['rows'])==80346 and all(r['metrics']['regressions']==0 for r in native['rows'])
assert 'All 1690 tests passed.'in(w/'unit-root.log').read_text()and 'All 15 tests passed.'in(w/'unit-emu-runner.log').read_text()and 'All 7 tests passed.'in(w/'unit-targeted.log').read_text()and 'All 4 tests passed.'in(w/'unit-bridge-final.log').read_text();assert '74 fixtures'in(w/'sections.log').read_text()
assert len(json.load(open(w/'adverse/proof.json'))['rows'])==6 and 'unattributed hardware byte'in(w/'adverse/hardware-provenance-metadata.log').read_text();assert json.load(open(w/'vice/proof.json'))['steps']==8
assert controls['corpus_round_delta']==dict(prg_bytes=-24,host_cycles=-72)and controls['original_history']==dict(common_exact_inputs=321,size_delta=-6682,cycle_delta=-126442)
deltas=[p for p,h in build['production_sha256'].items()if old['production_sha256'].get(p)!=h];assert set(deltas)=={'src/root.zig','src/codegen/tass64/pipeline.zig','src/codegen/tass64/saved_frame_links.zig','src/codegen/tass64/backend_tests.zig','src/static_bridge_link_tests.zig'}
snapshots=[]
for p in deltas:
 out=dest/('round267-code-'+Path(p).name);shutil.copy2(p,out);snapshots.append(out)
for p in [Path('AgentWorking')/n for n in ['STATIC_BRIDGE_LINKS_R267.md','NEXT_FEATURE_PLAN.md','LEARNINGS.md','OPTIMIZATION_FINDINGS.md','OPTIMIZATION_ROADMAP.md','SESSION_NOTES.md']]+[Path('docs/abi.md')]:
 out=dest/('round267-notes-'+p.name);shutil.copy2(p,out);snapshots.append(out)
for name in ['native.cpp','native-main.cpp','make-native.py','native-run.py','bind.py','inventory.py','profile.cpp','profile.py','adverse.py','provenance-fault.py','build-and-targeted.py','final-rebind.py','host-runner.py','corpus.py','controls.py','benchmark-controls.py','division-resources.py','sections.py','unit-extra.py','compile-time.py','vice.py','install.py','next-census.py','record.py']:
 out=dest/('round267-proof-'+name);shutil.copy2(w/name,out);snapshots.append(out)
out=dest/'round267-proof-inventory.zig';shutil.copy2(w/'source-proof/inventory.zig',out);snapshots.append(out)
files=[p for p in w.rglob('*')if p.is_file()and p.name!='final-installed-audit.json']+snapshots+[Path('zig-out/bin/zp64c'),dest/'round266-loop-argument-hoisting.json',dest/'round265-relocation-size-prototype.json',Path('build/opt-after/round265/native.cpp'),Path('build/opt-after/round222/source-proof/inventory.zig'),Path('third_party/peddle/zeropage_peddle.cpp'),*sorted(Path('third_party/peddle/Peddle').glob('*')),Path('../zeropage-tooling/bin/zig'),Path('../zeropage-tooling/bin/64tass')]
for kind in ['before','after']:
 for r in json.load(open(w/'production'/f'corpus-{kind}.json')).values():files += [Path(r['source']),*[Path(r['artifact']+suffix)for suffix in('','.asm','.labels','.zpmap.json')]]
for r in bench['rows']+bench['additional']:files += [Path(r['source']),*[Path(r['reference']+suffix)for suffix in('','.asm','.labels','.zpmap.json')]]
for r in old['source_archive']:files += [Path(r['source']),Path(r['archived_source'])]
for r in json.load(open(w/'vice/proof.json'))['rows']:files.append(Path(r['manifest']))
files += [Path(p)for p in deltas];hashes={str(p):sha(p)for p in files if p.is_file()}
xor=next(r for r in bench['rows']if r['changed']);resources=json.load(open(w/'division-resources.json'));footprints=[]
for name,a,b,allocated in [('xor',xor['previous_measurement'],xor['measurement'],9),('divide',resources['rows'][0]['measurement'],resources['rows'][1]['measurement'],8)]:
 assert a['footprint']['prg_bytes']-b['footprint']['prg_bytes']==4 and a['footprint']['linker']['resident_working_bytes']==b['footprint']['linker']['resident_working_bytes']
 assert a['footprint']['software_stack']==b['footprint']['software_stack']and a['footprint']['total_distinct_zp_bytes']==b['footprint']['total_distinct_zp_bytes']==6
 assert a['metrics']['peak_hardware_stack_additional_bytes']==b['metrics']['peak_hardware_stack_additional_bytes']
 footprints.append(dict(name=name,before=a['footprint'],after=b['footprint'],allocated_stack_high_water=[allocated,allocated],normal_hardware_peak=[a['metrics']['peak_hardware_stack_additional_bytes'],b['metrics']['peak_hardware_stack_additional_bytes']],resource_cases_per_phase=a['cases']))
record=dict(format=1,round=267,status='installed and verified',goal_status='active',compiler_before_sha256=old['compiler_after_sha256'],compiler_after_sha256=build['compiler_sha256'],compiler_mode='ReleaseSafe',runtime_safety_checks=True,prior_accepted_record='AgentWorking/optimization/round266-loop-argument-hoisting.json',unaccepted_size_prototype='AgentWorking/optimization/round265-relocation-size-prototype.json',source_deltas=deltas,source_archive=old['source_archive'],production_sha256=build['production_sha256'],proofs=dict(native='build/opt-after/round267/native-proof.json',binding='build/opt-after/round267/binding-proof.json',controls='build/opt-after/round267/controls.json',host='build/opt-after/round267/host-runner-proof.json',vice='build/opt-after/round267/vice/proof.json',adverse='build/opt-after/round267/adverse/proof.json',final_rebind='build/opt-after/round267/final-emission-rebind.json',installation='build/opt-after/round267/installation.json'),native_rows=native['rows'],current_native_pairs=80346,original_xor_protocol_cases=225,original_division_protocol_cases=5879,additive_xor_source_cases=74240,quick_source_cases=2,canonical_division_resource_cases_per_phase=5687,root_unit_tests=1690,runner_unit_tests=15,targeted_debug_entries=7,substantive_new_tests=4,original_backend_debug_entries=4,current_vice_cases=36,current_vice_steps=8,prior_full_app_vice_steps_transferred_by_identity=46,actual_native_faults=6,separate_provenance_metadata_controls=1,exact_installed_cli_emissions=41,footprints=footprints,original_history=controls['original_history'],corpus_inputs=356,changed_images=2,corpus_round_delta=controls['corpus_round_delta'],original_round_delta=controls['original_round_delta'],additive_round_delta=controls['additive_round_delta'],current_benchmark_emissions=34,unchanged_benchmark_emissions=33,additional_guard_division_controls=4,fresh_profile_cases=225,profile_cases_transferred_by_identity=6845,prior_paired_case_executions_transferred_by_identity=2048,host_compile_cost=json.load(open(w/'compile-time.json')),next_measured_opportunity=json.load(open(w/'next-opportunity.json')),claims=dict(unread_link_writes_only=True,original_frames_reservations_and_entry_FP_SP_retained=True,no_parameter_narrowing=True,allocated_memory_savings=0,corpus_loaded_byte_savings=24,benchmark_loaded_byte_savings_each=4,full_app_images_exact_R266=True,new_full_app_gain=False,r265_compaction_installed=False,source_abi_decimal='D clear; no widened arithmetic/addressing ABI',compiler_flags_added=False,competitor_rerun=False,main_thread_only=True,git_mutation=False),sha256=hashes)
path=dest/'round267-static-bridge-links.json'
if '--check'in sys.argv:assert json.load(open(path))==record;print('Frozen R267 record and all evidence exact',len(hashes),flush=True)
else:path.write_text(json.dumps(record,indent=2)+'\n');print('Frozen installed R267',len(hashes),'hashes',flush=True)
