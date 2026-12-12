"""Differential replay of the real nested stack ABI, including decimal calls."""
import argparse
import json
import os
from pathlib import Path
import subprocess

from call_calibration_protocol import SEEDS, oracle, word
from run_call_calibration import ROOT, command_tool, sha
from verify_static_calls import labels, records, source, write_cases


def binding(prg, *, branch=False):
    syms = labels(Path(str(prg) + '.labels'))
    sections = {(s['owner'], s['kind']): s for s in
                json.loads(Path(str(prg) + '.zpmap.json').read_text())['sections']}
    names = ('main', 'benchmark', 'workload_run') + (('workload_charge',) if branch else ('workload_update', 'workload_mix'))
    lines = [str(len(names))]
    assert set(names) == {key[0][9:] for key in sections if key[1]=='code' and key[0].startswith('function:')}
    for name in names:
        assert syms[name] == sections['function:' + name, 'code']['start']
        args = []
        if name == 'workload_run':
            seed = syms['workload_run_seed']
            args = [seed, seed + 1]
            if branch:
                args.append(syms['workload_run_first'])
            args.append(syms['workload_run_count'])
        lines.append(' '.join(map(str, [syms[name], len(args), *args])))
    frame = sections['function:workload_run', 'static_frame']
    size = 8 if branch else 7
    assert frame['start'] == seed and frame['size'] == size
    lines.append(' '.join(map(str, [size, *range(seed, seed + size)])))
    return '\n'.join(lines) + '\n'


def grid():
    for seed in range(65536):
        yield word(seed) + b'\1', word(oracle('nested', seed, 1)), 0x20 | (seed & 0xc7), seed & 255
    for seed in SEEDS:
        for count in range(256):
            yield word(seed) + bytes([count]), word(oracle('nested', seed, count)), 0x24, count


def decimal():
    # D-set callers use the retained loop. The reference is the actual older
    # CPU run, including the output port writes, not the binary formula.
    for bits in range(32):
        for count in (0, 1, 2, 3, 4, 15, 16, 127, 255):
            for sp in (0, 127, 247, 253):
                status = 0x28 | (bits & 7) | ((bits & 24) << 3)
                yield word(SEEDS[bits % len(SEEDS)]) + bytes([count]), bytes(2), status, sp


def main():
    if not __debug__:
        raise SystemExit('Use Python with assertions enabled')
    ap = argparse.ArgumentParser(description=__doc__)
    for flag in ('output', 'before', 'after', 'oracle'):
        ap.add_argument('--' + flag, type=Path, required=True)
    args = ap.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    images = [out/'before.prg', out/'after.prg']
    sample = source('nested', 'stack')
    env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
    for compiler, image in zip((args.before, args.after), images, strict=True):
        subprocess.run([compiler.resolve(), 'compile', sample, '-o', image], env=env, check=True, stdout=subprocess.DEVNULL)
    plan = out/'bindings.txt'
    plan.write_text(''.join(map(binding, images)))
    cmd = [args.oracle.resolve(), *images, plan]
    rows = []
    for name, cases in (('original', records('nested')), ('binary', grid()), ('decimal', decimal())):
        path = out/(name + '.txt')
        count = write_cases(path, cases)
        proc = subprocess.run([*cmd, path, '--nested-stack'], text=True, stdout=subprocess.PIPE, check=True)
        row = json.loads(proc.stdout)
        assert row['pairs'] == count and row['peak_including_caller'] == [10, 10]
        if name == 'original':
            assert row['cycles'] == [147372, 144802]
        rows.append(dict(domain=name, cases_sha256=sha(path), **row))
        print(name, row, flush=True)
    damaged = out/'damaged.prg'
    faults = []
    prg = images[1].read_bytes()
    start = labels(Path(str(images[1])+'.labels'))['workload_update'] - 0x801 + 2
    for pattern, offset, value in [('8d0cc88e0dc8', 3, 0x8d), ('8d0cc88e0dc8', 1, 6),
                                    ('6d0cc8a88a6d0dc8', 1, 6), ('6d0cc8a88a6d0dc8', 6, 12),
                                    ('a90c85f9', 1, 11), ('a91285f7', 1, 17),
                                    ('a00a84f7', 1, 9), ('a00084f9', 1, 1)]:
        index = prg.index(bytes.fromhex(pattern), start) + offset
        data = bytearray(prg)
        data[index] = value
        damaged.write_bytes(data)
        proc = subprocess.run([cmd[0], images[0], damaged, plan, out/'original.txt', '--nested-stack'],
                              text=True, capture_output=True)
        assert proc.returncode == 1 and 'failed:' in proc.stderr
        faults.append(dict(address=index+0x801-2, old=prg[index], new=value, reason=proc.stderr.strip()))
    proof = dict(status='green', source=str(sample.relative_to(ROOT)), source_sha256=sha(sample),
                 runner_sha256=sha(__file__), oracle_source_sha256=sha(ROOT/'tests/perf/static_call_peddle.cpp'),
                 image_sha256=list(map(sha, images)), bindings_sha256=sha(plan), rows=rows, faults=faults)
    (out/'proof.json').write_text(json.dumps(proof, indent=2)+'\n')


if __name__ == '__main__':
    main()
