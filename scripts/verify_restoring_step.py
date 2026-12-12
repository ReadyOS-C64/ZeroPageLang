"""Bind both division images and audit restoring division loops on Peddle."""
import argparse
import json
import subprocess
from pathlib import Path

from verify_compact_fallthrough import bind, domains
from verify_private_placement import checker, checker_source
from verify_static_calls import ROOT, sha, source

DRIVER = ROOT / 'tests/perf/restoring_step_peddle.cpp'


def plan(images, path):
    a, b = map(bind, images)
    starts = [t[0].index('while_0_top:') for t in (a,b)]
    ends = [t[0].index('while_0_done:') for t in (a,b)]
    countdown = b[0][starts[1]-5:starts[1]] == ['lda #16','sec','sbc #1','tay','iny']
    deferred = countdown or b[0][starts[1]-1] == 'ldy #16'
    in_x = b[0][starts[1]-2:starts[1]] == ['ldx math_divide_remainder+1','ldy #16']
    rotate = countdown and a[0][starts[0]-5:starts[0]] == b[0][starts[1]-5:starts[1]]
    binary = 'zeropage_restore_while_0_done_binary'
    packed = binary in b[2]
    if packed:
        deferred = in_x = countdown = rotate = True
        starts[0] -= 15
        starts[1] -= 22
        assert a[0][starts[0]] == 'ldx math_divide_numerator+1'
        assert b[0][starts[1]] == 'ldx #0'
        assert a[0].count('rol math_divide_quotient') == 1
        assert b[0].count('rol math_divide_quotient') == 2
    elif rotate:
        in_x = True
        starts = [i-5 for i in starts]
        assert 'inc math_divide_quotient' in a[0][starts[0]:ends[0]]
        assert 'inc math_divide_quotient' not in b[0][starts[1]:ends[1]]
        idx = b[0].index('rol math_divide_quotient', starts[1], ends[1])
        assert b[0][idx-4:idx+3] == ['sbc math_divide_denominator+1', 'tax', 'if_1_else:',
                                    'if_1_done:', 'rol math_divide_quotient',
                                    'rol math_divide_quotient+1', 'dey']
    elif countdown:
        assert a[0][starts[0]-2:starts[0]] == ['ldx math_divide_remainder+1','ldy #16']
        assert b[0][starts[1]-6] == 'stx math_divide_remainder+1'
        in_x = True
        starts[0] -= 2
        starts[1] -= 5
    elif deferred:
        assert (a[0][starts[0]-1] == 'ldy #16') == in_x
        starts[0] -= 1 if in_x else 2
        starts[1] -= 2 if in_x else 1
    if deferred:
        ends = [t[0].index('rts', i) for t, i in zip((a,b),ends)]
    assert a[0][:starts[0]] == b[0][:starts[1]] and a[0][ends[0]:] == b[0][ends[1]:]
    offset = ends[0]-ends[1]
    sites = [(pc, b[1][i if i < starts[0] else i-offset])
             for i, pc in a[1].items() if i < starts[0] or i >= ends[0]]
    sites.extend((pc, 0) for i, pc in a[1].items() if starts[0] <= i < ends[0])
    sites.extend((0, pc) for i, pc in b[1].items() if starts[1] <= i < ends[1])
    objects = []
    for x, y in zip(a[3], b[3], strict=True):
        added = []
        if deferred and not in_x and x['owner']=='function:math_divide' and x['kind']=='code':
            added = ['zeropage_restore_while_0_done_'+k for k in ('even','publish')]
        if packed and x['owner']=='function:math_divide' and x['kind']=='code':
            added = [binary]
        assert (x['kind'], x['owner'], sorted(x['labels']+added)) == (y['kind'], y['owner'], sorted(y['labels']))
        if x['kind'] != 'code' and x['size']:
            assert x['size'] == y['size']
            objects.append((x['start'], y['start'], x['size']))
    with path.open('w') as f:
        print(a[2]['benchmark'], int(deferred), int(in_x), int(countdown), int(rotate), int(packed), file=f)
        for index, (_, pcs, syms, _) in enumerate((a,b)):
            print(pcs[starts[index]] if deferred else 0, syms['while_0_top'],
                  pcs[ends[index]] if deferred else syms['while_0_done'],
                  *(syms['math_divide_'+key] for key in ('bits','remainder','quotient','denominator','count')),
                  syms['zeropage_math_tmp'], syms['zeropage_shift_value'], file=f)
        for group in (sites, objects):
            print(len(group), file=f)
            for row in group:
                print(*row, file=f)
    if deferred:
        faults = [('lda #16' if countdown else 'ldy #16',1,0), ('rol math_divide_bits+1',0,0x0e),
                  ('inc math_divide_quotient',0,0xce), ('sty math_divide_count',1,0),
                  ('cmp math_divide_quotient',0,0xcd ^ 0x80), ('sta zeropage_math_tmp',1,0),
                  ('stx zeropage_shift_value+1',1,0), ('sec',0,0x18)]
        if rotate:
            faults[2] = ('rol math_divide_quotient',0,0x0e)
            faults += [('rol math_divide_quotient+1',0,0x0e),
                       ('sbc math_divide_denominator+1',0,0x6d)]
        if packed:
            faults[1] = ('clc',0,0x38)
            faults += [('cpy #16',1,0), ('and #$c0',1,0), ('sta math_divide_bits+1',1,0),
                       ('stx math_divide_bits',1,0), ('sta math_divide_quotient+1',1,0)]
        if in_x:
            faults += [('rol math_divide_remainder',0,0x0e), ('stx math_divide_remainder+1',1,0),
                       ('txa',0,0x98), ('rol',0,0x0a)]
        if countdown:
            faults += [('iny',0,0xe8), ('clv',0,0xea), ('dey',0,0xca), ('sbc #1',1,0)]
    else:
        faults = [('rol math_divide_bits+1',0,0x0e), ('and #$fe',1,0),
                  ('inc math_divide_quotient',0,0xce), ('cmp #0',0,0x49)]
    result = [(b[1][b[0].index(op,starts[1],ends[1])], offset, value)
              for op, offset, value in faults]
    if packed:
        latch = b[0].index('bne while_0_body',starts[1],ends[1])
        for op in ('rol math_divide_quotient', 'rol math_divide_quotient+1'):
            result.append((b[1][b[0].index(op,latch,ends[1])], 0, 0x0e))
    return result


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    for key in ('before','after','output'):
        ap.add_argument('--'+key, type=Path, required=True)
    args = ap.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    src = checker_source()
    engine = checker(out, src[:src.index('int main(')] + DRIVER.read_text())
    rows, adverse = [], {}
    for abi in ('stack', 'static'):
        folder = out/abi
        folder.mkdir(exist_ok=True)
        images = [folder/'before.prg', folder/'after.prg']
        zp = source('divide',abi)
        for compiler, image in zip((args.before,args.after), images):
            subprocess.run([compiler.resolve(), 'compile', zp, '-o', image], check=True, capture_output=True)
        binding = folder/'sites'
        faults = plan(images, binding)
        inputs = list(domains('divide'))
        if int(binding.read_text().splitlines()[0].split()[4]):
            inputs.append(('decimal', [(arg, b'', 0x2c, 247) for arg, *_ in inputs[0][1]]))
        for domain, samples in inputs:
            if domain == 'flags':
                # Exercise each flag/stack combination on different operand pairs.
                grid = list(domains('divide'))[0][1]
                samples = [(grid[(i*997+13)%len(grid)][0], b'' if flags & 8 else grid[(i*997+13)%len(grid)][1],
                            flags, sp) for i, (_, _, flags, sp) in enumerate(samples)]
            data = folder/domain
            with data.open('w') as f:
                for arg, expected, flags, sp in samples:
                    print(int.from_bytes(arg,'little'), int.from_bytes(expected,'little'),
                          len(expected), flags, sp, file=f)
            stats = subprocess.check_output([engine, *images, binding, data], text=True)
            pairs, steps, cuts, old, new, calls, payload = map(int, stats.split())
            assert pairs == len(samples) and old>new and payload == 2*calls
            assert cuts == sum(20 if status & 8 else 32 for _, _, status, _ in samples)
            print(abi, domain, pairs, cuts, old, new, flush=True)
            rows.append(dict(profile='divide', abi=abi, domain=domain, pairs=pairs, cycles=[old,new],
                             paired_steps=steps, iterations=cuts, jsr=calls, return_bytes=payload,
                             image_sha256=list(map(sha,images)), source_sha256=sha(zp),
                             sites_sha256=sha(binding), inputs_sha256=sha(data)))
        adverse[abi] = []
        for at, offset, op in faults:
            bad = folder/'fault.prg'
            raw = bytearray(images[1].read_bytes())
            pos = at-0x801+2+offset
            raw[pos] = op if not offset else raw[pos]^1
            bad.write_bytes(raw)
            q = subprocess.run([engine, images[0], bad, binding, folder/'original'], capture_output=True)
            if q.returncode == 0 and (folder/'decimal').exists():
                q = subprocess.run([engine, images[0], bad, binding, folder/'decimal'], capture_output=True)
            assert q.returncode == 5, (abi, at, offset, op, q.returncode)
            adverse[abi].append(dict(pc=at, offset=offset, changed_byte=raw[pos], rejected=True))
    proof = dict(status='green', rows=rows, adverse=adverse, before_sha256=sha(args.before),
                 after_sha256=sha(args.after), oracle_sha256=sha(out/'check.cpp'),
                 sources={str(p.relative_to(ROOT)):sha(p) for p in
                          (Path(__file__).resolve(), DRIVER, ROOT/'scripts/verify_compact_fallthrough.py')})
    (out/'proof.json').write_text(json.dumps(proof,indent=2)+'\n')


if __name__ == '__main__':
    main()
