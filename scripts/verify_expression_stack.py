"""Replay both expression ABIs with exact temporary stack and scratch store sites."""
import argparse
import json
import os
from pathlib import Path
import subprocess

from run_call_calibration import ROOT, command_tool, sha
from verify_nested_forward import decimal
from verify_static_calls import RUN, WORD_PARAMS, bind, labels, records, source, supplement, word, write_cases


def sites(path, stack, old):
    data = path.read_bytes()
    syms = labels(Path(str(path) + '.labels'))
    leaf = syms['workload_mix']
    start = leaf - 0x7ff
    end = syms['workload_adjust'] - 0x7ff
    assert data[:2] == word(0x801) and start < end
    opcode = b'\xbe' if stack else b'\xae'
    target = 0xc803 if stack else syms['workload_mix_input'] + 1
    scratch = 4 if stack else syms['zeropage_math_tmp']
    prefix = (bytes.fromhex('aa68488a48') if old else b'\x48') + opcode + word(target)
    assert data.count(prefix, start, end) == 1
    reload_x = data.index(prefix, start, end) + len(prefix) - 3
    if stack:
        stores = ('e901a88ae901aa98a4f99904c88a9905c8' if old else 'e9019904c88ae9019905c8')
        packet = bytes.fromhex(stores)
    else:
        low = b'\x8d' + word(scratch)
        high = (b'\x8e' if old else b'\x8d') + word(scratch + 1)
        packet = (bytes.fromhex('e901488ae901aa68') + low + high if old else
                  b'\xe9\x01' + low + b'\x8a\xe9\x01' + high)
    arithmetic = reload_x + 7
    restored_x = arithmetic + len(packet) + 1
    assert data[arithmetic:restored_x + 2] == packet + b'\x68\xaa\x68'
    return reload_x + 0x7ff, restored_x + 0x7ff, scratch


def binding(image, stack, old):
    plan = bind(image, dict(workload_run=RUN, **WORD_PARAMS), 'word_expression' if stack else None, indexed=True)
    return plan + ' '.join(map(str, sites(image, stack, old))) + '\n'


def damage(check, folder, images, abi):
    stack = abi == 'stack'
    reload_x, restored_x, scratch = sites(images[1], stack, False)
    old_reload = sites(images[0], stack, True)[0]
    low = reload_x + 9
    high = restored_x - 4
    assert high == low + 6
    faults = [
        ('old_repeat', old_reload - 3, b'\x08'),
        ('wrong_high_push', reload_x - 1, b'\x08'),
        ('wrong_reload', reload_x + 1, word(0xc802 if stack else scratch)),
        ('low_subtract', low - 1, b'\x02'),
        ('low_alias', low + 1, word((0xc800 if stack else 0) + scratch + 1)),
        ('wrong_transfer', low + 3, b'\x98'),
        ('high_subtract', high - 1, b'\x02'),
        ('high_alias', high + 1, word((0xc800 if stack else 0) + scratch)),
        ('lost_restore', restored_x, b'\xea'),
        ('wrong_status', restored_x + 2, b'\xf8'),
    ]
    if stack:
        faults.extend([('wrong_index', low, b'\x9d'), ('old_fp_reload', old_reload + 16, b'\xfa')])
    else:
        faults.extend([('high_from_x', high, b'\x8e'), ('old_scratch_push', old_reload + 9, b'\x08')])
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
                               '--expression-' + abi], text=True, capture_output=True)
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
    name = 'word_expression'
    for abi in ('static', 'stack'):
        path = source(name, abi)
        folder = args.output / abi
        folder.mkdir(parents=True, exist_ok=True)
        images = [folder / 'before.prg', folder / 'after.prg']
        for compiler, image in zip((args.before, args.after), images, strict=True):
            subprocess.run([compiler.resolve(), 'compile', path, '-o', image], env=env, check=True,
                           capture_output=True)
        plan = folder / 'bindings.txt'
        plan.write_text(''.join(binding(image, abi == 'stack', image == images[0]) for image in images))
        for domain, cases in [('original', records(name)), ('supplement', supplement(name)), ('decimal', decimal())]:
            inputs = folder / (domain + '.txt')
            cases = list(cases)
            count = write_cases(inputs, cases)
            proc = subprocess.run([args.oracle.resolve(), *images, plan, inputs, '--expression-' + abi],
                                  text=True, stdout=subprocess.PIPE, check=True)
            result = json.loads(proc.stdout)
            assert count == result['pairs'] and result['parameter_bytes_per_side'] > 0
            assert result['improved'] == sum(data[2] != 0 for data, *_ in cases)
            iterations = sum(data[2] for data, *_ in cases)
            assert result['cycles'][0] - result['cycles'][1] == iterations * (66 if abi == 'stack' else 60)
            rows.append(dict(profile=name, abi=abi, domain=domain, source_sha256=sha(path),
                             image_sha256=list(map(sha, images)), bindings_sha256=sha(plan),
                             cases_sha256=sha(inputs), iterations=iterations, **result))
            print(name, abi, domain, count, result['cycles'], flush=True)
            if domain == 'original':
                adverse[abi] = damage(args.oracle.resolve(), folder, images, abi)
    sources = ['scripts/verify_expression_stack.py', 'scripts/verify_static_calls.py',
               'scripts/verify_nested_forward.py', 'tests/perf/static_call_peddle.cpp']
    proof = dict(status='green', before_sha256=sha(args.before), after_sha256=sha(args.after),
                 oracle_sha256=sha(args.oracle), sources={p: sha(ROOT / p) for p in sources}, rows=rows, adverse=adverse)
    (args.output / 'proof.json').write_text(json.dumps(proof, indent=2) + '\n')


if __name__ == '__main__':
    main()
