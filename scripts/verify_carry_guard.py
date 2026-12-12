"""Reproduce the R283 carry guard differential on the complete R282 games."""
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
    # checks. Replace its R279 scheduling window with the R283 guard window.
    base = HISTORY / 'round279-native.cpp'
    assert sha(base) == '0ab458dad5cfa9e1a2ba3c4f66d4f62421f3363321934b857d2ed20c0efa7696'
    src = base.read_text()
    a = src.index(' std::array<std::pair<unsigned,unsigned>,12> eliminated;')
    b = src.index(' Machine a,b;', a)
    src = src[:a] + ' unsigned state,formal; if(!(plan>>start>>stop>>state>>formal))return 4;\n' + src[b:]
    a = src.index('   if(a.reg.pc==start)')
    b = src.index('   if(!equal()||a.memory', a)
    src = src[:a] + '   if(a.reg.pc==start){if(!guard(pending))return false;continue;}\n' + src[b:]
    checker = (HISTORY / 'round283-guard.inc').read_text()
    src = src.replace(' auto cut=[&]', checker + ' auto cut=[&]')
    src = src.replace('auto equal=[&](){return a.cpu()==b.cpu()', '''
  bool pending=false;
  auto sameCPU=[&](){return (a.cpu()^b.cpu())==(uint64_t(pending)<<24);};
  auto equal=[&](){return sameCPU()''')
    src = src.replace('bool x=a.step(),y=b.step();', '''
   if(pending){
      switch(a.memory[a.reg.pc]){
        case 0x8d: case 0x8e: case 0xad: break; // STA, STX, LDA
        case 0x4e: pending=false;break; // LSR overwrites C
        default:return report(__LINE__);
      }
   }
   bool x=a.step(),y=b.step();''')
    src = src.replace('a.cpu()==b.cpu()&&pairedPosition()', 'sameCPU()&&pairedPosition()')
    src = src.replace('if(count>=10000000', 'if(pending||count>=10000000')
    src = src.replace('scheduled_calls', 'guards').replace('decimal_real_calls', 'decimal_guards')
    cpp = out / 'check.cpp'
    cpp.write_text(src)
    oracle = out / 'check'
    peddle = ROOT / 'third_party/peddle'
    subprocess.run([os.environ.get('CXX', 'c++'), '-std=c++20', '-O2', '-I', peddle,
                    '-I', peddle/'Peddle', cpp, *sorted((peddle/'Peddle').glob('*.cpp')),
                    '-o', oracle], check=True)
    return oracle


def bind(name, before, after, plan):
    prior = read(HISTORY / 'round282-capture-forwarding.json')
    source = next(row for row in prior['captures']['rows'] if row['name'] == name)
    probe = next(row for row in read(HISTORY / 'round282-guard-probe.json')['rows']
                 if row['name'] == name)
    assert sha(ROOT / source['source']) == source['source_sha256']
    assert sha(before) == source['prg_sha256'][1]
    assert [sha(before), sha(after)] == probe['prg_sha256']
    old, new = [labels(Path(str(p) + '.labels')) for p in (before, after)]
    prefix = 'zeropage_loop_inline_drawCell_pixelOffset_8_'
    start, stop = old[prefix+'entry'], old[prefix+'done']
    assert stop == start + 59 and new.pop(prefix+'decimal') == start + 54
    assert old.keys() == new.keys()
    moved = {k: [v, new[k]] for k, v in old.items() if v != new[k]}
    assert moved == probe['changed_labels']
    maps = [read(Path(str(p) + '.zpmap.json')) for p in (before, after)]
    section, = [s for s in maps[1]['sections'] if prefix+'decimal' in s['labels']]
    section['labels'].remove(prefix+'decimal')
    assert maps[0]['sections'] == maps[1]['sections']
    state, formal = old['pixelOffset_offset'], old['pixelOffset_pixel']
    offset = start - ORIGIN + 2
    raw = before.read_bytes()
    body = raw[offset:offset+56]
    assert body[:8].hex() == 'a9096901c90ad030' and body[16] == 0x18
    patch = bytes.fromhex('a9996901b030') + body[8:16] + body[17:41] + bytes([0xea]) + body[41:] + bytes.fromhex('a910')
    assert raw[:offset] + patch + raw[offset+56:] == after.read_bytes()
    # Each instruction outside the capture and guard intervals keeps its PC.
    # Decode both intervals from the pinned images, excluding unreachable fill.
    lines = (HISTORY / f'round279-{name}.plan').read_text().splitlines()
    count = int(lines[0])
    code = []
    widths = {0x8d:3, 0x8e:3, 0xa9:2, 0x69:2, 0xc9:2, 0xd0:2, 0xb0:2, 0xae:3,
              0xf0:2, 0xbd:3, 0x18:1, 0x6d:3, 0x90:2, 0xe8:1, 0x4c:3, 0xad:3}
    for line in lines[1:count+1]:
        _, _, pc, width, owner = map(int, line.split())
        if pc == 65536:
            continue
        if start-6 <= pc < start+56:
            if pc == start-6:
                code.extend(f'{pos} {pos} {pos} 3 {owner}' for pos in [start-6, start-3])
                for phase, data in enumerate((body, patch)):
                    i = 0
                    while i < len(data):
                        if data[i] == 0xea:
                            i += 1
                            continue
                        n = widths[data[i]]
                        a, b = (65536, start+i) if phase else (start+i, 65536)
                        code.append(f'{start+i+phase*65536} {a} {b} {n} {owner}')
                        i += n
                    assert i == len(data)
            continue
        code.append(f'{pc} {pc} {pc} {width} {owner}')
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
              *lines[count+2+size:-14], f'{start} {stop} {state} {formal}']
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
        for kind, pos, value in [('bad constant', 1, 9), ('wrong addend', 3, 0),
                                 ('branch reversed', 4, 0x90), ('seed reversed', 9, 0xd0),
                                 ('wrong selector', 7, 0), ('carry set', 14, 0x38),
                                 ('wrong high', 27, 0), ('wrong decimal result', 55, 15),
                                 ('wrong decimal edge', 5, 50)]:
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
    parser.add_argument('--before', type=Path, help='R282 compiler')
    parser.add_argument('--after', type=Path, help='R283 compiler')
    args = parser.parse_args()
    out = args.output
    out.mkdir(exist_ok=True, parents=True)
    oracle = build_checker(out)
    if bool(args.before) != bool(args.after):
        parser.error('provide both compilers or use existing emissions')
    if args.before:
        env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
        for entry in read(HISTORY / 'round282-capture-forwarding.json')['discovery'][39:]:
            for phase, compiler in [('before', args.before), ('after', args.after)]:
                dest = out / (phase + '-emissions') / str(entry['index']) / 'workload.prg'
                dest.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run([compiler.resolve(), 'compile', ROOT / entry['source'], '-o', dest],
                               env=env, check=True, capture_output=True)
    prior = read(HISTORY / 'round282-capture-forwarding.json')['native']['rows']
    jobs, bindings = [], []
    for name, index in [('original', 39), ('idiomatic', 40)]:
        before, after = [out / f'{phase}-emissions/{index}/workload.prg' for phase in ('before', 'after')]
        plan = out / f'{name}.plan'
        binding = bind(name, before, after, plan)
        grid = subprocess.run([oracle, before, after, plan, 'grid'], capture_output=True,
                              text=True, check=True)
        assert json.loads(grid.stdout) == dict(status='green', cases=9*256*32, decimal=9*256*16)
        binding['guard_grid_cases'] = 9*256*32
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
        assert row['guards'] == expected
        assert row['decimal_guards'] == (expected//2 if mode == 'cell' else 0)
        assert row['cycles'][0] - row['cycles'][1] == 34 * ((expected - row['decimal_guards'])//9)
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
                 method='R282 lockstep with paired guard traces. Require identical data accesses, '
                        'exact decimal fallback and identical carry after the first LSR. '
                        'Check every cycle delta at the seed, update and decimal joins.')
    (out / 'native-proof.json').write_text(json.dumps(proof, indent=2)+'\n')


if __name__ == '__main__':
    main()
