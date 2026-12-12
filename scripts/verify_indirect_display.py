"""Replay R291 against R290 with physical call, data and display checks."""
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
    src = src[:first] + ' if(!(plan>>start>>stop))return 4; p.data[1][start]=start;\n' + src[end:]
    first = src.index('   if(a.reg.pc==start)')
    end = src.index('   if(!equal()||a.memory', first)
    src = src[:first] + (HISTORY/'round291-display.inc').read_text() + src[end:]
    src = src.replace('scheduled_calls', 'packets').replace('removed_binary_payload_writes', 'packet_stores')
    src = src.replace('decimal_real_calls', 'tail_jumps')
    src = src.replace('return a.reg.pc==b.reg.pc;', 'return equal();')
    src = src.replace('if(a.reg.pc==p.inlineAt[0]||a.reg.pc==p.inlineEnd[0])',
                      'if(a.reg.pc==p.inlineAt[0]||a.reg.pc==p.inlineEnd[0]||'
                      'a.reg.pc==stop+34||a.reg.pc==stop+40)')
    # Direct calls to render exercise all five shared edges, including
    # game states that may be rare in the keyboard replay.
    src = src.replace('}else if(mode=="cell"){', r"""
 }else if(mode=="display"){
  p.roles[0]=28;
  for(unsigned mode=0;mode<2;++mode)for(unsigned outcome=0;outcome<5;++outcome)
   for(unsigned turn:{1u,2u})for(unsigned message=0;message<2;++message)
    for(unsigned bits=0;bits<64;++bits)if(!(bits&8))for(unsigned sp:sps)for(unsigned cursor:{0u,8u}){
     for(unsigned i=0;i<9;++i)board[i]=(i+turn+bits)%3;
     if(!check(0,{0x4000,cursor,mode,outcome,turn,message},status(bits),sp,false,{}))return 5;
    }
 }else if(mode=="cell"){""")
    cpp = out / 'check.cpp'
    cpp.write_text(src)
    engine = out / 'check'
    peddle = ROOT / 'third_party/peddle'
    subprocess.run([os.environ.get('CXX', 'c++'), '-std=c++20', '-O2', '-I', peddle,
                    '-I', peddle/'Peddle', cpp, *sorted((peddle/'Peddle').glob('*.cpp')),
                    '-o', engine], check=True)
    return engine


def bind(name, before, after, plan, prior):
    source = next(r for r in prior['native']['bindings'] if r['name'] == name)
    assert sha(ROOT/source['source']) == source['source_sha256']
    assert sha(before) == source['prg_sha256'][1]
    old, new = [labels(Path(str(p)+'.labels')) for p in (before, after)]
    assert old.keys() < new.keys() and len(new) == len(old)+6
    raw, candidate = before.read_bytes(), after.read_bytes()
    save = new['zeropage_literal_save']
    fast = source['target']-100
    assert save == source['target']+108 and old['main_game'] == new['main_game']
    assert candidate[save-ORIGIN+2] == raw[save-ORIGIN+2] == 0
    rotation = read(HISTORY / 'round287-rotated-loop.json')
    r = next(v for v in rotation['loops']['rows'] if v['name'] == name)
    write_plan(name, old, raw, raw, fast, r['start']+8, r['start'], r['stop'], plan)
    assert sha(plan) == r['plan_sha256']
    lines = plan.read_text().splitlines()
    count = int(lines[0])
    code = []
    for line in lines[1:count+1]:
        _, _, pc, width, owner = map(int, line.split())
        assert pc != 65536
        code.append(f'{pc} {pc} {pc} {width} {owner}')
    pc = source['target']
    for width in [3, 3, 3, 3, 1]*8 + [2, 1]:
        code.append(f'{pc} 65536 {pc} {width} 31')
        pc += width
    tail = lines[count+1:-1]
    plan.write_text('\n'.join([str(len(code)), *code, *tail, f"{source['patch']} {source['target']}"])+'\n')
    assert sha(plan) == source['plan_sha256']

    # Use exact instruction correspondence outside the four changed
    # functions. Inside, pair the same owner and check each real opcode,
    # bus operation, call, formal byte, stack return and register state.
    paired = []
    delta = old['handleKey']-new['handleKey']
    assert len(raw)-len(candidate) == delta
    for line in code:
        _, _, pc, width, owner = map(int, line.split())
        if 25 <= owner <= 28:
            paired.append(f'{65536+owner} {pc} 65536 {width} {owner}')
        else:
            now = pc-delta if pc >= old['handleKey'] else pc
            assert raw[pc-ORIGIN+2] == candidate[now-ORIGIN+2]
            paired.append(f'{pc} {pc} {now} {width} {owner}')

    sizes = {op: n for n, ops in [(1,'e8 60 ea 8a'), (2,'a9 a2 f0 d0 c9 e0'),
                                  (3,'ad ae 8d 8e 20 4c bd 9d')]
             for op in bytes.fromhex(ops)}
    saves = []
    for owner, fn in enumerate(('renderMode', 'renderOutcome', 'renderMessage', 'render'), 25):
        pc = new[fn]
        section = next(s for s in read(Path(str(after)+'.zpmap.json'))['sections']
                       if s['owner'] == 'function:'+fn and s['kind'] == 'code')
        assert pc == section['start']
        while pc < section['end']:
            pos = pc-ORIGIN+2
            op = candidate[pos]
            if not op:
                assert not any(candidate[pos:section['end']-ORIGIN+2])
                break
            width = sizes[op]
            if op == 0x8e and int.from_bytes(candidate[pos+1:pos+3],'little') == save:
                saves.append(pc)
            paired.append(f'{65536+owner} 65536 {pc} {width} {owner}')
            pc += width
        assert pc <= section['end']
    assert len(saves) == 17

    # Keep every original data object and every actual parameter. Labels
    # at the same address must still agree after placement.
    def move(at):
        targets = {new[k] for k,v in old.items() if v == at}
        assert len(targets) == 1, (at,targets)
        return targets.pop()

    n = int(tail[0])
    fields = []
    for i, line in enumerate(tail[1:-4]):
        if i == n:
            assert int(line) == 31
            fields.append(line)
            continue
        at, same, *rest = map(int, line.split())
        assert at == same
        dest = move(at)
        if i < n:
            size, = rest
            assert raw[at-ORIGIN+2:at-ORIGIN+2+size] == candidate[dest-ORIGIN+2:dest-ORIGIN+2+size]
        fields.append(' '.join(map(str,[at,dest,*rest])))
    assert tail[-1] == '0' and len(tail[-4].split()) == 8
    plan.write_text('\n'.join([str(len(paired)), *paired, str(n), *fields, *tail[-4:],
                               f'{save} {fast}'])+'\n')
    return dict(name=name, source=source['source'], source_sha256=source['source_sha256'],
                prg_sha256=[sha(before), sha(after)], save=save, entries=saves, plan_sha256=sha(plan))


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
    prior = read(HISTORY / 'round290-gap-clear.json')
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
        # Exercise the always executed title packet with damaged save,
        # register, screen and color operands and the normal restore.
        symbols = labels(Path(str(after)+'.labels'))
        pc = symbols['render']+3
        raw = after.read_bytes()
        assert pc in binding['entries']
        reload_at = raw.index(bytes([0xae])+binding['save'].to_bytes(2,'little'),pc-ORIGIN+2)+ORIGIN-2
        for addr in (pc+1,pc+4,pc+6,pc+8,pc+11,reload_at+1,reload_at+4,reload_at+6):
            damaged = out/'damaged.prg'
            data = bytearray(raw)
            data[addr-ORIGIN+2] ^= 1
            damaged.write_bytes(data)
            q = subprocess.run([oracle,before,damaged,plan,'startup'], capture_output=True,text=True)
            assert q.returncode == 5 and 'native failure' in q.stderr, (addr, q.stderr)
            faults.append(dict(name=name, pc=addr))
        jobs.extend((name, mode, before, after, plan) for mode in ("display", *MODES))

    def run(job):
        name, mode, before, after, plan = job
        path = out/f'native-{name}-{mode}.log'
        with path.open('w') as log:
            subprocess.run([oracle, before, after, plan, mode], stdout=log, stderr=log, check=True)
        row = read(path)
        if mode == 'display':
            assert row['pairs'] == 10240 and row['regressions'] == 0
            assert row['packets'] == 5*row['pairs'] and row['tail_jumps'] == 9216
            assert row['cycles'][1] < row['cycles'][0]
            print(name, mode, row['pairs'], row['cycles'], flush=True)
            return dict(name=name, mode=mode, **row)
        old = next(v for v in prior['native']['rows'] if v['mode'] == mode and v['name'] == name)
        assert row['status'] == 'green' and row['pairs'] == old['pairs']
        assert row['regressions'] == 0 and row['cycles'][0] == old['cycles'][1]
        if mode in ('startup','keys'):
            assert row['packets'] == 5*row['board_oracles'][0] and row['cycles'][1] < row['cycles'][0]
        else:
            assert not row['packets'] and row['cycles'][0] == row['cycles'][1]
        for key in ('hardware_peak', 'real_jsrs', 'board_oracles', 'source_cuts', 'formal_bytes',
                    'source_masks', 'validated_return_payload_bytes'):
            assert row[key][0] == row[key][1] == old[key][1]
        print(name, mode, row['pairs'], row['cycles'], flush=True)
        return dict(name=name, mode=mode, **row)

    with ThreadPoolExecutor(max_workers=2) as pool:
        rows = list(pool.map(run, jobs))
    display = [r for r in rows if r['mode'] == 'display']
    rows = [r for r in rows if r['mode'] != 'display']
    pairs = sum(r['pairs'] for r in rows)
    assert pairs == 1656358
    proof = dict(status='green', pairs=pairs, rows=rows, display=display, bindings=bindings, faults=faults,
                 engine_source_sha256=sha(out/'check.cpp'))
    (out/'native-proof.json').write_text(json.dumps(proof, indent=2)+'\n')


if __name__ == '__main__':
    main()
