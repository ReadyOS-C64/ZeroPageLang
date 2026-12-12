"""Prove R312 on complete CLI images with independently bound instruction PCs."""
import argparse
import json
import re
import subprocess
from pathlib import Path

from byte_call_protocol import cases as byte_cases
from parameter_alias_protocol import cases as xor_cases
from verify_private_placement import checker, checker_source
from verify_static_calls import ROOT, cases, command_tool, labels, sha, source

DRIVER = ROOT / 'tests/perf/compact_fallthrough_peddle.cpp'
PROFILES = [('xor', 'stack'), ('byte_nested', 'stack'), ('divide', 'stack'), ('divide', 'static')]


def bind(image):
    """Ask 64tass for each physical instruction boundary without changing a byte."""
    marked, lines, code = [], [], False
    for line in Path(str(image) + '.asm').read_text().splitlines():
        if line.startswith('; zeropage_section_'):
            code = '_begin ' in line and ' kind=code ' in line
        s = line.partition(';')[0].strip()
        if s:
            if (code and not s.endswith(':')) or s.startswith('.fill '):
                marked.append(f'proof_site_{len(lines)}:')
            lines.append(s)
        marked.append(line)
    asm, prg, syms = [image.with_suffix(ext) for ext in ('.marked.asm', '.marked.prg', '.marked.labels')]
    asm.write_text('\n'.join(marked) + '\n')
    subprocess.run([command_tool('ZEROPAGE_64TASS', '64tass', '64tass'), '--m65xx', '--cbm-prg',
                    '-q', '--vice-labels', '-l', syms, '-o', prg, asm], check=True)
    assert image.read_bytes() == prg.read_bytes()
    tables = labels(syms)
    pcs = {i: tables[f'proof_site_{i}'] for i in range(len(lines)) if f'proof_site_{i}' in tables}
    return lines, pcs, tables, json.loads(Path(str(image) + '.zpmap.json').read_text())['sections']


def match(images, name, abi, path):
    (old, pc, syms, before), (new, dest, labels_after, after) = map(bind, images)
    assert syms['main'] == labels_after['main'] == 0x80d
    # Enumerate permitted deletions. Compare all remaining labels, operands,
    # data directives and section identities in order, including cold paths.
    drops, links, objects = set(), [], []
    for i, at in pc.items():
        op = old[i]
        if op.startswith('jmp zeropage_stack_guard_'):
            target = op.split()[1]
            assert target.endswith('_ok') and old[i+4] == target + ':'
            assert old[i+1] in ('.fill 10,0', '.fill 12,0')
            assert old[i+2:i+4] == [target[:-2]+'overflow:', 'jmp zeropage_stack_overflow_trap']
            drops.update(range(i, i+4))
        elif op.startswith('jmp zeropage_word_funnel_'):
            assert old[i+1:i+3] == ['.fill 5,0', op.split()[1]+':']
            drops.update((i, i+1))
        elif op.startswith('jmp ') and syms[op.split()[1]] == at + 3:
            drops.add(i)
        elif op == old[i-1] == 'rts' or (old[i-1] == 'rts' and op in ('.fill 4,0', '.fill 9,0')):
            drops.add(i)
        if i in drops and op.startswith('jmp ') and not op.endswith('_trap'):
            links.append((at, 0, syms[op.split()[1]]))
    kept = [i for i in range(len(old)) if i not in drops]
    assert [old[i] for i in kept] == new
    for j, i in enumerate(kept):
        if i not in pc:
            continue
        a, b = pc[i], dest[j]
        links.append((a, b, 0))
        if re.match(r'b(cc|cs|ne|eq|mi|pl|vc|vs) ', old[i]):
            target = old[i].split()[1]
            assert (a+2)//256 != syms[target]//256 or (b+2)//256 == labels_after[target]//256
    for a, b in zip(before, after, strict=True):
        assert (a['kind'], a['owner']) == (b['kind'], b['owner'])
        if a['kind'] != 'code':
            assert a['size'] == b['size'] and a['labels'] == b['labels']
            if a['size']:
                objects.append((a['start'], b['start'], a['size']))
    zp, base = (0, 0) if abi == 'static' else (0xe0, 0xc8f9) if name == 'divide' else (0xf7, 0xc800)
    with path.open('w') as f:
        print(syms['main'], syms['benchmark'], zp, base, len(links), file=f)
        for row in links:
            print(*row, file=f)
        print(len(objects), file=f)
        for row in objects:
            print(*row, file=f)
    return [(dest[j], op) for j, op in enumerate(new) if j in dest]


def domains(name):
    grid = list({'byte_nested': byte_cases, 'xor': xor_cases}.get(name, cases)(name))
    yield 'original', [(c.inputs, c.outputs, 0x24, 247) for c in grid]
    # Include both decimal states. The source oracle applies in binary mode.
    extra = []
    for bits in range(64):
        flags = 0x20 | (bits & 15) | ((bits & 48) << 2)
        for sp in (0, 127, 247, 253):
            c = grid[-1]
            extra.append((c.inputs, b'' if flags & 8 else c.outputs, flags, sp))
    yield 'flags', extra


def replay(engine, compilers, out, name, abi):
    folder = out / (name+'-'+abi)
    folder.mkdir(exist_ok=True)
    src = source(name, abi) if name == 'divide' else ROOT / 'examples/benchmarks/calls' / f'{name}_{abi}.zp64'
    images = [folder / (phase+'.prg') for phase in ('before', 'after')]
    for compiler, image in zip(compilers, images):
        subprocess.run([compiler, 'compile', src, '-o', image], check=True, stdout=subprocess.DEVNULL)
    plan = folder / 'sites'
    ops = match(images, name, abi, plan)
    result = []
    for domain, samples in domains(name):
        data = folder / domain
        with data.open('w') as f:
            for arg, expected, flags, sp in samples:
                pad = ((0xc103*29)^0xc1^0x73) & 255
                print(int.from_bytes(arg.ljust(4, bytes([pad])), 'little'), int.from_bytes(expected, 'little'),
                      len(expected), flags, sp, file=f)
        stats = subprocess.check_output([engine, *images, plan, data], text=True)
        pairs, steps, jumps, old, new, faster, calls, payload = map(int, stats.split())
        assert pairs == len(samples) and old > new and payload == 2*calls
        print(name, abi, domain, pairs, old, new, faster, flush=True)
        result.append(dict(profile=name, abi=abi, domain=domain, pairs=pairs, cycles=[old,new],
                           faster=faster, paired_steps=steps, removed_jumps=jumps, jsr=calls,
                           return_bytes=payload, image_sha256=list(map(sha, images)), source_sha256=sha(src),
                           plan_sha256=sha(plan), inputs_sha256=sha(data)))
    adverse = []
    for prefix in ('jsr ', 'lda #', 'adc #', 'clv' if abi == 'stack' else 'ora '):
        at, op = next((pc, op) for pc, op in ops if op.startswith(prefix))
        bad = folder / 'fault.prg'
        raw = bytearray(images[1].read_bytes())
        raw[at - 0x801 + 2 + int(' ' in op)] ^= 1
        bad.write_bytes(raw)
        trial = subprocess.run([engine, images[0], bad, plan, folder/'original'], capture_output=True)
        assert trial.returncode == 5, (name, op, trial)
        adverse.append(dict(pc=at, instruction=op, rejected=True))
    return result, adverse


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    for key in ('before', 'after', 'output'):
        ap.add_argument('--'+key, type=Path, required=True)
    args = ap.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    src = checker_source()
    engine = checker(out, src[:src.index('int main(')] + DRIVER.read_text())
    compilers = [args.before.resolve(), args.after.resolve()]
    rows, adverse = [], {}
    for name, abi in PROFILES:
        records, adverse[name+'-'+abi] = replay(engine, compilers, out, name, abi)
        rows.extend(records)
    proof = dict(status='green', rows=rows, adverse=adverse, before_sha256=sha(compilers[0]),
                 after_sha256=sha(compilers[1]), oracle_sha256=sha(out/'check.cpp'),
                 sources={str(p.relative_to(ROOT)):sha(p) for p in (Path(__file__).resolve(), DRIVER)})
    (out/'proof.json').write_text(json.dumps(proof, indent=2)+'\n')


if __name__ == '__main__':
    main()
