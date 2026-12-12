"""Measure packing quotient and dividend bits in a single private word."""
import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'scripts'))
from call_calibration_measure import labels, make_machine, run_workload
from verify_compact_fallthrough import domains
from verify_restoring_step import DRIVER, plan as prepare_plan
from verify_private_placement import checker, checker_source
from verify_static_calls import cases, command_tool, sha, source


def measure(lib, machine, abi, path):
    stack = dict(base=0xc8f9, capacity=256, zp_sp=0xe0, zp_fp=0xe2) if abi == 'stack' else None
    request = dict(compiler='zeropage-divide-'+abi, workload='divide', artifact=str(path),
                   files={'workload.prg':sha(path)}, software_stack=stack)
    return run_workload(lib, machine, request, case_source=cases, required_inputs=lambda w,c:range(4))


def audit(engine, old, new, out, abi):
    plan = out/(abi+'.plan')
    prepare_plan((old,new),plan)
    rows = {}
    decimal = [(c.inputs, b'', 0x2c, 247) for c in cases('divide')]
    for domain, samples in [*domains('divide'), ('decimal', decimal)]:
        path = out/(abi+'.'+domain)
        with path.open('w') as f:
            for arg, expected, flags, sp in samples:
                print(int.from_bytes(arg,'little'), int.from_bytes(expected,'little'),
                      len(expected), flags, sp, file=f)
        stats = subprocess.check_output([engine,old,new,plan,path],text=True)
        pairs,steps,visits,before,after,calls,returns = map(int,stats.split())
        assert pairs == len(samples) and before>=after and calls*2 == returns
        rows[domain] = dict(pairs=pairs,iterations=visits,cycles=[before,after],calls=calls)
    return rows


def trial(lib, machine, compiler, out, abi, engine):
    old = out / (abi+'.prg')
    new = out / (abi+'-trial.prg')
    tass = command_tool('ZEROPAGE_64TASS', '64tass', '64tass')
    subprocess.run([compiler, 'compile', source('divide',abi), '-o', old], check=True,
                   capture_output=True, env=dict(os.environ, ZEROPAGE_64TASS=str(tass)))
    def side(path, ext):
        return Path(str(path)+'.'+ext)
    text = side(old,'asm').read_text()
    before = """    asl math_divide_bits
    rol math_divide_bits+1"""
    assert text.count(before)==1
    start=text.index('    ldx math_divide_numerator+1')
    end=text.index('while_0_top:',start)
    text=text[:start]+"""    ldx #0
    stx math_divide_bits
    stx math_divide_bits+1
    stx math_divide_remainder
    lda #16
    sec
    sbc #1
    tay
    iny
    lda math_divide_numerator
    cpy #16
    bcs zeropage_restore_while_0_done_binary
    asl
    asl
    sta math_divide_bits+1
    lda math_divide_numerator
    and #$c0
zeropage_restore_while_0_done_binary:
    sta math_divide_quotient
    lda math_divide_numerator+1
    sta math_divide_quotient+1
    clc
"""+text[end:]
    rotations = "    rol math_divide_quotient\n    rol math_divide_quotient+1"
    latch = "    dey\n    bne while_0_body"
    text = text.replace(rotations+"\n"+latch, latch+"\n"+rotations).replace(before,rotations)
    side(new,'asm').write_text(text)
    subprocess.run([tass, '--m65xx', '--cbm-prg', '-q', '--vice-labels', '-l', side(new,'labels'),
                    '-o', new, side(new,'asm')], check=True)
    before, after = [labels(side(p,'labels')) for p in (old,new)]
    shift = before['math_divide_numerator'] - after['math_divide_numerator']
    assert shift == old.stat().st_size - new.stat().st_size
    data = json.loads(side(old,'zpmap.json').read_text())
    # Preserve section membership for binding, with the new extent
    # of the division engine and relocation of everything after it.
    for s in data['sections']:
        if s['kind']=='code' and s['owner']=='function:math_divide':
            s['labels'].append('zeropage_restore_while_0_done_binary')
            s['size'] -= shift
            s['end'] -= shift
        elif s['start'] and s['start'] >= before['math_divide_numerator']:
            s['start'] -= shift
            s['end'] -= shift
        for sym in s['labels']:
            assert s['start'] <= after[sym] <= s['end']
    side(new,'zpmap.json').write_text(json.dumps(data))
    paired = audit(engine,old,new,out,abi)
    a,b = [measure(lib,machine,abi,p) for p in (old,new)]
    delta = [y['cycles']-x['cycles'] for x,y in zip(a['cases_detail'], b['cases_detail'], strict=True)]
    assert paired['original']['cycles'] == [x['metrics']['cycles'] for x in (a,b)]
    return dict(abi=abi, audit=paired, cases=len(delta), faster=sum(d<0 for d in delta), min_delta=min(delta), max_delta=max(delta),
                peaks=[x['metrics']['peak_hardware_stack_additional_bytes'] for x in (a,b)],
                cycles=[x['metrics']['cycles'] for x in (a,b)],
                prg_bytes=[x['footprint']['prg_bytes'] for x in (a,b)], images=[sha(old),sha(new)])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for flag in ('compiler','output','library'):
        parser.add_argument('--'+flag, type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    common = checker_source()
    driver = DRIVER.read_text()
    engine = checker(args.output.resolve(),common[:common.index('int main(')]+driver)
    lib, machine = make_machine(args.library.resolve())
    try:
        print(json.dumps([trial(lib,machine,args.compiler.resolve(),args.output.resolve(),abi,engine)
                          for abi in ('stack','static')], indent=2))
    finally:
        lib.calibration_destroy(machine)
