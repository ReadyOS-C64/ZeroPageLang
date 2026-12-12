"""Reproduce the R282 loop capture differential on the complete R281 games."""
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
    # checks. Replace its R279 scheduling window with the R282 capture window.
    base = HISTORY / 'round279-native.cpp'
    assert sha(base) == '0ab458dad5cfa9e1a2ba3c4f66d4f62421f3363321934b857d2ed20c0efa7696'
    src = base.read_text()
    a = src.index(' std::array<std::pair<unsigned,unsigned>,12> eliminated;')
    b = src.index(' Machine a,b;', a)
    src = src[:a] + ' unsigned state,formal; if(!(plan>>start>>stop>>state>>formal))return 4;\n' + src[b:]
    a = src.index('   if(a.reg.pc==start)')
    b = src.index('   if(!equal()||a.memory', a)
    src = src[:a] + '   if(a.reg.pc==start){if(!capture())return false;continue;}\n' + src[b:]
    checker = (HISTORY / 'round282-capture.inc').read_text()
    src = src.replace(' auto cut=[&]', checker + ' auto cut=[&]')
    # Require identical PCs except in the precise translated interval.
    src = src.replace('return a.reg.pc==b.reg.pc;', '''
        unsigned pc=a.reg.pc;
        return b.reg.pc == (pc>=stop && pc<start+44 ? pc-3 : pc);
    ''')
    src = src.replace('scheduled_calls', 'captures').replace('decimal_real_calls', 'decimal_captures')
    cpp = out / 'check.cpp'
    cpp.write_text(src)
    oracle = out / 'check'
    peddle = ROOT / 'third_party/peddle'
    subprocess.run([os.environ.get('CXX', 'c++'), '-std=c++20', '-O2', '-I', peddle,
                    '-I', peddle/'Peddle', cpp, *sorted((peddle/'Peddle').glob('*.cpp')),
                    '-o', oracle], check=True)
    return oracle


def bind(name, before, after, plan):
    prior = read(HISTORY / 'round281-binary-stride.json')
    source = next(row for row in prior['strides']['rows'] if row['name'] == name)
    probe = next(row for row in read(HISTORY / 'round281-capture-probe.json')['rows']
                 if row['name'] == name)
    assert sha(ROOT / source['source']) == source['source_sha256']
    assert sha(before) == source['prg_sha256'][1]
    assert [sha(before), sha(after)] == probe['prg_sha256']
    old, new = [labels(Path(str(p) + '.labels')) for p in (before, after)]
    assert old.keys() == new.keys()
    moved = {k: [v, new[k]] for k, v in old.items() if v != new[k]}
    assert moved == probe['changed_labels']
    start = old['for_8_body']
    prefix = 'zeropage_loop_inline_drawCell_pixelOffset_8_'
    assert old[prefix + 'entry'] == start + 9 and old[prefix + 'seed'] == start + 47
    assert old[prefix + 'publish'] == start + 38
    assert all(new[prefix + k] == old[prefix + k] - 3 for k in ('entry', 'publish'))
    maps = [read(Path(str(p) + '.zpmap.json')) for p in (before, after)]
    assert maps[0]['sections'] == maps[1]['sections']
    state, formal = old['drawCell_pixel'], old['pixelOffset_pixel']
    offset = start - ORIGIN + 2
    raw = before.read_bytes()
    body = bytearray(raw[offset:offset+47])
    assert body[:11] == (b'\x8d' + state.to_bytes(2, 'little') + b'\xad' +
                         state.to_bytes(2, 'little') + b'\x8d' + formal.to_bytes(2, 'little') + b'\xa9\x09')
    assert body[32:47].hex() == source['new']
    for pc, op, key in ((15, 0xd0, 'slow'), (20, 0xf0, 'seed')):
        assert body[pc] == op and start + pc + 2 + body[pc+1] == old[prefix + key]
        body[pc+1] += 3
    del body[3:6]
    body.extend([0xea]*3)
    assert raw[:offset] + body + raw[offset+47:] == after.read_bytes()

    # Rebuild the R281 instruction boundaries from R279 plus its two
    # intervening changes. Use the relocated R280 tables on both sides.
    lines = (HISTORY / f'round279-{name}.plan').read_text().splitlines()
    count = int(lines[0])
    code = []
    for line in lines[1:count+1]:
        _, _, pc, width, owner = map(int, line.split())
        if pc == 65536:
            continue
        if start + 32 <= pc < start + 47:
            if pc == start + 32:
                for pos, n in [(32, 3), (35, 2), (37, 1), (38, 3), (41, 3)]:
                    code.append(f'{start+pos} {start+pos} {start+pos-3} {n} {owner}')
            continue
        dest = 65536 if pc == start+3 else pc-3 if start+6 <= pc < start+32 else pc
        code.append(f'{pc} {pc} {dest} {width} {owner}')
    placement = read(HISTORY / 'round280-constant-placement.json')
    moves = dict(next(r for r in placement['placements']['rows'] if r['name'] == name)['moved'].values())
    size = int(lines[count+1])
    objects = []
    for line in lines[count+2:count+2+size]:
        left, right, n = map(int, line.split())
        assert left == right
        dest = moves.get(right, right)
        objects.append(f'{dest} {dest} {n}')
    assert sum(int(obj.split()[0]) in moves.values() for obj in objects) == 2
    result = [str(len(code)), *code, str(size), *objects,
              *lines[count+2+size:-14], f'{start} {start+11} {state} {formal}']
    plan.write_text('\n'.join(result) + '\n')
    return dict(name=name, source=source['source'], source_sha256=source['source_sha256'],
                prg_sha256=probe['prg_sha256'], start=start, state=state, formal=formal,
                moved=moved, plan_sha256=sha(plan))


def adverse(oracle, out, bindings):
    folder = out / 'adverse'
    folder.mkdir(exist_ok=True)
    rows = []
    for index, binding in enumerate(bindings, 39):
        before, after = [out / f'{p}-emissions/{index}/workload.prg' for p in ('before', 'after')]
        name = binding['name']
        for kind, pos, value in [('wrong capture', 1, 0), ('capture X', 0, 0x8e),
                                 ('formal X', 3, 0x8e), ('wrong formal', 4, 0),
                                 ('wrong guard', 7, 8), ('carry clobber', 6, 0x18),
                                 ('wrong seed', 18, 0x1d), ('wrong stride', 20, 0)]:
            raw = bytearray(after.read_bytes())
            offset = binding['start'] - ORIGIN + 2 + pos
            assert raw[offset] != value
            raw[offset] = value
            damaged = folder / f'{name}-{kind}.prg'
            damaged.write_bytes(raw)
            proc = subprocess.run([oracle, before, damaged, out / f'{name}.plan', 'startup'],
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
    parser.add_argument('--before', type=Path, help='R281 compiler')
    parser.add_argument('--after', type=Path, help='R282 compiler')
    args = parser.parse_args()
    out = args.output
    out.mkdir(exist_ok=True, parents=True)
    oracle = build_checker(out)
    if bool(args.before) != bool(args.after):
        parser.error('provide both compilers or use existing emissions')
    if args.before:
        env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
        for entry in read(HISTORY / 'round281-binary-stride.json')['discovery'][39:]:
            for phase, compiler in [('before', args.before), ('after', args.after)]:
                dest = out / (phase + '-emissions') / str(entry['index']) / 'workload.prg'
                dest.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run([compiler.resolve(), 'compile', ROOT / entry['source'], '-o', dest],
                               env=env, check=True, capture_output=True)
    prior = read(HISTORY / 'round281-binary-stride.json')['native']['rows']
    jobs, bindings = [], []
    for name, index in [('original', 39), ('idiomatic', 40)]:
        before, after = [out / f'{phase}-emissions/{index}/workload.prg' for phase in ('before', 'after')]
        plan = out / f'{name}.plan'
        binding = bind(name, before, after, plan)
        grid = subprocess.run([oracle, before, after, plan, 'grid'], capture_output=True,
                              text=True, check=True)
        assert json.loads(grid.stdout) == dict(status='green', cases=256*64)
        binding['capture_grid_cases'] = 256*64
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
        expected = (9 * row['pairs'] if mode == 'cell' else 81 * row['board_oracles'][0])
        assert row['captures'] == expected
        assert row['decimal_captures'] == (expected//2 if mode == 'cell' else 0)
        assert row['cycles'][0] - row['cycles'][1] == 4 * expected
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
                 method='R281 lockstep with one removed private reload. Compare both stores, '
                        'all registers and flags after the common immediate load, and every '
                        'subsequent instruction with its exact translated PC.')
    (out / 'native-proof.json').write_text(json.dumps(proof, indent=2)+'\n')


if __name__ == '__main__':
    main()
