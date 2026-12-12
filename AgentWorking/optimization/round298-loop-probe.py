"""Estimate loop-carried register savings in both ABIs with unchanged calls."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))
from run_real_call_calibration import command_tool, make_machine, run_workload, sha, verify_native_calls
from call_calibration_measure import labels


def trial(lib, machine, args, abi):
    out = args.output.resolve() / abi
    out.mkdir(parents=True, exist_ok=True)
    tass = command_tool('ZEROPAGE_64TASS', '64tass', '64tass')
    src = ROOT / f'examples/benchmarks/calls/real_calls/branch_{abi}.zp64'
    old = out / 'before.prg'
    subprocess.run([args.compiler.resolve(), 'compile', src, '-o', old], check=True,
                   env=dict(os.environ, ZEROPAGE_64TASS=str(tass)), capture_output=True)
    asm = Path(str(old)+'.asm').read_text()
    # X is already loaded from seed on the entry edge. Each call
    # establishes it on the backedge and the counter update leaves it live.
    x = '    ldx workload_run_total+1\n'
    assert asm.count(x) == 2
    head = 'while_0_top:\n' if abi == 'stack' else 'while_2_top:\n'
    counter = '    lda workload_run_i\n'
    assert asm.count(head + counter) == 1
    assert asm.count('    jsr workload_charge\n') == 1
    lab = labels(Path(str(old)+'.labels'))
    data = json.loads(Path(str(old)+'.zpmap.json').read_text())
    result = []
    for name in ('before', 'x', 'a', 'xa'):
        prg = out / (name+'.prg')
        if name != 'before':
            text = asm.replace(x, '') if 'x' in name else asm
            if 'a' in name:
                # Stack reservation clobbers A. Keep an initial load there.
                text = text.replace(head + counter, (counter if abi == 'stack' else '') + head)
            path = Path(str(prg)+'.asm')
            path.write_text(text)
            subprocess.run([tass, '--m65xx', '--cbm-prg', '-q', '--vice-labels',
                            '-l', str(prg)+'.labels', '-o', prg, path], check=True)
            delta = old.stat().st_size - prg.stat().st_size
            moved = labels(Path(str(prg)+'.labels'))
            work = []
            for section in data['sections']:
                if section['start'] is None or section['kind'] not in ('static_frame', 'scratch', 'data', 'bss', 'return_slot'):
                    continue
                shift = delta if section['start'] > lab['workload_run'] else 0
                assert all(moved[k] == lab[k] - shift for k in section['labels'])
                work.append(dict(section, start=section['start']-shift, end=section['end']-shift))
            Path(str(prg)+'.zpmap.json').write_text(json.dumps(dict(sections=work)))
        row = dict(compiler='zeropage-real-call-'+abi, workload='branch', artifact=str(prg),
                   software_stack=dict(base=0xc800, capacity=256) if abi == 'stack' else None,
                   files={'workload.prg': sha(prg)})
        verify_native_calls(lib, row, abi, require_all_source_calls=False)
        m = run_workload(lib, machine, row)
        if name == 'before':
            base = m
        assert base['cases'] == m['cases']
        diffs = []
        for a, b in zip(base['cases_detail'], m['cases_detail'], strict=True):
            assert a['name'] == b['name']
            diffs.append(b['cycles'] - a['cycles'])
        result.append(dict(abi=abi, variant=name, cases=len(diffs), improved=sum(d < 0 for d in diffs),
                           slower=sum(d > 0 for d in diffs), cycles=m['metrics']['cycles'],
                           prg_bytes=prg.stat().st_size, prg_sha256=sha(prg)))
    return result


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
        print(json.dumps([r for abi in ('static', 'stack') for r in trial(lib, machine, args, abi)], indent=2))
    finally:
        lib.calibration_destroy(machine)
