"""Bind both division images and audit private shift operations on Peddle."""
import argparse
import json
import subprocess
from pathlib import Path

from verify_compact_fallthrough import bind, domains
from verify_private_placement import checker, checker_source
from verify_static_calls import ROOT, sha, source

DRIVER = ROOT / 'tests/perf/private_shifts_peddle.cpp'


def plan(images, path):
    a, b = map(bind, images)
    words = ['math_divide_bits', 'math_divide_quotient']
    expected = []
    for w in words:
        expected.extend([f'ldx {w}+1', f'lda {w}', 'asl', 'tay', 'txa', 'rol', 'tax', 'tya',
                         'stx zeropage_shift_value+1', f'sta {w}', f'stx {w}+1'])
    replacement = [op for w in words for op in
                   (f'asl {w}', f'rol {w}+1', f'ldx {w}+1', 'stx zeropage_shift_value+1')]
    replacement.extend(['lda math_divide_quotient', 'tay'])
    start = b[0].index(replacement[0])
    assert a[0][start:start+22] == expected
    assert b[0] == a[0][:start] + replacement + a[0][start+22:]
    sites = []
    for i, pc in a[1].items():
        other = 0 if start <= i < start+22 else b[1][i if i < start else i-12]
        sites.append((pc, other))
    sites.extend((0, b[1][i]) for i in range(start, start+10))
    objects = []
    for x, y in zip(a[3], b[3], strict=True):
        assert (x['kind'], x['owner'], x['labels']) == (y['kind'], y['owner'], y['labels'])
        if x['kind'] != 'code' and x['size']:
            assert x['size'] == y['size']
            objects.append((x['start'], y['start'], x['size']))
    with path.open('w') as f:
        print(a[2]['benchmark'], file=f)
        for _, pcs, syms, _ in (a,b):
            print(pcs[start], *(syms[w] for w in words), syms['zeropage_shift_value']+1, file=f)
        for group in (sites, objects):
            print(len(group), file=f)
            for row in group:
                print(*row, file=f)
    return [b[1][start+i] for i in (0, 5, 7, 9)]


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
        for domain, samples in domains('divide'):
            data = folder/domain
            with data.open('w') as f:
                for arg, expected, flags, sp in samples:
                    print(int.from_bytes(arg,'little'), int.from_bytes(expected,'little'),
                          len(expected), flags, sp, file=f)
            stats = subprocess.check_output([engine, *images, binding, data], text=True)
            pairs, steps, cuts, old, new, calls, payload = map(int, stats.split())
            assert pairs == len(samples) and old-new == 18*cuts and payload == 2*calls
            if domain == 'original':
                assert cuts == 32*pairs
            print(abi, domain, pairs, cuts, old, new, flush=True)
            rows.append(dict(profile='divide', abi=abi, domain=domain, pairs=pairs, cycles=[old,new],
                             paired_steps=steps, shift_pairs=cuts, jsr=calls, return_bytes=payload,
                             image_sha256=list(map(sha,images)), source_sha256=sha(zp),
                             sites_sha256=sha(binding), inputs_sha256=sha(data)))
        adverse[abi] = []
        for at, offset, op in zip(faults, (0,0,1,0), (0x4e,0x0e,0,0xea)):
            bad = folder/'fault.prg'
            raw = bytearray(images[1].read_bytes())
            pos = at-0x801+2+offset
            raw[pos] = op if not offset else raw[pos]^1
            bad.write_bytes(raw)
            q = subprocess.run([engine, images[0], bad, binding, folder/'original'], capture_output=True)
            assert q.returncode == 5
            adverse[abi].append(dict(pc=at, offset=offset, changed_byte=raw[pos], rejected=True))
    proof = dict(status='green', rows=rows, adverse=adverse, before_sha256=sha(args.before),
                 after_sha256=sha(args.after), oracle_sha256=sha(out/'check.cpp'),
                 sources={str(p.relative_to(ROOT)):sha(p) for p in
                          (Path(__file__).resolve(), DRIVER, ROOT/'scripts/verify_compact_fallthrough.py')})
    (out/'proof.json').write_text(json.dumps(proof,indent=2)+'\n')


if __name__ == '__main__':
    main()
