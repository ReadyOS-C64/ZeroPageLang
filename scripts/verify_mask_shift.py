"""Replay R295 against R294 with physical call, data and display checks."""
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
    src = src[:first] + (HISTORY/'round295-mask.inc').read_text() + src[end:]
    src = src.replace('scheduled_calls', 'binary_cells').replace('removed_binary_payload_writes', 'shift_after')
    src = src.replace('decimal_real_calls', 'shift_before')
    src = src.replace('return a.reg.pc==b.reg.pc;', 'return equal();')
    src = src.replace('a.reg.pc==p.inlineEnd[0])',
                      'a.reg.pc==p.inlineEnd[0]||a.reg.pc==0x911)')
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
    source = next(r for r in prior['native']['bindings'] if r['name']==name)
    assert sha(ROOT/source['source'])==source['source_sha256']
    assert sha(before)==source['prg_sha256'][1]
    layout = HISTORY/f'round294-{name}.layout'
    assert sha(layout)==dict(original='5ea60b55f0b6b9caa4092deea77f0f78bf064caae75ad993f5c930d8151467f7',
                             idiomatic='50dcffb8eff6f84474c013c62c174515380579eb798cb162f88dc52b12add182')[name]
    lines = layout.read_text().splitlines()
    n = int(lines[0])
    old, new = [labels(Path(str(p)+'.labels')) for p in (before, after)]
    prefix = 'zeropage_loop_inline_drawCell_pixelOffset_8_'
    assert new.pop(prefix+'masked')==0x90e
    assert new.keys()==old.keys()
    assert {k for k in old if new[k]!=old[k]}=={prefix+k for k in ('binary','set','next')}
    raw = bytearray(before.read_bytes())
    pos = 0x908-ORIGIN+2
    assert old[prefix+'binary']==0x908 and new[prefix+'binary']==0x94b
    assert raw[pos:pos+9:3]==bytes.fromhex('8c 4e 6e')
    high = old['zeropage_loop_mask_drawCell_8_high']
    assert int.from_bytes(raw[pos+4:pos+6],'little')==high
    seed = raw[pos:pos+9] + bytes.fromhex('4c 0e 09')
    body = raw[pos:pos+4]+raw[pos+7:pos+70]
    assert body[31:34]==bytes.fromhex('4c 40 09') and body[59:61]==bytes.fromhex('90 b8')
    body[32],body[60] = 0x3d,0xbb
    raw[pos:pos+92] = body+seed+bytes(13)
    code = []
    entries = 0
    for line in lines[1:n+1]:
        addr, owner, widths = line.split()
        pc = int(addr)
        for width in map(int,widths):
            i = pc-ORIGIN+2
            if pc>=0x964 and raw[i:i+3]==bytes.fromhex('4c 08 09'):
                raw[i+1]=0x4b
                entries+=1
            dest = pc-3 if 0x911<=pc<0x94e else 65536 if pc==0x90e else pc
            code.append(f'{pc} {pc} {dest} {width} {owner}')
            pc += width
    assert entries==2 and raw==after.read_bytes()
    for pc in range(0x94b,0x957,3):
        code.append(f'{0x908+pc-0x94b} 65536 {pc} 3 23')
    plan.write_text('\n'.join([str(len(code)),*code,*lines[n+1:],str(high)])+'\n')
    return dict(name=name,source=source['source'],source_sha256=source['source_sha256'],
                prg_sha256=[sha(before),sha(after)],high=high,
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
    prior = read(HISTORY / 'round293-display-layout.json')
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
        raw = after.read_bytes()
        for addr in (0x909,0x90c,0x90f,0x944,0x94c,0x94f,0x952,0x955):
            damaged = out/'damaged.prg'
            data = bytearray(raw)
            data[addr-ORIGIN+2] ^= 1
            damaged.write_bytes(data)
            q = subprocess.run([oracle,before,damaged,plan,'startup'],capture_output=True,text=True)
            assert q.returncode==5 and 'native failure' in q.stderr,(addr,q.stderr)
            faults.append(dict(name=name,pc=addr))
        jobs.extend((name,mode,before,after,plan) for mode in ('prefix','display',*MODES))

    def run(job):
        name, mode, before, after, plan = job
        path = out/f'native-{name}-{mode}.log'
        with path.open('w') as log:
            subprocess.run([oracle, before, after, plan, mode], stdout=log, stderr=log, check=True)
        row = read(path)
        assert row['status']=='green' and row['regressions']==0
        old = next(v for v in prior['native']['rows']+prior['native']['display']+prior['native']['prefix']
                   if v['mode']==mode and v['name']==name)
        assert row['pairs']==old['pairs'] and row['cycles'][0]==old['cycles'][1]
        cells = {'cell':40960, 'kernels':0, 'prefix':0}.get(mode,9*row['board_oracles'][0])
        assert row['binary_cells']==cells
        assert row['shift_before']==144*cells and row['shift_after']==99*cells
        assert row['cycles'][0]-row['cycles'][1]==45*cells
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
