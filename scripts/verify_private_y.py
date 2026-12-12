"""Replay every real word call across private Y optimization."""
import argparse
import json
import os
from pathlib import Path
import subprocess

from run_call_calibration import ROOT, command_tool, sha
from verify_nested_forward import decimal
from verify_static_calls import RUN, WORD_PARAMS, bind, labels, records, source, supplement, word, write_cases


def sites(path, workload, stack, old):
    labels_map = labels(Path(str(path) + '.labels'))
    data = path.read_bytes()
    assert data[:2] == word(0x801)
    code = bytes(0x7ff) + data
    run, mix, adjust, end = (labels_map[k] for k in
                             ('workload_run', 'workload_mix', 'workload_adjust', 'benchmark'))
    assert run < mix < adjust < end

    def unique(seq, first, last):
        assert code.count(seq, first, last) == 1, (path, seq.hex())
        return code.index(seq, first, last)

    if stack:
        high = bytes.fromhex('a0c8') if old else b''
        state = b'\x8d' + word(labels_map['workload_run_state'])
        counter = b'\xad' + word(labels_map['workload_run_i'])
        first = unique(bytes.fromhex('8e01c8') + high + counter, run, mix) + 3
        latch = unique(bytes.fromhex('84f7') + high + state, run, mix) + 2
        tail = unique(b'\xaa' + (bytes.fromhex('a004') if old else b'') + b'\x68\x60', mix, adjust) + 1
        return [first, latch, tail]

    def save(name, first, last):
        addr = labels_map['workload_' + name + '_input'] + 1
        core = bytes.fromhex('8a6d') + word(addr) + b'\xaa'
        return unique((b'\x48' if old else b'\xa8') + core +
                      (b'\x68' if old else b'\x98') + b'\x60', first, last)

    return [save('mix', mix, adjust) if workload == 'word_sum' else 0, save('adjust', adjust, end), 0]


def binding(path, workload, stack, old):
    plan = bind(path, dict(workload_run=RUN, **WORD_PARAMS), workload if stack else None, indexed=True)
    fields = sites(path, workload, stack, old)
    if stack and not old:
        fields = [0, 0, 0]
    return plan + ' '.join(map(str, fields)) + '\n'


def damage(check, folder, images, abi, workload):
    stack = abi == 'stack'
    a, b, c = sites(images[1], workload, stack, False)
    first, last, tail = sites(images[0], workload, stack, True)
    if stack:
        faults = [('old_first', first + 1, b'\x00'), ('old_last', last + 1, b'\x01'),
                  ('old_tail', tail + 1, b'\x07'), ('bad_counter', a, b'\xb9'),
                  ('wrong_state', b, b'\x8e'), ('lost_low', c, b'\x98')]
    else:
        faults = [('old_save', last, b'\xa8'), ('save', b, b'\xea'),
                  ('restore', b + 6, b'\xea'), ('high', b + 5, b'\xa8'),
                  ('wrong_operand', b + 3, word(0xc100))]
        if a:
            faults.append(('mix_restore', a + 6, b'\x68'))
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
                               '--private-y-' + abi], text=True, capture_output=True)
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
        plan.write_text(''.join(binding(image, name, abi == 'stack', image == images[0]) for image in images))
        for domain, cases in [('original', records(name)), ('supplement', supplement(name)), ('decimal', decimal())]:
            inputs = folder / (domain + '.txt')
            cases = list(cases)
            count = write_cases(inputs, cases)
            proc = subprocess.run([args.oracle.resolve(), *images, plan, inputs, '--private-y-' + abi],
                                  text=True, stdout=subprocess.PIPE, check=True)
            result = json.loads(proc.stdout)
            assert count == result['pairs'] and result['parameter_bytes_per_side'] > 0
            assert result['improved'] == sum(data[2] != 0 for data, *_ in cases)
            iterations = sum(data[2] for data, *_ in cases)
            assert result['cycles'][0] - result['cycles'][1] == iterations * (10 if abi == 'stack' else 12 if name == 'word_sum' else 3)
            rows.append(dict(profile=name, abi=abi, domain=domain, source_sha256=sha(path),
                             image_sha256=list(map(sha, images)), bindings_sha256=sha(plan),
                             cases_sha256=sha(inputs), iterations=iterations, **result))
            print(name, abi, domain, count, result['cycles'], flush=True)
            if domain == 'original':
                adverse[folder.name] = damage(args.oracle.resolve(), folder, images, abi, name)
    sources = ['scripts/verify_private_y.py', 'scripts/verify_static_calls.py',
               'scripts/verify_nested_forward.py', 'tests/perf/static_call_peddle.cpp']
    proof = dict(status='green', before_sha256=sha(args.before), after_sha256=sha(args.after),
                 oracle_sha256=sha(args.oracle), sources={p: sha(ROOT / p) for p in sources}, rows=rows, adverse=adverse)
    (args.output / 'proof.json').write_text(json.dumps(proof, indent=2) + '\n')


if __name__ == '__main__':
    main()
