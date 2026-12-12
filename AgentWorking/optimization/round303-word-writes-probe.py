"""Price private word writes across calls using R303 CLI output."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))
from run_call_calibration import command_tool, sha
from verify_static_calls import labels, source
from run_word_context_calibration import (make_machine, run_workload, cases, verify_native_calls,
                                          PARAMS, oracle, expected_calls)


def trial(args, name, abi, lib, machine):
    out = args.output.resolve() / (name + '-' + abi)
    out.mkdir(parents=True, exist_ok=True)
    tass = command_tool('ZEROPAGE_64TASS', '64tass', '64tass')
    old = out/'before.prg'
    subprocess.run([args.compiler.resolve(), 'compile', source(name, abi), '-o', old], check=True,
                   env=dict(os.environ, ZEROPAGE_64TASS=str(tass)), capture_output=True)
    asm = Path(str(old)+'.asm').read_text()
    syms = labels(Path(str(old)+'.labels'))
    data = json.loads(Path(str(old)+'.zpmap.json').read_text())

    def measure(path):
        row = dict(compiler='zeropage-word-context-' + abi, workload=name, artifact=str(path),
                   software_stack=dict(base=0xc800, capacity=256, zp_sp=0xf7, zp_fp=0xf9) if abi == 'stack' else None,
                   files={'workload.prg': sha(path)})
        verify_native_calls(lib, row, abi, helper_params=PARAMS, oracle_fn=oracle,
                            expected_calls_fn=expected_calls)
        return run_workload(lib, machine, row, case_source=cases, required_inputs=lambda w, c: (0, 1, 2))

    baseline = measure(old)
    # Preserve the final state, both native calls and every physical
    # argument. Only price writes to the caller's private locals.
    state = '    sta workload_run_state\n    stx workload_run_state+1\n'
    first = asm.index('    jsr workload_mix\n')
    assert asm.count(state) == 3 and asm.startswith(state, first + len('    jsr workload_mix\n'))
    left_store = '    sta $c804\n    stx $c805\n'
    right_store = '    sta $c806\n    stx $c807\n'
    variants = ['caller']
    if abi == 'stack':
        assert asm.count(left_store) == asm.count(right_store) == 1
        variants += ['locals', 'both']
    results = []
    for variant in variants:
        text = asm
        if variant != 'locals':
            text = asm[:first] + asm[first:].replace(state, '', 1)
        if variant != 'caller':
            text = text.replace(left_store, '').replace(right_store, '')
        new = out/(variant+'.prg')
        path = Path(str(new)+'.asm')
        path.write_text(text)
        subprocess.run([tass, '--m65xx', '--cbm-prg', '-q', '--vice-labels',
                        '-l', str(new)+'.labels', '-o', new, path], check=True)
        moved = labels(Path(str(new)+'.labels'))
        frames = []
        for item in data['sections']:
            if item['kind'] not in ('static_frame', 'scratch') or not item['size']:
                continue
            delta = syms[item['labels'][0]] - moved[item['labels'][0]]
            assert all(moved[k] == syms[k]-delta for k in item['labels'])
            frames.append(dict(item, start=item['start']-delta, end=item['end']-delta))
        Path(str(new)+'.zpmap.json').write_text(json.dumps(dict(sections=frames)))
        after = measure(new)
        diffs = []
        for left, right in zip(baseline['cases_detail'], after['cases_detail'], strict=True):
            assert left['name'] == right['name']
            diffs.append(right['cycles'] - left['cycles'])
        assert len(diffs) == 224
        results.append(dict(workload=name, abi=abi, variant=variant, prg_bytes=[p.stat().st_size for p in (old, new)],
                            images=[sha(old), sha(new)], cycles=[x['metrics']['cycles'] for x in (baseline, after)],
                            faster=sum(d < 0 for d in diffs), slower=sum(d > 0 for d in diffs)))
    return results


if __name__ == '__main__':
    if not __debug__:
        raise SystemExit('Use Python with assertions enabled')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    parser.add_argument('--compiler', type=Path, default=ROOT/'zig-out/bin/zp64c')
    parser.add_argument('--library', type=Path, required=True)
    args = parser.parse_args()
    lib, machine = make_machine(args.library.resolve())
    try:
        print(json.dumps([row for n in ('word_sum', 'word_expression')
                          for abi in ('static', 'stack') for row in trial(args, n, abi, lib, machine)], indent=2))
    finally:
        lib.calibration_destroy(machine)
