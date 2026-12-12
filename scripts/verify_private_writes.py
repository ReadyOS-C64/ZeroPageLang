"""Replay every real word call across private return-store elimination."""
import argparse
import json
import os
from pathlib import Path
import subprocess

from run_call_calibration import ROOT, command_tool, sha
from verify_nested_forward import decimal
from verify_static_calls import RUN, WORD_PARAMS, bind, labels, records, source, supplement, word, write_cases


def store(addr):
    return b'\x8d' + word(addr) + b'\x8e' + word(addr + 1)


def sites(path, stack, old):
    syms = labels(Path(str(path) + '.labels'))
    data = path.read_bytes()
    assert data[:2] == word(0x801)
    code = bytes(0x7ff) + data
    run, mix, adjust, end = (
        syms['workload_run'], syms['workload_mix'], syms['workload_adjust'], syms['benchmark'])
    assert run < mix < adjust < end
    state = syms['workload_run_state']
    call = b'\x20' + word(mix)
    assert code.count(call, run, mix) == 1 and code.count(call, adjust, end) == 2
    outer = code.index(call, run, mix) + 3
    child = code.index(call, adjust, end) + 3
    last = code.index(call, child, end) + 3
    dest = 0xc800 if stack else syms['workload_adjust_state']
    first = (store(state) if old else b'') + (bytes.fromhex('a00884f7') if stack else b'') + store(dest)
    assert code.startswith(first, outer)
    assert code.count(store(state), run, mix) == 2 + old
    final = code.rindex(store(state), run, mix)
    assert code.startswith(b'\xee' + word(syms['workload_run_i']), final + 6)
    if stack:
        assert code.startswith((store(0xc804) if old else b'') + store(0xc80a), child)
        assert code.startswith(bytes.fromhex('a00884f7a00084f9'), last)
        last += 8
        assert code.startswith((store(0xc806) if old else b'') + bytes.fromhex('186d02c8'), last)
    else:
        assert code.startswith(store(syms['workload_mix_state']), child)
    return state, outer, child, last, final, syms


def binding(path, workload, stack, old):
    plan = bind(path, dict(workload_run=RUN, **WORD_PARAMS), workload if stack else None, indexed=True)
    state, outer, child, last, *_ = sites(path, stack, old)
    fields = [state]
    if old:
        fields.extend([outer, child, last] if stack else [outer])
    return plan + ' '.join(map(str, fields)) + '\n'


def damage(check, folder, images, abi):
    stack = abi == 'stack'
    state, outer, child, last, final, syms = sites(images[1], stack, False)
    _, old_outer, old_child, old_last, *_ = sites(images[0], stack, True)
    first = outer + (4 if stack else 0)
    faults = [
        ('old_state_high', old_outer + 3, b'\x8d'),
        ('wrong_callee', outer - 2, word(syms['workload_mix'] + 1)),
        ('lost_parameter', first + 3, b'\x8d'),
        ('child_parameter', child + 3, b'\x8d'),
        ('wrong_final', final + 4, word(state)),
        ('lost_increment', final + 7, word(syms['workload_run_i'] + 1)),
        ('return_status', final + 9, b'\xf8'),
    ]
    if stack:
        faults.extend([('old_left', old_child, b'\x8e'), ('old_right', old_last, b'\x8e'),
                       ('pointer_restore', last - 1, b'\xf7'), ('local_alias', child + 1, word(0xc804)),
                       ('wrong_argument', last + 2, word(0xc804))])
        if folder.name.startswith('word_expression'):
            data = images[1].read_bytes()
            pc = data.index(bytes.fromhex('9904c8'), syms['workload_mix'] - 0x7ff,
                            syms['workload_adjust'] - 0x7ff) + 0x7ff
            faults.append(('reused_scratch', pc + 1, word(0xc805)))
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
                               '--writes-' + abi], text=True, capture_output=True)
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
            proc = subprocess.run([args.oracle.resolve(), *images, plan, inputs, '--writes-' + abi],
                                  text=True, stdout=subprocess.PIPE, check=True)
            result = json.loads(proc.stdout)
            assert count == result['pairs'] and result['parameter_bytes_per_side'] > 0
            assert result['improved'] == sum(data[2] != 0 for data, *_ in cases)
            iterations = sum(data[2] for data, *_ in cases)
            assert result['cycles'][0] - result['cycles'][1] == iterations * (24 if abi == 'stack' else 8)
            rows.append(dict(profile=name, abi=abi, domain=domain, source_sha256=sha(path),
                             image_sha256=list(map(sha, images)), bindings_sha256=sha(plan),
                             cases_sha256=sha(inputs), iterations=iterations, **result))
            print(name, abi, domain, count, result['cycles'], flush=True)
            if domain == 'original':
                adverse[folder.name] = damage(args.oracle.resolve(), folder, images, abi)
    sources = ['scripts/verify_private_writes.py', 'scripts/verify_static_calls.py',
               'scripts/verify_nested_forward.py', 'tests/perf/static_call_peddle.cpp']
    proof = dict(status='green', before_sha256=sha(args.before), after_sha256=sha(args.after),
                 oracle_sha256=sha(args.oracle), sources={p: sha(ROOT / p) for p in sources}, rows=rows, adverse=adverse)
    (args.output / 'proof.json').write_text(json.dumps(proof, indent=2) + '\n')


if __name__ == '__main__':
    main()
