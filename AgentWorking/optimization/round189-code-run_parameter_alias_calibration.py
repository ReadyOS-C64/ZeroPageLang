"""Compile and measure matched static/stack XOR/word calling examples.

Uses the existing Peddle runner and memory accounting with a separate integer
oracle. A separate direct static XOR profile exercises multi-argument preparation.
Original branch/leaf/nested source and measurement profiles stay intact.
"""
import argparse
import json
import os
from pathlib import Path
import shutil
import sys

from call_calibration_measure import make_machine, run_workload
from parameter_alias_protocol import cases, required_input_offsets
from run_call_calibration import ROOT, command_tool, run, sha


def main():
    if not __debug__:
        raise SystemExit('Verification requires assertions; do not use Python -O.')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--compiler', type=Path, default=ROOT / 'zig-out/bin/zp64c')
    parser.add_argument('--library', type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    compiler = output / 'zp64c-frozen'
    if compiler.exists():
        if sha(compiler) != sha(args.compiler):
            raise RuntimeError('output belongs to a different compiler; use another directory')
    else:
        shutil.copy2(args.compiler.resolve(), compiler)
    env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
    rows = []
    for variant, relative_source in (('static', 'examples/benchmarks/calls/xor_static.zp64'),
                                     ('stack', 'examples/benchmarks/calls/xor_stack.zp64'),
                                     ('direct-static', 'tests/fixtures/optimization/readonly_parameters_xor_runtime.zp64'),
                                     ('addition-static', 'tests/fixtures/optimization/readonly_parameters_add_runtime.zp64')):
        source = ROOT / relative_source
        folder = output / variant
        folder.mkdir(exist_ok=True)
        artifact = folder / 'workload.prg'
        command = [compiler, 'compile', source, '-o', artifact]
        run(command, folder, folder / 'compile.log', env)
        rows.append(dict(compiler='zeropage-xor-' + variant, compiler_sha256=sha(compiler),
                         workload='leaf' if variant=='addition-static' else 'xor', source_profile='xor-word-parameters', source=str(source),
                         source_sha256=sha(source), command=list(map(str, command)), artifact=str(artifact),
                         software_stack=dict(base=0xC800, capacity=256, zp_sp=0xF7, zp_fp=0xF9) if variant == 'stack' else None,
                         files={'workload.prg': sha(artifact)}))
    manifest = output / 'xor-builds.json'
    manifest.write_text(json.dumps(rows, indent=2) + '\n')
    lib, machine = make_machine(args.library.resolve())
    try:
        measured = [run_workload(lib, machine, row) if row['workload']=='leaf' else
                    run_workload(lib, machine, row, case_source=cases,
                                 required_inputs=required_input_offsets) for row in rows]
    finally:
        lib.calibration_destroy(machine)
    assert len(measured) == 4 and sum(row['cases'] for row in measured) == 900
    (output / 'xor-measurements.json').write_text(json.dumps(dict(status='green',
        runner_sha256=sha(args.library), manifest_sha256=sha(manifest), rows=measured), indent=2) + '\n')
    for row in measured:
        print(row['compiler'], row['cases'], row['footprint']['prg_bytes'], row['metrics']['cycles'])


if __name__ == '__main__':
    main()
