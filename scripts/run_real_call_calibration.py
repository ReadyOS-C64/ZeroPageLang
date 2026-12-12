"""Measure explicit static/stack helper ABIs and verify actual native calls.

These separate profiles supplement the natural/private-helper matrix. No source
is generated or modified by this runner. Peddle checks parameter RAM and AX
results at real call/return boundaries as well as the shared performance oracle.
"""
import argparse
import ctypes as c
import json
import os
from pathlib import Path
import re
import shutil

from call_calibration_measure import (INITIAL_SP, SENTINEL, make_machine,
                                      prg_sys, run_workload, seed_memory)
from call_calibration_protocol import Case, oracle, word
from run_call_calibration import ROOT, command_tool, run, sha
from verify_pointer_reuse import Image
from verify_runtime_loop_pages import bind

PARAMS = {
    'branch': {'workload_charge': (('total', 2), ('sample', 1))},
    'leaf': {'workload_step': (('state', 2), ('input', 2))},
    'nested': {'workload_update': (('state', 2), ('input', 2)),
               'workload_mix': (('word', 2), ('salt', 2))},
}


def freeze_inputs(output, manifest):
    path = output / 'inputs.json'
    if path.exists():
        if json.loads(path.read_text()) != manifest:
            raise AssertionError('benchmark inputs changed; use a new output directory')
    else:
        path.write_text(json.dumps(manifest, indent=2) + '\n')


def validate_pair(workload, static, stack):
    """Fail if the source pair changes more than the declared ABI/arena."""
    for convention, text in (('static', static), ('stack', stack)):
        for helper in PARAMS[workload]:
            pattern = rf'fn {helper}\([^\n]+\) callconv\(\.{convention}\) u16\s*\{{'
            if len(re.findall(pattern, text)) != 1:
                raise AssertionError((helper, convention, 'explicit helper ABI required'))
    normalized = stack.replace('    region frames: c64 at 0xc800 size 256;\n', '')
    normalized = normalized.replace('    stack in frames;\n', '')
    normalized = normalized.replace('callconv(.stack)', 'callconv(.static)')
    if static != normalized:
        raise AssertionError((workload, 'source pair differs beyond ABI/arena'))


def expected_calls(workload, seed, sample, count):
    """Expected preorder entries, complete scalar params, and word results."""
    events = []
    state = seed
    for i in range(count):
        if workload == 'branch':
            current = (sample + 9 * i) & 255
            result = (state + (3 if current < 64 else 256 if current < 160 else 512)) & 65535
            events.append(('workload_charge', (state, current), result))
        elif workload == 'leaf':
            result = (state + i + 3 + 0x8100) & 65535
            events.append(('workload_step', (state, i + 3), result))
        elif workload == 'nested':
            left = (state + 4 * i) & 65535
            mixed = (left + i + 0x0305) & 65535
            result = (left + mixed) & 65535
            events += [('workload_update', (state, i), result),
                       ('workload_mix', (left, i), mixed)]
        else:
            raise ValueError(workload)
        state = result
    if state != oracle(workload, seed, count, sample):
        raise AssertionError('entry oracle disagrees with independent output oracle')
    return events


def compare_rows(reference, candidate):
    """Compare exact source profiles and every case, retaining regressions."""
    def key(row):
        return row['compiler'], row['workload']
    before = {key(r): r for r in reference}
    after = {key(r): r for r in candidate}
    if before.keys() != after.keys() or len(before) != len(reference) or len(after) != len(candidate):
        raise AssertionError('different or duplicate benchmark profiles')
    rows = []
    for k, old in before.items():
        new = after[k]
        if old['source_sha256'] != new['source_sha256']:
            raise AssertionError((k, 'different source input'))
        left, right = old['measurement'], new['measurement']
        a = {r['name']: r for r in left['cases_detail']}
        b = {r['name']: r for r in right['cases_detail']}
        if a.keys() != b.keys() or len(a) != left['cases'] or len(b) != right['cases']:
            raise AssertionError((k, 'different or duplicate cases'))
        if any(sum(case['cycles'] for case in m['cases_detail']) != m['metrics']['cycles'] for m in (left, right)):
            raise AssertionError((k, 'aggregate cycles do not match saved cases'))
        deltas = {name: b[name]['cycles'] - a[name]['cycles'] for name in a}
        rows.append(dict(compiler=k[0], workload=k[1],
                         prg_bytes=[left['footprint']['prg_bytes'], right['footprint']['prg_bytes']],
                         cycles=[left['metrics']['cycles'], right['metrics']['cycles']],
                         working_ram=[left['footprint']['linker']['resident_working_bytes'],
                                      right['footprint']['linker']['resident_working_bytes']],
                         footprints=[left['footprint'], right['footprint']],
                         hardware_peak=[left['metrics']['peak_hardware_stack_additional_bytes'],
                                        right['metrics']['peak_hardware_stack_additional_bytes']],
                         case_cycle_deltas=deltas,
                         regressions={n: d for n, d in deltas.items() if d > 0}))
    return rows


def source_event(expected, start, name, params, require_all):
    """Match every retained native call to its original ordered source event.

    Pure recurrence summaries may skip source calls. They do not permit an
    extra, reordered or differently parameterized actual helper call.
    """
    for i in range(start, min(start + 1, len(expected)) if require_all else len(expected)):
        if (name, params) == expected[i][:2]:
            return i
    raise AssertionError(('actual typed parameter RAM', name, params, start, expected))


def verify_native_calls(library, row, convention, *, helper_params=None,
                        oracle_fn=oracle, expected_calls_fn=expected_calls,
                        require_all_source_calls=True):
    """Observe actual executed JSR/RTS and full physical parameter RAM."""
    image = Image(library, Path(row['artifact']))
    m = image.machine
    helpers = PARAMS[row['workload']] if helper_params is None else helper_params
    by_address = {image.labels[name]: name for name in helpers}
    asm = Path(row['artifact'] + '.asm').read_text()
    pointers = {}
    for name in ('zeropage_stack_sp', 'zeropage_stack_fp'):
        match = re.search(r'^' + name + r' = \$([0-9a-fA-F]+)$', asm, re.M)
        if match:
            pointers[name] = int(match[1], 16)
    def read_word(address):
        return image.read(m, address) | image.read(m, address + 1) << 8
    if convention == 'stack':
        assert set(pointers) == {'zeropage_stack_sp', 'zeropage_stack_fp'}
    load = bind(library, 'load', [c.c_void_p, c.c_uint16, c.POINTER(c.c_uint8), c.c_size_t])
    prg = Path(row['artifact']).read_bytes()
    origin = int.from_bytes(prg[:2], 'little')
    end = origin + len(prg) - 2
    records = []
    try:
        for seed, sample, count in ((0, 255, 0), (65535, 63, 1),
                                    (33023, 159, 2), (32767, 255, 17)):
            inputs = word(seed) + bytes((sample, count) if row['workload'] == 'branch' else (count,))
            case = Case(f'native_{seed}_{sample}_{count}', inputs,
                        word(oracle_fn(row['workload'], seed, count, sample)), count=count)
            memory = seed_memory(prg, origin, end, case)
            raw = (c.c_uint8 * 65536).from_buffer(memory)
            load(m, 0, raw, len(memory))
            image.reset(m)
            image.set_pc(m, prg_sys(prg))
            image.set_sp(m, INITIAL_SP)
            image.set_a(m, 0x59)
            image.set_x(m, 0xa6)
            image.set_y(m, 0x37)
            image.set_p(m, 0x24)  # source language uses binary arithmetic
            expected = expected_calls_fn(row['workload'], seed, sample, count)
            entries, returns, calls = [], [], []
            next_source_event = 0
            for _ in range(100000):
                regs = image.regs(m)
                if regs.pc == SENTINEL:
                    assert not calls and regs.sp == INITIAL_SP + 2
                    break
                assert origin <= regs.pc < end
                op = image.read(m, regs.pc)
                assert op != 0, (row['compiler'], case.name, 'unexpected BRK')
                if op == 0x20:
                    target = read_word(regs.pc + 1)
                    event = None
                    if target in by_address:
                        name = by_address[target]
                        if convention == 'static':
                            params = tuple(sum(image.read(m, image.labels[name + '_' + p] + i) << (8 * i)
                                               for i in range(width)) for p, width in helpers[name])
                            frame = None
                        else:
                            fp, sp = (read_word(pointers[n]) for n in ('zeropage_stack_fp', 'zeropage_stack_sp'))
                            assert 0xc800 <= fp < sp <= 0xc900
                            offset, values = 0, []
                            for _, width in helpers[name]:
                                assert fp + offset + width <= sp
                                values.append(sum(image.read(m, fp + offset + i) << (8 * i) for i in range(width)))
                                offset += width
                            params, frame = tuple(values), dict(fp=fp, sp=sp, parameter_bytes=offset)
                        event = len(entries)
                        source_index = source_event(expected, next_source_event, name, params, require_all_source_calls)
                        next_source_event = source_index + 1
                        entries.append(dict(helper=name, params=params, frame=frame, jsr_pc=regs.pc,
                                            entry_sp=(regs.sp - 2) & 255, return_ax=expected[source_index][2],
                                            source_event=source_index))
                    calls.append((regs.pc + 3, regs.sp, event))
                    image.step(m)
                    after = image.regs(m)
                    assert after.pc == target and after.sp == (regs.sp - 2) & 255
                    assert read_word(0x100 + after.sp + 1) == regs.pc + 2
                    continue
                if op == 0x60 and calls:
                    address, sp, event = calls.pop()
                    assert regs.sp == (sp - 2) & 255
                    if event is not None:
                        assert regs.a | regs.x << 8 == entries[event]['return_ax'], (
                            row['compiler'], case.name, 'full AX return', entries[event])
                        returns.append(event)
                    image.step(m)
                    after = image.regs(m)
                    assert after.pc == address and after.sp == sp
                    continue
                image.step(m)
            else:
                raise AssertionError((row['compiler'], case.name, 'native trace budget'))
            if require_all_source_calls:
                assert len(entries) == len(expected)
            else:
                # These calling benchmarks must still execute a real helper
                # when their source loop runs. Report eliminated pure calls;
                # do not invent equivalent JSRs or parameter publications.
                assert bool(entries) == bool(expected)
            assert sorted(returns) == list(range(len(entries)))
            assert bytes(image.read(m, 0xc110 + i) for i in range(2)) == case.outputs
            assert bytes(image.read(m, 0x1f8 + i) for i in range(8)) == bytes(memory[0x1f8:0x200])
            if convention == 'stack':
                assert all(read_word(p) == 0xc800 for p in pointers.values())
            records.append(dict(case=case.name, entries=entries, return_order=returns,
                                source_calls=len(expected), retained_native_calls=len(entries),
                                elided_pure_source_calls=len(expected) - len(entries),
                                require_all_source_calls=require_all_source_calls))
    finally:
        image.close()
    return records


def main():
    if not __debug__:
        raise SystemExit('Verification requires assertions; do not use Python -O.')
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--output', type=Path, required=True)
    ap.add_argument('--compiler', type=Path, default=Path(os.environ.get('ZEROPAGE_TEST_COMPILER', ROOT / 'zig-out/bin/zp64c')))
    ap.add_argument('--library', type=Path, required=True)
    ap.add_argument('--reference', type=Path, help='prior real-call measurements.json with the same source inputs')
    args = ap.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    inputs = [ROOT / f'examples/benchmarks/calls/real_calls/{workload}_{variant}.zp64'
              for workload in PARAMS for variant in ('static', 'stack')]
    proof_sources = [ROOT / p for p in (
        'scripts/run_real_call_calibration.py', 'scripts/run_call_calibration.py',
        'scripts/call_calibration_measure.py', 'scripts/call_calibration_protocol.py',
        'scripts/verify_pointer_reuse.py', 'scripts/verify_runtime_loop_pages.py',
        'tests/perf/call_calibration_peddle.cpp', 'third_party/peddle/zeropage_peddle.cpp')]
    library = args.library.resolve()
    manifest = dict(compiler_sha256=sha(args.compiler), library_sha256=sha(library),
                    source_sha256={str(p.relative_to(ROOT)): sha(p) for p in inputs},
                    proof_sources_sha256={str(p.relative_to(ROOT)): sha(p) for p in proof_sources})
    freeze_inputs(output, manifest)
    compiler = output / 'zp64c-frozen'
    if compiler.exists():
        assert sha(compiler) == sha(args.compiler), 'use a new output directory for a different compiler'
    else:
        shutil.copy2(args.compiler.resolve(), compiler)
    env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
    rows = []
    lib, machine = make_machine(library)
    try:
        for workload in PARAMS:
            sources = {v: ROOT / f'examples/benchmarks/calls/real_calls/{workload}_{v}.zp64' for v in ('static', 'stack')}
            validate_pair(workload, *(sources[v].read_text() for v in ('static', 'stack')))
            for variant, source in sources.items():
                folder = output / workload / variant
                folder.mkdir(parents=True, exist_ok=True)
                shutil.copy2(source, folder / 'source.zp64')
                artifact = folder / 'workload.prg'
                command = [compiler, 'compile', source, '-o', artifact]
                run(command, folder, folder / 'compile.log', env)
                row = dict(compiler='zeropage-real-call-' + variant, compiler_sha256=sha(compiler),
                           workload=workload, source_profile='explicit-helper-abi', source=str(source),
                           source_sha256=sha(source), artifact=str(artifact), command=list(map(str, command)),
                           software_stack=dict(base=0xc800, capacity=256) if variant == 'stack' else None,
                           files={'workload.prg': sha(artifact)})
                # Helpers in these frozen arithmetic source profiles are pure.
                # Preserve their original source cases and audit each actual
                # JSR/RTS; current optimizers can summarize a pure loop prefix.
                row['native_calls'] = verify_native_calls(lib, row, variant, require_all_source_calls=False)
                row['measurement'] = run_workload(lib, machine, row)
                row['files'].update({suffix: sha(Path(str(artifact) + suffix)) for suffix in ('.asm', '.labels', '.zpmap.json')})
                rows.append(row)
                measured = row['measurement']
                print(variant, workload, measured['cases'], measured['footprint']['prg_bytes'],
                      measured['metrics']['cycles'], measured['footprint']['linker']['resident_working_bytes'], flush=True)
    finally:
        lib.calibration_destroy(machine)
    assert len(rows) == 6 and sum(r['measurement']['cases'] for r in rows) == 1414
    result = dict(status='green', compiler_sha256=sha(compiler), library_sha256=sha(library),
                  runner_sha256=sha(__file__), inputs_sha256=sha(output / 'inputs.json'),
                  rows=rows, fresh_native_calls=1414, native_trace_cases=24)
    if args.reference:
        prior = json.loads(args.reference.read_text())
        assert prior['status'] == 'green'
        assert prior['library_sha256'] == result['library_sha256'], 'reference uses a different timing engine'
        assert prior['runner_sha256'] == result['runner_sha256'], 'reference uses different verification code'
        result['comparison'] = dict(reference=str(args.reference.resolve()), reference_sha256=sha(args.reference),
                                    compiler_before_sha256=prior['compiler_sha256'],
                                    rows=compare_rows(prior['rows'], rows))
    (output / 'measurements.json').write_text(json.dumps(result, indent=2) + '\n')


if __name__ == '__main__':
    main()
