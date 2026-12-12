"""Rebuild the R281 Peddle differential using the pinned R279 application harness."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import subprocess

from call_calibration_measure import labels
from run_call_calibration import ROOT, command_tool, sha

HISTORY = ROOT / 'AgentWorking/optimization'
ORIGIN = 0x0801
MODES = ('startup', 'keys', 'cell', 'kernels', 'renderer')


def read(path):
    return json.loads(path.read_text())


def build_checker(out):
    # Reuse the original stack, formal, source, board and IO checks and all
    # their exact input grids. Replace just the isolated scheduling comparison.
    base = HISTORY / 'round279-native.cpp'
    assert sha(base) == '0ab458dad5cfa9e1a2ba3c4f66d4f62421f3363321934b857d2ed20c0efa7696'
    src = base.read_text()
    a = src.index(' std::array<std::pair<unsigned,unsigned>,12> eliminated;')
    b = src.index(' Machine a,b;', a)
    src = src[:a] + ' unsigned state; if(!(plan>>start>>stop>>state))return 4;\n' + src[b:]
    a = src.index('   if(a.reg.pc==start)')
    b = src.index('   if(!equal()||a.memory', a)
    src = src[:a] + (HISTORY / 'round281-stride.inc').read_text() + src[b:]
    src = src.replace('auto equal=[&](){return a.cpu()==b.cpu()', '''
  unsigned pendingFlags=0;
  auto sameCPU=[&](){return ((a.cpu()^b.cpu()) & ~(uint64_t(pendingFlags)<<24))==0;};
  auto equal=[&](){return sameCPU()''')
    # Only allow the exact instructions between the join and first ADC.
    # Remove each permission before comparing the defining instruction.
    src = src.replace('bool x=a.step(),y=b.step();', '''
   if(pendingFlags){
     switch(a.memory[a.reg.pc]){
       case 0x8d: case 0x8e: break; // STA, STX
       case 0xad: pendingFlags &= ~0x82; break; // LDA
       case 0x4e: pendingFlags &= ~0x83; break; // LSR
       case 0x6e: if(pendingFlags&1)return report(__LINE__);pendingFlags &= ~0x83;break;
       case 0x90: if(pendingFlags&1)return report(__LINE__);break;
       case 0x18: pendingFlags &= ~1;break;
       case 0x69: if(pendingFlags&1)return report(__LINE__);pendingFlags=0;break;
       default:return report(__LINE__);
     }
   }
   bool x=a.step(),y=b.step();''')
    src = src.replace('a.cpu()==b.cpu()&&pairedPosition()', 'sameCPU()&&pairedPosition()')
    src = src.replace('if(count>=10000000', 'if(pendingFlags||count>=10000000')
    src = src.replace('scheduled_calls', 'binary_updates').replace('decimal_real_calls', 'carry_updates')
    grid = (HISTORY / 'round281-grid.inc').read_text()
    src = src.replace(' auto cut=[&]', grid + ' auto cut=[&]')
    cpp = out / 'check.cpp'
    cpp.write_text(src)
    oracle = out / 'check'
    peddle = ROOT / 'third_party/peddle'
    subprocess.run([os.environ.get('CXX', 'c++'), '-std=c++20', '-O2', '-I', peddle,
                    '-I', peddle/'Peddle', cpp, *sorted((peddle/'Peddle').glob('*.cpp')),
                    '-o', oracle], check=True)
    return oracle


def bind(name, before, after, plan):
    prior = read(HISTORY / 'round280-constant-placement.json')
    entry = next(row for row in prior['placements']['rows'] if row['name'] == name)
    assert sha(ROOT / entry['source']) == entry['source_sha256']
    assert sha(before) == entry['prg_sha256'][1]
    old, new = [labels(Path(str(p) + '.labels')) for p in (before, after)]
    prefix = 'zeropage_loop_inline_drawCell_pixelOffset_8_'
    start = new.pop(prefix + 'publish') - 6
    assert old == new and start + 15 == old[prefix + 'seed']
    stop = old[prefix + 'done']
    state = old['pixelOffset_offset']
    assert (start + 5) >> 8 == (start + 6) >> 8
    maps = [read(Path(str(p) + '.zpmap.json')) for p in (before, after)]
    section, = [s for s in maps[1]['sections'] if prefix + 'publish' in s['labels']]
    assert section['kind'] == 'code' and section['start'] <= start < stop < section['end']
    section['labels'].remove(prefix + 'publish')
    assert maps[0]['sections'] == maps[1]['sections']
    word = lambda n: n.to_bytes(2, 'little')
    encoded = lambda op, n: bytes([op]) + word(n)
    low = encoded(0xad, state)
    high = encoded(0x8e, state + 1)
    jump = encoded(0x4c, stop)
    a = encoded(0xad, state + 1) + bytes.fromhex('69 00 aa') + high + low + jump
    b = encoded(0xae, state + 1) + bytes.fromhex('90 01 e8') + high + jump + bytes([0xea])*3
    offset = start - ORIGIN + 2
    raw = before.read_bytes()
    assert raw[offset:offset+15] == a
    assert raw[:offset] + b + raw[offset+15:] == after.read_bytes()
    # The R280 stream had all R279 final PCs, with two relocated objects.
    lines = (HISTORY / f'round279-{name}.plan').read_text().splitlines()
    count = int(lines[0])
    code = []
    for line in lines[1:count+1]:
        _, _, pc, width, owner = map(int, line.split())
        if pc == 65536:
            continue
        dest = 65536 if start <= pc < start + 15 else pc
        code.append(f'{pc} {pc} {dest} {width} {owner}')
        if pc == start:
            for pos, size in [(0, 3), (3, 2), (5, 1), (6, 3), (9, 3)]:
                code.append(f'{pc if pos == 0 else 65536+pc+pos} 65536 {pc+pos} {size} {owner}')
    size = int(lines[count+1])
    objects = []
    moves = dict(entry['moved'].values())
    for line in lines[count+2:count+2+size]:
        left, right, n = map(int, line.split())
        assert left == right
        dest = moves.get(right, right)
        objects.append(f'{dest} {dest} {n}')
    assert sum(int(obj.split()[0]) in moves.values() for obj in objects) == 2
    result = [str(len(code)), *code, str(size), *objects,
              *lines[count+2+size:-14], f'{start} {stop} {state}']
    plan.write_text('\n'.join(result) + '\n')
    return dict(name=name, source=entry['source'], source_sha256=entry['source_sha256'],
                prg_sha256=[sha(before), sha(after)], start=start, stop=stop, state=state,
                old=a.hex(), new=b.hex(), plan_sha256=sha(plan))


def adverse(oracle, out, bindings):
    folder = out / 'adverse'
    folder.mkdir(exist_ok=True)
    rows = []
    for index, binding in enumerate(bindings, 39):
        before, after = [out / f'{p}-emissions/{index}/workload.prg' for p in ('before', 'after')]
        name = binding['name']
        for kind, pos, value in [('load low', 1, binding['state'] & 255),
                                 ('wrong branch', 3, 0xb0), ('skip increment', 5, 0xea),
                                 ('decrement', 5, 0xca), ('store A', 6, 0x8d),
                                 ('wrong store', 7, binding['state'] & 255),
                                 ('wrong join', 10, (binding['stop'] + 3) & 255)]:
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
    parser.add_argument('--before', type=Path, help='R280 compiler')
    parser.add_argument('--after', type=Path, help='R281 compiler')
    args = parser.parse_args()
    out = args.output
    out.mkdir(exist_ok=True, parents=True)
    oracle = build_checker(out)
    if bool(args.before) != bool(args.after):
        parser.error('provide both compilers or use existing emissions')
    if args.before:
        env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
        for entry in read(HISTORY / 'round280-constant-placement.json')['discovery'][39:]:
            for phase, compiler in [('before', args.before), ('after', args.after)]:
                dest = out / (phase + '-emissions') / str(entry['index']) / 'workload.prg'
                dest.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run([compiler.resolve(), 'compile', ROOT / entry['source'], '-o', dest],
                               env=env, check=True, capture_output=True)
    prior = read(HISTORY / 'round280-constant-placement.json')['native']['rows']
    jobs, bindings = [], []
    for name, index in [('original', 39), ('idiomatic', 40)]:
        before, after = [out / f'{phase}-emissions/{index}/workload.prg' for phase in ('before', 'after')]
        plan = out / f'{name}.plan'
        binding = bind(name, before, after, plan)
        grid = subprocess.run([oracle, before, after, plan, 'grid'], capture_output=True,
                              text=True, check=True)
        assert json.loads(grid.stdout) == dict(status='green', cases=65536*32)
        binding['exhaustive_binary_cases'] = 65536*32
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
        updates = row['binary_updates']
        assert row['cycles'][0] - row['cycles'][1] == 5 * updates - row['carry_updates']
        if mode == 'cell':
            assert updates == row['pairs'] * 4
        if mode in ('renderer', 'startup', 'keys'):
            assert updates == 72 * row['board_oracles'][0]
            assert row['carry_updates'] == 3 * row['board_oracles'][0]
        assert not row['changed_raw_hardware_bytes_with_actual_call_provenance']
        for key in ('hardware_peak', 'real_jsrs', 'board_oracles', 'source_cuts', 'formal_bytes'):
            assert row[key][0] == row[key][1] == old[key][1]
        print(name, mode, row['pairs'], row['cycles'], flush=True)
        return dict(name=name, mode=mode, log=str(path), **row)

    with ThreadPoolExecutor(max_workers=2) as pool:
        rows = list(pool.map(run, jobs))
    pairs = sum(r['pairs'] for r in rows)
    assert pairs == 1656358
    proof = dict(status='green', pairs=pairs, engine_sha256=sha(oracle), rows=rows,
                 engine_source_sha256=sha(out / 'check.cpp'),
                 method='R280 PRGs in lockstep outside the binary stride. Compare every write, '
                        'the high read, A/X/Y/SP and exact cycle costs. Track N/Z/C/V to first kill.')
    (out / 'native-proof.json').write_text(json.dumps(proof, indent=2)+'\n')


if __name__ == '__main__':
    main()
