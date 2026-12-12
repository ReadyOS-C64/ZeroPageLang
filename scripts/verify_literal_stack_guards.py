"""Measure literal stack guards in normal CLI images and prove full state.

Uses original XOR/byte-nested protocols and the matched division pair, with
saved compiler and source identities. Isolated CPU packet tests supplement
complete startup/source/caller executions; they grant no optimizer permission.
"""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess

from call_calibration_measure import labels, prg_sys
from parameter_alias_protocol import cases as xor_cases
from byte_call_protocol import cases as byte_cases
from optimization_report import input_digest
from run_call_calibration import sha


def run(command, log):
    q = subprocess.run(command, capture_output=True, text=True, env=dict(os.environ,
        ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())))
    log.write_text(q.stdout + q.stderr)
    q.check_returncode()
    return q.stdout


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    for name in ('before','after','reference-controls','output'):
        ap.add_argument('--'+name,required=True,type=Path)
    args = ap.parse_args()
    out = args.output
    out.mkdir(parents=True,exist_ok=True)
    native = out/'literal-guard-native'
    cpp = Path('tests/perf/literal_stack_guard_peddle.cpp')
    run(['/usr/bin/clang++','-std=c++20','-O2',str(cpp),*[str(Path('third_party/peddle/Peddle')/name)
         for name in ('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(native)],out/'native-build.log')
    controls = json.loads(args.reference_controls.read_text())['rows']
    wanted = {'zeropage-xor-stack-xor':'xor','zeropage-byte-stack-byte_nested':'byte_nested'}
    tasks = [dict(name=r['name'],source=r['source'],reference=r,kind=wanted[r['name']])for r in controls if r['name']in wanted]
    assert len(tasks)==2
    tasks.append(dict(name='divide-stack',source='examples/benchmarks/arithmetic/divide_stack.zp64',reference=None,kind='divide'))
    rows=[]
    for task in tasks:
        name,source,kind=task['name'],Path(task['source']),task['kind']
        images=[]
        for phase,compiler in (('before',args.before),('after',args.after)):
            dest=out/(name+'-'+phase+'.prg')
            run([str(compiler),'compile',str(source),'-o',str(dest)],Path(str(dest)+'.log'))
            images.append(dest)
        if task['reference']:
            ref=task['reference']
            assert sha(source)==ref['source_sha256']and input_digest(source)==ref['input_sha256']
            assert sha(images[0])==ref['prg_sha256']
        lab=[labels(Path(str(p)+'.labels'))for p in images]
        assert lab[0]==lab[1], 'All old labels, call PCs and entries must remain fixed'
        maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images]
        for m in maps:m['prg'].pop('path')
        assert maps[0]==maps[1], 'No map, frame, section or memory reservation changes'
        asm=Path(str(images[1])+'.asm').read_text()
        match=re.search(r'; constant stack guard owner=(\w+) result=(\d+) extent=(\d+)\n.*?jmp (zeropage_stack_guard_\d+)_ok',asm,re.S)
        assert match and asm.count('; constant stack guard ')==1
        extent=int(match[3]);stem=match[4];overflow=lab[1][stem+'_overflow'];start=overflow-extent;done=lab[1][stem+'_ok']
        raw=[p.read_bytes()for p in images];origin=int.from_bytes(raw[0][:2],'little')
        assert len(raw[0])==len(raw[1])
        assert raw[0][:start-origin+2]==raw[1][:start-origin+2]and raw[0][overflow-origin+2:]==raw[1][overflow-origin+2:]
        stack=(dict(base=0xc8f9,capacity=256,zp_sp=0xe0,zp_fp=0xe2)if kind=='divide'else task['reference']['measurement']['footprint']['software_stack'])
        stack=dict(stack)
        for symbol,key in [('zeropage_stack_sp','zp_sp'),('zeropage_stack_fp','zp_fp')]:
            binding=re.search(r'(?m)^'+symbol+r' = \$([0-9a-fA-F]+)$',asm)
            assert binding
            value=int(binding[1],16)
            if key in stack:assert stack[key]==value
            stack[key]=value
        codes=[s for s in maps[1]['sections']if s['kind']=='code'and s['start']is not None]
        ordinary=[(s['start'],s['end'])for s in maps[1]['sections']if s['kind']in('static_frame','scratch','return_slot','data','bss')and s['start']is not None]
        plan=out/(name+'.plan')
        plan.write_text('\n'.join([f'{prg_sys(raw[1])} {lab[1]["benchmark"]} {start} {done} {stack["base"]} {stack["base"]+stack["capacity"]} {stack["zp_sp"]} {stack["zp_fp"]} {2 if kind=="divide"else 1} {len(codes)}',
            *[f'{s["start"]} {s["end"]}'for s in codes],str(len(ordinary)),*[f'{lo} {hi}'for lo,hi in ordinary]])+'\n')
        cases=[]
        if kind=='divide':
            for x in range(0,65536,127):
                for y in (0,1,2,3,7,255,256,257,32767,32768,65535):
                    cases.append([x&255,x>>8,y&255,y>>8,2,((x//y if y else 65535)+1)&65535,((y//x if x else 65535)+1)&65535,0x24,247])
            for bits in range(64):
                for sp in (127,247,253):
                    flags=0x20|(bits&7)|((bits&16)<<2)|((bits&32)<<2)
                    cases.append([255,255,1,1,2,256,1,flags,sp])
        else:
            for case in (xor_cases if kind=='xor'else byte_cases)(kind):
                inputs=list(case.inputs)
                assert len(inputs)<=4
                inputs+= [0]*(4-len(inputs))
                cases.append([*inputs,case.count,int.from_bytes(case.outputs,'little'),0,0x24,247])
        casefile=out/(name+'.cases')
        casefile.write_text('\n'.join(' '.join(map(str,row))for row in cases)+'\n')
        metrics=json.loads(run([str(native),*map(str,images),str(plan),str(casefile)],out/(name+'-native.log')))
        assert metrics['pairs']==len(cases)and metrics['oracles']==len(cases)and metrics['isolated_packet_pairs']==128
        if task['reference']:assert metrics['benchmark_cycles'][0]==task['reference']['measurement']['metrics']['cycles']
        faults=[]
        packet=raw[1][start-origin+2:overflow-origin+2]
        assert packet[0]==0xa9 and packet[2]==0xa2 and packet[4]==0xb8
        for fault,offset,value in [('x-result',3,packet[3]^1),('overflow-only',4,0xea)]:
            mutated=bytearray(raw[1]);mutated[start-origin+2+offset]=value
            path=out/(name+'-'+fault+'-fault.prg');path.write_bytes(mutated)
            q=subprocess.run([str(native),str(images[0]),str(path),str(plan),str(casefile)],capture_output=True,text=True)
            (out/(name+'-'+fault+'-fault.log')).write_text(q.stdout+q.stderr)
            assert q.returncode in(5,6)and not q.stdout
            faults.append(dict(name=fault,address=start+offset,status=q.returncode,diagnostic=q.stderr.strip(),sha256=sha(path)))
        row=dict(name=name,source=str(source),source_sha256=sha(source),input_sha256=input_digest(source),before=str(images[0]),after=str(images[1]),
            prg_bytes=[len(p)for p in raw],working_bytes=sum(hi-lo for lo,hi in ordinary),software_stack=stack,
            guard=dict(owner=match[1],result=int(match[2]),extent=extent,start=start,overflow=overflow,done=done),metrics=metrics,faults=faults)
        rows.append(row);print(name,json.dumps(metrics),flush=True)
    record=dict(status='green',before_compiler_sha256=sha(args.before),after_compiler_sha256=sha(args.after),rows=rows,
        method='Original full-width source and normal CLI images; every old label, callPC, map/frame/reservation unchanged and bytes outside guard unchanged. Complete startup/source/caller executions use independent original protocol oracles; full AXYP/SP, source/guard cuts with owned frames, ZP, arena and allhardwarebytes; ordered writes/allnoncodefinalRAM/realJSRRTS/FP-SP/canaries/peaks.128isolatednativepacket flag/register/SP comparisons per actualguard supplement wholeprogramproof. SourceDclear ABI; realX-result/V-only opcodefaultsreject.',
        sha256={str(p):sha(p)for p in [cpp,Path(__file__),args.reference_controls,native,*out.glob('*.prg*'),*out.glob('*.plan'),*out.glob('*.cases'),*out.glob('*native.log'),*out.glob('*fault.log')]if p.is_file()})
    (out/'measurements.json').write_text(json.dumps(record,indent=2)+'\n')


if __name__=='__main__':main()
