"""Check R290 screen clearing against R289 at every write and return."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import subprocess

from call_calibration_measure import labels
from run_call_calibration import ROOT, command_tool, sha
from verify_binary_stride import HISTORY, MODES, ORIGIN, read
from verify_rotated_loop import write_plan


def checker(out):
    base = HISTORY / 'round279-native.cpp'
    assert sha(base) == '0ab458dad5cfa9e1a2ba3c4f66d4f62421f3363321934b857d2ed20c0efa7696'
    src = base.read_text()
    first = src.index(' std::array<std::pair<unsigned,unsigned>,12> eliminated;')
    end = src.index(' Machine a,b;', first)
    src = src[:first] + ' if(!(plan>>start>>stop))return 4;\n' + src[end:]
    first = src.index('   if(a.reg.pc==start)')
    end = src.index('   if(!equal()||a.memory', first)
    src = src[:first] + (HISTORY/'round290-clear.inc').read_text() + src[end:]
    src = src.replace('scheduled_calls', 'clears').replace('removed_binary_payload_writes', 'screen_stores')
    # R287 checked the two inlined glyph boundaries inside its
    # differential loop. Both sides now run that same binary path.
    src = src.replace('if(a.reg.pc==p.inlineAt[0]||a.reg.pc==p.inlineEnd[0])',
                      'if(a.reg.pc==p.inlineAt[0]||a.reg.pc==p.inlineEnd[0]||'
                      'a.reg.pc==stop-100+34||a.reg.pc==stop-100+40)')
    cpp = out / 'check.cpp'
    cpp.write_text(src)
    engine = out / 'check'
    peddle = ROOT / 'third_party/peddle'
    subprocess.run([os.environ.get('CXX', 'c++'), '-std=c++20', '-O2', '-I', peddle,
                    '-I', peddle/'Peddle', cpp, *sorted((peddle/'Peddle').glob('*.cpp')),
                    '-o', engine], check=True)
    return engine


def bind(name, before, after, plan, prior):
    source = next(r for r in prior['loops']['rows'] if r['name'] == name)
    assert sha(ROOT/source['source']) == source['source_sha256']
    assert sha(before) == source['prg_sha256'][1]
    old, new = [labels(Path(str(p)+'.labels')) for p in (before, after)]
    target = new.pop('zeropage_clear_unrolled')
    assert old == new and target == source['fast'] + 100
    patch = old['clearScreenLoop']
    prev, now = [read(Path(str(p)+'.zpmap.json'))['sections'] for p in (before, after)]
    assert prev[:1] == now[:1] and prev[2:] == now[3:]
    assert now[1] == dict(prev[1], end=target, size=100)
    assert now[2] == dict(prev[1], owner='compiler:clear_unrolled', start=target,
                          size=109, labels=['zeropage_clear_unrolled'])
    raw = before.read_bytes()
    expected = bytearray(raw)
    body = bytes.fromhex('9d0004 9d0005 9d0006 9de806 e8')
    i, j = (pc-ORIGIN+2 for pc in (target, patch))
    assert raw[i:i+109] == bytes(109)
    assert raw[j:j+16] == body + bytes.fromhex('d0 f1 60')
    expected[j:j+3] = b'\x4c' + target.to_bytes(2, 'little')
    expected[i:i+107] = body*8 + bytes.fromhex('d0 96 60')
    assert after.read_bytes() == expected

    # Reconstruct the pinned R287 plan and use its post-rotation PCs
    # on both sides. The subsequent two rounds left the games intact.
    write_plan(name, old, raw, raw, source['fast'], source['start']+8,
               source['start'], source['stop'], plan)
    assert sha(plan) == source['plan_sha256']
    lines = plan.read_text().splitlines()
    count = int(lines[0])
    code = []
    for line in lines[1:count+1]:
        _, _, pc, width, owner = map(int, line.split())
        assert pc != 65536
        code.append(f'{pc} {pc} {pc} {width} {owner}')
    pc = target
    for width in [3, 3, 3, 3, 1]*8 + [2, 1]:
        code.append(f'{pc} 65536 {pc} {width} 31')
        pc += width
    assert pc == target + 107
    plan.write_text('\n'.join([str(len(code)), *code, *lines[count+1:-1], f'{patch} {target}'])+'\n')
    return dict(name=name, source=source['source'], source_sha256=source['source_sha256'],
                prg_sha256=[sha(before), sha(after)], patch=patch, target=target, plan_sha256=sha(plan))


def main():
    if not __debug__:
        raise RuntimeError('requires Python assertions')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--before', type=Path)
    parser.add_argument('--after', type=Path)
    args = parser.parse_args()
    if bool(args.before) != bool(args.after):
        parser.error('provide both compilers or use existing emissions')
    out = args.output
    out.mkdir(exist_ok=True, parents=True)
    oracle = checker(out)
    prior = read(HISTORY / 'round287-rotated-loop.json')
    jobs, bindings, faults = [], [], []
    for index, name in enumerate(('original', 'idiomatic'), 39):
        before, after = [out/f'{phase}-emissions/{index}/workload.prg' for phase in ('before', 'after')]
        if args.before:
            env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
            for compiler, dest in [(args.before, before), (args.after, after)]:
                dest.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run([compiler.resolve(), 'compile', ROOT/prior['discovery'][index]['source'],
                                '-o', dest], env=env, check=True, capture_output=True)
        plan = out/f'{name}.plan'
        binding = bind(name, before, after, plan, prior)
        bindings.append(binding)
        target = binding['target']
        for pc in [binding['patch']+1, *(target+13*i+1 for i in range(8)),
                   target+103, target+105, target+106]:
            raw = bytearray(after.read_bytes())
            raw[pc-ORIGIN+2] ^= 2 if pc == target+103 else 1
            damaged = out/'damaged.prg'
            damaged.write_bytes(raw)
            q = subprocess.run([oracle, before, damaged, plan, 'startup'], capture_output=True, text=True)
            assert q.returncode == 5 and 'native failure' in q.stderr, (pc, q.stderr)
            faults.append(dict(name=name, pc=pc))
        jobs.extend((name, mode, before, after, plan) for mode in MODES)

    def run(job):
        name, mode, before, after, plan = job
        path = out/f'native-{name}-{mode}.log'
        with path.open('w') as log:
            subprocess.run([oracle, before, after, plan, mode], stdout=log, stderr=log, check=True)
        row = read(path)
        old = next(v for v in prior['native']['rows'] if v['mode'] == mode and v['name'] == name)
        assert row['status'] == 'green' and row['pairs'] == old['pairs']
        assert row['regressions'] == 0 and row['cycles'][0] == old['cycles'][1]
        clears = row['board_oracles'][0] if mode in ('startup', 'keys') else 0
        assert row['clears'] == clears and row['screen_stores'] == 1024*clears
        assert row['cycles'][0]-row['cycles'][1] == 669*clears
        assert not row['changed_raw_hardware_bytes_with_actual_call_provenance']
        for key in ('hardware_peak', 'real_jsrs', 'board_oracles', 'source_cuts', 'formal_bytes',
                    'source_masks', 'validated_return_payload_bytes'):
            assert row[key][0] == row[key][1] == old[key][1]
        print(name, mode, row['pairs'], row['cycles'], flush=True)
        del row['decimal_real_calls']
        return dict(name=name, mode=mode, **row)

    with ThreadPoolExecutor(max_workers=2) as pool:
        rows = list(pool.map(run, jobs))
    pairs = sum(r['pairs'] for r in rows)
    assert pairs == 1656358
    proof = dict(status='green', pairs=pairs, rows=rows, bindings=bindings, faults=faults,
                 engine_source_sha256=sha(out/'check.cpp'))
    (out/'native-proof.json').write_text(json.dumps(proof, indent=2)+'\n')


if __name__ == '__main__':
    main()
