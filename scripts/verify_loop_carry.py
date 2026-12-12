"""Replay private counted loops in both conventions and the nested stack control."""
import argparse
import json
import os
from pathlib import Path
import subprocess

from run_call_calibration import ROOT, command_tool, sha
from verify_nested_forward import binding, decimal, grid
from verify_stack_entries import branch_decimal, branch_grid
from verify_static_calls import PROFILES, bind, labels, records, source, write_cases


def loop_binding(image, abi, baseline, private):
    syms = labels(Path(str(image) + '.labels'))
    if abi == 'static':
        params = PROFILES['branch'].copy()
        if private:
            # Private call sites pass sample in A. The machine checks the
            # complete register state and the remaining physical word.
            params['workload_charge'] = (('total', 2),)
            assert 'workload_charge_sample' not in syms
            assert image.read_bytes()[syms['workload_charge'] - 0x801 + 2:][:2] == b'\xc9\x40'
        lines = bind(image, params).splitlines()
    else:
        lines = binding(image, branch=True).splitlines()
    # The helper precedes the loop and scratch follows it. Track all bytes
    # by logical position even when only part of the image moves.
    sections = json.loads(Path(str(image) + '.zpmap.json').read_text())['sections']
    cells = [addr for item in sections if item['kind'] in ('static_frame', 'scratch') and item['size']
             for addr in range(item['start'], item['end'])]
    assert len(set(cells)) == len(cells) == (18 if private else 19 if abi == 'static' else 16)
    lines[-1] = ' '.join(map(str, [len(cells), *cells]))
    top, = [v for k, v in syms.items() if k.startswith('while_') and k.endswith('_top')]
    compare = top + (3 if baseline else 0)
    start = compare - 0x801 + 2
    code = image.read_bytes()
    assert code[start:start+3] == b'\xcd' + syms['workload_run_count'].to_bytes(2, 'little')
    lines.append(f"{compare} {syms['workload_run_i']} {syms['workload_run_total'] + 1}")
    return '\n'.join(lines) + '\n'


def corrupt(cmd, out, images, plan, mode):
    syms = labels(Path(str(images[1])+'.labels'))
    prg = images[1].read_bytes()
    first = syms['workload_run'] - 0x801 + 2
    last = syms['workload_run_seed'] - 0x801 + 2
    def stores(op, field, offset=0):
        packet = bytes([op]) + (syms['workload_run_' + field] + offset).to_bytes(2, 'little')
        return [i for i in range(first, last) if prg.startswith(packet, i)]
    initial, update = stores(0x8e, 'total', 1)
    zero, counter = stores(0x8d, 'i')
    compare, = stores(0xcd, 'count')
    edits = [(initial, 0x8d), (update, 0x8d), (zero, 0x8e), (counter, 0x8e), (compare, 0xec)]
    if mode == '--loop-stack':
        assert prg[compare-3] == 0xad
        edits.append((compare - 2, syms['workload_run_count'] & 255))
    faults = []
    for index, value in edits:
        damaged = out/'damaged.prg'
        data = bytearray(prg)
        assert data[index] != value
        data[index] = value
        damaged.write_bytes(data)
        proc = subprocess.run([cmd[0], images[0], damaged, plan, out/'original.txt', mode],
                              text=True, capture_output=True)
        assert proc.returncode == 1 and 'failed:' in proc.stderr, (index, proc)
        faults.append(dict(address=index+0x801-2, old=prg[index], new=value, reason=proc.stderr.strip()))
    return faults


def exercise(args, name, abi, variant=None):
    loop = name == 'branch'
    out = args.output.resolve() / (variant or name + '-' + abi)
    out.mkdir(parents=True, exist_ok=True)
    images = [out/'before.prg', out/'after.prg']
    sample = source(name, abi)
    if variant:
        sample = ROOT/'examples/benchmarks/calls/branch_static.zp64'
        if variant == 'default':
            # Recreate the archived default-ABI input from the same source.
            text = sample.read_text()
            assert text.count(' callconv(.static)') == 1
            sample = out/'workload.zp64'
            sample.write_text(text.replace(' callconv(.static)', ''))
    env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
    for compiler, image in zip((args.before, args.after), images, strict=True):
        subprocess.run([compiler.resolve(), 'compile', sample, '-o', image], env=env, check=True,
                       stdout=subprocess.DEVNULL)
    plan = out/'bindings.txt'
    plan.write_text(''.join(loop_binding(image, abi, i == 0, bool(variant)) if loop else binding(image)
                            for i, image in enumerate(images)))
    cmd = [args.oracle.resolve(), *images, plan]
    mode = '--loop-' + abi if loop else '--nested-current'
    rows = []
    for domain, cases in (('original', records(name)), ('binary', branch_grid() if loop else grid()),
                          ('decimal', branch_decimal() if loop else decimal())):
        path = out/(domain + '.txt')
        count = write_cases(path, cases)
        proc = subprocess.run([*cmd, path, mode], text=True, stdout=subprocess.PIPE, check=True)
        row = json.loads(proc.stdout)
        print(variant or name, abi, domain, row, flush=True)
        peak = (9 if abi == 'static' and not variant else 8) if loop else 10
        assert row['pairs'] == count and row['peak_including_caller'] == [peak, peak]
        assert row['improved'] == (count if loop else 0)
        if not loop:
            assert row['cycles'][0] == row['cycles'][1] and sha(images[0]) == sha(images[1])
        elif domain == 'original' and not variant:
            assert row['cycles'] == ([1512045, 1413189] if abi == 'static' else [1376570, 1278742])
        rows.append(dict(domain=domain, cases_sha256=sha(path), **row))
    faults = corrupt(cmd, out, images, plan, mode) if loop else []
    return dict(source='derived-default' if variant == 'default' else str(sample.relative_to(ROOT)), source_sha256=sha(sample), image_sha256=list(map(sha, images)),
                bindings_sha256=sha(plan), rows=rows, faults=faults)


def main():
    if not __debug__:
        raise SystemExit('Use Python with assertions enabled')
    ap = argparse.ArgumentParser(description=__doc__)
    for flag in ('output', 'before', 'after', 'oracle'):
        ap.add_argument('--' + flag, type=Path, required=True)
    args = ap.parse_args()
    proof = {abi: exercise(args, 'branch', abi) for abi in ('static', 'stack')}
    proof['nested'] = exercise(args, 'nested', 'stack')
    for variant in ('private', 'default'):
        proof[variant] = exercise(args, 'branch', 'static', variant)
    sources = ['scripts/verify_loop_carry.py', 'scripts/verify_stack_entries.py', 'scripts/verify_nested_forward.py',
               'scripts/verify_static_calls.py', 'tests/perf/static_call_peddle.cpp']
    proof.update(status='green', sources={path: sha(ROOT/path) for path in sources})
    (args.output/'proof.json').write_text(json.dumps(proof, indent=2)+'\n')


if __name__ == '__main__':
    main()
