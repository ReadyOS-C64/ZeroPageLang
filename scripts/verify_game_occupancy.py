"""Check the occupancy invariant of the assembled game helpers in Peddle."""
import argparse
import json
import os
import resource
from pathlib import Path
import subprocess

from call_calibration_measure import labels
from run_call_calibration import ROOT, sha

SYMBOLS = ('main_game initGame initGame_game initGame_mode applyMove applyMove_game '
           'applyMove_index findWinningMove findWinningMove_board findWinningMove_mark '
           'recordSnapshot recordSnapshot_game').split()


def adverse(out, image, symbols, engine, plan):
    raw = image.read_bytes()
    assert raw[:2] == bytes([1, 8])

    def operand(function, op, value):
        start = symbols[function]-0x801+2
        end = symbols[function + ('_board' if function == 'findWinningMove' else '_game')]-0x801+2
        pos = raw.index(bytes((op, value)), start, end)
        return pos+1

    def assignment(function, field, value):
        start = symbols[function]-0x801+2
        addr = symbols[field]
        return raw.index(bytes((0xa9, value, 0x8d, addr & 255, addr >> 8)), start)+1

    call = symbols['winner']
    restore = raw.index(bytes([0x20, call & 255, call >> 8, 0x8d]),
                        symbols['findWinningMove']-0x801+2)+6
    assert raw[restore:restore+3] == bytes([0xa9, 0, 0x48])
    tests = {
        'short reset': (operand('initGame', 0xc9, 9), 8),
        'permit index nine': (operand('applyMove', 0xc9, 9), 10),
        'move slot': (operand('applyMove', 0x69, 9), 10),
        'double increment': (operand('applyMove', 0x69, 1), 2),
        'reject empty': (assignment('applyMove', 'applyMove_valid', 1), 0),
        'shift history': (operand('recordSnapshot', 0x69, 38), 40),
        'leave trial mark': (restore+1, 1),
    }
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    for name, (pos, changed) in tests.items():
        data = bytearray(raw)
        assert data[pos] != changed
        data[pos] = changed
        path = out/'occupancy-damaged.prg'
        path.write_bytes(data)
        q = subprocess.run([engine, path, plan], capture_output=True, text=True)
        assert q.returncode != 0 and 'Assertion' in q.stderr, (name, q.stderr)
    return tests


def main():
    if not __debug__:
        raise RuntimeError('requires assertions')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True, help='directory populated by verify_gap_clear.py')
    out = parser.parse_args().output
    peddle = ROOT/'third_party/peddle'
    source = ROOT/'AgentWorking/optimization/round290-occupancy.cpp'
    engine = out/'occupancy'
    subprocess.run([os.environ.get('CXX', 'c++'), '-std=c++20', '-O2', '-I', peddle,
                    '-I', peddle/'Peddle', source, *sorted((peddle/'Peddle').glob('*.cpp')),
                    '-o', engine], check=True)
    proof = json.loads((out/'native-proof.json').read_text())
    rows = []
    for i, binding in enumerate(proof['bindings'], 39):
        image = out/f'after-emissions/{i}/workload.prg'
        assert sha(image) == binding['prg_sha256'][1]
        symbols = labels(Path(str(image)+'.labels'))
        game = symbols['main_game']
        for name, offset in zip('board_cells moves x_history o_history move_count turn cursor mode outcome message ptr'.split(),
                                (0, 9, 18, 38, 58, 59, 60, 61, 62, 63, 64), strict=True):
            assert symbols['main_game_'+name] == game+offset
        plan = out/f'occupancy-{i}.plan'
        plan.write_text(' '.join(str(symbols[k]) for k in SYMBOLS)+'\n')
        result = subprocess.check_output([engine, image, plan], text=True)
        print(binding['name'], result, flush=True)
        faults = adverse(out, image, symbols, engine, plan)
        rows.append(dict(name=binding['name'], prg_sha256=sha(image), faults=faults, **json.loads(result)))
    (out/'occupancy.json').write_text(json.dumps(dict(source_sha256=sha(source), rows=rows), indent=2)+'\n')


if __name__ == '__main__':
    main()
