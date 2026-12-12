"""Check static or stack call scheduling in full before/after CLI images with Peddle."""
import argparse
import json
import os
from pathlib import Path
import subprocess

from call_calibration_measure import labels
from call_calibration_protocol import Case, SEEDS, cases as real_cases, word
from run_call_calibration import ROOT, command_tool, sha
from run_real_call_calibration import PARAMS
from run_word_context_calibration import PARAMS as WORD_PARAMS, cases as word_cases, oracle

RUN = (('seed', 2), ('count', 1))
PROFILES = {
    'branch': dict(PARAMS['branch'], workload_run=(('seed', 2), ('first', 1), ('count', 1))),
    'leaf': dict(PARAMS['leaf'], workload_run=RUN),
    'nested': dict(PARAMS['nested'], workload_run=RUN),
    'word_sum': dict(WORD_PARAMS, workload_run=RUN),
    'word_expression': dict(WORD_PARAMS, workload_run=RUN),
    'affine_sum_additions': {f'sum{n}': (('count', 1), ('seed', 2)) for n in (3, 7, 256)},
    'mixed_compare': {'maskLeft': (('word', 2), ('byte', 1)), 'maskRight': (('byte', 1), ('word', 2))},
    'divide': {'divide': (('a', 2), ('b', 2)), 'math_divide': (('numerator', 2), ('denominator', 2))},
}


def source(name, abi='static'):
    folder = ('calls/real_calls' if name in PARAMS else 'calls' if name.startswith('word_')
              else 'arithmetic' if name == 'divide' else 'loops')
    return ROOT / 'examples/benchmarks' / folder / (name + '_' + abi + '.zp64')


def mask(a, b):
    return sum(1 << i for i, flag in enumerate((a == b, a != b, a < b, a <= b, a > b, a >= b)) if flag)


def division(a, b):
    return word(1 + (a // b if b else 65535))


def cases(name):
    if name in PARAMS:
        yield from real_cases(name)
    elif name.startswith('word_'):
        yield from word_cases(name)
    elif name == 'affine_sum_additions':
        for seed in SEEDS:
            for n in (0, 1, 2, 3, 7, 8, 15, 16, 31, 32, 63, 64, 127, 128, 254, 255):
                result = b''.join(word(seed + m * n * (n - 1) // 2 + b * n)
                                  for m, b in ((3, 7), (7, 509), (256, 65535)))
                yield Case(f'{seed}_{n}', bytes([n, 0x83]) + word(seed), result)
    elif name == 'mixed_compare':
        for a in SEEDS:
            for b in (0, 1, 2, 7, 17, 31, 63, 127, 128, 129, 159, 160, 192, 253, 254, 255):
                yield Case(f'{a}_{b}', word(a) + bytes([b]), bytes([mask(a, b), mask(b, a)]))
    elif name == 'divide':
        for a in range(0, 65536, 127):
            for b in (0, 1, 2, 3, 7, 255, 256, 257, 32767, 32768, 65535):
                yield Case(f'{a}_{b}', word(a) + word(b), division(a, b) + division(b, a))
    else:
        raise ValueError(name)


def records(name):
    for case in cases(name):
        yield case.inputs, case.outputs, 0x24, 247
    if name == 'divide':
        # Preserve the historical 192 extra status/SP runs, including repeats.
        for bits in range(64):
            for sp in (127, 247, 253):
                yield word(65535) + word(257), word(256) + word(1), 0x20 | (bits & 7) | ((bits & 48) << 2), sp


def supplement(name):
    if name.startswith('word_'):
        for seed in range(65536):
            yield word(seed) + bytes([1]), word(oracle(name, seed, 1)), 0x20 | (seed & 0xc7), seed & 255
        for n in range(256):
            for seed in SEEDS:
                yield word(seed) + bytes([n]), word(oracle(name, seed, n)), 0x20 | (n & 0xc7), n
    last = list(cases(name))[-1]
    for bits in range(32):
        for sp in (0, 127, 249, 253):
            yield last.inputs, last.outputs, 0x20 | (bits & 7) | ((bits & 24) << 3), sp


def return_sites(image, syms, baseline):
    raw = image.read_bytes()
    assert raw[:2] == word(0x801)
    child = syms['zeropage_stack_guard_1_ok']
    state = syms['workload_run_state']
    inner = bytes.fromhex('ad04c88d0ac88a8d0bc8' if baseline else '8d0ac88e0bc8')
    assert raw[child - 0x7ff:child - 0x7ff + len(inner)] == inner
    stores = b'\x8d' + word(state) + b'\x8e' + word(state + 1)
    setup = bytes.fromhex('8d00c88e01c8')
    if baseline:
        packet = b'\xa0\xc8' + stores + b'\xa9\x08\x85\xf7'
        suffix = b'\xae' + word(state + 1) + b'\xad' + word(state) + setup
    else:
        packet = stores
        suffix = b'\xa0\x08\x84\xf7' + setup + b'\xa0\xc8'
    start = syms['workload_run'] - 0x7ff
    assert raw.count(packet + suffix, start) == 1
    outer = raw.index(packet + suffix, start) + len(packet) + 0x7ff
    return child, outer, state


def bind(image, params, stack_profile=None, return_baseline=None, indexed=False):
    syms = labels(Path(str(image) + '.labels'))
    meta = json.loads(Path(str(image) + '.zpmap.json').read_text())
    entries = dict(main=(), benchmark=(), **params)
    if stack_profile:
        # Keep in sync with the wordFrame IDs in static_call_peddle.cpp.
        entries = dict(main=(), benchmark=(), workload_run=RUN, workload_mix=(), workload_adjust=())
    sections = {(s['owner'], s['kind']): s for s in meta['sections'] if s['owner'].startswith('function:')}
    assert set(entries) == {owner[9:] for owner, kind in sections if kind == 'code'}
    lines = [str(len(entries))]
    for name, fields in entries.items():
        owner = 'function:' + name
        assert syms[name] == sections[owner, 'code']['start']
        if stack_profile and name in WORD_PARAMS:
            assert (owner, 'static_frame') not in sections
            lines.append(f'{syms[name]} 0')
            continue
        frame = sections[owner, 'static_frame']
        addresses = []
        for field, width in fields:
            label = name + '_' + field
            assert label in frame['labels'] and syms[label] == frame['start'] + len(addresses)
            assert syms[label] + width <= frame['end']
            addresses.extend(range(syms[label], syms[label] + width))
        lines.append(' '.join(map(str, [syms[name], len(addresses), *addresses])))
    frames = [sections['function:' + name, 'static_frame'] for name in entries
              if not (stack_profile and name in WORD_PARAMS)]
    cells = [a for frame in frames if frame['size'] for a in range(frame['start'], frame['end'])]
    if return_baseline is not None or indexed:
        for section in meta['sections']:
            if section['kind'] == 'scratch' and section['owner'] == 'compiler':
                cells.extend(range(section['start'], section['end']))
    assert len(cells) == len(set(cells))
    lines.append(' '.join(map(str, [len(cells), *cells])))
    if stack_profile:
        lines.append({'word_sum': '5', 'word_expression': '6'}[stack_profile])
    if return_baseline is not None:
        lines.append(' '.join(map(str, return_sites(image, syms, return_baseline))))
    return '\n'.join(lines) + '\n'


def write_cases(path, rows):
    pad = ((0xc103 * 29) ^ 0xc1 ^ 0x73) & 255
    rows = list(rows)
    width = len(rows[0][1])
    with path.open('w') as f:
        print(len(rows), width, file=f)
        for inputs, outputs, status, sp in rows:
            assert len(inputs) in (3, 4) and len(outputs) == width
            print(*inputs.ljust(4, bytes([pad])), *outputs, status, sp, file=f)
    return len(rows)


def current_word_stack(image):
    # The link-free adjust helper copies the first word with LDY/STY.
    start = labels(Path(str(image) + '.labels'))['workload_adjust'] - 0x7ff
    return image.read_bytes()[start:start + 6] == bytes.fromhex('ac00c88c0ac8')


def adverse(oracle_path, folder, word_stack=False, word_returns=False, indexed=False, private_writes=False):
    # Mutate copies only. Target the emitted store, not an arbitrary matching
    # byte in data or another function. Return validation must catch a status
    # change even if the output word still agrees.
    before, after = (folder / (p + '.prg') for p in ('before', 'after'))
    syms = labels(Path(str(after) + '.labels'))
    original = after.read_bytes()
    start = syms['workload_adjust'] - 0x801 + 2
    current = word_stack and not (word_returns or indexed) and current_word_stack(after)
    if current:
        end = syms['benchmark'] - 0x7ff
        pc = original.index(b'\x8e' + word(0xc80d), start, end)
        fp = original.index(b'\x85\xf9', pc, end)
        call = original.index(b'\x20' + word(syms['workload_mix']), fp, end)
        faults = [('high_from_wrong_register', pc, b'\x8d'),
                  ('unused_link_read', start + 1, word(0xc808)),
                  ('unused_link_write', start + 4, word(0xc809)),
                  ('wrong_frame_pointer', fp + 1, b'\xf7'),
                  ('wrong_callee', call + 1, word(syms['workload_mix'] + 1))]
    elif word_stack:
        end = syms['workload_run'] - 0x801 + 2
        pc = original.rindex(b'\x8e' + word(0xc80d), start, end)
        call = original.index(b'\x20' + word(syms['workload_mix']), pc, end)
        link = original.index(b'\x8d' + word(0xc808), start, pc)
        fp = original.index(b'\x85\xf9', link, pc)
        faults = [('high_from_wrong_register', pc, b'\x8d'),
                  ('wrong_saved_link', link + 1, word(0xc809)),
                  ('wrong_frame_pointer', fp + 1, b'\xf7'),
                  ('wrong_callee', call + 1, word(syms['workload_mix'] + 1))]
    else:
        end = syms['workload_adjust_state'] - 0x801 + 2
        high = syms['workload_mix_state'] + 1
        pc = original.index(b'\x8e' + word(high), start, end)
        call = original.index(b'\x20' + word(syms['workload_mix']), pc, end)
        leaf = syms['workload_mix'] - 0x801 + 2
        # R307 can end this leaf with TYA instead of PLA. Bind the
        # entire TAX/restore/RTS tail and require one unambiguous site.
        tails = [i + 1 for i in range(leaf, start - 2)
                 if original[i:i + 3] in (b'\xaa\x68\x60', b'\xaa\x98\x60')]
        assert len(tails) == 1, tails
        final = tails[0]
        faults = [('high_from_wrong_register', pc, b'\x8d'), ('high_aliases_low', pc + 1, word(high - 1)),
                  ('wrong_callee', call + 1, word(syms['workload_mix'] + 1)),
                  ('lost_low_return', final, b'\x8a')]
    if word_returns:
        child, outer, state = return_sites(after, syms, False)
        child -= 0x7ff
        outer -= 0x7ff
        local = original.index(bytes.fromhex('8d04c88e05c8'), start, child)
        faults.extend([('child_high_from_a', child + 3, b'\x8d'),
                       ('corrupt_saved_low', local, b'\x8e'),
                       ('wrong_sp_source', outer + 2, b'\x85'),
                       ('wrong_y_restore', outer + 11, b'\xc9'),
                       ('state_alias', outer - 2, word(state)),
                       ('wrong_old_reload', return_sites(before, labels(Path(str(before) + '.labels')),
                                                         True)[0] - 0x7ff + 1, b'\x05')])
    if indexed:
        leaf = syms['workload_mix'] - 0x7ff
        assert original[leaf:leaf+8] == bytes.fromhex('a4f9be01c8b900c8')
        restore = original.index(bytes.fromhex('a0046860'), leaf, start)
        faults.extend([('wrong_index', leaf + 1, b'\xf7'),
                       ('wrong_page', leaf + 4, b'\xc9'),
                       ('wrong_slot', leaf + 6, b'\x01'),
                       ('wrong_return_y', restore + 1, b'\x05')])
        if folder.name == 'word_expression':
            reload = original.index(bytes.fromhex('a4f99904c8'), leaf, start)
            faults.extend([('lost_index_after_tay', reload + 1, b'\xfa'),
                           ('scratch_alias', reload + 3, b'\x05')])
    # On the count-one run this is the final latch. SED replaces CLV
    # after arithmetic and before the last compare and return.
    done = syms['while_0_done'] - 0x801 + 2
    assert original[done - 4:done] == b'\xb8\x4c' + word(syms['while_0_top'])
    faults.append(('decimal_flag_at_return', done - 4, b'\xf8'))
    failures = []
    for name, offset, replacement in faults:
        old = name == 'wrong_old_reload'
        data = bytearray(before.read_bytes() if old else original)
        data[offset:offset + len(replacement)] = replacement
        assert data != (before.read_bytes() if old else original)
        path = folder / (name + '.prg')
        path.write_bytes(data)
        options = ['--word-returns' if word_returns else '--word-stack'] if word_stack else []
        if current:
            options = ['--word-current']
        if indexed:
            options = ['--indexed-frames']
        if private_writes:
            options = ['--writes-static']
        images = [path, after] if old else [before, path]
        result = subprocess.run([oracle_path, *images, folder / 'bindings.txt',
                                 folder / 'original.txt', *options], capture_output=True, text=True)
        assert result.returncode == 1 and 'failed:' in result.stderr, (name, result)
        if name in ('unused_link_read', 'unused_link_write'):
            assert 'link ' + name.rsplit('_', 1)[1] in result.stderr
        if name == 'decimal_flag_at_return':
            assert 'return registers or flags' in result.stderr
        failures.append(dict(name=name, pc=offset + 0x801 - 2, replacement=replacement.hex(),
                             diagnostic=result.stderr.strip(), sha256=sha(path)))
    return failures


def main():
    if not __debug__:
        raise SystemExit('Use Python with assertions enabled')
    ap = argparse.ArgumentParser(description=__doc__)
    for key in ('before', 'after', 'oracle', 'output'):
        ap.add_argument('--' + key, type=Path, required=True)
    modes = ap.add_mutually_exclusive_group()
    modes.add_argument('--division-x', action='store_true', help='audit R315 division pushes removed by R316')
    modes.add_argument('--private-y', action='store_true', help='check temporary Y across both static word profiles')
    modes.add_argument('--private-writes', action='store_true', help='check intermediate word writes in both static profiles')
    modes.add_argument('--expression-static', action='store_true', help='bind temporary writes in the static expression helper')
    modes.add_argument('--indexed-frames', action='store_true', help='compare R300 and indexed stack frames')
    modes.add_argument('--word-returns', action='store_true', help='verify the R300 A/X stack return rewrite')
    modes.add_argument('--word-stack', action='store_true', help='exercise both word workloads with stack helpers')
    args = ap.parse_args()
    options = []
    domains = [('original', records), ('supplement', supplement)]
    if args.word_returns or args.indexed_frames:
        from verify_nested_forward import decimal
        domains.append(('decimal', lambda _: decimal()))
        args.word_stack = True
        options.append('--word-returns' if args.word_returns else '--indexed-frames')
    elif args.word_stack:
        options.append('--word-stack')
    abi = 'stack' if args.word_stack else 'static'
    root = args.output.resolve()
    root.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
    rows, faults = [], []
    for name, params in PROFILES.items():
        if args.word_stack and not name.startswith('word_'):
            continue
        folder = root / name
        folder.mkdir(exist_ok=True)
        images = [folder / (phase + '.prg') for phase in ('before', 'after')]
        for compiler, image in zip((args.before, args.after), images, strict=True):
            subprocess.run([compiler.resolve(), 'compile', source(name, abi), '-o', image], env=env,
                           check=True, stdout=subprocess.DEVNULL)
        plan = folder / 'bindings.txt'
        profile_options = options
        if options == ['--word-stack'] and all(map(current_word_stack, images)):
            profile_options = ['--word-current']
        if args.division_x and name == 'divide':
            profile_options = ['--division-x']
            syms = labels(Path(str(images[0])+'.labels'))
            rem = syms['math_divide_remainder']
            raw = images[0].read_bytes()
            packet = (bytes.fromhex('29 fe 48 ad') + word(rem+1) + bytes.fromhex('2a 8d') +
                      word(rem+1) + bytes.fromhex('aa 48 68 68'))
            assert raw.count(packet) == 1
            low = raw.index(packet) + 2 + 0x7ff
            assert syms['while_0_top'] <= low < low+9 < syms['while_0_done']
            old, new = [bind(image, params) for image in images]
            plan.write_text(old + f'{low} {low+9} {rem}\n' + new)
        elif args.private_y and name.startswith('word_'):
            from verify_private_y import binding as y_binding
            profile_options = ['--private-y-static']
            plan.write_text(''.join(y_binding(image, name, False, image == images[0]) for image in images))
        elif args.private_writes and name.startswith('word_'):
            from verify_private_writes import binding as write_binding
            profile_options = ['--writes-static']
            plan.write_text(''.join(write_binding(image, name, False, image == images[0]) for image in images))
        elif args.expression_static and name == 'word_expression':
            from verify_expression_stack import binding
            profile_options = ['--expression-static']
            plan.write_text(''.join(binding(image, False, image == images[0]) for image in images))
        else:
            plan.write_text(''.join(bind(image, params, name if args.word_stack else None,
                                         image == images[0] if args.word_returns else None,
                                         indexed=args.indexed_frames) for image in images))
        for domain, cases_fn in domains:
            path = folder / (domain + '.txt')
            count = write_cases(path, cases_fn(name))
            proc = subprocess.run([args.oracle.resolve(), *images, plan, path,
                                   *profile_options], text=True,
                                  stdout=subprocess.PIPE, check=True)
            result = json.loads(proc.stdout)
            assert result['pairs'] == count and result['parameter_bytes_per_side'] > 0
            print(name, domain, count, result['cycles'], flush=True)
            rows.append(dict(profile=name, domain=domain, source_sha256=sha(source(name, abi)),
                             image_sha256=list(map(sha, images)), bindings_sha256=sha(plan),
                             cases_sha256=sha(path), **result))
        if args.division_x and name == 'divide':
            for i, field in enumerate(('low_push', 'high_push', 'remainder')):
                damaged = [low, low+9, rem]
                damaged[i] += 1
                bad = folder / ('wrong_' + field + '.txt')
                bad.write_text(old + ' '.join(map(str, damaged)) + '\n' + new)
                proc = subprocess.run([args.oracle.resolve(), *images, bad, folder/'original.txt',
                                       *profile_options], text=True, capture_output=True)
                assert proc.returncode == 1 and 'failed: division' in proc.stderr
                faults.append(dict(binding=field, rejected=True, diagnostic=proc.stderr.strip()))
    for workload in (('word_sum', 'word_expression') if args.indexed_frames or options == ['--word-stack'] else ('word_sum',)):
        if args.private_y:
            from verify_private_y import damage
            folder = root / workload
            faults.extend(damage(args.oracle.resolve(), folder, [folder / 'before.prg', folder / 'after.prg'],
                                 abi, workload))
            continue
        for fault in adverse(args.oracle.resolve(), root / workload, args.word_stack, args.word_returns,
                             args.indexed_frames, args.private_writes):
            if args.indexed_frames or options == ['--word-stack']:
                fault['workload'] = workload
            faults.append(fault)
    result = dict(status='green', abi=abi, before_sha256=sha(args.before), after_sha256=sha(args.after),
                  oracle_sha256=sha(args.oracle), runner_sha256=sha(__file__), rows=rows,
                  adverse=faults)
    (root / 'proof.json').write_text(json.dumps(result, indent=2) + '\n')


if __name__ == '__main__':
    main()
