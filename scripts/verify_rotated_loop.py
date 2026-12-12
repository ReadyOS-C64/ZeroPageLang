"""Reproduce the R287 binary loop differential on the complete R286 games."""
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
    # checks. Replace its R279 scheduling window with the R287 loop window.
    base = HISTORY / 'round279-native.cpp'
    assert sha(base) == '0ab458dad5cfa9e1a2ba3c4f66d4f62421f3363321934b857d2ed20c0efa7696'
    src = base.read_text()
    a = src.index(' std::array<std::pair<unsigned,unsigned>,12> eliminated;')
    b = src.index(' Machine a,b;', a)
    src = src[:a] + ' unsigned fast,formal,state,output,counter,maskLow,maskHigh,color; if(!(plan>>start>>stop>>fast>>formal>>state>>output>>counter>>maskLow>>maskHigh>>color))return 4;\n' + src[b:]
    a = src.index('   if(a.reg.pc==start)')
    b = src.index('   if(!equal()||a.memory', a)
    src = src[:a] + '   if(a.reg.pc==start){if(!rotate())return false;continue;}\n' + src[b:]
    checker = (HISTORY / 'round287-rotate.inc').read_text()
    src = src.replace(' auto check=[&]', checker + ' auto check=[&]')
    src = src.replace('scheduled_calls', 'binary_cells').replace('decimal_real_calls', 'filled_pixels')
    src = src.replace('removed_binary_payload_writes', 'removed_reads')
    cpp = out / 'check.cpp'
    cpp.write_text(src)
    oracle = out / 'check'
    peddle = ROOT / 'third_party/peddle'
    subprocess.run([os.environ.get('CXX', 'c++'), '-std=c++20', '-O2', '-I', peddle,
                    '-I', peddle/'Peddle', cpp, *sorted((peddle/'Peddle').glob('*.cpp')),
                    '-o', oracle], check=True)
    return oracle


def bind(name, before, after, plan):
    prior = read(HISTORY / 'round286-stride-index.json')
    source = next(row for row in prior['indices']['rows'] if row['name'] == name)
    assert sha(ROOT / source['source']) == source['source_sha256']
    assert sha(before) == source['prg_sha256'][1]
    old, new = [labels(Path(str(p) + '.labels')) for p in (before, after)]
    prefix = 'zeropage_loop_inline_drawCell_pixelOffset_8_'
    pivot = old[prefix+'done']
    start, stop = pivot-8, old['for_8_done']
    fast = new[prefix+'rotate']
    extra = [prefix+k for k in ('rotate', 'high', 'binary', 'set', 'next')]
    assert [new.pop(k) for k in extra] == [fast+v for v in (0, 19, 22, 68, 87)]
    assert old == new and fast == 0x900 and old[prefix+'entry'] == start-51
    prev, now = [read(Path(str(p) + '.zpmap.json'))['sections'] for p in (before, after)]
    assert prev[1:] == now[2:]
    assert now[0] == dict(prev[0], end=fast, size=fast-prev[0]['start'])
    assert now[1] == dict(prev[0], owner='compiler:rotate_drawCell', start=fast,
                          size=prev[0]['end']-fast, labels=extra)
    probe = next(r for r in read(HISTORY / 'round287-probes.json')['probes']
                 if r['variant'] == 'rotated' and r['name'] == name)
    assert [sha(before), sha(after)] == probe['prg_sha256']
    raw = before.read_bytes()
    expected = bytearray(raw)
    i = fast-ORIGIN+2
    assert raw[i:i+100] == bytes(100)
    expected[i:i+100] = after.read_bytes()[i:i+100]
    for pc in (start-22, start):
        k = pc-ORIGIN+2
        assert raw[k] == 0x4c and raw[k+1:k+3] == (pivot+3).to_bytes(2, 'little')
        expected[k+1:k+3] = (fast+22).to_bytes(2, 'little')
    assert after.read_bytes() == expected
    formal, state, output = write_plan(name, old, raw, expected, fast, pivot, start, stop, plan)
    return dict(name=name, source=source['source'], source_sha256=source['source_sha256'],
                prg_sha256=[sha(before), sha(after)], start=start, stop=stop, fast=fast,
                formal=formal, state=state, output=output, plan_sha256=sha(plan))


def write_plan(name, old, raw, expected, fast, pivot, start, stop, plan):
    """Recover both instruction maps for the R287 rotation differential."""
    counter = old['drawCell_for_8_index']
    lo, hi = [old['zeropage_loop_mask_drawCell_8_'+k] for k in ('low','high')]
    color = old['drawCell_chosen_color']
    # Decode the unchanged main and recurrence intervals at R286 PCs.
    main, resume = old['main'], old['zeropage_resume_init']
    body = raw[main-ORIGIN+2:main-ORIGIN+2+211]
    base, dest = old['zeropage_call_arg_0']+4, old['zeropage_call_arg_2']
    formal = old['pixelOffset_pixel']
    state, output = old['pixelOffset_offset'], old['drawCell_offset']
    lines = (HISTORY / f'round279-{name}.plan').read_text().splitlines()
    count = int(lines[0])
    code = []
    widths = {op: n for n, ops in [(1, '18 8a e8 a8'), (2, 'a9 a2 69 b0 f0 90 85 a0 91 c9'),
                                   (3, '8d ae bd b9 6d 8e 4c ad 20 ac 8c 4e 6e ee')]
              for op in bytes.fromhex(ops)}

    def emit(pc, width, owner):
        code.append(f'{pc} {pc} {pc} {width} {owner}')

    for line in lines[1:count+1]:
        _, _, pc, width, owner = map(int, line.split())
        if pc == 65536:
            continue
        if main <= pc < resume:
            if pc == main:
                pos = 0
                while pos < len(body):
                    n = widths[body[pos]]
                    emit(pc+pos, n, owner)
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
    pc = fast
    while pc < fast + 100:
        n = widths[expected[pc-ORIGIN+2]]
        code.append(f'{65536+pc} 65536 {pc} {n} 23')
        pc += n
    assert pc == fast + 100
    placement = read(HISTORY / 'round280-constant-placement.json')
    moves = dict(next(r for r in placement['placements']['rows'] if r['name'] == name)['moved'].values())
    size = int(lines[count+1])
    objects = []
    for line in lines[count+2:count+2+size]:
        left, right, n = map(int, line.split())
        assert left == right
        if left == base-4:
            assert n == 12
            objects.extend([f'{left} {left} 4', f'{dest} {dest} 8'])
        else:
            addr = moves.get(right, right)
            objects.append(f'{addr} {addr} {n}')
    assert len(objects) == size+1
    assert sum(int(obj.split()[0]) in moves.values() for obj in objects) == 2
    result = [str(len(code)), *code, str(len(objects)), *objects,
              *lines[count+2+size:-14], f'{start} {stop} {fast} {formal} {state} {output} {counter} {lo} {hi} {color}']
    plan.write_text('\n'.join(result) + '\n')
    return formal, state, output


def adverse(oracle, out, bindings):
    folder = out / 'adverse'
    folder.mkdir(exist_ok=True)
    rows = []
    for index, binding in enumerate(bindings, 39):
        before, after = [out / f'{p}-emissions/{index}/workload.prg' for p in ('before', 'after')]
        name = binding['name']
        faults = [('capture', 1), ('formal', 4), ('stride', 8), ('state', 11),
                  ('carry', 16), ('publish', 20), ('low', 23), ('high', 26),
                  ('selector', 32), ('mask', 35), ('pointer', 41), ('y', 43),
                  ('predicate', 45), ('empty screen', 48), ('empty char', 52),
                  ('empty color', 62), ('filled screen', 69), ('filled char', 73),
                  ('filled color', 83), ('counter', 88), ('count', 94), ('exit', 98)]
        for kind, pos in faults:
            raw = bytearray(after.read_bytes())
            offset = binding['fast'] - ORIGIN + 2 + pos
            raw[offset] ^= 1
            damaged = folder / f'{name}-{kind}.prg'
            damaged.write_bytes(raw)
            proc = subprocess.run([oracle, before, damaged, out / f'{name}.plan',
                                   'grid'],
                                  capture_output=True, text=True)
            assert proc.returncode == 5 and 'native failure' in proc.stderr, (kind, proc.stderr)
            rows.append(dict(name=name, case=kind, pc=binding['fast'] + pos,
                             sha256=sha(damaged), exit=proc.returncode))
    proof = dict(status='green', rejected=len(rows), rows=rows)
    (folder / 'proof.json').write_text(json.dumps(proof, indent=2) + '\n')


def main():
    if not __debug__:
        raise RuntimeError('run Python with assertions enabled')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--before', type=Path, help='R286 compiler')
    parser.add_argument('--after', type=Path, help='R287 compiler')
    args = parser.parse_args()
    out = args.output
    out.mkdir(exist_ok=True, parents=True)
    oracle = build_checker(out)
    if bool(args.before) != bool(args.after):
        parser.error('provide both compilers or use existing emissions')
    if args.before:
        env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
        for entry in read(HISTORY / 'round286-stride-index.json')['discovery'][39:]:
            for phase, compiler in [('before', args.before), ('after', args.after)]:
                dest = out / (phase + '-emissions') / str(entry['index']) / 'workload.prg'
                dest.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run([compiler.resolve(), 'compile', ROOT / entry['source'], '-o', dest],
                               env=env, check=True, capture_output=True)
    prior = read(HISTORY / 'round286-stride-index.json')['native']['rows']
    jobs, bindings = [], []
    for name, index in [('original', 39), ('idiomatic', 40)]:
        before, after = [out / f'{phase}-emissions/{index}/workload.prg' for phase in ('before', 'after')]
        plan = out / f'{name}.plan'
        binding = bind(name, before, after, plan)
        grid = subprocess.run([oracle, before, after, plan, 'grid'], capture_output=True,
                              text=True, check=True)
        assert json.loads(grid.stdout) == dict(status='green', cases=512*64)
        binding['loop_grid_cases'] = 512*64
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
        expected = row['pairs']//2 if mode == 'cell' else 9 * row['board_oracles'][0]
        assert row['binary_cells'] == expected and row['removed_reads'] == 25*expected
        probe = next(r for r in read(HISTORY / 'round287-probes.json')['rows']
                     if r['mode'] == mode and r['name'] == name)
        assert row['cycles'] == probe['cycles']
        assert row['cycles'][0]-row['cycles'][1] == 217*expected+6*row['filled_pixels']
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
                 method='Lockstep outside the binary loop including real decimal calls. '
                        'Compare ordered RAM and IO effects per pixel, two source boundaries, '
                        'CPU after the mask and at exit, and 25 removed reads per binary cell.')
    (out / 'native-proof.json').write_text(json.dumps(proof, indent=2)+'\n')


if __name__ == '__main__':
    main()
