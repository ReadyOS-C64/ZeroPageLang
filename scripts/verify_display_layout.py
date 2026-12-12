"""Replay R293 against R292 with physical call, data and display checks."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import subprocess

from call_calibration_measure import labels
from run_call_calibration import ROOT, command_tool, sha
from verify_binary_stride import HISTORY, MODES, ORIGIN, read


def checker(out):
    base = HISTORY / 'round279-native.cpp'
    assert sha(base) == '0ab458dad5cfa9e1a2ba3c4f66d4f62421f3363321934b857d2ed20c0efa7696'
    src = base.read_text()
    first = src.index(' std::array<std::pair<unsigned,unsigned>,12> eliminated;')
    end = src.index(' Machine a,b;', first)
    src = src[:first] + ' if(!(plan>>start))return 4;\n' + src[end:]
    first = src.index('   if(a.reg.pc==start)')
    end = src.index('   if(!equal()||a.memory', first)
    src = src[:first] + (HISTORY/'round293-layout.inc').read_text() + src[end:]
    src = src.replace('scheduled_calls', 'prefixes').replace('removed_binary_payload_writes', 'prefix_writes')
    src = src.replace('decimal_real_calls', 'first_arm')
    src = src.replace('return a.reg.pc==b.reg.pc;', 'return equal();')
    src = src.replace('a.reg.pc==p.inlineEnd[0])',
                      'a.reg.pc==p.inlineEnd[0]||a.reg.pc==0x90b||a.reg.pc==0x911)')
    # Direct calls to render exercise all display paths, including
    # game states that may be rare in the keyboard replay.
    src = src.replace('}else if(mode=="cell"){', r"""
 }else if(mode=="prefix"){
  p.roles[0]=25;
  for(unsigned value=0;value<256;++value)for(unsigned bits=0;bits<64;++bits)
   for(unsigned sp:sps)if(!check(0,{value},status(bits),sp,false,{}))return 5;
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
    start = old['renderMode']
    assert new.keys() == old.keys() and new['renderMode'] == start
    assert all(new[k]==v for k,v in old.items() if v < start)
    raw, candidate = before.read_bytes(), after.read_bytes()
    delta = len(raw)-len(candidate)
    assert delta == (46 if name=='original' else 74)
    assert new['renderMessage'] < new['renderOutcome'] if name=='idiomatic' else new['renderMessage'] > new['renderOutcome']
    offset = ORIGIN-2
    a = raw[start-offset:start-offset+245]
    b = candidate[start-offset:start-offset+197]
    assert a[10:55] == a[72:117] == b[:45]
    assert a[3:8] == bytes.fromhex('c9 01 f0 03 4c')
    assert b[48:52] == bytes.fromhex('c9 01 d0 11')
    assert a[55:69] == b[52:66] and a[117:] == b[69:]
    assert a[69] == b[66] == 0x4c
    assert int.from_bytes(a[70:72],'little') == start+133
    assert int.from_bytes(b[67:69],'little') == start+85
    assert (start+52)>>8 == (start+69)>>8
    assert old['main_game'] == new['main_game']
    for p, symbols in [(before,old),(after,new)]:
        sections = read(Path(str(p)+'.zpmap.json'))['sections']
        for fn in ('renderMode','renderMessage','renderOutcome','render','handleKey'):
            sec = next(k for k in sections if k['owner']=='function:'+fn and k['kind']=='code')
            assert sec['start'] == symbols[fn]
        assert symbols['clearScreenLoop']==symbols['clearScreen']+4
    layout = HISTORY/f'round291-{name}.layout'
    assert sha(layout)==source['layout_sha256']
    lines = layout.read_text().splitlines()
    count = int(lines[0])
    code = []
    changes = []
    def add(pc, dest, width, owner):
        if dest != 65536:
            op = raw[pc-offset]
            assert op==candidate[dest-offset], (hex(pc),hex(dest))
            if op & 31 == 16:
                assert width==2
                d = int.from_bytes(raw[pc-offset+1:pc-offset+2],'little',signed=True)
                e = int.from_bytes(candidate[dest-offset+1:dest-offset+2],'little',signed=True)
                assert d==e
                crossed = (pc+2)>>8 != (pc+2+d)>>8
                crosses = (dest+2)>>8 != (dest+2+e)>>8
                assert not crosses or crossed
                if crossed and not crosses:
                    changes.append([pc,dest])
        code.append(f'{pc} {pc} {dest} {width} {owner}')

    # R292 placed the loop and its exit in former padding. All other
    # anchors retain R291's instruction widths, including the runtime.
    sizes = {op: width for width, ops in [(1,'88 e8 8a 18 c8'),
             (2,'a5 a9 a0 65 90 85 b0 69 91 c0'), (3,'8c 8e 8d 4c b9 4e 6e ad ac')]
             for op in bytes.fromhex(ops)}
    pc = 0x8e1
    while pc < 0x94e:
        width = sizes[raw[pc-offset]]
        add(pc,pc,width,23)
        pc += width
    assert pc == 0x94e
    for line in lines[1:count+1]:
        addr, owner, widths = line.split()
        pc = int(addr)
        for width in map(int,widths):
            if 0x900 <= pc < 0x964:
                pc += width
                continue
            if pc < start:
                dest = pc
            elif int(owner)==25:
                rel = pc-start
                if rel < 63 or 72 <= rel < 119:
                    # One interval with different instruction order.
                    code.append(f'{pc} {pc} 65536 {width} 25')
                    pc += width
                    continue
                dest = pc - (3 if rel < 72 else 48)
            elif int(owner) in (26,27):
                fn = 'renderOutcome' if int(owner)==26 else 'renderMessage'
                dest = pc+new[fn]-old[fn]
            else:
                dest = pc-delta
            add(pc,dest,width,owner)
            pc += width
    for rels in (range(60),range(69,71)):
        rel = rels.start
        while rel < rels.stop:
            width = {0x8e:3,0x8d:3,0xad:3,0xa9:2,0xa2:2,0xc9:2,0xd0:2}[b[rel]]
            identity = start if not rel else 65536+rel
            code.append(f'{identity} 65536 {start+rel} {width} 25')
            rel += width
        assert rel == rels.stop

    # Bind every label alias for every original RAM object and parameter.
    tail = lines[count+1:]
    n = int(tail[0])
    save = new['zeropage_literal_save']
    assert save == old['zeropage_literal_save']
    fields = [str(n+1), f'{save} {save} 1']
    for i,line in enumerate(tail[1:-4]):
        if i==n:
            assert int(line)==31
            fields.append(line)
            continue
        addr, same, *rest = map(int,line.split())
        assert addr==same
        targets = {new[k] for k,v in old.items() if v==addr}
        assert len(targets)==1
        dest = targets.pop()
        if i<n:
            length, = rest
            assert raw[addr-offset:addr-offset+length]==candidate[dest-offset:dest-offset+length]
        fields.append(' '.join(map(str,[addr,dest,*rest])))
    plan.write_text('\n'.join([str(len(code)),*code,*fields,*tail[-4:],str(start)])+'\n')
    return dict(name=name,source=source['source'],source_sha256=source['source_sha256'],
                prg_sha256=[sha(before),sha(after)],start=start,removed_crossings=changes,
                layout_sha256=sha(layout),plan_sha256=sha(plan))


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
    prior = read(HISTORY / 'round292-rotate-publication.json')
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
        # Corrupt the save, X, screen, color, compare, branch and else arm.
        raw = after.read_bytes()
        for rel in (1,4,6,8,11,49,51,70):
            addr = binding['start']+rel
            damaged = out/'damaged.prg'
            data = bytearray(raw)
            data[addr-ORIGIN+2] ^= 1
            damaged.write_bytes(data)
            q = subprocess.run([oracle,before,damaged,plan,'prefix'], capture_output=True,text=True)
            assert q.returncode == 5 and 'native failure' in q.stderr, (addr, q.stderr)
            faults.append(dict(name=name, pc=addr))
        jobs.extend((name, mode, before, after, plan) for mode in ("prefix","display", *MODES))

    def run(job):
        name, mode, before, after, plan = job
        path = out/f'native-{name}-{mode}.log'
        with path.open('w') as log:
            subprocess.run([oracle, before, after, plan, mode], stdout=log, stderr=log, check=True)
        row = read(path)
        assert row['status']=='green' and row['regressions']==0
        assert row['prefix_writes']==row['prefixes']*11+row['first_arm']*2
        if mode=='prefix':
            assert row['prefixes']==row['pairs']==65536 and row['first_arm']==256
            assert row['cycles'][0]-row['cycles'][1]==2*65536-256
            print(name, mode, row['pairs'], row['cycles'], flush=True)
            return dict(name=name, mode=mode, **row)
        old = next(v for v in prior['native']['rows']+prior['native']['display']
                   if v['mode'] == mode and v['name'] == name)
        assert row['pairs']==old['pairs'] and row['cycles'][0]==old['cycles'][1]
        assert row['prefixes']==(row['board_oracles'][0] if mode in ('startup','keys','display') else 0)
        assert row['cycles'][0]-row['cycles'][1]>=2*row['prefixes']-row['first_arm']
        if not row['prefixes']:
            assert row['cycles'][0]==row['cycles'][1]
        for key in ('hardware_peak', 'real_jsrs', 'board_oracles', 'source_cuts', 'formal_bytes',
                    'source_masks', 'validated_return_payload_bytes'):
            assert row[key][0] == row[key][1] == old[key][1]
        print(name, mode, row['pairs'], row['cycles'], flush=True)
        return dict(name=name, mode=mode, **row)

    with ThreadPoolExecutor(max_workers=2) as pool:
        rows = list(pool.map(run, jobs))
    display = [r for r in rows if r['mode'] == 'display']
    prefix = [r for r in rows if r['mode']=='prefix']
    rows = [r for r in rows if r['mode'] in MODES]
    pairs = sum(r['pairs'] for r in rows)
    assert pairs == 1656358
    proof = dict(status='green', pairs=pairs, rows=rows, display=display, prefix=prefix, bindings=bindings, faults=faults,
                 engine_source_sha256=sha(out/'check.cpp'))
    (out/'native-proof.json').write_text(json.dumps(proof, indent=2)+'\n')


if __name__ == '__main__':
    main()
