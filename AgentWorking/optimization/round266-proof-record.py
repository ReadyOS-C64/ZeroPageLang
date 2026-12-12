"""Freeze accepted R266 evidence and immutable code/note snapshots."""
import json,hashlib,shutil
from pathlib import Path
w=Path('build/opt-after/round266');dest=Path('AgentWorking/optimization')
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
build=json.loads((w/'initial-build-proof.json').read_text());old=json.loads((dest/'round264-literal-stack-guards.json').read_text());native=json.loads((w/'native-proof.json').read_text());installed=json.loads((w/'installation.json').read_text());controls=json.loads((w/'controls.json').read_text())
assert all(sha(p)==h for p,h in build['production_sha256'].items());assert len(build['production_sha256'])==264
assert sha('zig-out/bin/zp64c')==sha(w/'zp64c-after')==installed['installed_sha256']==build['compiler_sha256'];assert sha(w/'zp64c-before')==old['compiler_after_sha256']
assert installed['exact_installed_cli_emissions']==41 and installed['fresh_vice_steps']==46;assert native['pairs']==1656358 and all(r['regressions']==0 for r in native['rows'])
for row in installed['rows']:
 for suffix in ('','.asm','.labels'):assert Path(row['reference']+suffix).read_bytes()==Path(row['installed_artifact']+suffix).read_bytes()
 maps=[json.loads(Path(row[k]+'.zpmap.json').read_text())for k in ('reference','installed_artifact')]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
assert 'All 1686 tests passed.'in(w/'unit-root.log').read_text()and 'All 15 tests passed.'in(w/'unit-emu-runner.log').read_text()and 'All 7 tests passed.'in(w/'unit-targeted.log').read_text();assert '74 fixtures'in(w/'sections.log').read_text()
assert json.loads((w/'host-runner-proof.json').read_text())['host_metric_rows_exact']==350
assert len(json.loads((w/'adverse/proof.json').read_text())['rows'])==3 and 'unattributed hardware byte'in(w/'adverse/hardware-provenance-metadata.log').read_text()
deltas=[p for p,h in build['production_sha256'].items()if old['sha256'].get(p)!=h];assert set(deltas)=={'src/root.zig','src/codegen/tass64/pipeline.zig','src/codegen/tass64/loop_argument_hoisting.zig','src/codegen/tass64/loop_formal_bytes.zig','src/codegen/tass64/loop_scratch_sinking.zig','src/loop_argument_hoisting_tests.zig'}
snapshots=[]
for p in deltas:
 out=dest/('round266-code-'+Path(p).name);shutil.copy2(p,out);snapshots.append(out)
for name in ['LOOP_ARGUMENT_HOISTING_R266.md','NEXT_FEATURE_PLAN.md','LEARNINGS.md','OPTIMIZATION_FINDINGS.md','OPTIMIZATION_ROADMAP.md','SESSION_NOTES.md']:
 out=dest/('round266-notes-'+name);shutil.copy2(Path('AgentWorking')/name,out);snapshots.append(out)
for name in ['native.cpp','bind.py','make-native.py','native-matrix.py','adverse.py','provenance-fault.py','profile.cpp','profile.py','analyze.py','build-and-targeted.py','applications.py','full-checks.py','host-runner.py','corpus.py','controls.py','benchmark-controls.py','sections.py','unit-extra.py','compile-time.py','vice.py','install.py','record.py']:
 out=dest/('round266-proof-'+name);shutil.copy2(w/name,out);snapshots.append(out)
files=[p for p in w.rglob('*')if p.is_file()and p.name!='final-installed-audit.json']+snapshots+[Path('zig-out/bin/zp64c'),dest/'round264-literal-stack-guards.json',dest/'round265-relocation-size-prototype.json',Path('third_party/peddle/zeropage_peddle.cpp'),*sorted(Path('third_party/peddle/Peddle').glob('*')),Path('../zeropage-tooling/bin/zig'),Path('../zeropage-tooling/bin/64tass')]
# Bind the actual prior complete protocols and every immutable comparison
# image, not just new target output. Historic records retain their own domains.
for kind in ('before','after'):
 for r in json.loads((w/'production'/f'corpus-{kind}.json').read_text()).values():
  files += [Path(r['source']),*[Path(r['artifact']+suffix)for suffix in('','.asm','.labels','.zpmap.json')]]
bench=json.loads((w/'benchmark-controls.json').read_text())
for r in bench['rows']+bench['additional']:
 files += [Path(r['source']),*[Path(r['reference']+suffix)for suffix in('','.asm','.labels','.zpmap.json')]]
for r in old['source_archive']:files+=[Path(r['source']),Path(r['archived_source'])]
for r in json.loads((w/'vice/proof.json').read_text())['rows']:files+=[Path(r['manifest'])]
for p in deltas:files.append(Path(p))
hashes={str(p):sha(p)for p in files if p.is_file()};footprints=[]
for name,working in [('original',262),('idiomatic',250)]:
 phases=[json.loads((w/'applications'/f'tictactoe_{name}-{phase}.prg.zpmap.json').read_text())for phase in ['before','after']]
 for m in phases:assert sum(s['size']or 0 for s in m['sections']if s['kind']in('static_frame','scratch','data','bss','return_slot'))==working
 assert phases[0]['memory_regions']==phases[1]['memory_regions']and phases[0]['memory_placements']==phases[1]['memory_placements']
 footprints.append(dict(name=name,prg_bytes=phases[1]['prg']['bytes'],working_bytes=working,prg_byte_delta=0,working_byte_delta=0,arena_and_zp_delta=0))
record=dict(format=1,round=266,status='installed and verified',goal_status='active',compiler_before_sha256=old['compiler_after_sha256'],compiler_after_sha256=build['compiler_sha256'],compiler_mode='ReleaseSafe',runtime_safety_checks=True,prior_accepted_record='AgentWorking/optimization/round264-literal-stack-guards.json',prior_prototype_record='AgentWorking/optimization/round265-relocation-size-prototype.json',source_deltas=deltas,source_archive=old['source_archive'],production_sha256=build['production_sha256'],proofs=dict(native='build/opt-after/round266/native-proof.json',binding='build/opt-after/round266/binding-proof.json',controls='build/opt-after/round266/controls.json',host='build/opt-after/round266/host-runner-proof.json',vice='build/opt-after/round266/vice/proof.json',adverse='build/opt-after/round266/adverse/proof.json',installation='build/opt-after/round266/installation.json'),native_rows=native['rows'],current_native_pairs=1656358,root_unit_tests=1686,runner_unit_tests=15,targeted_debug_entries=7,substantive_new_tests=4,current_vice_steps=46,actual_native_faults=3,separate_provenance_metadata_controls=1,exact_installed_cli_emissions=41,footprints=footprints,original_history=controls['original_history'],corpus_inputs=356,changed_images=2,corpus_round_delta=dict(bytes=0,host_cycles=0),original_round_delta=controls['original_round_delta'],additive_round_delta=controls['additive_round_delta'],current_benchmark_emissions=34,additional_guard_division_controls=4,profile_cases_transferred_by_identity=7070,paired_cases_transferred_by_identity=2048,host_compile_cost=json.loads((w/'compile-time.json').read_text()),claims=dict(loaded_byte_savings=0,working_byte_savings=0,full_spreadsheet_image_exact=True,full_spreadsheet_timing_improvement=False,r265_compaction_installed=False,source_abi_decimal='D clear; original supplemental D1 domains retained',compiler_flags_added=False,source_parameter_or_interface_narrowing=False,competitor_rerun=False,main_thread_only=True,git_mutation=False),sha256=hashes)
path=dest/'round266-loop-argument-hoisting.json'
if '--check'in __import__('sys').argv:
 expected=json.loads(path.read_text());assert expected==record,'record differs';print('Frozen R266 record and all evidence hashes exact',len(hashes),flush=True)
else:path.write_text(json.dumps(record,indent=2)+'\n');print('Frozen accepted R266',len(hashes),'hashes',flush=True)
