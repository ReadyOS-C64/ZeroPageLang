"""Replay R305 against R304 with physical call, data and display checks."""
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
    src = src[:first] + ' unsigned pixel; if(!(plan>>start>>stop>>pixel))return 4;\n' + src[end:]
    first = src.index('   if(a.reg.pc==start)')
    end = src.index('   if(!equal()||a.memory', first)
    src = src[:first] + (HISTORY/'round305-screen.inc').read_text() + src[end:]
    src = src.replace('scheduled_calls', 'binary_cells').replace('removed_binary_payload_writes', 'page_crossings')
    src = src.replace('decimal_real_calls', 'display_reads')
    src = src.replace('return a.reg.pc==b.reg.pc;', 'return equal();')
    src = src.replace('if(at>=0xd000)io.push_back', 'if(at>=0xd000||(at>=0x400&&at<0x800))io.push_back')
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
    layout = HISTORY/f'round305-{name}.layout'
    lines = layout.read_text().splitlines()
    n = int(lines[0])
    old, new = [labels(Path(str(p)+'.labels')) for p in (before, after)]
    trial = read(HISTORY/'round304-private-word-writes.json')['experimental_display']
    expected = next(r for r in trial if r['name']==name and r['mode']=='screen')
    assert [sha(before),sha(after)] == expected['prg_sha256']
    prefix = 'zeropage_loop_inline_drawCell_pixelOffset_8_'
    assert new.pop(prefix+'screen')==0x910 and new.keys()==old.keys()
    assert {k for k in old if old[k]!=new[k]}=={prefix+k for k in ('binary','next','set')}
    assert old[prefix+'binary']==0x94b and new[prefix+'binary']==0x946
    assert old[prefix+'exit']==0x8e1 and old[prefix+'rotate']==0x900
    assert old['zeropage_clear_unrolled']==0x964
    def writable(p):
        return [s for s in read(Path(str(p)+'.zpmap.json'))['sections'] if s['kind']!='code']
    assert writable(before)==writable(after)
    raw = bytearray(before.read_bytes())
    candidate = after.read_bytes()
    offset = ORIGIN-2
    raw[0x900-offset:0x964-offset] = candidate[0x900-offset:0x964-offset]
    for entry,delta in [('seed',12),('publish',3)]:
        j = old[prefix+entry]+delta-offset
        assert raw[j:j+3]==bytes.fromhex('4c 4b 09')
        raw[j+1]=0x46
    assert raw==candidate
    code = []
    for line in lines[1:n+1]:
        addr,owner,widths = line.split()
        pc = int(addr)
        for width in map(int,widths):
            if not 0x900<=pc<0x964:
                code.append(f'{pc} {pc} {pc} {width} {owner}')
            pc+=width
    # Decode only the two real schedules in the aligned private gap.
    widths = {0xb9:3,0x65:2,0x90:2,0xe8:1,0x8c:3,0x4e:3,0x6e:3,
              0x85:2,0x86:2,0xa0:2,0x8a:1,0xb0:2,0x69:2,0xa9:2,
              0x91:2,0x18:1,0x4c:3,0xad:3,0xac:3,0xc8:1,0xc0:2,0xe9:2,0xaa:1}
    for phase,image in enumerate((before.read_bytes(),candidate)):
        pc=0x900
        while image[pc-offset]:
            width=widths[image[pc-offset]]
            addr = [65536,65536]
            addr[phase] = pc
            identity = 0x94b if pc==(0x946 if phase else 0x94b) else pc
            code.append(f'{identity} {addr[0]} {addr[1]} {width} 23')
            pc+=width
        assert pc==(0x959 if phase else 0x957) and not any(image[pc-offset:0x964-offset])
    fields = [old[prefix+'binary'],new[prefix+'binary'],old['glyphFilled_pixel']]
    plan.write_text('\n'.join([str(len(code)),*code,*lines[n+1:],' '.join(map(str,fields))])+'\n')
    faults=[0x907,0x911,0x913,0x91c,0x92c,0x941,0x94b,0x94e,0x951]
    return dict(name=name,source=source['source'],source_sha256=source['source_sha256'],
                prg_sha256=[sha(before),sha(after)],mutations=faults,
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
    prior = read(HISTORY / 'round297-display-slots.json')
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
        for addr in binding['mutations']:
            damaged = out/'damaged.prg'
            data = bytearray(raw)
            data[addr-ORIGIN+2] ^= 1
            damaged.write_bytes(data)
            q = subprocess.run([oracle,before,damaged,plan,'keys'],capture_output=True,text=True)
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
        assert row['cycles'][0]-row['cycles'][1]==40*row['binary_cells']
        assert row['display_reads']==18*row['binary_cells']
        assert row['changed_raw_hardware_bytes_with_actual_call_provenance']==0
        assert row['binary_cells']==(40960 if mode=='cell' else 9*row['board_oracles'][0])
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
