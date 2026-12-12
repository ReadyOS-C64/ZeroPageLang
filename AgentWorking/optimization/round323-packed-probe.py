"""Measure packing quotient and dividend bits in a single private word."""
import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'scripts'))
from call_calibration_measure import labels, make_machine, run_workload
from verify_compact_fallthrough import bind, domains
from verify_private_placement import checker, checker_source
from verify_static_calls import cases, command_tool, sha, source


def measure(lib, machine, abi, path):
    stack = dict(base=0xc8f9, capacity=256, zp_sp=0xe0, zp_fp=0xe2) if abi == 'stack' else None
    request = dict(compiler='zeropage-divide-'+abi, workload='divide', artifact=str(path),
                   files={'workload.prg':sha(path)}, software_stack=stack)
    return run_workload(lib, machine, request, case_source=cases, required_inputs=lambda w,c:range(4))


def audit(engine, old, new, out, abi):
    # Bind every instruction using actual assembler PCs. The only
    # differences are within the private restoring loop.
    bindings = [bind(p) for p in (old, new)]
    data = []
    for a, b in zip(bindings[0][3], bindings[1][3], strict=True):
        assert (a['owner'],a['kind'],a['labels']) == (b['owner'],b['kind'],b['labels'])
        if a['kind'] != 'code' and a['size']:
            assert a['size'] == b['size']
            data.append((a['start'],b['start'],a['size']))
    start = [b[0].index('while_0_top:') - n for b,n in zip(bindings,(15,15))]
    end = [b[0].index('rts',i) for b,i in zip(bindings,start)]
    assert bindings[0][0][:start[0]] == bindings[1][0][:start[1]]
    assert bindings[0][0][end[0]:] == bindings[1][0][end[1]:]
    sites = [(pc,bindings[1][1][i if i < start[0] else i+end[1]-end[0]])
             for i,pc in bindings[0][1].items() if i < start[0] or i >= end[0]]
    for j,b in enumerate(bindings):
        sites.extend((0,pc) if j else (pc,0) for i,pc in b[1].items() if start[j]<=i<end[j])
    plan = out/(abi+'.plan')
    with plan.open('w') as f:
        print(bindings[0][2]['benchmark'], 1, 1, 1, 1, file=f)
        for i,(_,pc,syms,_) in enumerate(bindings):
            print(pc[start[i]], syms['while_0_top'], pc[end[i]],
                  *(syms['math_divide_'+k] for k in ('bits','remainder','quotient','denominator','count')),
                  syms['zeropage_math_tmp'], syms['zeropage_shift_value'], file=f)
        for items in (sites, data):
            print(len(items),file=f)
            for item in items:
                print(*item,file=f)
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
    # Initialize the packed quotient directly. The low bits word is
    # always zero on return, even when decimal mode stops after 10 bits.
    text = text.replace("    sta math_divide_bits\n    stx math_divide_bits+1","    sta math_divide_quotient\n    stx math_divide_quotient+1")
    text = text.replace("    txa\n    sta math_divide_quotient\n    stx math_divide_quotient+1", "    txa\n    sta math_divide_bits")
    text = text.replace(before, "    lda math_divide_quotient+1\n    asl")
    text = text.replace("    iny\nwhile_0_top:", "    iny\n    sty math_divide_count\nwhile_0_top:")
    text = text.replace("    sty math_divide_count\n    lda math_divide_quotient", """    tya
    ldx math_divide_count
    cpx #16
    bcs packed_publish
    lda math_divide_quotient+1
    and #$03
    sta math_divide_quotient+1
    lda math_divide_numerator
    asl
    asl
packed_publish:
    sta math_divide_bits+1
    sty math_divide_count
    lda math_divide_quotient""")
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
    driver = (Path(__file__).resolve().parents[2]/'tests/perf/restoring_step_peddle.cpp').read_text()
    # Model the relation to both original words at every back edge.
    driver = driver[:driver.index('            if (deferred && a.reg.pc == s[0].entry)')] + """
            if (a.reg.pc == s[0].entry) {
                if (b.reg.pc!=s[1].entry || a.cpu()!=b.cpu()) return 5;
                for (unsigned i=0;i<15;++i)
                    if (!a.step() || !b.step() || !a.io.empty() || !b.io.empty()) return 5;
                if (a.reg.pc!=s[0].top || b.reg.pc!=s[1].top || a.cpu()!=b.cpu() ||
                    b.word(s[1].q)!=a.word(s[0].bits) || b.memory[s[1].counter]!=a.reg.y) return 5;
            }
""" + driver[driver.index('            if (a.reg.pc == s[0].top)'):]
    driver = driver.replace("m.word(bits)!=((v<<1)&65535)", "(!m.phase && m.word(bits)!=((v<<1)&65535))")
    driver = driver.replace("if (!(oldP&8))", "if (!m.phase && !(oldP&8))")
    driver = driver.replace("if (rotate) subtractions", """if (!exit && (b.word(s[1].q)!=(a.word(s[0].bits)|a.word(s[0].q)) ||
                    (a.word(s[0].bits)&a.word(s[0].q)) || b.memory[s[1].bits]!=0 ||
                    b.memory[s[1].counter]!=((flags&8) ? 10 : 16))) return 5;
                if (rotate) subtractions""")
    driver = driver.replace("if (inX && !countdown && !exit", """if (!exit && (at==s[0].bits || at==s[0].bits+1 || at==s[0].q || at==s[0].q+1 || at==s[0].counter)) continue;
                    if (inX && !countdown && !exit""")
    driver = driver.replace("ca != cb + 6*subtractions", "ca < cb")
    engine = checker(args.output.resolve(),common[:common.index('int main(')]+driver)
    lib, machine = make_machine(args.library.resolve())
    try:
        print(json.dumps([trial(lib,machine,args.compiler.resolve(),args.output.resolve(),abi,engine)
                          for abi in ('stack','static')], indent=2))
    finally:
        lib.calibration_destroy(machine)
