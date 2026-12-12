"""Bind and execute relative-word transports from two complete normal CLI images."""
import argparse
import json
from pathlib import Path
import re
import subprocess

from run_call_calibration import ROOT, command_tool, sha

SOURCE = ROOT / 'tests/fixtures/emu/lang/pass/parity/abi/stack_relative_word_transport.zp64'


def listing(path):
    rows = []
    for line in path.read_text().splitlines():
        match = re.match(r'^\.([0-9a-f]+)\t([0-9a-f ]*)\t', line)
        if match:
            rows.append(dict(pc=int(match[1], 16), code=bytes.fromhex(match[2]),
                             text=line.split('\t')[-1].strip()))
    return rows


def tail(rows, name):
    start = next(i for i, r in enumerate(rows) if r['text'] == name + ':')
    begin = next(i for i in range(start, len(rows))
                 if re.fullmatch(r'if_\d+_end:', rows[i]['text']))
    end = next(i for i in range(begin, len(rows)) if rows[i]['text'] == 'rts')
    return rows[begin]['pc'], rows[end]['pc'], [r for r in rows[begin:end] if r['code']]


def bind_transport(before, after, scratch):
    expected, stores, loads, old_cuts, new_cuts = [], [], [], [], []
    old_to_expected = {}
    i = 0
    while i < len(before):
        text = [r['text'] for r in before[i:i + 8]]
        low = f'ldy #${scratch:02x}'
        if (len(text) == 8 and text[0:3] == [low, 'sta (zeropage_stack_fp),y', 'txa']
                and re.fullmatch(r'ldy #\$[0-9a-f]{2}', text[3])
                and text[4] in ('adc (zeropage_stack_fp),y', 'sbc (zeropage_stack_fp),y')
                and text[5:] == ['tax', low, 'lda (zeropage_stack_fp),y']):
            assert i > 0 and before[i - 1]['text'] == text[4]
            stores.append(before[i + 1]['pc']); loads.append(before[i + 7]['pc'])
            old_cuts.append(before[i + 7]['pc'])
            expected += ['pha', 'txa', text[3], text[4], 'tax', low, 'pla']
            new_cuts.append(len(expected) - 1)
            i += 8
        elif (len(text) >= 7 and text[:3] == ['sta (zeropage_stack_fp),y', 'txa', 'iny']
              and text[3] in ('adc (zeropage_stack_fp),y', 'sbc (zeropage_stack_fp),y')
              and text[4:7] == ['tax', 'dey', 'lda (zeropage_stack_fp),y']):
            assert i > 1 and before[i - 1]['text'] == text[3]
            stores.append(before[i]['pc']); loads.append(before[i + 6]['pc'])
            old_cuts.append(before[i + 6]['pc'])
            expected += ['pha', 'txa', 'iny', text[3], 'tax', 'dey', 'pla']
            new_cuts.append(len(expected) - 1)
            i += 7
        else:
            old_to_expected[before[i]['pc']] = len(expected)
            expected.append(before[i]['text']); i += 1
    assert stores
    mapping, omitted, j = {}, set(), 0
    for i, text in enumerate(expected):
        if (i + 1 in new_cuts and text == f'ldy #${scratch:02x}'
                and j < len(after) and after[j]['text'] == 'pla'):
            # Existing final cleanup can omit this Y definition when a later
            # actual LDY kills it. Keep full CPU comparison at that real kill;
            # never mask or repair the transient Y difference.
            omitted.add(i + 1)
            continue
        assert j < len(after) and after[j]['text'] == text, 'unexpected instruction change outside bound transports/actual Y kill'
        mapping[i] = j
        j += 1
    assert j == len(after)
    actual_old_cuts, actual_new_cuts = [], []
    for old_pc, new_index in zip(old_cuts, new_cuts, strict=True):
        if new_index in omitted:
            at = next(i for i, row in enumerate(before) if row['pc'] == old_pc) + 1
            while at < len(before) and before[at]['text'] in ('pha', 'pla', 'txa', 'tax'):
                at += 1
            assert at < len(before) and re.fullmatch(r'ldy #\$[0-9a-f]{2}', before[at]['text'])
            old_pc = before[at]['pc']
            new_index = old_to_expected[old_pc]
        actual_old_cuts.append(old_pc)
        actual_new_cuts.append(after[mapping[new_index]]['pc'])
    return stores, loads, actual_old_cuts, actual_new_cuts


def main():
    if not __debug__:
        raise SystemExit('Verification requires assertions; do not use Python -O.')
    ap = argparse.ArgumentParser(description=__doc__)
    for flag in ('before', 'after', 'inventory', 'oracle', 'output'):
        ap.add_argument('--' + flag, type=Path, required=True)
    args = ap.parse_args()
    out = args.output.resolve(); out.mkdir(parents=True, exist_ok=True)
    assembler = command_tool('ZEROPAGE_64TASS', '64tass', '64tass')
    phases, proof = [], []
    for name, compiler in (('before', args.before), ('after', args.after)):
        folder = out / name; folder.mkdir(exist_ok=True)
        artifact = folder / 'workload.prg'
        subprocess.run([compiler.resolve(), 'compile', SOURCE, '-o', artifact], cwd=ROOT, check=True, capture_output=True)
        log = folder / 'listing.txt'
        assembled = folder / 'reassembled.prg'
        subprocess.run([assembler, '-q', '--cbm-prg', '-L', log, '-o', assembled,
                        Path(str(artifact) + '.asm')], check=True, capture_output=True)
        assert assembled.read_bytes() == artifact.read_bytes(), 'listing must bind exact normal-CLI image'
        phases.append((artifact, listing(log)))
        proof.append(dict(phase=name, compiler_sha256=sha(compiler), prg_sha256=sha(artifact),
                          assembly_sha256=sha(Path(str(artifact) + '.asm'))))
    inventory = out / 'source-inventory.json'
    subprocess.run([args.inventory.resolve(), SOURCE, inventory], cwd=ROOT, check=True)
    original = json.loads(inventory.read_text())
    frames = {f['function_name']: f for f in original['frames']}
    plan = ['3']; functions = []
    for name in ('add', 'sub', 'general'):
        frame = frames[name]
        slots = {s['name']: s for s in frame['slots']}
        assert [(slots[p]['kind'], slots[p]['offset'], slots[p]['size'], slots[p]['ty'])
                for p in ('a', 'b', 'depth')] == [('param', 0, 2, {'u16': {}}), ('param', 2, 2, {'u16': {}}), ('param', 4, 1, {'u8': {}})]
        scratch = slots['zeropage_math_tmp']
        assert scratch['kind'] == 'compiler_scratch' and scratch['size'] == (2 if name == 'general' else 1)
        a, b = [tail(rows, name) for _, rows in phases]
        stores, loads, old_cuts, new_cuts = bind_transport(a[2], b[2], scratch['offset'])
        assert len(stores) == (3 if name == 'general' else 1)
        plan.append(' '.join(map(str, [a[0], a[1], b[0], b[1], scratch['offset'], scratch['size']])))
        for pcs in (stores, loads, old_cuts, new_cuts):
            plan.append(' '.join(map(str, [len(pcs), *pcs])))
        functions.append(dict(name=name, frame_bytes=frame['byte_size'], scratch=scratch,
                              before=[a[0], a[1]], after=[b[0], b[1]],
                              retired_stores=stores, retired_loads=loads, cuts=[old_cuts, new_cuts]))
    plan_path = out / 'plan.txt'; plan_path.write_text('\n'.join(plan) + '\n')
    command = [args.oracle.resolve(), phases[0][0], phases[1][0], plan_path]
    native = subprocess.run(command, capture_output=True, text=True)
    (out / 'native.log').write_text(native.stdout + native.stderr)
    native.check_returncode()
    result = json.loads(native.stdout)
    # Positive proof used untouched complete CLI binaries. Adverse copies
    # change real opcodes/operands, with identical source inputs and proof plan.
    artifact, rows = phases[1]
    _, _, first = tail(rows, 'add')
    pha = next(r for r in first if r['text'] == 'pha')
    pla = next(r for r in first if r['text'] == 'pla')
    high = next(r for r in first if r['pc'] > pha['pc'] and r['text'] == 'adc (zeropage_stack_fp),y')
    final_y = next(r for r in first if r['pc'] > high['pc'] and r['text'].startswith('ldy '))
    operand_y = next(r for r in first if pha['pc'] < r['pc'] < high['pc'] and r['text'].startswith('ldy '))
    faults = [('missing_push', pha['pc'], 0xea), ('missing_pop', pla['pc'], 0xaa),
              ('wrong_high_alu', high['pc'], 0xf1), ('wrong_return_y', final_y['pc'] + 1, 12),
              ('wrong_full_word_operand', operand_y['pc'] + 1, 2)]
    adverse = []
    payload = artifact.read_bytes()
    origin = int.from_bytes(payload[:2], 'little')
    for label, pc, value in faults:
        mutated = bytearray(payload); offset = pc - origin + 2
        assert mutated[offset] != value
        mutated[offset] = value
        path = out / (label + '.prg'); path.write_bytes(mutated)
        failure = subprocess.run([command[0], phases[0][0], path, plan_path], capture_output=True, text=True)
        (out / (label + '.log')).write_text(failure.stdout + failure.stderr)
        assert failure.returncode == 1, (label, 'native oracle failed to reject actual instruction fault')
        adverse.append(dict(name=label, pc=pc, replacement=value, sha256=sha(path), rejected=True))
    forged = list(plan)
    fields = forged[1].split(); fields[-2] = '0'; forged[1] = ' '.join(fields)
    path = out / 'forged-source-slot.plan'; path.write_text('\n'.join(forged) + '\n')
    failure = subprocess.run([command[0], phases[0][0], artifact, path], capture_output=True, text=True)
    (out / 'forged-source-slot.log').write_text(failure.stdout + failure.stderr)
    assert failure.returncode == 1, 'source parameter must never be accepted as compiler temporary storage'
    adverse.append(dict(name='forged-source-slot', sha256=sha(path), rejected=True))
    result.update(source_sha256=sha(SOURCE), images=proof, functions=functions,
                  adverse=adverse, plan_sha256=sha(plan_path), inventory_sha256=sha(inventory), oracle_sha256=sha(args.oracle))
    (out / 'proof.json').write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result), flush=True)


if __name__ == '__main__':
    main()
