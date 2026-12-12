"""Reproduce the R285 startup placement differential on the complete R284 games."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import subprocess

from call_calibration_measure import labels
from run_call_calibration import ROOT, command_tool, sha
from verify_binary_stride import HISTORY, MODES, ORIGIN, read


def build_checker(out):
    # Pin the application oracle, including its case grids, function and IO
    # checks. Replace its R279 scheduling window with the R285 initializer.
    base = HISTORY / 'round279-native.cpp'
    assert sha(base) == '0ab458dad5cfa9e1a2ba3c4f66d4f62421f3363321934b857d2ed20c0efa7696'
    src = base.read_text()
    a = src.index(' std::array<std::pair<unsigned,unsigned>,12> eliminated;')
    b = src.index(' Machine a,b;', a)
    src = src[:a] + ' unsigned temp,game; if(!(plan>>start>>stop>>temp>>game))return 4;\n' + src[b:]
    a = src.index('   if(a.reg.pc==start)')
    b = src.index('   if(!equal()||a.memory', a)
    src = src[:a] + '   if(a.reg.pc==start){if(!initialize())return false;continue;}\n' + src[b:]
    checker = (HISTORY / 'round285-startup.inc').read_text()
    src = src.replace(' auto check=[&]', checker + ' auto check=[&]')
    src = src.replace('scheduled_calls', 'initializers').replace('decimal_real_calls', 'decimal_initializers')
    src = src.replace('removed_binary_payload_writes', 'removed_scratch_writes')
    cpp = out / 'check.cpp'
    cpp.write_text(src)
    oracle = out / 'check'
    peddle = ROOT / 'third_party/peddle'
    subprocess.run([os.environ.get('CXX', 'c++'), '-std=c++20', '-O2', '-I', peddle,
                    '-I', peddle/'Peddle', cpp, *sorted((peddle/'Peddle').glob('*.cpp')),
                    '-o', oracle], check=True)
    return oracle


def bind(name, before, after, plan):
    prior = read(HISTORY / 'round284-selector-register.json')
    source = next(row for row in prior['selectors']['rows'] if row['name'] == name)
    assert sha(ROOT / source['source']) == source['source_sha256']
    assert sha(before) == source['prg_sha256'][1]
    old, new = [labels(Path(str(p) + '.labels')) for p in (before, after)]
    start, stop = old['main'], new.pop('zeropage_resume_init')
    assert (start, stop) == (2061, 2521) and old.keys() == new.keys()
    temp, game = old['zeropage_math_tmp'], old['main_game']
    suffix = [f'zeropage_call_arg_{i}' for i in range(2, 6)]
    moved = {k: [v, new[k]] for k, v in old.items() if v != new[k]}
    base, dest = moved[suffix[0]]
    assert dest == stop-8 and moved == {k: [base+2*i, dest+2*i] for i, k in enumerate(suffix)}
    prev, now = [read(Path(str(p) + '.zpmap.json'))['sections'] for p in (before, after)]
    assert now[3:-1] == prev[1:-1]
    assert now[0] == dict(prev[0], end=dest, size=dest-start, labels=['main'])
    assert now[1] == dict(prev[-1], start=dest, end=stop, size=8, labels=suffix)
    assert now[2] == dict(prev[0], start=stop, size=prev[0]['end']-stop,
                          labels=['zeropage_resume_init', *prev[0]['labels'][1:]])
    assert now[-1] == dict(prev[-1], end=base, size=4, labels=prev[-1]['labels'][:2])
    assert prev[-1]['end'] == base + 8 and prev[-1]['labels'][2:] == suffix

    def word(v):
        return v.to_bytes(2, 'little')

    def stores(lo, hi):
        return b''.join(bytes([0x8d])+word(game+i) for i in range(lo, hi))

    # Reconstruct the exact expected initializer from the field values.
    raw = before.read_bytes()
    expected = bytearray(raw[:-8])
    assert len(expected) == base - ORIGIN + 2 and raw[-8:] == bytes(8)
    body = (bytes.fromhex('a900') + stores(0, 9) + bytes.fromhex('a9ff') + stores(9, 18) +
            bytes.fromhex('a2008a8d') + word(temp) + bytes([0x8e]) + word(temp+1) +
            stores(18, 59) + bytes.fromhex('a901') + stores(59, 60) + bytes([0x8a]) +
            stores(60, 64) + bytes([0x4c]) + word(stop))
    assert len(body) == 211
    expected[start-ORIGIN+2:stop-ORIGIN+2] = body + bytes(stop-start-len(body))

    # Decode the changed recurrence interval on the pinned R284 image.
    # Reuse the R279 plan elsewhere and track every relocated operand.
    lines = (HISTORY / f'round279-{name}.plan').read_text().splitlines()
    count = int(lines[0])
    code, refs = [], []
    widths = {op: n for n, ops in [(1, '18 8a e8'), (2, 'a9 a2 69 b0 f0 90 85 a0 91'),
                                   (3, '8d ae bd 6d 8e 4c ad 20 ac 8c 4e 6e ee')]
              for op in bytes.fromhex(ops)}
    pivot = old['zeropage_loop_inline_drawCell_pixelOffset_8_done']

    def emit(pc, width, owner):
        code.append(f'{pc} {pc} {pc} {width} {owner}')
        k = pc - ORIGIN + 2
        if width != 3:
            return
        at = int.from_bytes(raw[k+1:k+3], 'little')
        if base <= at < base+8:
            assert raw[k] in (0x8c, 0x8d, 0xad)
            expected[k+1:k+3] = word(dest+at-base)
            refs.append(pc)

    for line in lines[1:count+1]:
        _, _, pc, width, owner = map(int, line.split())
        if pc == 65536:
            continue
        if start <= pc < stop:
            code.append(f'{pc} {pc} 65536 {width} {owner}')
            if pc == start:
                pos = 0
                while pos < len(body):
                    n = widths[body[pos]]
                    code.append(f'{65536+pc+pos} 65536 {pc+pos} {n} {owner}')
                    pos += n
                assert pos == len(body)
        elif pivot-65 <= pc < pivot+100:
            if pc == pivot-65:
                while pc < pivot+100:
                    op = raw[pc-ORIGIN+2]
                    if op == 0xea:
                        pc += 1
                        continue
                    emit(pc, widths[op], owner)
                    pc += widths[op]
                assert pc == pivot+100
        else:
            emit(pc, width, owner)
    assert len(refs) == 22 and after.read_bytes() == expected
    placement = read(HISTORY / 'round280-constant-placement.json')
    moves = dict(next(r for r in placement['placements']['rows'] if r['name'] == name)['moved'].values())
    size = int(lines[count+1])
    objects = []
    for line in lines[count+2:count+2+size]:
        left, right, n = map(int, line.split())
        assert left == right
        if left == base-4:
            assert n == 12
            objects.extend([f'{left} {left} 4', f'{base} {dest} 8'])
        else:
            addr = moves.get(right, right)
            objects.append(f'{addr} {addr} {n}')
    assert len(objects) == size+1
    assert sum(int(obj.split()[0]) in moves.values() for obj in objects) == 2
    result = [str(len(code)), *code, str(len(objects)), *objects,
              *lines[count+2+size:-14], f'{start} {stop} {temp} {game}']
    plan.write_text('\n'.join(result) + '\n')
    return dict(name=name, source=source['source'], source_sha256=source['source_sha256'],
                prg_sha256=[sha(before), sha(after)], start=start, stop=stop, moved=moved,
                references=refs, plan_sha256=sha(plan))


def adverse(oracle, out, bindings):
    folder = out / 'adverse'
    folder.mkdir(exist_ok=True)
    rows = []
    for index, binding in enumerate(bindings, 39):
        before, after = [out / f'{p}-emissions/{index}/workload.prg' for p in ('before', 'after')]
        name = binding['name']
        faults = [('initial zero', 1), ('first cell', 3), ('moves', 30), ('high byte', 59),
                  ('scratch low', 62), ('scratch high', 65), ('history', 68),
                  ('turn', 191), ('last store', 206), ('jump', 209)]
        faults.extend((f'argument {pc}', pc+1-binding['start']) for pc in binding['references'][:8])
        for kind, pos in faults:
            raw = bytearray(after.read_bytes())
            offset = binding['start'] - ORIGIN + 2 + pos
            raw[offset] ^= 1
            damaged = folder / f'{name}-{kind}.prg'
            damaged.write_bytes(raw)
            proc = subprocess.run([oracle, before, damaged, out / f'{name}.plan',
                                   'startup' if kind.startswith('argument') else 'grid'],
                                  capture_output=True, text=True)
            assert proc.returncode == 5 and 'native failure' in proc.stderr, (kind, proc.stderr)
            rows.append(dict(name=name, case=kind, pc=binding['start'] + pos,
                             sha256=sha(damaged), exit=proc.returncode))
    proof = dict(status='green', rejected=len(rows), rows=rows)
    (folder / 'proof.json').write_text(json.dumps(proof, indent=2) + '\n')


def main():
    if not __debug__:
        raise RuntimeError('run Python with assertions enabled')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--before', type=Path, help='R284 compiler')
    parser.add_argument('--after', type=Path, help='R285 compiler')
    args = parser.parse_args()
    out = args.output
    out.mkdir(exist_ok=True, parents=True)
    oracle = build_checker(out)
    if bool(args.before) != bool(args.after):
        parser.error('provide both compilers or use existing emissions')
    if args.before:
        env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
        for entry in read(HISTORY / 'round284-selector-register.json')['discovery'][39:]:
            for phase, compiler in [('before', args.before), ('after', args.after)]:
                dest = out / (phase + '-emissions') / str(entry['index']) / 'workload.prg'
                dest.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run([compiler.resolve(), 'compile', ROOT / entry['source'], '-o', dest],
                               env=env, check=True, capture_output=True)
    prior = read(HISTORY / 'round284-selector-register.json')['native']['rows']
    jobs, bindings = [], []
    for name, index in [('original', 39), ('idiomatic', 40)]:
        before, after = [out / f'{phase}-emissions/{index}/workload.prg' for phase in ('before', 'after')]
        plan = out / f'{name}.plan'
        binding = bind(name, before, after, plan)
        grid = subprocess.run([oracle, before, after, plan, 'grid'], capture_output=True,
                              text=True, check=True)
        assert json.loads(grid.stdout) == dict(status='green', cases=256*64, decimal=256*32)
        binding['startup_grid_cases'] = 256*64
        bindings.append(binding)
        jobs.extend((name, mode, before, after, plan) for mode in MODES)
    (out / 'source-binding-proof.json').write_text(json.dumps(dict(status='green', rows=bindings), indent=2)+'\n')

    adverse(oracle, out, bindings)

    def run(job):
        name, mode, before, after, plan = job
        path = out / f'native-{name}-{mode}.log'
        with path.open('w') as log:
            subprocess.run([oracle, before, after, plan, mode], stdout=log, stderr=log, check=True)
        row = read(path)
        old = next(v for v in prior if v['mode'] == mode and v['name'] == name)
        assert row['status'] == 'green' and row['pairs'] == old['pairs']
        assert row['regressions'] == 0
        assert row['cycles'][0] == old['cycles'][1]
        expected = row['pairs'] if mode in ('startup', 'keys') else 0
        assert row['initializers'] == expected and row['decimal_initializers'] == 0
        assert row['removed_scratch_writes'] == 38 * expected
        assert row['cycles'][0] - row['cycles'][1] == 305 * expected
        assert not row['changed_raw_hardware_bytes_with_actual_call_provenance']
        for key in ('hardware_peak', 'real_jsrs', 'board_oracles', 'source_cuts', 'formal_bytes',
                    'source_masks', 'validated_return_payload_bytes'):
            assert row[key][0] == row[key][1] == old[key][1]
        print(name, mode, row['pairs'], row['cycles'], flush=True)
        return dict(name=name, mode=mode, log=str(path), **row)

    with ThreadPoolExecutor(max_workers=2) as pool:
        rows = list(pool.map(run, jobs))
    pairs = sum(r['pairs'] for r in rows)
    assert pairs == 1656358
    proof = dict(status='green', pairs=pairs, engine_sha256=sha(oracle), rows=rows,
                 engine_source_sha256=sha(out / 'check.cpp'),
                 method='R284 application lockstep outside a paired entry initializer. Require '
                        'all 64 user stores and both initial temporary writes in order, '
                        'identical CPU, exactly 305 cycles saved and 22 relocated operands.')
    (out / 'native-proof.json').write_text(json.dumps(proof, indent=2)+'\n')


if __name__ == '__main__':
    main()
