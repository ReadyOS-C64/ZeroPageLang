"""Freeze implementation, baseline tiers, behavior and measured resource proof."""
import difflib
import json
from pathlib import Path
import re
import sys
sys.path.insert(0, 'scripts')
from run_call_calibration import sha
from optimization_report import TIMING_MODEL

w = Path('build/opt-after/round263')
out = Path('AgentWorking/optimization')
target = out / 'round263-word-funnel.json'
prior_path = out / 'round262-native-layout-proofs.json'
prior = json.loads(prior_path.read_text())
before, after = [sha(w / ('zp64c-' + phase)) for phase in ('before', 'after')]
assert before == prior['compiler_after_sha256']
assert sha('zig-out/bin/zp64c') in (before, after)
files = {Path(__file__), w/'install.py', w/'final-audit.py', prior_path}
proofs, docs = {}, {}
for name in ('compiler-build-evidence.json', 'host-runner-proof.json', 'benchmark-controls.json',
             'application-builds.json', 'controls.json', 'compile-time.json', 'divide/measurements.json', 'vice/proof.json'):
    p = w/name
    d = json.loads(p.read_text())
    assert d['status'] == 'green', name
    for path, value in d.get('sha256', {}).items():
        assert sha(path) == value, (name, path)
        files.add(Path(path))
    files.add(p)
    docs[name] = d
    proofs[name] = dict(path=str(p), sha256=sha(p))
build = docs['compiler-build-evidence.json']
assert build['binary_sha256'] == after and build['host_build_mode'] == 'ReleaseSafe' and build['runtime_safety_checks']
assert 'All 1679 tests passed.' in (w/'unit-root.log').read_text()
assert 'All 15 tests passed.' in (w/'unit-emu-runner.log').read_text()
assert 'All 9 tests passed.' in (w/'unit-funnel-debug.log').read_text()
for name, count in [('test_optimization_report.py',14),('test_byte_call_protocol.py',4),('test_real_call_calibration.py',4)]:
    assert re.search(r'Ran '+str(count)+r' tests.*\n\nOK', (w/(name+'.log')).read_text())
assert 'section marker verification passed: 74 fixtures' in (w/'sections.log').read_text()
host = docs['host-runner-proof.json']
assert (host['host_metric_rows'],host['host_metric_rows_changed'],host['host_metric_rows_exact']) == (350,6,344)
assert docs['compile-time.json']['compiler_sha256'] == dict(before=before,after=after)
control = docs['controls.json']
assert control['compiler_sha256'] == after
assert (control['source_archives_exact'],control['module_prgs_exact'],control['module_sidecars_exact']) == (117,103,818)
assert control['corpus_changed'] == 7 and control['corpus_delta'] == dict(prg_bytes=0,host_cycles=-1441)
assert control['original_history'] == dict(common_exact_inputs=321,size_delta=-6662,cycle_delta=-126202)
assert control['additive_round_delta'] == dict(prg_bytes=0,host_cycles=0)
bench = docs['benchmark-controls.json']
assert len(bench['rows']) == 34 and bench['compiler_sha256'] == after and bench['current_native_measurements'] == 0
native = docs['divide/measurements.json']
assert native['before_compiler_sha256'] == before and native['after_compiler_sha256'] == after
for row in native['rows']:
    m = row['metrics']
    assert m['pairs'] == m['oracles'] == 5879
    assert m['benchmark_cycles'][0]-m['benchmark_cycles'][1] == 480*m['pairs']
    assert m['packet_cuts_per_phase'] == 376256 and m['real_jsrs_per_phase'] == 29395 and m['own_return_bytes_per_phase'] == 58790
    assert row['packet']['extent'] == 50 and row['packet']['variant'] == 18
    assert len(row['rejected_actual_opcode_faults']) == 2 and m['hardware_peak'] == [8,8]
    assert m['arena_highwater'] == ([8,8] if row['mode']=='stack' else [0,0])
vice = docs['vice/proof.json']
assert vice['source_cases'] == 36 and vice['steps'] == 8 and len(vice['rows']) == 4
corpus = [json.loads((w/'production'/('corpus-'+phase+'.json')).read_text()) for phase in ('before','after')]
assert len(corpus[0]) == len(corpus[1]) == 356
for rows in corpus:
    for source,row in rows.items():
        assert sha(row['artifact']) == row['prg_sha256']
        files.update(Path(row['artifact']+suffix) for suffix in ('','.asm','.labels','.zpmap.json'))
for row in prior['source_archive']:
    assert sha(row['source']) == sha(row['archived_source']) == row['sha256']
    files.update((Path(row['source']),Path(row['archived_source'])))
oldbuild = json.loads(Path('build/opt-after/round262/compiler-build-evidence.json').read_text())
sources = {p for p in Path('src').rglob('*') if p.is_file() and p.suffix in ('.zig','.asm')}
assert sources == {Path(p) for p in build['sha256']} and len(sources) == 260
paths = sorted(Path(p) for p,h in build['sha256'].items() if oldbuild['sha256'].get(p) != h)
assert set(map(str,paths)) == {'src/codegen/tass64/cfg_dead_values.zig','src/codegen/tass64/regional_control.zig',
    'src/codegen/tass64/pipeline.zig','src/codegen/tass64/word_funnel.zig','src/root.zig','src/word_funnel_tests.zig'}
outputs, patch = {}, ''
for p in paths:
    old = w/'pre-source'/p
    if str(p) in oldbuild['sha256']:
        assert sha(old) == oldbuild['sha256'][str(p)]
        oldtext, oldname = old.read_text(), 'a/'+str(p)
    else:
        assert not old.exists()
        oldtext, oldname = '', '/dev/null'
    outputs['round263-code-'+p.name] = p.read_text()
    patch += ''.join(difflib.unified_diff(oldtext.splitlines(keepends=True),p.read_text().splitlines(keepends=True),fromfile=oldname,tofile='b/'+str(p)))
outputs['round263-implementation.patch'] = patch
for name,p in [('design',Path('AgentWorking/WORD_FUNNEL_R263.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:
    outputs['round263-'+name+'.md'] = p.read_text()
    files.add(p)
for p in sorted(w.glob('*.py')):
    outputs['round263-audit-'+p.name] = p.read_text()
for phase,rows in zip(('before','after'),corpus):
    meta = dict(format='zeropage-optimization-v1',round=263,phase=phase,compiler_sha256=before if phase=='before'else after,
                timing_model=TIMING_MODEL,execution_provenance='Saved accepted R262 baseline on identical356inputs' if phase=='before'else
                'Fresh full350host+6extra checked normal CLI. Seven images/six timing rows change,0loadedbyte delta/-1441hostcycles. New11758native pairs/fourfault controls/fourimage36caseVICEbatch recorded separately. Unchanged profiles/fullapps transfer accepted resources byidentity only.')
    outputs['round263-'+phase+'.jsonl'] = '\n'.join(json.dumps(r,sort_keys=True) for r in [meta,*[rows[s]for s in sorted(rows)]])+'\n'
for name,key in [('benchmark-controls','benchmark-controls.json'),('costs-and-controls','controls.json'),('paired-division','divide/measurements.json')]:
    outputs['round263-'+name+'.json'] = json.dumps(docs[key],indent=2)+'\n'
for p in w.rglob('*'):
    if p.is_file() and p.name not in ('installation.json','record.log','audit.log','install.log','final-installed-audit.json') and 'installed-smoke' not in p.parts and '__pycache__' not in p.parts:
        files.add(p)
files.update(sources)
files.update(Path(p)for p in ('build.zig','docs/abi.md','docs/memory-model.md','scripts/verify_word_funnel.py',
    'tests/perf/word_funnel_peddle.cpp','examples/benchmarks/README.md','examples/benchmarks/arithmetic/divide_static.zp64',
    'examples/benchmarks/arithmetic/divide_stack.zp64','AgentWorking/LEARNINGS.md','AgentWorking/SESSION_NOTES.md',
    'AgentWorking/OPTIMIZATION_FINDINGS.md','AgentWorking/OPTIMIZATION_ROADMAP.md'))
check = '--check' in sys.argv
for name,value in outputs.items():
    p = out/name
    if check: assert p.read_text() == value,p
    else: p.write_text(value)
    files.add(p)
record = dict(format='zeropage-optimization-round-v1',round=263,status='verified',goal_status='active',
    compiler_before_sha256=before,compiler_after_sha256=after,compiler_mode='ReleaseSafe',runtime_safety_checks=True,
    prior_record=str(prior_path),source_deltas=list(map(str,paths)),proofs=proofs,original_history=control['original_history'],
    source_archive=prior['source_archive'],additive_inputs=35,root_unit_tests=1679,runner_unit_tests=15,targeted_debug_tests=9,
    substantive_new_tests=6,current_native_timing_pairs=11758,current_vice_steps=8,current_vice_source_cases=36,
    prior_vice_steps_transferred=46,corpus_inputs=356,changed_images=7,improved_host_inputs=6,corpus_round_delta=control['corpus_delta'],
    original_round_delta=control['original_round_delta'],additive_round_delta=control['additive_round_delta'],
    current_benchmark_emissions=34,new_paired_benchmarks=2,fresh_unchanged_profile_timing_cases=0,
    claims='Normal generic source/native word-funnel selection, including Y-normalized forms, fixed extents/fullCPU/scratch/hardware state. New paired static/stack-parameter examples share original unchanged static division engine;6.322834/6.165380percent fewer case-set benchmark cycles,480saved per two-callcase. Loaded504/568B,working29/23B,arena0/256/high0/8/HW8/ZP2/6unchanged. Not all-stack expression support or overall Spreadsheet gain. Four real lost-seed/carry-only faults reject. Exact scalar allocation-result note schemas separately enable existing pure optimizers. All prior histories/ABI/module/fullapp controls retained, transfers explicitly byimageidentity. Next stack bridge/recurrence/application coverage. Goalactive/mainthread/no gitmutation.',
    sha256={str(p):sha(p)for p in sorted(files)})
if check: assert json.loads(target.read_text()) == record
else: target.write_text(json.dumps(record,indent=2)+'\n')
print('R263 frozen audit green',len(record['sha256']),'hashes; history',control['original_history'],flush=True)
