"""Measure the same two runtime full-word divisions across native C64 compilers."""
import argparse
import json
import os
from pathlib import Path
import subprocess

from call_calibration_measure import make_machine, run_workload
from verify_static_calls import ROOT, cases, command_tool, sha, source


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ('compiler', 'library', 'output'):
        parser.add_argument('--'+key, type=Path, required=True)
    parser.add_argument('--tools', type=Path, default=ROOT.parent/'sidetris-compiler-comparison')
    args = parser.parse_args()
    out = args.output.resolve()
    tools = args.tools.resolve()
    pins = json.loads((tools/'TOOLCHAINS.json').read_text())
    oscar = tools/pins['oscar64']['executable']
    prog8 = tools/pins['prog8']['jar']
    assembler = command_tool('ZEROPAGE_64TASS', '64tass', '64tass')
    java = command_tool('ZEROPAGE_JAVA','java','java')
    assert sha(oscar)==pins['oscar64']['sha256'] and sha(prog8)==pins['prog8']['sha256']
    env = dict(os.environ, PATH=str(assembler.parent)+os.pathsep+os.environ['PATH'],
               ZEROPAGE_64TASS=str(assembler))
    lib, machine = make_machine(args.library.resolve())
    rows = []
    try:
        for profile in ('zeropage-static','zeropage-stack','oscar64-size','oscar64-speed','prog8','prog8-nosysinit'):
            folder = out/profile
            folder.mkdir(parents=True, exist_ok=True)
            image = folder/'workload.prg'
            stack = None
            if profile.startswith('zeropage'):
                src = source('divide', profile.split('-')[1])
                exe = args.compiler.resolve()
                cmd = [exe, 'compile', src, '-o', image]
                if profile.endswith('stack'):
                    stack = dict(base=0xc8f9, capacity=256, zp_sp=0xe0, zp_fp=0xe2)
            elif profile.startswith('oscar64'):
                src = ROOT/'examples/comparison/arithmetic/divide.c'
                exe = oscar
                cmd = [exe, '-ii='+str(tools/'tools/oscar64/include'), '-n',
                       '-Os' if profile.endswith('size') else '-O3', '-tm=c64', '-tf=prg', '-g', '-o=workload.prg', src]
            else:
                src = ROOT/'examples/comparison/arithmetic/divide.p8'
                exe = prog8
                consumed = folder/'workload.p8'
                prefix = '%option no_sysinit\n' if profile.endswith('nosysinit') else ''
                consumed.write_text(prefix+src.read_text())
                cmd = [java, '-jar', exe, '-target', 'c64', '-out', folder, consumed]
            result = subprocess.run(cmd, cwd=folder, env=env, text=True, capture_output=True)
            (folder/'compile.log').write_text(result.stdout+result.stderr)
            result.check_returncode()
            request = dict(compiler=profile, workload='divide', artifact=str(image),
                           files={'workload.prg':sha(image)}, software_stack=stack)
            row = run_workload(lib, machine, request, case_source=cases, required_inputs=lambda w,c:range(4))
            assert row['cases']==5687
            (folder/'full.json').write_text(json.dumps(row)+'\n')
            times = row.pop('cases_detail')
            if not rows:
                baseline = times
            assert [x['name'] for x in times] == [x['name'] for x in baseline]
            deltas = [x['cycles']-y['cycles'] for x,y in zip(times,baseline)]
            row.update(compiler_sha256=sha(exe), source=str(src.relative_to(ROOT)), source_sha256=sha(src),
                       consumed_sha256=sha(cmd[-1]) if profile.startswith('prog8') else sha(src),
                       faster_than_static=sum(x<0 for x in deltas), slower_than_static=sum(x>0 for x in deltas),
                       cycle_delta_range=[min(deltas),max(deltas)])
            del row['image']
            rows.append(row)
            print(profile, row['metrics']['cycles'], row['footprint']['prg_bytes'],
                  row['footprint']['total_distinct_zp_bytes'], row['metrics']['peak_hardware_stack_additional_bytes'],flush=True)
    finally:
        lib.calibration_destroy(machine)
    data = dict(status='green',rows=rows,oscar64=pins['oscar64']['version'],prog8=pins['prog8']['version'],
                library_sha256=sha(args.library),assembler_sha256=sha(assembler),script_sha256=sha(Path(__file__)))
    (out/'comparison.json').write_text(json.dumps(data,indent=2)+'\n')


if __name__ == '__main__':
    main()
