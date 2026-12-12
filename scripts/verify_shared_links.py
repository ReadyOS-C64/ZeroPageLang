"""Replay every real word call across shared frame link elimination."""
import argparse
import json
import os
from pathlib import Path
import subprocess

from run_call_calibration import ROOT, command_tool, sha
from verify_nested_forward import decimal
from verify_static_calls import RUN, WORD_PARAMS, bind, labels, records, source, supplement, word, write_cases


def damage(check, folder, images):
    old, new = [bytes(0x7ff) + p.read_bytes() for p in images]
    start = labels(Path(str(images[0]) + '.labels'))['workload_adjust']
    assert old[start:start + 10] == bytes.fromhex('a9008d08c8a9c88d09c8')
    assert new[start:start + 6] == bytes.fromhex('ad00c88d0ac8')
    assert len(old) - len(new) == 10
    fp = new.index(bytes.fromhex('85f9'), start)
    sp = new.index(bytes.fromhex('85f7'), fp)
    faults = [
        ('old_saved_low', start + 1, b'\x01'),
        ('old_saved_high', start + 6, b'\xc7'),
        ('old_address', start + 3, b'\x09'),
        ('link_read', start + 1, b'\x08'),
        ('link_write', start + 4, b'\x09'),
        ('argument', start + 4, b'\x0b'),
        ('frame_pointer', fp + 1, b'\xfa'),
        ('stack_pointer', sp + 1, b'\xf8'),
    ]
    result = []
    for name, pc, replacement in faults:
        pair = images.copy()
        side = 0 if name.startswith('old_') else 1
        data = bytearray(pair[side].read_bytes())
        data[pc - 0x7ff:pc - 0x7ff + len(replacement)] = replacement
        assert data != pair[side].read_bytes()
        pair[side] = folder / (name + '.prg')
        pair[side].write_bytes(data)
        proc = subprocess.run([check, *pair, folder / 'bindings.txt', folder / 'original.txt',
                               '--shared-links-stack'], text=True, capture_output=True)
        assert proc.returncode == 1 and 'failed:' in proc.stderr, (name, proc)
        result.append(dict(name=name, pc=pc, replacement=replacement.hex(), diagnostic=proc.stderr.strip(),
                           sha256=sha(pair[side])))
    return result


def main():
    if not __debug__:
        raise SystemExit('Use Python with assertions enabled')
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ('before', 'after', 'oracle', 'output'):
        parser.add_argument('--' + key, type=Path, required=True)
    args = parser.parse_args()
    env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
    rows, adverse = [], {}
    for name, abi in ((n, a) for n in ('word_expression', 'word_sum') for a in ('stack', 'static')):
        path = source(name, abi)
        folder = args.output / (name + '-' + abi)
        folder.mkdir(parents=True, exist_ok=True)
        images = [folder / 'before.prg', folder / 'after.prg']
        for compiler, image in zip((args.before, args.after), images, strict=True):
            subprocess.run([compiler.resolve(), 'compile', path, '-o', image], env=env, check=True,
                           capture_output=True)
        plan = folder / 'bindings.txt'
        stack = abi == 'stack'
        plan.write_text(''.join(bind(image, dict(workload_run=RUN, **WORD_PARAMS),
                                     name if stack else None, indexed=True) for image in images))
        if not stack:
            assert sha(images[0]) == sha(images[1])
        for domain, cases in [('original', records(name)), ('supplement', supplement(name)), ('decimal', decimal())]:
            inputs = folder / (domain + '.txt')
            cases = list(cases)
            count = write_cases(inputs, cases)
            proc = subprocess.run([args.oracle.resolve(), *images, plan, inputs, '--shared-links-' + abi],
                                  text=True, stdout=subprocess.PIPE, check=True)
            result = json.loads(proc.stdout)
            assert count == result['pairs'] and result['parameter_bytes_per_side'] > 0
            assert result['improved'] == (sum(data[2] != 0 for data, *_ in cases) if stack else 0)
            iterations = sum(data[2] for data, *_ in cases)
            assert result['cycles'][0] - result['cycles'][1] == iterations * (12 if stack else 0)
            rows.append(dict(profile=name, abi=abi, domain=domain, source_sha256=sha(path),
                             image_sha256=list(map(sha, images)), bindings_sha256=sha(plan),
                             cases_sha256=sha(inputs), iterations=iterations, **result))
            print(name, abi, domain, count, result['cycles'], flush=True)
            if domain == 'original' and stack:
                adverse[folder.name] = damage(args.oracle.resolve(), folder, images)
    sources = ['scripts/verify_shared_links.py', 'scripts/verify_static_calls.py',
               'scripts/verify_nested_forward.py', 'tests/perf/static_call_peddle.cpp']
    proof = dict(status='green', before_sha256=sha(args.before), after_sha256=sha(args.after),
                 oracle_sha256=sha(args.oracle), sources={p: sha(ROOT / p) for p in sources}, rows=rows, adverse=adverse)
    (args.output / 'proof.json').write_text(json.dumps(proof, indent=2) + '\n')


if __name__ == '__main__':
    main()
