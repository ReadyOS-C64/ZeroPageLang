"""Replay the two R280 application placements against the R279 Peddle plans."""

import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import subprocess

from call_calibration_measure import labels
from run_call_calibration import ROOT, command_tool, sha

HISTORY = ROOT / 'AgentWorking/optimization'
ORIGIN = 0x0801
MODES = ('startup', 'keys', 'cell', 'kernels', 'renderer')


def read(path):
    return json.loads(path.read_text())


def sections(path):
    return [s for s in read(Path(str(path) + '.zpmap.json'))['sections'] if s['start'] is not None]


def bind(name, before, after, plan):
    prior = read(HISTORY / 'round279-loop-calls.json')
    source = next(r for r in prior['discovery'] if r['name'] == 'tictactoe_' + name)
    assert sha(ROOT / source['source']) == source['source_sha256']
    assert sha(before) == source['prg_sha256'][1]
    left, right = [labels(Path(str(p) + '.labels')) for p in (before, after)]
    assert left.keys() == right.keys()
    moved = {k: (left[k], right[k]) for k in left if left[k] != right[k]}
    assert len(moved) == 8 and all(k.startswith(('zeropage_arr_', 'zeropage_lookup_')) for k in moved)
    old, new = sections(before), sections(after)
    assert len(old) == len(new)
    original = before.read_bytes()
    assert int.from_bytes(original[:2], 'little') == ORIGIN
    expected = bytearray(original[:-67])
    relocated = {}
    for section in old:
        match, = [s for s in new if s['owner'] == section['owner'] and
                  s['kind'] == section['kind'] and s['labels'] == section['labels']]
        if section['kind'] == 'code':
            assert section['start'] == match['start'] and section['end'] >= match['end']
        elif section['start'] != match['start']:
            assert section['kind'] == 'rodata' and section['size'] == match['size']
            assert all(k in moved for k in section['labels'])
            start, target, n = section['start'], match['start'], section['size']
            assert start >= ORIGIN + len(expected) - 2
            assert all(left[k] - start == right[k] - target for k in section['labels'])
            offset = target - ORIGIN + 2
            assert expected[offset:offset+n] == bytes(n)
            expected[offset:offset+n] = original[start-ORIGIN+2:start-ORIGIN+2+n]
            relocated[start] = (target, n)
        else:
            assert section == match
    assert sorted(n for target, n in relocated.values()) == [33, 34]

    # Project the AFTER instruction stream of the pinned R279 plan onto both
    # phases. No asynchronous scheduling window is permitted in this round.
    lines = (HISTORY / f'round279-{name}.plan').read_text().splitlines()
    count = int(lines[0])
    instructions, uses = [], []
    for line in lines[1:1+count]:
        _, _, pc, width, owner = map(int, line.split())
        if pc == 65536:
            continue
        instructions.append(f'{pc} {pc} {pc} {width} {owner}')
        offset = pc - ORIGIN + 2
        if original[offset] not in (0xb9, 0xbe) or width != 3:
            continue
        operand = int.from_bytes(original[offset+1:offset+3], 'little')
        for label, (start, target) in moved.items():
            switch = label.startswith('zeropage_lookup_')
            bias = int(switch and start == operand + 1)
            if operand != start - bias:
                continue
            high = 7 if label.startswith('zeropage_arr_win_') else 8
            assert ((target - bias) & 255) + high <= 255
            expected[offset+1:offset+3] = (target - bias).to_bytes(2, 'little')
            uses.append(dict(label=label, pc=pc, bias=bias, maximum=high))
    assert len(uses) == 11 and {u['label'] for u in uses} == moved.keys()
    assert bytes(expected) == after.read_bytes(), 'unexpected PRG bytes beyond tables and indexed operands'

    size = int(lines[1+count])
    objects = []
    for line in lines[count+2:count+2+size]:
        a, b, n = map(int, line.split())
        assert a == b
        target, length = relocated.get(a, (a, n))
        assert n == length
        objects.append(f'{a} {target} {n}')
    assert sum(a != b for a, b, _ in (map(int, line.split()) for line in objects)) == 2
    result = [str(len(instructions)), *instructions, str(size), *objects,
              *lines[count+2+size:-14], '65536 65536', *lines[-13:]]
    plan.write_text('\n'.join(result) + '\n')
    return dict(name=name, source=source['source'], source_sha256=source['source_sha256'],
                prg_sha256=[sha(before), sha(after)], moved=moved, uses=uses, plan_sha256=sha(plan))


def adverse(oracle, out, bindings):
    # Each bad table must be detected even if the startup path never reads
    # it. Also force the real renderer to read the obsolete table address.
    folder = out / 'adverse'
    folder.mkdir(exist_ok=True)
    rows = []
    for index, binding in enumerate(bindings, 39):
        before, after = [out / f'{p}-emissions/{index}/workload.prg' for p in ('before', 'after')]
        name = binding['name']
        edits = [(label, dst, None) for label, (_, dst) in binding['moved'].items()]
        for use in binding['uses']:
            if use['bias'] == 1:
                label = use['label']
                edits.append(('old operand ' + label, use['pc'] + 1, binding['moved'][label][0] - 1))
        assert len(edits) == 10
        for number, (kind, pc, address) in enumerate(edits):
            raw = bytearray(after.read_bytes())
            offset = pc - ORIGIN + 2
            if address is None:
                raw[offset] ^= 1
            else:
                raw[offset:offset+2] = address.to_bytes(2, 'little')
            damaged = folder / f'{name}-{number}.prg'
            damaged.write_bytes(raw)
            proc = subprocess.run([oracle, before, damaged, out / f'{name}.plan', 'startup'],
                                  capture_output=True, text=True)
            assert proc.returncode == 5 and 'native failure' in proc.stderr, (kind, proc.stderr)
            rows.append(dict(name=name, case=kind, pc=pc, sha256=sha(damaged), exit=proc.returncode))
    proof = dict(status='green', rejected=len(rows), rows=rows)
    (folder / 'proof.json').write_text(json.dumps(proof, indent=2) + '\n')


def main():
    if not __debug__:
        raise RuntimeError('run Python with assertions enabled')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--oracle', type=Path, required=True)
    parser.add_argument('--before', type=Path, help='R279 compiler')
    parser.add_argument('--after', type=Path, help='compiler with table placement')
    args = parser.parse_args()
    out = args.output
    if bool(args.before) != bool(args.after):
        parser.error('provide both compilers or use existing emissions')
    if args.before:
        env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
        for entry in read(HISTORY / 'round279-loop-calls.json')['discovery'][39:]:
            for phase, compiler in [('before', args.before), ('after', args.after)]:
                dest = out / (phase + '-emissions') / str(entry['index']) / 'workload.prg'
                dest.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run([compiler.resolve(), 'compile', ROOT / entry['source'], '-o', dest],
                               env=env, check=True, capture_output=True)
    prior = read(HISTORY / 'round279-loop-calls.json')['native']['rows']
    jobs, bindings = [], []
    for name, index in [('original', 39), ('idiomatic', 40)]:
        before, after = [out / f'{phase}-emissions/{index}/workload.prg' for phase in ('before', 'after')]
        plan = out / f'{name}.plan'
        bindings.append(bind(name, before, after, plan))
        jobs.extend((name, mode, before, after, plan) for mode in MODES)
    (out / 'source-binding-proof.json').write_text(json.dumps(dict(status='green', rows=bindings), indent=2)+'\n')

    adverse(args.oracle, out, bindings)

    def run(job):
        name, mode, before, after, plan = job
        path = out / f'native-{name}-{mode}.log'
        with path.open('w') as log:
            subprocess.run([args.oracle, before, after, plan, mode], stdout=log, stderr=log, check=True)
        row = read(path)
        old = next(v for v in prior if v['mode'] == mode and v['name'] == name)
        assert row['status'] == 'green' and row['pairs'] == old['pairs']
        assert row['regressions'] == row['scheduled_calls'] == 0
        assert not row['changed_raw_hardware_bytes_with_actual_call_provenance']
        for key in ('cycles', 'hardware_peak', 'real_jsrs', 'board_oracles', 'source_cuts', 'formal_bytes'):
            assert row[key][0] == row[key][1] == old[key][1]
        print(name, mode, row['pairs'], row['cycles'], flush=True)
        return dict(name=name, mode=mode, log=str(path), **row)

    with ThreadPoolExecutor(max_workers=2) as pool:
        rows = list(pool.map(run, jobs))
    pairs = sum(r['pairs'] for r in rows)
    assert pairs == 1656358
    proof = dict(status='green', pairs=pairs, engine_sha256=sha(args.oracle), rows=rows,
                 method='R279 after stream in lockstep. Only table addresses translate. '
                        'All PCs, registers, status, SP, retained accesses, visible effects and cycles match.')
    (out / 'native-proof.json').write_text(json.dumps(proof, indent=2)+'\n')


if __name__ == '__main__':
    main()
