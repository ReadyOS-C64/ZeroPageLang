"""Reproduce the R284 selector register differential on the complete R283 games."""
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
    # checks. Replace its R279 scheduling window with the R284 selector window.
    base = HISTORY / 'round279-native.cpp'
    assert sha(base) == '0ab458dad5cfa9e1a2ba3c4f66d4f62421f3363321934b857d2ed20c0efa7696'
    src = base.read_text()
    a = src.index(' std::array<std::pair<unsigned,unsigned>,12> eliminated;')
    b = src.index(' Machine a,b;', a)
    src = src[:a] + ' unsigned selector,mask; if(!(plan>>start>>stop>>selector>>mask))return 4;\n' + src[b:]
    a = src.index('   if(a.reg.pc==start)')
    b = src.index('   if(!equal()||a.memory', a)
    src = src[:a] + '   if(a.reg.pc==start){if(!selectByte())return false;continue;}\n' + src[b:]
    checker = (HISTORY / 'round284-selector.inc').read_text()
    src = src.replace(' auto check=[&]', checker + ' auto check=[&]')
    src = src.replace('return a.reg.pc==b.reg.pc;',
                      'return a.identity(a.reg.pc)!=0 && a.identity(a.reg.pc)==b.identity(b.reg.pc);')
    src = src.replace('scheduled_calls', 'selectors').replace('decimal_real_calls', 'decimal_selectors')
    cpp = out / 'check.cpp'
    cpp.write_text(src)
    oracle = out / 'check'
    peddle = ROOT / 'third_party/peddle'
    subprocess.run([os.environ.get('CXX', 'c++'), '-std=c++20', '-O2', '-I', peddle,
                    '-I', peddle/'Peddle', cpp, *sorted((peddle/'Peddle').glob('*.cpp')),
                    '-o', oracle], check=True)
    return oracle


def bind(name, before, after, plan):
    prior = read(HISTORY / 'round283-carry-guard.json')
    source = next(row for row in prior['guards']['rows'] if row['name'] == name)
    assert sha(ROOT / source['source']) == source['source_sha256']
    assert sha(before) == source['prg_sha256'][1]
    old, new = [labels(Path(str(p) + '.labels')) for p in (before, after)]
    prefix = 'zeropage_loop_inline_drawCell_pixelOffset_8_'
    start, stop = old[prefix+'done'], old['for_8_done']
    assert stop == start + 100 and old.keys() == new.keys()
    moved = {k: [v, new[k]] for k, v in old.items() if v != new[k]}
    join = 'if_39_done' if name == 'original' else 'if_35_done'
    assert moved == {k: [start+94, start+91] for k in (join, 'for_8_next')}
    maps = [read(Path(str(p) + '.zpmap.json')) for p in (before, after)]
    assert maps[0]['sections'] == maps[1]['sections']
    state, selector = old['drawCell_offset'], old['drawCell_pixel']
    mask = old['zeropage_loop_mask_drawCell_8_low']
    offset = start - ORIGIN + 2
    raw = before.read_bytes()
    body = bytearray(raw[offset:offset+100])
    for pos in (23, 61):
        assert body[pos:pos+3] == bytes([0xad]) + state.to_bytes(2, 'little')
    for pos, op, dest in [(6, 0xad, selector), (9, 0x8d, old['zeropage_call_arg_2']),
                          (12, 0x8d, old['glyphFilled_pixel'])]:
        assert body[pos:pos+3] == bytes([op]) + dest.to_bytes(2, 'little')
        body[pos] -= 1  # absolute A to absolute Y
    assert body[59:61] == (start+94).to_bytes(2, 'little')
    body[59:61] = (start+91).to_bytes(2, 'little')
    pad = bytes([0xea])*3
    patch = body[:23] + body[26:61] + pad + body[64:] + pad
    assert raw[:offset] + patch + raw[offset+100:] == after.read_bytes()
    # Rebuild the preceding guard, then map the two shortened arms.
    lines = (HISTORY / f'round279-{name}.plan').read_text().splitlines()
    count = int(lines[0])
    code = []
    widths = {0x20:3, 0x8d:3, 0x8e:3, 0xa9:2, 0x69:2, 0xc9:2, 0xd0:2, 0xb0:2, 0xae:3,
              0xf0:2, 0xbd:3, 0x18:1, 0x6d:3, 0x90:2, 0xe8:1, 0x4c:3, 0xad:3}
    for line in lines[1:count+1]:
        _, _, pc, width, owner = map(int, line.split())
        if pc == 65536:
            continue
        if start-65 <= pc < start:
            if pc == start-65:
                i = pc
                while i < start:
                    op = raw[offset+i-start]
                    if op == 0xea:
                        i += 1
                        continue
                    n = widths[op]
                    code.append(f'{i} {i} {i} {n} {owner}')
                    i += n
                assert i == start
            continue
        pos = pc - start
        dest = 65536 if pos in (23, 61) else pc-3 if 26 <= pos < 61 or 64 <= pos < 100 else pc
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
              *lines[count+2+size:-14], f'{start} {stop} {selector} {mask}']
    plan.write_text('\n'.join(result) + '\n')
    return dict(name=name, source=source['source'], source_sha256=source['source_sha256'],
                prg_sha256=[sha(before), sha(after)], start=start, state=state, selector=selector, mask=mask,
                moved=moved, plan_sha256=sha(plan))


def adverse(oracle, out, bindings):
    folder = out / 'adverse'
    folder.mkdir(exist_ok=True)
    rows = []
    for index, binding in enumerate(bindings, 39):
        before, after = [out / f'{p}-emissions/{index}/workload.prg' for p in ('before', 'after')]
        name = binding['name']
        for kind, pos, value in [('wrong offset', 1, 0), ('wrong high', 4, 0),
                                 ('wrong selector', 7, 0), ('load A', 6, 0xad),
                                 ('scratch stores A', 9, 0x8d), ('formal stores A', 12, 0x8d),
                                 ('mask direction', 18, 0x4e), ('reversed branch', 21, 0xb0),
                                 ('true carry', 23, 0x38), ('true high', 30, 5),
                                 ('true Y', 34, 1), ('false low', 62, 1),
                                 ('false high', 67, 5), ('false Y', 71, 1)]:
            raw = bytearray(after.read_bytes())
            offset = binding['start'] - ORIGIN + 2 + pos
            assert raw[offset] != value
            raw[offset] = value
            damaged = folder / f'{name}-{kind}.prg'
            damaged.write_bytes(raw)
            proc = subprocess.run([oracle, before, damaged, out / f'{name}.plan', 'grid'],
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
    parser.add_argument('--before', type=Path, help='R283 compiler')
    parser.add_argument('--after', type=Path, help='R284 compiler')
    args = parser.parse_args()
    out = args.output
    out.mkdir(exist_ok=True, parents=True)
    oracle = build_checker(out)
    if bool(args.before) != bool(args.after):
        parser.error('provide both compilers or use existing emissions')
    if args.before:
        env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
        for entry in read(HISTORY / 'round283-carry-guard.json')['discovery'][39:]:
            for phase, compiler in [('before', args.before), ('after', args.after)]:
                dest = out / (phase + '-emissions') / str(entry['index']) / 'workload.prg'
                dest.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run([compiler.resolve(), 'compile', ROOT / entry['source'], '-o', dest],
                               env=env, check=True, capture_output=True)
    prior = read(HISTORY / 'round283-carry-guard.json')['native']['rows']
    jobs, bindings = [], []
    for name, index in [('original', 39), ('idiomatic', 40)]:
        before, after = [out / f'{phase}-emissions/{index}/workload.prg' for phase in ('before', 'after')]
        plan = out / f'{name}.plan'
        binding = bind(name, before, after, plan)
        grid = subprocess.run([oracle, before, after, plan, 'grid'], capture_output=True,
                              text=True, check=True)
        assert json.loads(grid.stdout) == dict(status='green', cases=2*256*64, decimal=2*256*32)
        binding['selector_grid_cases'] = 2*256*64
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
        assert row['selectors'] == expected
        assert row['decimal_selectors'] == (expected//2 if mode == 'cell' else 0)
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
                 method='R283 lockstep with two shortened arms. Compare paired accesses except '
                        'one validated private low reload. Require identical CPU and four cycles '
                        'saved before the first value load, in both binary and decimal modes.')
    (out / 'native-proof.json').write_text(json.dumps(proof, indent=2)+'\n')


if __name__ == '__main__':
    main()
