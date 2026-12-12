"""Replay R296 against R295 with physical call, data and display checks."""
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
    src = src[:first] + ' unsigned oldTop,done,call,leaf,staged,arg0,arg1,value0,value1,cursor,screen,selected,formal0,formal1; if(!(plan>>oldTop>>done>>call>>leaf>>staged>>arg0>>arg1>>value0>>value1>>cursor>>screen>>selected>>formal0>>formal1))return 4;\n' + src[end:]
    first = src.index('   if(a.reg.pc==start)')
    end = src.index('   if(!equal()||a.memory', first)
    src = src[:first] + (HISTORY/'round296-calls.inc').read_text() + src[end:]
    src = src.replace('scheduled_calls', 'board_entries').replace('removed_binary_payload_writes', 'forward_savings')
    src = src.replace('decimal_real_calls', 'hoist_savings')
    src = src.replace('return a.reg.pc==b.reg.pc;', 'return equal();')
    src = src.replace('a.reg.pc==p.inlineEnd[0])',
                      'a.reg.pc==p.inlineEnd[0]||a.reg.pc==0x90b||a.reg.pc==0x94e||a.reg.pc==0x90e)')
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
    layout = HISTORY/f'round295-{name}.layout'
    assert sha(layout)==dict(original='5e7b8a2617dce9d3953567a0c40a27f1c6f61ca8a9ccdeb37723124091106912',
                             idiomatic='fca97d479b17c30852762bc348491b20e854a13b4aeb11f08e5740523107b79a')[name]
    lines = layout.read_text().splitlines()
    n = int(lines[0])
    old, new = [labels(Path(str(p)+'.labels')) for p in (before, after)]
    expected = next(r for r in prior['experimental_calls'] if r['name']==name and r['mode']=='both')
    assert [sha(before),sha(after)] == expected['prg_sha256']
    leaf = new.pop('zeropage_forward_leaf')
    staged = new.pop('zeropage_forward_staged')
    assert new.keys()==old.keys()
    assert {k:new[k]-old[k] for k in old if new[k]!=old[k]}=={'for_9_top':18,'for_9_body':18}
    assert old['drawCell_color']==old['drawCell_screen']+2
    start, top, done, call = (old[k] for k in ('drawBoard','for_9_top','for_9_done','zeropage_scheduled_call_drawBoard_9'))
    fields = [top, done, call, leaf, staged] + [old[k] for k in (
        'zeropage_call_arg_0','zeropage_call_arg_1','drawCell_cell','drawCell_selected',
        'drawBoard_cursor','drawCell_screen','drawCell_cursor','glyphColor_cell','glyphColor_selected')]
    code = []
    for line in lines[1:n+1]:
        addr, owner, widths = line.split()
        pc = int(addr)
        for width in map(int,widths):
            changed = start<=pc<call or leaf-24<=pc<leaf or staged-12<=pc<staged
            code.append(f'{pc} {pc} {65536 if changed else pc} {width} {owner}')
            pc += width
    raw = after.read_bytes()
    sizes = {0xa2:2,0xa9:2,0x8d:3,0x8e:3,0xad:3,0xc9:2,0xb0:2,0xa8:1,0xb9:3,
             0x85:2,0xb1:2,0x8c:3,0x4c:3,0xea:1}
    for pc,end,owner in ((start,call,24),(leaf-24,leaf,23),(staged-12,staged,23)):
        while pc<end:
            i=pc-ORIGIN+2
            width=sizes[raw[i]]
            identity=top if pc==top+18 else pc if pc in (start,leaf-24,staged-12) else pc+65536
            code.append(f'{identity} 65536 {pc} {width} {owner}')
            if raw[i]==0x4c:
                assert int.from_bytes(raw[i+1:i+3],'little')==end
                assert all(x==(0xea if owner==24 else 0) for x in raw[i+3:end-ORIGIN+2])
                break
            pc+=width
    plan.write_text('\n'.join([str(len(code)),*code,*lines[n+1:],' '.join(map(str,fields))])+'\n')
    faults = [start+i for i in (12,14,28,30,36)] + [leaf-17,leaf-8,staged-11]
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
    prior = read(HISTORY / 'round295-mask-shift.json')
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
        boards = row['board_oracles'][0]
        cells = 81920 if mode=='cell' else 9*boards
        assert row['board_entries']==boards
        assert row['hoist_savings']==192*boards and row['forward_savings']==18*cells
        assert row['cycles'][0]-row['cycles'][1]==192*boards+18*cells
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
