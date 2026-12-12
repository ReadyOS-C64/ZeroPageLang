"""Compare R301 and reordered word loops in both calling conventions."""
import argparse
import json
import os
from pathlib import Path
import subprocess

from parameter_alias_protocol import cases as xor_cases, oracle as xor_oracle
from run_call_calibration import ROOT, command_tool, sha
from verify_nested_forward import decimal
from verify_static_calls import RUN, WORD_PARAMS, bind, labels, records, source, supplement, word, write_cases


def sites(prg, abi, old):
    syms = labels(Path(str(prg) + '.labels'))
    code = prg.read_bytes()
    assert code[:2] == word(0x801)
    start = syms['workload_run']
    if 'workload_step' in syms:
        assert start > syms['workload_step']
    else:
        assert (start > syms['workload_adjust']) == old
        assert (start > syms['workload_mix']) == old
    state = syms['workload_run_state']
    counter = syms['workload_run_i']
    body = syms['while_0_body'] + (4 if abi == 'stack' else 0)
    done = syms['while_0_done']
    for pc in (body, done):
        packet = (b'\xae' + word(state + 1) if old else b'') + b'\xad' + word(state)
        assert code[pc - 0x7ff:][:len(packet)] == packet
    top = syms['while_0_top']
    init = ((b'\xa2\x00\x8a' if old else b'\xa9\x00') + b'\x8d' + word(counter)
            + (b'\x8e' if old else b'\x8d') + word(counter + 1))
    assert code[top - 0x7ff - len(init):top - 0x7ff] == init
    assert code[done - 0x7ff - 7:done - 0x7ff] == b'\xee' + word(counter) + b'\xb8\x4c' + word(top)
    return syms, body, done, state, counter


def binding(prg, workload, abi, old):
    _, body, done, state, counter = sites(prg, abi, old)
    # The checker addresses relocated cells by owner and offset. Use the
    # same function order regardless of their actual position in the PRG.
    params = (dict(workload_run=RUN, workload_step=WORD_PARAMS['workload_mix'], workload_root=RUN)
              if workload == 'xor' else dict(workload_run=RUN, **WORD_PARAMS))
    plan = bind(prg, params, workload if abi == 'stack' else None, indexed=True)
    delta = 3 if old else 0
    return plan + f'{body + delta} {done + delta} {state + 1} {counter}\n'


def damage(check, folder, abi):
    images = [folder / 'before.prg', folder / 'after.prg']
    syms, body, done, state, counter = sites(images[1], abi, False)
    top = syms['while_0_top']
    old_body = sites(images[0], abi, True)[1]
    faults = [
        ('seed_x_lost', top - 8, b'\xa2'),
        ('high_counter_from_x', top - 3, b'\x8e'),
        ('state_store_alias', done - 9, word(state)),
        ('wrong_increment', done - 6, word(counter + 1)),
        ('return_status', done - 4, b'\xf8'),
        ('wrong_backedge', done - 2, word(top + 3)),
        ('old_reload_alias', old_body + 1, word(sites(images[0], abi, True)[3])),
    ]
    code = images[1].read_bytes()
    helper = syms['workload_step'] if 'workload_step' in syms else syms['workload_mix']
    call = code.index(b'\x20' + word(helper), body - 0x7ff, done - 0x7ff) + 0x7ff
    faults.append(('wrong_relocation', call + 1, word(helper + 1)))
    if abi == 'stack':
        faults.append(('wrong_sp', body - 3, b'\x02'))
    result = []
    for name, pc, new in faults:
        i = 0 if name == 'old_reload_alias' else 1
        data = bytearray(images[i].read_bytes())
        data[pc - 0x7ff:pc - 0x7ff + len(new)] = new
        assert data != images[i].read_bytes()
        bad = folder / (name + '.prg')
        bad.write_bytes(data)
        pair = images.copy()
        pair[i] = bad
        proc = subprocess.run([check, *pair, folder / 'bindings.txt', folder / 'original.txt',
                               '--word-loop-' + abi], text=True, capture_output=True)
        assert proc.returncode == 1 and 'failed:' in proc.stderr, (name, proc)
        result.append(dict(name=name, pc=pc, replacement=new.hex(), diagnostic=proc.stderr.strip(),
                           sha256=sha(bad)))
    return result


def domains(workload):
    if workload == 'xor':
        yield 'original', ((c.inputs, c.outputs, 0x24, 247) for c in xor_cases(workload))
        yield 'supplement', ((data, word(xor_oracle(int.from_bytes(data[:2], 'little'), data[2])), status, sp)
                             for data, _, status, sp in supplement('word_sum'))
    else:
        yield 'original', records(workload)
        yield 'supplement', supplement(workload)
    yield 'decimal', decimal()


def main():
    if not __debug__:
        raise SystemExit('Use Python with assertions enabled')
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ('before', 'after', 'output', 'oracle'):
        parser.add_argument('--' + key, type=Path, required=True)
    args = parser.parse_args()
    env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
    check = args.oracle.resolve()
    rows, adverse = [], {}
    for workload in ('xor', 'word_sum', 'word_expression'):
        for abi in (('static',) if workload == 'xor' else ('static', 'stack')):
            path = (ROOT / 'examples/benchmarks/calls/xor_static.zp64'
                    if workload == 'xor' else source(workload, abi))
            folder = args.output / (workload + '-' + abi)
            folder.mkdir(parents=True, exist_ok=True)
            images = [folder / 'before.prg', folder / 'after.prg']
            for compiler, prg in zip((args.before, args.after), images, strict=True):
                subprocess.run([compiler.resolve(), 'compile', path, '-o', prg], env=env, check=True,
                               capture_output=True)
            plan = folder / 'bindings.txt'
            plan.write_text(''.join(binding(prg, workload, abi, prg == images[0]) for prg in images))
            for domain, cases in domains(workload):
                inputs = folder / (domain + '.txt')
                n = write_cases(inputs, cases)
                proc = subprocess.run([check, *images, plan, inputs, '--word-loop-' + abi],
                                      text=True, stdout=subprocess.PIPE, check=True)
                result = json.loads(proc.stdout)
                assert n == result['pairs'] == result['improved'] and result['parameter_bytes_per_side'] > 0
                rows.append(dict(profile=workload, abi=abi, domain=domain, source_sha256=sha(path),
                                 image_sha256=list(map(sha, images)), bindings_sha256=sha(plan),
                                 cases_sha256=sha(inputs), **result))
                print(workload, abi, domain, n, result['cycles'], flush=True)
            adverse[folder.name] = damage(check, folder, abi)
    sources = ['scripts/parameter_alias_protocol.py', 'scripts/verify_word_loops.py', 'scripts/verify_static_calls.py',
               'scripts/verify_nested_forward.py', 'tests/perf/static_call_peddle.cpp']
    proof = dict(status='green', before_sha256=sha(args.before), after_sha256=sha(args.after),
                 oracle_sha256=sha(check), sources={p: sha(ROOT / p) for p in sources}, rows=rows, adverse=adverse)
    (args.output / 'proof.json').write_text(json.dumps(proof, indent=2) + '\n')


if __name__ == '__main__':
    main()
