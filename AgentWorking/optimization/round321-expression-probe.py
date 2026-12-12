"""Trial for reusing X across two operations after the R321 commuted addition."""
import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'scripts'))
from call_calibration_measure import labels, make_machine, run_workload
from run_word_context_calibration import cases
from verify_static_calls import command_tool, sha, source


def change(text, abi):
    high,low = ('$c803,y','$c802,y') if abi == 'stack' else ('workload_mix_input+1','workload_mix_input')
    left = '$c801,y' if abi == 'stack' else 'workload_mix_state+1'
    prefix = f"""    txa
    adc {left}
    pha
    ldx {high}
    lda {low}
    sec
"""
    assert text.count(prefix) == 1
    return text.replace(prefix, prefix.replace(f'    ldx {high}\n',''))


def side(p, ext):
    return Path(str(p)+'.'+ext)


def trial(lib, machine, compiler, out, workload, abi):
    name = workload+'-'+abi
    old, new = out/(name+'.prg'), out/(name+'-trial.prg')
    tass = command_tool('ZEROPAGE_64TASS', '64tass', '64tass')
    src = source(workload, abi)
    subprocess.run([compiler, 'compile', src, '-o', old], check=True,
                   capture_output=True, env=dict(os.environ, ZEROPAGE_64TASS=str(tass)))
    side(new, 'asm').write_text(change(side(old, 'asm').read_text(), abi))
    subprocess.run([tass, '--m65xx', '--cbm-prg', '-q', '--vice-labels', '-l', side(new,'labels'),
                    '-o', new, side(new,'asm')], check=True)
    before, after = [labels(side(p,'labels')) for p in (old, new)]
    sections = []
    for s in json.loads(side(old, 'zpmap.json').read_text())['sections']:
        if s['kind'] == 'code' or not s['size']:
            continue
        delta, = {after[k]-before[k] for k in s['labels']}
        s['start'] += delta
        s['end'] += delta
        sections.append(s)
    side(new,'zpmap.json').write_text(json.dumps(dict(sections=sections)))
    stack = dict(base=0xc800, capacity=256, zp_sp=0xf7, zp_fp=0xf9) if abi == 'stack' else None

    def measure(p):
        req = dict(compiler='zeropage-'+name, workload=workload, artifact=str(p),
                   files={'workload.prg':sha(p)}, software_stack=stack)
        return run_workload(lib, machine, req, case_source=cases, required_inputs=lambda w,c:range(3))

    a,b = map(measure, (old, new))
    changes = [y['cycles']-x['cycles'] for x,y in zip(a['cases_detail'], b['cases_detail'], strict=True)]
    return dict(workload=workload, abi=abi, cases=len(changes), faster=sum(x < 0 for x in changes),
                min_delta=min(changes), max_delta=max(changes),
                cycles=[x['metrics']['cycles'] for x in (a,b)],
                prg_bytes=[x['footprint']['prg_bytes'] for x in (a,b)],
                source_sha256=sha(src), images=[sha(old),sha(new)])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for flag in ('compiler','output','library'):
        parser.add_argument('--'+flag, type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    lib, machine = make_machine(args.library.resolve())
    try:
        print(json.dumps([trial(lib, machine, args.compiler.resolve(), args.output.resolve(), w, abi)
                          for w in ('word_expression',) for abi in ('stack','static')], indent=2))
    finally:
        lib.calibration_destroy(machine)
