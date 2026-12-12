"""Replay R297 against R296 with physical call, data and display checks."""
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
    src = src[:first] + ' unsigned capture,keysOld,keysNew; if(!(plan>>start>>stop>>capture>>keysOld>>keysNew))return 4;\n' + src[end:]
    first = src.index('   if(a.reg.pc==start)')
    end = src.index('   if(!equal()||a.memory', first)
    src = src[:first] + (HISTORY/'round297-slots.inc').read_text() + src[end:]
    src = src.replace('scheduled_calls', 'carried_indices').replace('removed_binary_payload_writes', 'relocated_returns')
    src = src.replace('decimal_real_calls', 'getin_entries')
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
    layout = HISTORY/f'round296-{name}.layout'
    assert sha(layout)==dict(original='69f1c33630d122e0a56955cd4eeb3472a679cbf2c271be5dec5c4b445ae765e1',
                             idiomatic='42bcbde1d7303e37de8465e2a3b00d53f6b195bb21eb5f32da270bcf0b04e1bc')[name]
    lines = layout.read_text().splitlines()
    n = int(lines[0])
    old, new = [labels(Path(str(p)+'.labels')) for p in (before, after)]
    expected = next(r for r in prior['experimental_layout'] if r['name']==name and r['mode']=='both')
    assert [sha(before),sha(after)] == expected['prg_sha256']
    assert old.keys()==new.keys()
    data = ('zeropage_math_tmp','zeropage_keyboard_key','zeropage_ptr_value',
            'zeropage_call_arg_0','zeropage_call_arg_1')
    routines = ('keyboardWaitPetscii','keyboardWaitPetsciiDown','keyboardWaitPetsciiUp',
                'clearScreen','clearScreenLoop')
    keys,clear = old[routines[0]],old['clearScreen']
    start,call = old['for_9_body'],old['zeropage_scheduled_call_drawBoard_9']
    base = new['zeropage_forward_staged']-9
    assert {k for k in old if old[k]!=new[k]}==set(data+routines)
    assert [new[k]-base for k in data]==[0,2,3,5,7]
    assert [new[k]-(call-29) for k in routines]==[0,0,10,21,25]
    assert before.stat().st_size-after.stat().st_size==50
    # Map sections may split, but no writable extent can become code.
    def sections(path):
        return read(Path(str(path)+'.zpmap.json'))['sections']
    def writable(path):
        return sorted((s['owner'],s['kind'],s['size'],tuple(s['labels'])) for s in sections(path)
                      if s['kind']!='code')
    assert writable(before)==writable(after)
    slots = [(s['start'],s['end'],s['kind'],s['owner']) for s in sections(after)
             if s['start'] is not None and (base<=s['start']<base+9 or call-29<=s['start']<call)]
    assert slots==[(base,base+2,'scratch','compiler'),(base+2,base+3,'data','runtime'),
                   (base+3,base+5,'scratch','compiler'),(base+5,base+9,'scratch','compiler'),
                   (call-29,call,'code','runtime')]
    raw = after.read_bytes()
    assert raw[base-ORIGIN+2:base-ORIGIN+11]==bytes(9)
    assert raw[start-ORIGIN+5]==0xa8
    for addr in (call-29,call-19):
        assert raw[addr-ORIGIN+2:addr-ORIGIN+5]==bytes.fromhex('20 e4 ff')
    code = []
    for line in lines[1:n+1]:
        addr, owner, widths = line.split()
        pc = int(addr)
        for width in map(int,widths):
            dest = pc
            if start+3<=pc<start+24:
                dest+=1
            elif pc==start+24:
                dest=65536
            elif pc==start+27:
                dest=start+3
            elif start+28<=pc<call:
                dest-=3
            elif clear<=pc<clear+7:
                dest=new['clearScreen']+pc-clear
            elif clear+7<=pc<keys:
                dest=65536
            elif keys<=pc<keys+21:
                dest=call-29+pc-keys
            code.append(f'{pc} {pc} {dest} {width} {owner}')
            pc+=width
    tail=lines[n+1:]
    moved=0
    for j in range(1,int(tail[0])+1):
        addr,other,size=map(int,tail[j].split())
        assert addr==other
        if addr>=old[data[0]]:
            tail[j]=f'{addr} {base+addr-old[data[0]]} {size}'
            moved+=size
    assert moved==9
    fields = [start,start+31,old['drawBoard_i'],keys,call-29]
    plan.write_text('\n'.join([str(len(code)),*code,*tail,' '.join(map(str,fields))])+'\n')
    faults=[start+3,start+6,start+11,start+14,call-28,call-18,call-7,call-5]
    return dict(name=name,source=source['source'],source_sha256=source['source_sha256'],
                prg_sha256=[sha(before),sha(after)],mutations=faults,slots=slots,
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
    prior = read(HISTORY / 'round296-display-calls.json')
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
        assert row['carried_indices']==9*boards
        assert row['cycles'][0]-row['cycles'][1]==36*boards
        assert row['getin_entries']==row['relocated_returns']
        assert (row['getin_entries']>0)==(mode in ('keys','startup'))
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
