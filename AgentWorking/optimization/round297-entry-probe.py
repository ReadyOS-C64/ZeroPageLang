"""Measure private stack entry reloads independently of the compiler."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))
from run_real_call_calibration import command_tool, make_machine, run_workload, sha, verify_native_calls
from call_calibration_measure import labels


def main():
    if not __debug__:
        raise RuntimeError('requires assertions')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    parser.add_argument('--compiler', type=Path, default=ROOT/'zig-out/bin/zp64c')
    parser.add_argument('--library', type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True,exist_ok=True)
    tass = command_tool('ZEROPAGE_64TASS','64tass','64tass')
    lib, machine = make_machine(args.library.resolve())
    rows = []
    for workload, helper, loads in [('branch','workload_charge','    lda $c802\n'),
                                    ('nested','workload_update','    ldx #$00\n    lda $c802\n')]:
        source = ROOT/f'examples/benchmarks/calls/real_calls/{workload}_stack.zp64'
        old = out/(workload+'.prg')
        subprocess.run([args.compiler.resolve(),'compile',source,'-o',old],check=True,
                       env=dict(os.environ,ZEROPAGE_64TASS=str(tass)),capture_output=True)
        text = Path(str(old)+'.asm').read_text()
        anchor = helper+':\n'
        assert text.count(anchor+loads)==1
        assert text.count('    jsr '+helper+'\n')==1
        new = out/(workload+'-carry.prg')
        asm = Path(str(new)+'.asm')
        asm.write_text(text.replace(anchor+loads,anchor))
        subprocess.run([tass,'--m65xx','--cbm-prg','-q','--vice-labels','-l',str(new)+'.labels','-o',new,asm],check=True)
        # Translate only the working ranges read by run_workload. The
        # experimental file has no compiler-generated section map.
        delta = old.stat().st_size-new.stat().st_size
        assert delta==(3 if workload=='branch' else 5)
        moved = labels(Path(str(new)+'.labels'))
        original = labels(Path(str(old)+'.labels'))
        assert original[helper]==moved[helper]
        data=json.loads(Path(str(old)+'.zpmap.json').read_text())
        work=[]
        for section in data['sections']:
            if section['start'] is None or section['kind'] not in ('static_frame','scratch','data','bss','return_slot'):
                continue
            assert section['start']>original[helper]
            assert all(moved[k]==original[k]-delta for k in section['labels'])
            work.append(dict(section,start=section['start']-delta,end=section['end']-delta))
        Path(str(new)+'.zpmap.json').write_text(json.dumps(dict(sections=work)))
        measurements=[]
        for prg in (old,new):
            row=dict(compiler='zeropage-real-call-stack',workload=workload,artifact=str(prg),
                     software_stack=dict(base=0xc800,capacity=256),files={'workload.prg':sha(prg)})
            verify_native_calls(lib,row,'stack',require_all_source_calls=False)
            measurements.append(run_workload(lib,machine,row))
        a,b=measurements
        assert a['cases']==b['cases']
        diffs = []
        for x,y in zip(a['cases_detail'],b['cases_detail'],strict=True):
            assert x['name']==y['name']
            diffs.append(y['cycles']-x['cycles'])
        rows.append(dict(workload=workload,cases=len(diffs),improved=sum(d<0 for d in diffs),
                         slower=sum(d>0 for d in diffs),cycles=[r['metrics']['cycles'] for r in measurements],
                         prg_bytes=[p.stat().st_size for p in (old,new)],prg_sha256=list(map(sha,(old,new)))))
    lib.calibration_destroy(machine)
    print(json.dumps(rows,indent=2))


if __name__=='__main__':
    main()
