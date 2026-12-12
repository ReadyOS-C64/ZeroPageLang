"""Reproduce the R286 stride index differential on the complete R285 games."""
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
    # checks. Replace its R279 scheduling window with the R286 index window.
    base = HISTORY / 'round279-native.cpp'
    assert sha(base) == '0ab458dad5cfa9e1a2ba3c4f66d4f62421f3363321934b857d2ed20c0efa7696'
    src = base.read_text()
    a = src.index(' std::array<std::pair<unsigned,unsigned>,12> eliminated;')
    b = src.index(' Machine a,b;', a)
    src = src[:a] + ' unsigned capture,formal,state,output; if(!(plan>>start>>stop>>capture>>formal>>state>>output))return 4;\n' + src[b:]
    a = src.index('   if(a.reg.pc==start)')
    b = src.index('   if(!equal()||a.memory', a)
    src = src[:a] + '   if((a.reg.pc==start && !(a.getP()&8)) || a.reg.pc==stop-18){if(!forward())return false;continue;}\n' + src[b:]
    checker = (HISTORY / 'round286-index.inc').read_text()
    src = src.replace(' auto check=[&]', checker + ' auto check=[&]')
    src = src.replace('scheduled_calls', 'indices').replace('decimal_real_calls', 'decimal_indices')
    src = src.replace('removed_binary_payload_writes', 'removed_index_reads')
    cpp = out / 'check.cpp'
    cpp.write_text(src)
    oracle = out / 'check'
    peddle = ROOT / 'third_party/peddle'
    subprocess.run([os.environ.get('CXX', 'c++'), '-std=c++20', '-O2', '-I', peddle,
                    '-I', peddle/'Peddle', cpp, *sorted((peddle/'Peddle').glob('*.cpp')),
                    '-o', oracle], check=True)
    return oracle


def bind(name, before, after, plan):
    prior = read(HISTORY / 'round285-startup-placement.json')
    source = next(row for row in prior['initializers']['rows'] if row['name'] == name)
    assert sha(ROOT / source['source']) == source['source_sha256']
    assert sha(before) == source['prg_sha256'][1]
    old, new = [labels(Path(str(p) + '.labels')) for p in (before, after)]
    prefix = 'zeropage_loop_inline_drawCell_pixelOffset_8_'
    pivot = old[prefix+'done']
    start, stop = old[prefix+'entry'], pivot+18
    assert start == pivot-59 and new.pop(prefix+'ready') == pivot+3 and old == new
    prev, now = [read(Path(str(p) + '.zpmap.json'))['sections'] for p in (before, after)]
    section = next(s for s in now if prefix+'ready' in s.get('labels', []))
    section['labels'].remove(prefix+'ready')
    assert prev == now
    probe = next(r for r in read(HISTORY / 'round285-probes.json')['rows']
                 if r['baseline'] == 'R285' and r['name'] == name)
    assert [sha(before), sha(after)] == probe['prg_sha256']
    raw = before.read_bytes()
    expected = bytearray(raw)
    i = start-ORIGIN+2
    assert raw[i+6] == 0xae and raw[i+11] == 0xbd
    expected[i+6], expected[i+11] = 0xac, 0xb9
    for pos in (30, 52):
        assert raw[i+pos-1] == 0x4c and raw[i+pos:i+pos+2] == pivot.to_bytes(2, 'little')
        expected[i+pos:i+pos+2] = (pivot+3).to_bytes(2, 'little')
    expected[i+59:i+68] = raw[i+65:i+68] + raw[i+59:i+65]
    assert after.read_bytes() == expected

    # Rebuild the R279 oracle at the R285 addresses. Both versions use
    # identical instruction boundaries, including the reordered triplet.
    main, resume = old['main'], old['zeropage_resume_init']
    body = raw[main-ORIGIN+2:main-ORIGIN+2+211]
    base, dest = old['zeropage_call_arg_0']+4, old['zeropage_call_arg_2']
    capture, formal = old['drawCell_pixel'], old['pixelOffset_pixel']
    state, output = old['pixelOffset_offset'], old['drawCell_offset']
    lines = (HISTORY / f'round279-{name}.plan').read_text().splitlines()
    count = int(lines[0])
    code = []
    widths = {op: n for n, ops in [(1, '18 8a e8'), (2, 'a9 a2 69 b0 f0 90 85 a0 91'),
                                   (3, '8d ae bd 6d 8e 4c ad 20 ac 8c 4e 6e ee')]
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
              *lines[count+2+size:-14], f'{start} {stop} {capture} {formal} {state} {output}']
    plan.write_text('\n'.join(result) + '\n')
    return dict(name=name, source=source['source'], source_sha256=source['source_sha256'],
                prg_sha256=[sha(before), sha(after)], start=start, stop=stop, capture=capture,
                formal=formal, state=state, output=output, plan_sha256=sha(plan))


def adverse(oracle, out, bindings):
    folder = out / 'adverse'
    folder.mkdir(exist_ok=True)
    rows = []
    for index, binding in enumerate(bindings, 39):
        before, after = [out / f'{p}-emissions/{index}/workload.prg' for p in ('before', 'after')]
        name = binding['name']
        faults = [('index opcode', 6), ('index operand', 7), ('seed branch', 9),
                  ('stride opcode', 11), ('stride address', 12), ('state', 15),
                  ('update exit', 30), ('seed exit', 52), ('reload', 60),
                  ('output low', 63), ('output high', 66), ('selector', 72), ('mask', 75)]
        for kind, pos in faults:
            raw = bytearray(after.read_bytes())
            offset = binding['start'] - ORIGIN + 2 + pos
            raw[offset] ^= 1
            damaged = folder / f'{name}-{kind}.prg'
            damaged.write_bytes(raw)
            proc = subprocess.run([oracle, before, damaged, out / f'{name}.plan',
                                   'grid'],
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
    parser.add_argument('--before', type=Path, help='R285 compiler')
    parser.add_argument('--after', type=Path, help='R286 compiler')
    args = parser.parse_args()
    out = args.output
    out.mkdir(exist_ok=True, parents=True)
    oracle = build_checker(out)
    if bool(args.before) != bool(args.after):
        parser.error('provide both compilers or use existing emissions')
    if args.before:
        env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
        for entry in read(HISTORY / 'round285-startup-placement.json')['discovery'][39:]:
            for phase, compiler in [('before', args.before), ('after', args.after)]:
                dest = out / (phase + '-emissions') / str(entry['index']) / 'workload.prg'
                dest.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run([compiler.resolve(), 'compile', ROOT / entry['source'], '-o', dest],
                               env=env, check=True, capture_output=True)
    prior = read(HISTORY / 'round285-startup-placement.json')['native']['rows']
    jobs, bindings = [], []
    for name, index in [('original', 39), ('idiomatic', 40)]:
        before, after = [out / f'{phase}-emissions/{index}/workload.prg' for phase in ('before', 'after')]
        plan = out / f'{name}.plan'
        binding = bind(name, before, after, plan)
        grid = subprocess.run([oracle, before, after, plan, 'grid'], capture_output=True,
                              text=True, check=True)
        assert json.loads(grid.stdout) == dict(status='green', cases=9*256*32, decimal=9*256*16)
        binding['index_grid_cases'] = 9*256*32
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
        expected = 9 * row['pairs'] if mode == 'cell' else 81 * row['board_oracles'][0]
        decimal = expected // 2 if mode == 'cell' else 0
        assert row['indices'] == expected and row['decimal_indices'] == decimal
        assert row['removed_index_reads'] == expected - decimal
        assert row['cycles'][0] - row['cycles'][1] == 4 * (expected - decimal)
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
                 method='R285 lockstep including real decimal calls. Compare both binary '
                        'index paths and decimal return stores, allow only N/Z differences '
                        'until LSR, require one fewer read and four cycles saved per binary pixel.')
    (out / 'native-proof.json').write_text(json.dumps(proof, indent=2)+'\n')


if __name__ == '__main__':
    main()
