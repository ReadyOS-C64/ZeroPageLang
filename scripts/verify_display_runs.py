"""Build R287 and current display demos, audit mapped data and compare runs."""
import argparse
import json
import os
import resource
from pathlib import Path
import subprocess

from call_calibration_measure import labels
from run_call_calibration import ROOT, command_tool, sha

HISTORY = ROOT / 'AgentWorking/optimization'
NAMES = ['02_flow', '03_functions', '04_types', '05_struct_fields',
         '06_module_main', '07_loop_control', '08_assignment_math']


def build(out):
    peddle = ROOT / 'third_party/peddle'
    subprocess.run([os.environ.get('CXX', 'c++'), '-std=c++20', '-O2', '-I', peddle,
                    '-I', peddle/'Peddle', HISTORY/'round288-display.cpp',
                    *sorted((peddle/'Peddle').glob('*.cpp')), '-o', out/'display-check'],
                   check=True)


def inspect(image):
    symbols = labels(Path(str(image) + '.labels'))
    info = json.loads(Path(str(image) + '.zpmap.json').read_text())
    assert info['prg']['bytes'] == image.stat().st_size
    data, addresses = [], []
    save = symbols.get('zeropage_literal_save', 0)
    for section in info['sections']:
        if section['kind'] == 'code':
            continue
        assert section['kind'] in ('static_frame', 'scratch')
        if section['labels'] == ['zeropage_literal_save']:
            assert section['start'] == save and section['size'] == 1
            continue
        data.append([section[k] for k in ['owner', 'kind', 'labels', 'size']])
        if section["start"] is None:
            assert section["size"] == 0 and section["end"] is None and not section["labels"]
            continue
        addresses.extend(range(section['start'], section['end']))
    if save:
        assert save == 0x801 + image.stat().st_size - 3
    assert save not in addresses
    return symbols, data, addresses


def compare(out, name, pair):
    views = [inspect(p) for p in pair]
    assert views[0][1] == views[1][1]
    left, right = (v[0] for v in views)
    extra = right.keys() - left.keys()
    joins = {s for s in extra if s.startswith('zeropage_display_tail_')}
    assert extra - joins == {'zeropage_literal_save'} and left.keys() <= right.keys()
    assert len(joins) == int(name == 'display_shared_tails')
    lines = []
    for symbols, _, data in views:
        lines.extend([symbols['main'], symbols['zeropage_test_exit'],
                      symbols.get('zeropage_literal_save', 0), len(data), *data,
                      len(left), *(symbols[key] for key in sorted(left))])
    plan = out / (name + '.plan')
    plan.write_text(' '.join(map(str, lines)) + '\n')
    result = subprocess.check_output([out/'display-check', *pair, plan], text=True)
    fields = ('cases', 'ordered_writes', 'calls', 'peak', 'saves', 'min_cycles_saved', 'max_cycles_saved')
    row = dict(zip(fields, map(int, result.split()), strict=True))
    row.update(name=name, prg_bytes=[p.stat().st_size for p in pair],
               prg_sha256=[sha(p) for p in pair], data_bytes=[len(views[0][2]), len(views[1][2])+1])
    print(name, result.strip(), flush=True)
    return row


def adverse(out):
    """Corrupt the two rendered branches independently, then the shared body."""
    name = 'display_shared_tails'
    image = out / (name+'-after.prg')
    data = image.read_bytes()
    labels_by_name = labels(Path(str(image)+'.labels'))
    join = next(v for k,v in labels_by_name.items() if k.startswith('zeropage_display_tail_'))
    save = labels_by_name['zeropage_literal_save'].to_bytes(2, 'little')
    entry = labels_by_name['draw'] - 0x801 + 2
    pos = join - 0x801 + 2
    faults = {'first arm': data.index(bytes([0xa9, 24]), entry)+1,
              'second arm': data.index(bytes([0xa9, 25]), entry)+1,
              'first color': data.index(bytes([0xa2, 1]), entry)+1,
              'second color': data.rindex(bytes([0xa2, 1]), entry, pos)+1,
              'shared character': pos+1,
              'screen destination': pos+3,
              'color destination': pos+6,
              'save': data.index(bytes([0x8e])+save, entry)+1,
              'restore': data.index(bytes([0xae])+save, entry)+1}
    assert len(set(faults.values())) == len(faults)
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    for kind, index in faults.items():
        raw = bytearray(data)
        raw[index] ^= 1
        damaged = out / 'damaged.prg'
        damaged.write_bytes(raw)
        test = subprocess.run([out/'display-check', out/(name+'-before.prg'), damaged,
                               out/(name+'.plan')], capture_output=True, text=True)
        assert test.returncode != 0 and 'Assertion' in test.stderr, (kind, test.stderr)
    (out/'adverse.json').write_text(json.dumps(faults, indent=2)+'\n')


def main():
    if not __debug__:
        raise RuntimeError('requires Python assertions')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--before', type=Path, required=True)
    parser.add_argument('--after', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    build(out)
    env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
    rows = []
    for name in [*NAMES, 'display_shared_tails']:
        folder = 'examples/small' if name in NAMES else 'tests/fixtures/optimization'
        source = ROOT/folder/(name+'.zp64')
        images = []
        for phase, compiler in [('before', args.before), ('after', args.after)]:
            image = out / (name+'-'+phase+'.prg')
            subprocess.run([compiler.resolve(), 'compile', source, '-o', image],
                           check=True, capture_output=True, env=env)
            images.append(image)
        rows.append(compare(out, name, images))
    adverse(out)
    (out/'display.json').write_text(json.dumps(rows, indent=2)+'\n')


if __name__ == '__main__':
    main()
