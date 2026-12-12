"""Price expression stack traffic and scratch scheduling using R302 CLI output."""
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
    # PLA/PHA round-trips the top byte. TAX/TXA around that pair
    # only copies the high result, and the following LDX replaces X.
    packet = '    tax\n    pla\n    pha\n    txa\n    pha\n    ldx '
    if abi == 'static':
        temp = """    sbc #1
    pha
    txa
    sbc #1
    tax
    pla
    sta zeropage_math_tmp
    stx zeropage_math_tmp+1
    pla
    tax
"""
        direct = """    sbc #1
    sta zeropage_math_tmp
    txa
    sbc #1
    sta zeropage_math_tmp+1
    pla
    tax
"""
    else:
        temp = """    sbc #$01
    tay
    txa
    sbc #$01
    tax
    tya
    ldy zeropage_stack_fp
    sta $c804,y
    txa
    sta $c805,y
    pla
    tax
"""
        direct = """    sbc #$01
    sta $c804,y
    txa
    sbc #$01
    sta $c805,y
    pla
    tax
"""
    assert asm.count(packet) == asm.count(temp) == 1
    results = []
    for variant in ('pair', 'transfers', 'scratch', 'both'):
        text = asm
        if variant == 'pair':
            text = text.replace(packet, '    tax\n    txa\n    pha\n    ldx ')
        if variant in ('transfers', 'both'):
            text = text.replace(packet, '    pha\n    ldx ')
        if variant in ('scratch', 'both'):
            text = text.replace(temp, direct)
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
        print(json.dumps([row for n in ('word_expression',)
                          for abi in ('static', 'stack') for row in trial(args, n, abi, lib, machine)], indent=2))
    finally:
        lib.calibration_destroy(machine)
