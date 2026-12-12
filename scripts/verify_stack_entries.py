"""Check private stack argument forwarding against the preceding compiler on Peddle."""
import argparse
import json
import os
from pathlib import Path
import subprocess

from call_calibration_protocol import SEEDS, oracle, word
from run_call_calibration import ROOT, command_tool, sha
from verify_nested_forward import binding, decimal, grid
from verify_static_calls import labels, records, source, write_cases


def branch_grid():
    for seed in range(65536):
        sample = seed & 255
        yield (word(seed) + bytes([sample, 1]), word(oracle('branch', seed, 1, sample)),
               0x20 | (seed & 0xc7), seed & 255)
    for seed in SEEDS:
        for count in range(256):
            sample = (seed ^ count) & 255
            yield (word(seed) + bytes([sample, count]), word(oracle('branch', seed, count, sample)),
                   0x24, count)


def branch_decimal():
    # Decimal increment can wrap at $99. Exercise terminating ranges only.
    for bits in range(32):
        for count in (0, 1, 2, 3, 4, 15, 16, 127, 153):
            for sp in (0, 127, 247, 253):
                status = 0x28 | (bits & 7) | ((bits & 24) << 3)
                sample = (0, 63, 64, 159, 160, 255)[bits % 6]
                yield word(SEEDS[bits % len(SEEDS)]) + bytes([sample, count]), bytes(2), status, sp


def exercise(args, name):
    branch = name == 'branch'
    out = args.output.resolve() / name
    out.mkdir(parents=True, exist_ok=True)
    images = [out/'before.prg', out/'after.prg']
    sample = source(name, 'stack')
    env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
    for compiler, image in zip((args.before, args.after), images, strict=True):
        subprocess.run([compiler.resolve(), 'compile', sample, '-o', image], env=env, check=True,
                       stdout=subprocess.DEVNULL)
    plan = out/'bindings.txt'
    plan.write_text(''.join(binding(image, branch=branch) for image in images))
    cmd = [args.oracle.resolve(), *images, plan]
    mode = '--' + name + '-entry'
    rows = []
    for domain, cases in (('original', records(name)), ('binary', branch_grid() if branch else grid()),
                          ('decimal', branch_decimal() if branch else decimal())):
        path = out/(domain + '.txt')
        count = write_cases(path, cases)
        proc = subprocess.run([*cmd, path, mode], text=True, stdout=subprocess.PIPE, check=True)
        row = json.loads(proc.stdout)
        print(name, domain, row, flush=True)
        assert row['pairs'] == count and row['peak_including_caller'] == ([8, 8] if branch else [10, 10])
        if domain == 'original':
            assert row['cycles'] == ([1424970, 1376570] if branch else [144802, 143260])
        rows.append(dict(domain=domain, cases_sha256=sha(path), **row))

    # Check the oracle by damaging the incoming stores, value and first use.
    faults = []
    prg = images[1].read_bytes()
    syms = labels(Path(str(images[1])+'.labels'))
    entry = syms['workload_charge' if branch else 'workload_update'] - 0x801 + 2
    store = prg.index(bytes.fromhex('8d02c8'), syms['workload_run'] - 0x801 + 2)
    edits = [(store, 0x8e), (store + 1, 1), (entry, 0xe0 if branch else 0x4a)]
    if branch:
        edits.append((entry + 1, 0x20))
    else:
        assert prg[store-5:store-3] == bytes.fromhex('a200')
        edits.extend([(store - 4, 1), (store + 3, 0x8d)])
    for index, value in edits:
        damaged = out/'damaged.prg'
        data = bytearray(prg)
        assert data[index] != value
        data[index] = value
        damaged.write_bytes(data)
        proc = subprocess.run([cmd[0], images[0], damaged, plan, out/'original.txt', mode],
                              text=True, capture_output=True)
        assert proc.returncode == 1 and 'failed:' in proc.stderr
        faults.append(dict(address=index+0x801-2, old=prg[index], new=value, reason=proc.stderr.strip()))
    return dict(source=str(sample.relative_to(ROOT)), source_sha256=sha(sample), image_sha256=list(map(sha, images)),
                bindings_sha256=sha(plan), rows=rows, faults=faults)


def main():
    if not __debug__:
        raise SystemExit('Use Python with assertions enabled')
    ap = argparse.ArgumentParser(description=__doc__)
    for flag in ('output', 'before', 'after', 'oracle'):
        ap.add_argument('--' + flag, type=Path, required=True)
    args = ap.parse_args()
    proof = {name: exercise(args, name) for name in ('branch', 'nested')}
    proof.update(status='green', runner_sha256=sha(__file__), binding_sha256=sha(ROOT/'scripts/verify_nested_forward.py'),
                 oracle_source_sha256=sha(ROOT/'tests/perf/static_call_peddle.cpp'))
    (args.output/'proof.json').write_text(json.dumps(proof, indent=2)+'\n')


if __name__ == '__main__':
    main()
