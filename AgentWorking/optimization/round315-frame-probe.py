"""Experiment with forwarding a pair of words to a nested private call in R315."""
import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'scripts'))
from call_calibration_measure import labels, make_machine, run_workload
from run_word_context_calibration import WORKLOADS, cases
from verify_static_calls import command_tool, sha, source


def change(text, abi):
    # Only for these four images. Leave the current frame and second
    # argument stores intact. Forward the first result while AX holds it.
    if abi == 'stack':
        first = '    sta $c800\n    stx $c801\n'
        copies = '    sta $c80a\n    stx $c80b\n'
        prefix = """    lda $c800
    sta $c80a
    lda $c801
    sta $c80b
    ldx $c803
    lda $c802
"""
        replacement = ''  # ORA #0 in the caller already sets N and Z.
    else:
        first = '    sta workload_adjust_state\n    stx workload_adjust_state+1\n'
        copies = '    sta workload_mix_state\n    stx workload_mix_state+1\n'
        prefix = """    ldx workload_adjust_state+1
    lda workload_adjust_state
    sta workload_mix_state
    stx workload_mix_state+1
    ldx workload_adjust_input+1
    lda workload_adjust_input
"""
        replacement = '    ora #0\n'
    before, call, tail = text.partition('    jsr workload_adjust\n')
    assert call and call not in tail and before.endswith(
        '    stx $c803\n' if abi == 'stack' else
        '; call input dead value owner=workload_run callee=workload_adjust outputs=97\n')
    pos = before.rindex(first) + len(first)
    assert 'jsr' not in before[pos:] and tail.count(prefix) == 1
    return before[:pos] + copies + before[pos:] + call + tail.replace(prefix, replacement)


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
                          for w in WORKLOADS for abi in ('stack','static')], indent=2))
    finally:
        lib.calibration_destroy(machine)
