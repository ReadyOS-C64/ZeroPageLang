"""Replay R292 against R291 with physical call, data and display checks."""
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
    src = src[:first] + ' unsigned pixel; std::array<unsigned,8> slots; if(!(plan>>start>>stop>>pixel))return 4; for(auto& slot:slots)if(!(plan>>slot))return 4;\n' + src[end:]
    first = src.index('   if(a.reg.pc==start)')
    end = src.index('   if(!equal()||a.memory', first)
    src = src[:first] + (HISTORY/'round292-publication.inc').read_text() + src[end:]
    src = src.replace('scheduled_calls', 'binary_cells').replace('removed_binary_payload_writes', 'loop_after')
    src = src.replace('decimal_real_calls', 'loop_before')
    src = src.replace('return a.reg.pc==b.reg.pc;', 'return equal();')
    # Direct calls to render exercise all display paths, including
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
    prefix = 'zeropage_loop_inline_drawCell_pixelOffset_8_'
    start = old[prefix+'binary']
    assert start == 0x916 and new.pop(prefix+'exit') == 0x8e1
    assert old.keys() == new.keys()
    assert {k for k in old if old[k] != new[k]} == {
        prefix+k for k in ('high', 'binary', 'set', 'next')}
    assert new[prefix+'binary'] == 0x908
    assert new['zeropage_clear_unrolled'] == 0x964
    raw, candidate = before.read_bytes(), after.read_bytes()
    offset = ORIGIN-2
    expected = bytearray(raw)
    expected[0x8e1-offset:0x964-offset] = candidate[0x8e1-offset:0x964-offset]
    assert not any(candidate[0x94e-offset:0x964-offset])
    for k in ('publish', 'seed'):
        i = old[prefix+k]-offset+(3 if k=='publish' else 12)
        assert expected[i:i+3] == bytes.fromhex('4c 16 09')
        expected[i+1] = 8
    assert expected == candidate
    prev, now = [read(Path(str(p)+'.zpmap.json'))['sections'] for p in (before, after)]
    assert prev[2:] == now[2:] and now[0]['end'] == now[1]['start'] == 0x8e1
    assert now[1]['end'] == prev[1]['end'] == 0x964

    # Compact R291 candidate layout. Each run records start, function
    # owner and instruction widths. The remaining records are its physical
    # objects, functions, formals and source cut points at candidate PCs.
    layout = HISTORY / f'round291-{name}.layout'
    lines = layout.read_text().splitlines()
    count = int(lines[0])
    code = []
    for line in lines[1:count+1]:
        addr, owner, widths = line.split()
        pc = int(addr)
        for width in widths:
            dest = 65536 if 0x900 <= pc < 0x964 else pc
            code.append(f'{pc} {pc} {dest} {width} {owner}')
            pc += int(width)
    sizes = {op: size for size, ops in [(1,'88 e8 8a 18 c8'),
             (2,'a5 a9 a0 65 90 85 b0 69 91 c0'), (3,'8c 8e 8d 4c b9 4e 6e ad ac')]
             for op in bytes.fromhex(ops)}
    pc = 0x8e1
    while pc < 0x94e:
        width = sizes[candidate[pc-offset]]
        identity = start if pc == 0x908 else pc+65536
        code.append(f'{identity} 65536 {pc} {width} 23')
        pc += width
    assert pc == 0x94e
    tail = lines[count+1:]
    n = int(tail[0])
    save = new['zeropage_literal_save']
    tail[0] = str(n+1)
    tail.insert(1, f'{save} {save} 1')
    state = new['pixelOffset_offset']
    output = new['drawCell_offset']
    slots = [state,state+1,output,output+1,new['drawCell_pixel'],new['pixelOffset_pixel'],
             new['zeropage_call_arg_2'],new['drawCell_for_8_index']]
    assert len(set(slots)) == 8
    args = [start,old['for_8_done'],old['glyphFilled_pixel'],*slots]
    plan.write_text('\n'.join([str(len(code)),*code,*tail,' '.join(map(str,args))])+'\n')
    return dict(name=name, source=source['source'], source_sha256=source['source_sha256'],
                prg_sha256=[sha(before), sha(after)], slots=slots, layout_sha256=sha(layout),
                plan_sha256=sha(plan))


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
    prior = read(HISTORY / 'round291-indirect-display.json')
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
        # Faults in stride, mask, counter, pointer, display and exit.
        raw = after.read_bytes()
        for addr in (0x904,0x909,0x90c,0x912,0x91d,0x945,0x948,0x8fb):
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
        old = next(v for v in prior['native']['rows']+prior['native']['display']
                   if v['mode'] == mode and v['name'] == name)
        assert row['status']=='green' and row['pairs']==old['pairs']
        assert row['regressions']==0 and row['cycles'][0]==old['cycles'][1]
        cells = {'cell':40960, 'kernels':0}.get(mode,9*row['board_oracles'][0])
        assert row['binary_cells']==cells
        assert row['loop_before']-row['loop_after']==row['cycles'][0]-row['cycles'][1]==252*cells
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
