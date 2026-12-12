"""Reproduce the R292 nested stack selection profile with Peddle."""
import argparse
import ctypes
import json
import os
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT/'scripts'))
from call_calibration_measure import make_machine, run_workload
from run_call_calibration import command_tool, sha


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    parser.add_argument('--compiler', type=Path, default=ROOT/'zig-out/bin/zp64c')
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    lib = ROOT/'third_party/peddle'
    source = ROOT/'tests/perf/call_calibration_peddle.cpp'
    body = source.read_text()
    assert body.count('stepInstruction();') == 1
    body = body.replace('#include "../../third_party/peddle/zeropage_peddle.cpp"',
                        '#include "zeropage_peddle.cpp"\nextern "C" {uint64_t cycles_at[65536]={};}')
    body = body.replace('stepInstruction();', '''
            const auto pc = reg.pc;
            const auto t = clock;
            stepInstruction();
            if (phase == 1) cycles_at[pc] += clock - t;''')
    cpp = out/'profile.cpp'
    cpp.write_text(body)
    profile = out/'profile.dylib'
    subprocess.run([os.environ.get('CXX','c++'),'-std=c++20','-O2','-dynamiclib','-I',lib,
                    '-I',lib/'Peddle',cpp,*sorted((lib/'Peddle').glob('*.cpp')),
                    '-o',profile],check=True)
    prg = out/'workload.prg'
    sample = ROOT/'examples/benchmarks/calls/real_calls/nested_stack.zp64'
    tass = command_tool('ZEROPAGE_64TASS','64tass','64tass')
    subprocess.run([args.compiler.resolve(),'compile',sample,'-o',prg],
                   env=dict(os.environ,ZEROPAGE_64TASS=str(tass)),check=True,capture_output=True)
    assert sha(prg) == '3bf78901dfe6b3ce536579f15792cc3a3869d0c4df641fab5dedbf7132dbf2a2'
    row = dict(workload='nested',compiler='zeropage-real-call-stack',artifact=str(prg),
               files={'workload.prg':sha(prg)},software_stack=dict(base=0xc800,capacity=256))
    lib, machine = make_machine(profile)
    try:
        report = run_workload(lib,machine,row)
        costs = (ctypes.c_uint64*65536).in_dll(lib,'cycles_at')
        assert sum(costs)==report['metrics']['cycles']==147372
        totals = dict(inputs=report['cases'],cycles=sum(costs),mix_calls=costs[0x86f]//6,
                      frame_setup_and_restore_cycles=sum(costs[0x867:0x86f])+sum(costs[0x872:0x87a]),
                      argument_preparation_cycles=sum(costs[0x855:0x867]))
        print(json.dumps(totals,indent=2))
    finally:
        lib.calibration_destroy(machine)


if __name__ == '__main__':
    main()
