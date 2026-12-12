"""Measure full-width word arithmetic under multiple real static/stack contexts.

The source pairs differ only in their helper ABI and private stack arena.
Existing benchmark inputs/history are independent of these additive profiles.
"""
import argparse
import json
import os
from pathlib import Path
import re
import shutil

from call_calibration_measure import make_machine, run_workload
from call_calibration_protocol import Case, COUNTS, SEEDS, word
from run_call_calibration import ROOT, command_tool, run, sha
from run_real_call_calibration import compare_rows, freeze_inputs, verify_native_calls

WORKLOADS = ('word_sum', 'word_expression')
PARAMS = {name: (('state', 2), ('input', 2))
          for name in ('workload_mix', 'workload_adjust')}


def validate_pair(static, stack):
    for convention, text in (('static', static), ('stack', stack)):
        for helper in PARAMS:
            pattern = rf'fn {helper}\(state: u16, input: u16\) callconv\(\.{convention}\) u16\s*\{{'
            if len(re.findall(pattern, text)) != 1:
                raise AssertionError((helper, convention, 'full-width explicit helper ABI required'))
    normalized = stack.replace('    region frames: c64 at 0xc800 size 256;\n', '')
    normalized = normalized.replace('    stack in frames;\n', '')
    normalized = normalized.replace('callconv(.stack)', 'callconv(.static)')
    if static != normalized:
        raise AssertionError('source pair differs beyond its ABI/arena')


def oracle(workload, seed, count, sample=0):
    if workload == 'word_sum':
        # Closed recurrence, independent of the three source mix calls.
        return ((seed << count) + sum((4 * i + 514) << (count - i - 1)
                                      for i in range(count))) & 65535
    if workload != 'word_expression':
        raise ValueError(workload)
    # Independent closed recurrence after composing the three expression calls.
    return (seed * 3 ** count + sum((9 * i - 514) * 3 ** (count - i - 1)
                                   for i in range(count))) & 65535


def cases(workload):
    for seed in SEEDS:
        for count in COUNTS:
            yield Case(f'seed_{seed}_count_{count}', word(seed) + bytes((count,)),
                       word(oracle(workload, seed, count)), count=count)


def expected_calls(workload, seed, sample, count):
    def mix(x, y):
        return ((x + y) if workload == 'word_sum' else
                (x + y) + (y - 257)) & 65535
    if workload not in WORKLOADS:
        raise ValueError(workload)
    events = []
    state = seed
    for i in range(count):
        first = mix(state, i)
        operand = i + 257
        left = mix(first, operand)
        right = mix(left, first)
        result = (right + operand) & 65535
        events += [('workload_mix', (state, i), first),
                   ('workload_adjust', (first, operand), result),
                   ('workload_mix', (first, operand), left),
                   ('workload_mix', (left, first), right)]
        state = result
    if state != oracle(workload, seed, count):
        raise AssertionError('call oracle disagrees with independent result oracle')
    return events


def main():
    if not __debug__:
        raise SystemExit('Verification requires assertions; do not use Python -O.')
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--output', type=Path, required=True)
    ap.add_argument('--compiler', type=Path, default=Path(os.environ.get('ZEROPAGE_TEST_COMPILER', ROOT / 'zig-out/bin/zp64c')))
    ap.add_argument('--library', type=Path, required=True)
    ap.add_argument('--reference', type=Path)
    args = ap.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    source_paths = [ROOT / f'examples/benchmarks/calls/{w}_{v}.zp64'
                    for w in WORKLOADS for v in ('static', 'stack')]
    for w in WORKLOADS:
        validate_pair(*[(ROOT / f'examples/benchmarks/calls/{w}_{v}.zp64').read_text()
                        for v in ('static', 'stack')])
    proof_paths = [ROOT / 'scripts' / name for name in (
        'run_word_context_calibration.py', 'run_real_call_calibration.py',
        'run_call_calibration.py', 'call_calibration_measure.py',
        'call_calibration_protocol.py', 'verify_pointer_reuse.py',
        'verify_runtime_loop_pages.py')]
    proof_paths += [ROOT / 'tests/perf/call_calibration_peddle.cpp',
                    ROOT / 'third_party/peddle/zeropage_peddle.cpp']
    freeze_inputs(output, dict(compiler_sha256=sha(args.compiler),
                              library_sha256=sha(args.library),
                              source_sha256={str(p.relative_to(ROOT)): sha(p) for p in source_paths},
                              proof_sha256={str(p.relative_to(ROOT)): sha(p) for p in proof_paths}))
    compiler = output / 'zp64c-frozen'
    shutil.copy2(args.compiler.resolve(), compiler)
    env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
    lib, machine = make_machine(args.library.resolve())
    rows = []
    try:
        for workload in WORKLOADS:
            for variant in ('static', 'stack'):
                source = ROOT / f'examples/benchmarks/calls/{workload}_{variant}.zp64'
                folder = output / f'{workload}-{variant}'
                folder.mkdir(exist_ok=True)
                artifact = folder / 'workload.prg'
                run([compiler, 'compile', source, '-o', artifact], ROOT, folder / 'compile.log', env)
                row = dict(compiler='zeropage-word-context-' + variant, workload=workload,
                           source=str(source), source_sha256=sha(source), artifact=str(artifact),
                           software_stack=dict(base=0xc800, capacity=256, zp_sp=0xf7, zp_fp=0xf9) if variant == 'stack' else None,
                           files={'workload.prg': sha(artifact)})
                row['measurement'] = run_workload(lib, machine, row, case_source=cases,
                                                 required_inputs=lambda w, case: (0, 1, 2))
                row['native_calls'] = verify_native_calls(lib, row, variant, helper_params=PARAMS,
                                                         oracle_fn=oracle, expected_calls_fn=expected_calls)
                if variant == 'stack':
                    frames = {entry['frame']['fp'] for record in row['native_calls']
                              for entry in record['entries'] if entry['helper'] == 'workload_mix'}
                    if len(frames) < 2:
                        raise AssertionError('benchmark must exercise multiple actual leaf frame contexts')
                    row['actual_mix_frame_addresses'] = sorted(frames)
                rows.append(row)
                m = row['measurement']
                print(workload, variant, m['cases'], m['footprint']['prg_bytes'], m['metrics']['cycles'], flush=True)
    finally:
        lib.calibration_destroy(machine)
    result = dict(status='green', rows=rows)
    if args.reference:
        result['comparison'] = compare_rows(json.loads(args.reference.read_text())['rows'], rows)
    (output / 'measurements.json').write_text(json.dumps(result, indent=2) + '\n')


if __name__ == '__main__':
    main()
