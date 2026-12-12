"""Check register reuse against real nested calls in both word ABIs."""
import argparse
import json
import os
from pathlib import Path
import subprocess

from run_call_calibration import ROOT, command_tool, sha
from verify_nested_forward import decimal
from verify_static_calls import RUN, WORD_PARAMS, bind, labels, records, source, supplement, write_cases


def damage(check, folder, images, abi):
    sites = []
    for image in images:
        table = labels(Path(str(image) + '.labels'))
        sites.append(table['workload_adjust'])
    stack = abi == 'stack'
    changes = [('old_high_read',0,13,1), ('old_low_read',0,16,1),
               ('first_load',1,1,1), ('first_store',1,4,1),
               ('second_load',1,7,1), ('second_store',1,10,1),
               ('restore',1,13 if stack else 12,1 if stack else 0x12),
               ('second_argument',1,15 if stack else 14,1)]
    faults = []
    for name, side, offset, mask in changes:
        pair = images.copy()
        pc = sites[side]+offset
        data = bytearray(pair[side].read_bytes())
        data[pc-0x7ff] ^= mask
        pair[side] = folder / (name+'.prg')
        pair[side].write_bytes(data)
        proc = subprocess.run([check, *pair, folder/'bindings.txt', folder/'original.txt',
                               '--argument-copy-'+abi], text=True, capture_output=True)
        assert proc.returncode == 1 and 'failed:' in proc.stderr, (name, proc)
        faults.append(dict(fault=name, side=side, pc=pc, diagnostic=proc.stderr.strip(), sha256=sha(pair[side])))
    return faults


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
        assert images[0].stat().st_size - images[1].stat().st_size == (4 if stack else 5)
        for domain, cases in [('original', records(name)), ('supplement', supplement(name)), ('decimal', decimal())]:
            inputs = folder / (domain + '.txt')
            cases = list(cases)
            count = write_cases(inputs, cases)
            proc = subprocess.run([args.oracle.resolve(), *images, plan, inputs, '--argument-copy-' + abi],
                                  text=True, stdout=subprocess.PIPE, check=True)
            result = json.loads(proc.stdout)
            assert count == result['pairs'] and result['parameter_bytes_per_side'] > 0
            assert result['improved'] == sum(data[2] != 0 for data, *_ in cases)
            iterations = sum(data[2] for data, *_ in cases)
            assert result['cycles'][0] - result['cycles'][1] == iterations * 6
            rows.append(dict(profile=name, abi=abi, domain=domain, source_sha256=sha(path),
                             image_sha256=list(map(sha, images)), bindings_sha256=sha(plan),
                             cases_sha256=sha(inputs), iterations=iterations, **result))
            print(name, abi, domain, count, result['cycles'], flush=True)
            if domain == 'original':
                adverse[folder.name] = damage(args.oracle.resolve(), folder, images, abi)
    sources = ['scripts/verify_argument_copy.py', 'scripts/verify_static_calls.py',
               'scripts/verify_nested_forward.py', 'tests/perf/static_call_peddle.cpp']
    proof = dict(status='green', before_sha256=sha(args.before), after_sha256=sha(args.after),
                 oracle_sha256=sha(args.oracle), sources={p: sha(ROOT / p) for p in sources}, rows=rows, adverse=adverse)
    (args.output / 'proof.json').write_text(json.dumps(proof, indent=2) + '\n')


if __name__ == '__main__':
    main()
