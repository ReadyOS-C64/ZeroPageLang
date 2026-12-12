"""Measure moving private loop state and scratch to the division exit."""
import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'scripts'))
from call_calibration_measure import labels, make_machine, run_workload
from verify_static_calls import cases, command_tool, sha, source


def measure(lib, machine, abi, path):
    stack = dict(base=0xc8f9, capacity=256, zp_sp=0xe0, zp_fp=0xe2) if abi == 'stack' else None
    request = dict(compiler='zeropage-divide-'+abi, workload='divide', artifact=str(path),
                   files={'workload.prg':sha(path)}, software_stack=stack)
    return run_workload(lib, machine, request, case_source=cases, required_inputs=lambda w,c:range(4))


def trial(lib, machine, compiler, out, abi):
    old = out / (abi+'.prg')
    new = out / (abi+'-trial.prg')
    tass = command_tool('ZEROPAGE_64TASS', '64tass', '64tass')
    subprocess.run([compiler, 'compile', source('divide',abi), '-o', old], check=True,
                   capture_output=True, env=dict(os.environ, ZEROPAGE_64TASS=str(tass)))
    def side(path, ext):
        return Path(str(path)+'.'+ext)
    text = side(old,'asm').read_text()
    first = text.index('    lda #16\n    sta math_divide_count')
    last = text.index('    ldx math_divide_quotient+1\n    lda math_divide_quotient\n    rts', first)
    text = text[:first]+"""    ldy #16
while_0_top:
while_0_body:
    tya
    sec
    sbc #1
    tay
    asl math_divide_bits
    rol math_divide_bits+1
    lda math_divide_remainder
    rol
    sta math_divide_remainder
    and #$fe
    pha
    lda math_divide_remainder+1
    rol
    sta math_divide_remainder+1
    tax
    pha
    pla
    pla
zeropage_word_funnel_math_divide_0_done:
    asl math_divide_quotient
    rol math_divide_quotient+1
    lda math_divide_remainder
    cpx math_divide_denominator+1
    bne cmp_word_2_done
    cmp math_divide_denominator
cmp_word_2_done:
    bcc if_1_else
if_1_then:
    sbc math_divide_denominator
    sta math_divide_remainder
    lda math_divide_remainder+1
    sbc math_divide_denominator+1
    sta math_divide_remainder+1
    inc math_divide_quotient
if_1_else:
if_1_done:
    tya
    bne while_0_body
    sty math_divide_count
    lda math_divide_quotient
    and #$fe
    tay
    cmp math_divide_quotient
    bcs no_subtract
    lda math_divide_denominator
    ldx math_divide_denominator+1
    bcc publish
no_subtract:
    lda math_divide_remainder
    and #1
    ldx #0
publish:
    sta zeropage_math_tmp
    stx zeropage_math_tmp+1
    sec
while_0_done:
"""+text[last:].replace("    ldx math_divide_quotient+1\n", "    ldx math_divide_quotient+1\n    stx zeropage_shift_value+1\n", 1)
    side(new,'asm').write_text(text)
    subprocess.run([tass, '--m65xx', '--cbm-prg', '-q', '--vice-labels', '-l', side(new,'labels'),
                    '-o', new, side(new,'asm')], check=True)
    before, after = [labels(side(p,'labels')) for p in (old,new)]
    shift = before['math_divide_numerator'] - after['math_divide_numerator']
    assert shift == old.stat().st_size - new.stat().st_size
    data = json.loads(side(old,'zpmap.json').read_text())
    working = []
    for s in data['sections']:
        if s['kind'] == 'code':
            continue
        if s['start'] and s['start'] >= before['while_0_done']:
            s['start'] -= shift
            s['end'] -= shift
        working.append(s)
    side(new,'zpmap.json').write_text(json.dumps(dict(sections=working)))
    a,b = [measure(lib,machine,abi,p) for p in (old,new)]
    delta = [y['cycles']-x['cycles'] for x,y in zip(a['cases_detail'], b['cases_detail'], strict=True)]
    return dict(abi=abi, cases=len(delta), min_delta=min(delta), max_delta=max(delta),
                cycles=[x['metrics']['cycles'] for x in (a,b)],
                prg_bytes=[x['footprint']['prg_bytes'] for x in (a,b)], images=[sha(old),sha(new)])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for flag in ('compiler','output','library'):
        parser.add_argument('--'+flag, type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    lib, machine = make_machine(args.library.resolve())
    try:
        print(json.dumps([trial(lib,machine,args.compiler.resolve(),args.output.resolve(),abi)
                          for abi in ('stack','static')], indent=2))
    finally:
        lib.calibration_destroy(machine)
