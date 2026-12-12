"""Verify and measure both parameter ABIs against saved pre-pass normal CLI.

Run with --before/--after compiler paths and --output evidence directory.
Uses actual benchmark startup, calls, stack payloads and complete machine state.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess

from call_calibration_measure import labels, prg_sys
from optimization_report import input_digest


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def run(command, log):
    result = subprocess.run(command, capture_output=True, text=True,
                            env=dict(os.environ, ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())))
    log.write_text(result.stdout + result.stderr)
    result.check_returncode()
    return result.stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--before', required=True, type=Path)
    parser.add_argument('--after', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    out = args.output
    out.mkdir(parents=True, exist_ok=True)
    native = out / 'word-funnel-native'
    cpp = Path('tests/perf/word_funnel_peddle.cpp')
    command = ['/usr/bin/clang++', '-std=c++20', '-O2', str(cpp),
               *[str(Path('third_party/peddle/Peddle') / name) for name in
                 ('Peddle.cpp', 'PeddleDebugger.cpp', 'PeddleDisassembler.cpp', 'StrWriter.cpp')], '-o', str(native)]
    run(command, out / 'native-build.log')
    rows = []
    for mode in ('static', 'stack'):
        source = Path(f'examples/benchmarks/arithmetic/divide_{mode}.zp64')
        images = []
        maps = []
        labs = []
        for stage, compiler in (('before', args.before), ('after', args.after)):
            dest = out / f'{mode}-{stage}.prg'
            run([str(compiler), 'compile', str(source), '-o', str(dest)], Path(str(dest) + '.log'))
            images.append(dest)
            maps.append(json.loads(Path(str(dest) + '.zpmap.json').read_text()))
            labs.append(labels(Path(str(dest) + '.labels')))
        assert images[0].stat().st_size == images[1].stat().st_size
        assert all(labs[1].get(key) == value for key, value in labs[0].items()), 'Old label/return PC moved'
        asm = Path(str(images[1]) + '.asm').read_text()
        matches = re.findall(r'; word funnel owner=(\w+) lhs=(\w+) rhs=(\w+) extent=(\d+) variant=(\d+)', asm)
        assert len(matches) == 1 and matches[0][0] == 'math_divide'
        extent = int(matches[0][3])
        done = labs[1]['zeropage_word_funnel_math_divide_0_done']
        start = done - extent
        raw = [p.read_bytes() for p in images]
        origin = int.from_bytes(raw[0][:2], 'little')
        assert raw[0][:start-origin+2] == raw[1][:start-origin+2]
        assert raw[0][done-origin+2:] == raw[1][done-origin+2:], 'Changed bytes outside selected packet'
        codes = [s for s in maps[1]['sections'] if s['kind'] == 'code' and s['start'] is not None]
        ordinary = [(s['start'], s['end']) for s in maps[1]['sections']
                    if s['kind'] in ('static_frame', 'scratch', 'return_slot', 'data', 'bss') and s['start'] is not None]
        base, end = (0xc8f9, 0xc9f9) if mode == 'stack' else (0, 0)
        plan = out / f'{mode}.plan'
        plan.write_text('\n'.join([
            f'{prg_sys(raw[1])} {labs[1]["benchmark"]} {start} {done} {base} {end} {len(codes)}',
            *[f'{s["start"]} {s["end"]}' for s in codes], str(len(ordinary)),
            *[f'{lo} {hi}' for lo, hi in ordinary]]) + '\n')
        metrics = json.loads(run([str(native), *map(str, images), str(plan)], out / f'{mode}-native.log'))
        # Real opcode faults. The final ASL fault changes only carry at the
        # packet boundary (A is replaced by TYA); final results alone miss it.
        faults = []
        packet = raw[1][start-origin+2:done-origin+2]
        assert packet[7] == 0x2a
        carry = packet.index(bytes.fromhex('0a0a984c')) + 1
        for name, offset, old, new in [('lost-seed', 7, 0x2a, 0x0a), ('carry-only', carry, 0x0a, 0x4a)]:
            mutated = bytearray(raw[1])
            index = start-origin+2+offset
            assert mutated[index] == old
            mutated[index] = new
            path = out / f'{mode}-{name}-fault.prg'
            path.write_bytes(mutated)
            result = subprocess.run([str(native), str(images[0]), str(path), str(plan)], capture_output=True, text=True)
            (out / f'{mode}-{name}-fault.log').write_text(result.stdout + result.stderr)
            assert result.returncode == 5 and not result.stdout and 'cuts0' in result.stderr
            faults.append(dict(name=name, address=start+offset, expected_return_code=5,
                               diagnostic=result.stderr.strip(), sha256=sha(path)))
        row = dict(mode=mode, source=str(source), source_sha256=sha(source), input_sha256=input_digest(source),
                   before=str(images[0]), after=str(images[1]), prg_bytes=[p.stat().st_size for p in images],
                   working_bytes=sum(hi-lo for lo,hi in ordinary), arena_reserved_bytes=end-base,
                   packet=dict(owner=matches[0][0], extent=extent, variant=int(matches[0][4]), start=start, end=done),
                   metrics=metrics, rejected_actual_opcode_faults=faults)
        rows.append(row)
        print(mode, json.dumps(metrics), flush=True)
    record = dict(status='green', method='Actual normal CLI images, same full-word source engine and runtime inputs; only wrapper parameter ABI/arena differs. Source D-clear ABI. Complete AXYP/SP, own JSR/RTS bytes, ordered ordinary/compiler writes, all non-code final RAM; source and packet cuts include owned frames, arena, all ZP and all 256 hardware stack bytes. No opcode/flag/parameter/source substitutions.',
                  before_compiler_sha256=sha(args.before), after_compiler_sha256=sha(args.after), rows=rows,
                  sha256={str(p):sha(p) for p in [cpp,Path(__file__),native,*out.glob('*.prg*'),*out.glob('*.plan'),*out.glob('*native.log')] if p.is_file()})
    (out / 'measurements.json').write_text(json.dumps(record, indent=2) + '\n')


if __name__ == '__main__':
    main()
