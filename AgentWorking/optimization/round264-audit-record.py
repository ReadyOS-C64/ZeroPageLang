"""Freeze implementation, baseline tiers, behavior and measured resource proof."""
import difflib
import json
from pathlib import Path
import re
import sys
sys.path.insert(0, 'scripts')
from run_call_calibration import sha
from optimization_report import TIMING_MODEL

w = Path('build/opt-after/round264')
out = Path('AgentWorking/optimization')
target = out / 'round264-literal-stack-guards.json'
prior_path = out / 'round263-word-funnel.json'
prior = json.loads(prior_path.read_text())
before, after = [sha(w / ('zp64c-' + phase)) for phase in ('before', 'after')]
assert before == prior['compiler_after_sha256']
assert sha('zig-out/bin/zp64c') in (before, after)
files = {Path(__file__), w/'install.py', w/'final-audit.py', prior_path}
proofs, docs = {}, {}
for name in ('compiler-build-evidence.json', 'host-runner-proof.json', 'benchmark-controls.json',
             'application-builds.json', 'controls.json', 'compile-time.json', 'targeted/measurements.json', 'paired-division-controls.json', 'vice/proof.json'):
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
assert 'All 1682 tests passed.' in (w/'unit-root.log').read_text()
assert 'All 15 tests passed.' in (w/'unit-emu-runner.log').read_text()
assert 'All 11 tests passed.' in (w/'unit-debug.log').read_text()
for name, count in [('test_optimization_report.py',14),('test_byte_call_protocol.py',4),('test_real_call_calibration.py',4)]:
    assert re.search(r'Ran '+str(count)+r' tests.*\n\nOK', (w/(name+'.log')).read_text())
assert 'section marker verification passed: 74 fixtures' in (w/'sections.log').read_text()
host = docs['host-runner-proof.json']
assert (host['host_metric_rows'],host['host_metric_rows_changed'],host['host_metric_rows_exact']) == (350,9,341)
assert docs['compile-time.json']['compiler_sha256'] == dict(before=before,after=after)
control = docs['controls.json']
assert control['compiler_sha256'] == after
assert (control['source_archives_exact'],control['module_prgs_exact'],control['module_sidecars_exact']) == (117,103,818)
assert control['corpus_changed'] == 9 and control['corpus_delta'] == dict(prg_bytes=0,host_cycles=-8170)
assert control['original_history'] == dict(common_exact_inputs=321,size_delta=-6662,cycle_delta=-126382)
assert control['additive_round_delta'] == dict(prg_bytes=0,host_cycles=-7990)
bench = docs['benchmark-controls.json']
assert len(bench['rows']) == 34 and bench['compiler_sha256'] == after and bench['current_native_measurements'] == 2
native = docs['targeted/measurements.json']
assert native['before_compiler_sha256'] == before and native['after_compiler_sha256'] == after
assert sum(r['metrics']['pairs']for r in native['rows'])==6361
assert sum(r['metrics']['isolated_packet_pairs']for r in native['rows'])==384
for row in native['rows']:
    m=row['metrics'];expected={'zeropage-xor-stack-xor':225,'zeropage-byte-stack-byte_nested':257,'divide-stack':5879}[row['name']]
    assert m['pairs']==m['oracles']==expected and m['isolated_packet_pairs']==128
    assert len(row['faults'])==2 and row['prg_bytes'][0]==row['prg_bytes'][1]
    assert m['hardware_peak'][0]==m['hardware_peak'][1]and m['arena_highwater'][0]==m['arena_highwater'][1]
assert sum(r['metrics']['packet_cuts_per_phase']for r in native['rows'])==69888
assert sum(r['metrics']['real_jsrs_per_phase']for r in native['rows'])==76956
vice=docs['vice/proof.json']
assert vice['source_cases']==54 and vice['steps']==12 and len(vice['rows'])==6
assert len(docs['paired-division-controls.json']['rows'])==2
corpus = [json.loads((w/'production'/('corpus-'+phase+'.json')).read_text()) for phase in ('before','after')]
assert len(corpus[0]) == len(corpus[1]) == 356
for rows in corpus:
    for source,row in rows.items():
        assert sha(row['artifact']) == row['prg_sha256']
        files.update(Path(row['artifact']+suffix) for suffix in ('','.asm','.labels','.zpmap.json'))
for row in prior['source_archive']:
    assert sha(row['source']) == sha(row['archived_source']) == row['sha256']
    files.update((Path(row['source']),Path(row['archived_source'])))
oldbuild = json.loads(Path('build/opt-after/round263/compiler-build-evidence.json').read_text())
sources = {p for p in Path('src').rglob('*') if p.is_file() and p.suffix in ('.zig','.asm')}
assert sources == {Path(p) for p in build['sha256']} and len(sources) == 262
paths = sorted(Path(p) for p,h in build['sha256'].items() if oldbuild['sha256'].get(p) != h)
assert set(map(str,paths))=={'src/codegen/tass64/literal_stack_guards.zig','src/codegen/tass64/pipeline.zig','src/root.zig','src/literal_stack_guard_tests.zig'}
outputs, patch = {}, ''
for p in paths:
    old = w/'pre-source'/p
    if str(p) in oldbuild['sha256']:
        assert sha(old) == oldbuild['sha256'][str(p)]
        oldtext, oldname = old.read_text(), 'a/'+str(p)
    else:
        assert not old.exists()
        oldtext, oldname = '', '/dev/null'
    outputs['round264-code-'+p.name] = p.read_text()
    patch += ''.join(difflib.unified_diff(oldtext.splitlines(keepends=True),p.read_text().splitlines(keepends=True),fromfile=oldname,tofile='b/'+str(p)))
outputs['round264-implementation.patch'] = patch
for name,p in [('design',Path('AgentWorking/LITERAL_STACK_GUARDS_R264.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:
    outputs['round264-'+name+'.md'] = p.read_text()
    files.add(p)
for p in sorted(w.glob('*.py')):
    outputs['round264-audit-'+p.name] = p.read_text()
for phase,rows in zip(('before','after'),corpus):
    meta = dict(format='zeropage-optimization-v1',round=264,phase=phase,compiler_sha256=before if phase=='before'else after,
                timing_model=TIMING_MODEL,execution_provenance='Saved accepted R263 baseline on identical356inputs' if phase=='before'else
                'Fresh full350host+6extra checked normal CLI. Nine changedimages/timings;0loadedbyte/-8170cycle delta(original-180/additive-7990).6361whole-source pairs/384isolatednativepacketpairs/6fault controls/54caseVICEbatch separate. Two changed profile protocols freshly measured482casespercompiler; other saved timings/resources transferbyidentity only.')
    outputs['round264-'+phase+'.jsonl'] = '\n'.join(json.dumps(r,sort_keys=True) for r in [meta,*[rows[s]for s in sorted(rows)]])+'\n'
for name,key in [('benchmark-controls','benchmark-controls.json'),('costs-and-controls','controls.json'),('targeted-guards','targeted/measurements.json')]:
    outputs['round264-'+name+'.json'] = json.dumps(docs[key],indent=2)+'\n'
for p in w.rglob('*'):
    if p.is_file() and p.name not in ('installation.json','record.log','audit.log','install.log','final-installed-audit.json') and 'installed-smoke' not in p.parts and '__pycache__' not in p.parts:
        files.add(p)
files.update(sources)
files.update(Path(p)for p in ('build.zig','docs/abi.md','docs/memory-model.md','scripts/verify_literal_stack_guards.py',
    'tests/perf/literal_stack_guard_peddle.cpp','examples/benchmarks/README.md','examples/benchmarks/arithmetic/divide_static.zp64',
    'examples/benchmarks/arithmetic/divide_stack.zp64','AgentWorking/LEARNINGS.md','AgentWorking/SESSION_NOTES.md',
    'AgentWorking/OPTIMIZATION_FINDINGS.md','AgentWorking/OPTIMIZATION_ROADMAP.md'))
check = '--check' in sys.argv
for name,value in outputs.items():
    p = out/name
    if check: assert p.read_text() == value,p
    else: p.write_text(value)
    files.add(p)
record = dict(format='zeropage-optimization-round-v1',round=264,status='verified',goal_status='active',
    compiler_before_sha256=before,compiler_after_sha256=after,compiler_mode='ReleaseSafe',runtime_safety_checks=True,
    prior_record=str(prior_path),source_deltas=list(map(str,paths)),proofs=proofs,original_history=control['original_history'],
    source_archive=prior['source_archive'],additive_inputs=35,root_unit_tests=1682,runner_unit_tests=15,targeted_debug_tests=11,
    substantive_new_tests=3,current_native_timing_pairs=6361,isolated_native_packet_pairs=384,current_vice_steps=12,current_vice_source_cases=54,
    prior_vice_steps_transferred=46,corpus_inputs=356,changed_images=9,improved_host_inputs=9,corpus_round_delta=control['corpus_delta'],
    original_round_delta=control['original_round_delta'],additive_round_delta=control['additive_round_delta'],
    current_benchmark_emissions=34,new_paired_benchmarks=0,fresh_unchanged_profile_timing_cases=0,fresh_changed_profile_cases_per_compiler=482,
    claims='Normal generic literal stack-capacity selection retains live CPU/flags and actual original frame/parameter types, entries/labels/trap/callPCs/fullphysicalenclosures. Original DclearABI; nativeSED/dynamic/overflowing/unprovedguards remain.6361whole-sourcepairs/oracles+384isolatedpacketpairs/6realX-Vfaultsreject; siximage54case12stepVICEgreen. StackXOR2.676924%,byte-nested3.085575%,pairedstackdivision0.383278%fewer case-setcycles; all loaded/working/arena/HW/ZP unchanged. Original321/prior356/additive35 histories/regressions/publicinterfaces retained;0B/-8170hostcycle rounddelta; all3fullapps unchanged, no appgain. Two changed original profiles freshly measured482casespercompiler; other timings/resources explicitly transferbyidentity. Next concrete loaded-size application proof plus broader stack/loop/safeapplicationcoverage. Goalactive/mainthread/noagents/gitmutation.',
    sha256={str(p):sha(p)for p in sorted(files)})
if check: assert json.loads(target.read_text()) == record
else: target.write_text(json.dumps(record,indent=2)+'\n')
print('R264 frozen audit green',len(record['sha256']),'hashes; history',control['original_history'],flush=True)
