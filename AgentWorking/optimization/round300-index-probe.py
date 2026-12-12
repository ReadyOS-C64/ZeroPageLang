"""Price page-relative software frames using R300 CLI output."""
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


def trial(args, name, lib, machine):
    out = args.output.resolve() / name
    out.mkdir(parents=True, exist_ok=True)
    tass = command_tool('ZEROPAGE_64TASS', '64tass', '64tass')
    old = out/'before.prg'
    subprocess.run([args.compiler.resolve(), 'compile', source(name, 'stack'), '-o', old], check=True,
                   env=dict(os.environ, ZEROPAGE_64TASS=str(tass)), capture_output=True)
    asm = Path(str(old)+'.asm').read_text()
    syms = labels(Path(str(old)+'.labels'))
    data = json.loads(Path(str(old)+'.zpmap.json').read_text())

    def measure(path):
        row = dict(compiler='zeropage-word-context-stack', workload=name, artifact=str(path),
                   software_stack=dict(base=0xc800, capacity=256, zp_sp=0xf7, zp_fp=0xf9),
                   files={'workload.prg': sha(path)})
        verify_native_calls(lib, row, 'stack', helper_params=PARAMS, oracle_fn=oracle,
                            expected_calls_fn=expected_calls)
        return run_workload(lib, machine, row, case_source=cases, required_inputs=lambda w, c: (0, 1, 2))

    baseline = measure(old)
    prefix = """    ldy #$01
    lda (zeropage_stack_fp),y
    tax
    ldy #$00
    lda (zeropage_stack_fp),y
    clc
    ldy #$02
    adc (zeropage_stack_fp),y
    pha
    txa
    ldy #$03
    adc (zeropage_stack_fp),y
    tax
"""
    indexed = """    ldy zeropage_stack_fp
    ldx $c801,y
    lda $c800,y
    clc
    adc $c802,y
    pha
    txa
    adc $c803,y
    tax
"""
    second = """    ldy #$03
    lda (zeropage_stack_fp),y
    tax
    ldy #$02
    lda (zeropage_stack_fp),y
"""
    assert asm.count(prefix) == 1
    results = []
    expression = name == 'word_expression'
    for variant in (('first', 'loads', 'all') if expression else ('first',)):
        text = asm.replace(prefix, indexed)
        if expression:
            if variant != 'first':
                assert text.count(second) == 1
                text = text.replace(second, '    ldx $c803,y\n    lda $c802,y\n')
            if variant == 'all':
                start, tail = text.split('    ldy #$04\n    sta (zeropage_stack_fp),y\n')
                _, end = tail.split('    dey\n    pla\n    rts\n', 1)
                text = start + """    ldy zeropage_stack_fp
    sta $c804,y
    txa
    sta $c805,y
    pla
    tax
    pla
    clc
    adc $c804,y
    pha
    txa
    adc $c805,y
    tax
    ldy #$04
    pla
    rts
""" + end
            # Keep the exit branch on its original page.
            saved = {'first': 3, 'loads': 6, 'all': 5}[variant]
            text = text.replace('    .fill 30,0', f'    .fill {30 + saved},0')
        new = out/(variant+'.prg')
        path = Path(str(new)+'.asm')
        path.write_text(text)
        subprocess.run([tass, '--m65xx', '--cbm-prg', '-q', '--vice-labels',
                        '-l', str(new)+'.labels', '-o', new, path], check=True)
        moved = labels(Path(str(new)+'.labels'))
        if expression:
            assert moved['while_0_body'] == syms['while_0_body']
        frames = []
        for item in data['sections']:
            if item['kind'] not in ('static_frame', 'scratch') or not item['size']:
                continue
            delta = old.stat().st_size - new.stat().st_size
            assert all(moved[k] == syms[k]-delta for k in item['labels'])
            frames.append(dict(item, start=item['start']-delta, end=item['end']-delta))
        Path(str(new)+'.zpmap.json').write_text(json.dumps(dict(sections=frames)))
        after = measure(new)
        diffs = []
        for left, right in zip(baseline['cases_detail'], after['cases_detail'], strict=True):
            assert left['name'] == right['name']
            diffs.append(right['cycles'] - left['cycles'])
        assert len(diffs) == 224
        results.append(dict(workload=name, variant=variant, prg_bytes=[p.stat().st_size for p in (old, new)],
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
                          for row in trial(args, n, lib, machine)], indent=2))
    finally:
        lib.calibration_destroy(machine)
