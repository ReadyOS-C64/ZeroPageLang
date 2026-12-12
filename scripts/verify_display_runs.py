"""Build paired display demos, audit mapped data and compare runs."""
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
    save = 'zeropage_literal_save'
    extra = right.keys() - left.keys()
    joins = {s for s in extra if s.startswith('zeropage_display_tail_')}
    assert extra - joins <= {save} and left.keys() - right.keys() <= {save}
    assert sum(key.startswith('zeropage_display_tail_') for key in right) == int(name == 'display_shared_tails')
    # R287 and R289 both omit the slot on the last demo.
    assert (save in left or save in right) or name == '08_assignment_math'
    common = sorted((left.keys() & right.keys()) - {save})
    lines = []
    for symbols, _, data in views:
        lines.extend([symbols['main'], symbols['zeropage_test_exit'],
                      symbols.get('zeropage_literal_save', 0), len(data), *data,
                      len(common), *(symbols[key] for key in common)])
    plan = out / (name + '.plan')
    plan.write_text(' '.join(map(str, lines)) + '\n')
    result = subprocess.check_output([out/'display-check', *pair, plan], text=True)
    fields = ('cases', 'ordered_writes', 'calls', 'peak', 'saves', 'min_cycles_saved', 'max_cycles_saved')
    row = dict(zip(fields, map(int, result.split()), strict=True))
    if save not in right:
        assert name == '08_assignment_math' and row['saves'] == 0 and row['min_cycles_saved'] > 0
    row.update(name=name, prg_bytes=[p.stat().st_size for p in pair],
               prg_sha256=[sha(p) for p in pair], data_bytes=[len(data)+int(save in symbols) for symbols, _, data in views])
    print(name, result.strip(), flush=True)
    return row


def prefix_faults(data, symbols):
    # Both suffixes execute, with the same incoming text. Each replicated
    # clear body must still touch each original address in the same order.
    draw = symbols['draw'] - 0x801 + 2
    loop = symbols['clearScreenLoop'] - 0x801 + 2
    first = symbols['if_0_then'] - 0x801 + 2
    second = symbols['if_0_else'] - 0x801 + 2
    assert data[loop:loop+13] == data[loop+13:loop+26]
    assert data[draw] == 0x8e and data[first] == data[second] == 0xa9
    assert data[loop+25] == 0xe8 and data[first-7] == 0xc9
    return {'first clear': loop+1, 'second clear': loop+14, 'second increment': loop+25,
            'shared prefix': draw+6, 'comparison': first-6,
            'true suffix': first+1, 'false suffix': second+1}


def adverse(out, prefix=False):
    """Corrupt the two rendered branches independently, then the shared body."""
    name = 'display_shared_prefix' if prefix else 'display_shared_tails'
    image = out / (name+'-after.prg')
    data = image.read_bytes()
    labels_by_name = labels(Path(str(image)+'.labels'))
    if prefix:
        return corrupt(out, name, data, prefix_faults(data, labels_by_name))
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
    return corrupt(out, name, data, faults)


def corrupt(out, name, data, faults):
    assert len(set(faults.values())) == len(faults)
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    for kind, index in faults.items():
        raw = bytearray(data)
        raw[index] ^= 2 if kind == "second increment" else 1
        damaged = out / 'damaged.prg'
        damaged.write_bytes(raw)
        test = subprocess.run([out/'display-check', out/(name+'-before.prg'), damaged,
                               out/(name+'.plan')], capture_output=True, text=True)
        assert test.returncode != 0 and 'Assertion' in test.stderr, (kind, test.stderr)
    return faults


def main():
    if not __debug__:
        raise RuntimeError('requires Python assertions')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--before', type=Path, required=True)
    parser.add_argument('--after', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--prefix', action='store_true', help='Include the R289 common-prefix and unroll checks')
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    build(out)
    env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool('ZEROPAGE_64TASS', '64tass', '64tass')))
    rows = []
    fixtures = ['display_shared_tails']
    if args.prefix:
        fixtures.append('display_shared_prefix')
    for name in [*NAMES, *fixtures]:
        folder = 'examples/small' if name in NAMES else 'tests/fixtures/optimization'
        source = ROOT/folder/(name+'.zp64')
        images = []
        for phase, compiler in [('before', args.before), ('after', args.after)]:
            image = out / (name+'-'+phase+'.prg')
            subprocess.run([compiler.resolve(), 'compile', source, '-o', image],
                           check=True, capture_output=True, env=env)
            images.append(image)
        rows.append(compare(out, name, images))
    faults = adverse(out)
    if args.prefix:
        faults.update(adverse(out, True))
    (out/'adverse.json').write_text(json.dumps(faults, indent=2)+'\n')
    (out/'display.json').write_text(json.dumps(rows, indent=2)+'\n')


if __name__ == '__main__':
    main()
