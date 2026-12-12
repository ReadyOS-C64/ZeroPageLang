"""Price two private word forwarding opportunities using R299 CLI output."""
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
    local = '    lda $c804\n    sta $c80a\n    txa\n    sta $c80b\n'
    caller = ('    ldy #$c8\n    sta workload_run_state\n    stx workload_run_state+1\n'
              '    lda #$08\n    sta zeropage_stack_sp\n    ldx workload_run_state+1\n'
              '    lda workload_run_state\n    sta $c800\n    stx $c801\n')
    assert asm.count(local) == asm.count(caller) == 1
    results = []
    for variant in ('child', 'caller', 'both'):
        text = asm
        # The next LDX/LDA replace the temporary CPU state before use.
        if variant != 'caller':
            text = text.replace(local, '    sta $c80a\n    stx $c80b\n')
        if variant != 'child':
            # Publish the new FP-relative words after SP as before. Y is
            # live at the call, so the experiment keeps its original value.
            text = text.replace(caller, '    sta workload_run_state\n    stx workload_run_state+1\n'
                                '    ldy #$08\n    sty zeropage_stack_sp\n    sta $c800\n    stx $c801\n    ldy #$c8\n')
        # Price the expression case with its loop PC fixed at the same page.
        if name == 'word_expression' and variant != 'caller':
            text = text.replace('    .fill 26,0', '    .fill 30,0')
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
