"""Measure byte arithmetic/branch workloads with source-owned static/stack calls."""
import argparse
import json
import os
from pathlib import Path
import shutil

from byte_call_protocol import WORKLOADS, cases, required_input_offsets
from call_calibration_measure import make_machine, run_workload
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
    for workload in WORKLOADS:
        for variant in ('static', 'stack'):
            source = ROOT / f'examples/benchmarks/calls/{workload}_{variant}.zp64'
            folder = output / workload / variant
            folder.mkdir(parents=True, exist_ok=True)
            artifact = folder / 'workload.prg'
            command = [compiler, 'compile', source, '-o', artifact]
            run(command, folder, folder / 'compile.log', env)
            metadata = json.loads(Path(str(artifact) + '.zpmap.json').read_text())
            arena = next((r for r in metadata['memory_regions'] if r['name'] == 'frames'), None)
            assert bool(arena) == (variant == 'stack')
            rows.append(dict(compiler='zeropage-byte-' + variant, compiler_sha256=sha(compiler),
                             workload=workload, source_profile='byte-parameters', source=str(source),
                             source_sha256=sha(source), command=list(map(str, command)), artifact=str(artifact),
                             software_stack=dict(base=arena['start'], capacity=arena['size']) if arena else None,
                             files={'workload.prg': sha(artifact)}))
    manifest = output / 'byte-builds.json'
    manifest.write_text(json.dumps(rows, indent=2) + '\n')
    lib, machine = make_machine(args.library.resolve())
    try:
        measured = [run_workload(lib, machine, row, case_source=cases,
                                 required_inputs=required_input_offsets) for row in rows]
    finally:
        lib.calibration_destroy(machine)
    assert len(measured) == 4 and sum(r['cases'] for r in measured) == 1028
    (output / 'byte-measurements.json').write_text(json.dumps(dict(status='green',
        runner_sha256=sha(args.library), manifest_sha256=sha(manifest), rows=measured), indent=2) + '\n')
    for row in measured:
        print(row['compiler'], row['workload'], row['cases'], row['footprint']['prg_bytes'],
              row['metrics']['cycles'], row['footprint']['linker']['resident_working_bytes'],
              row['footprint']['software_stack_written_high_water'])


if __name__ == '__main__':
    main()
