"""Measure source benchmark entries in exact native PRGs with one shared oracle."""
import argparse

if not __debug__:
    raise SystemExit("Native calibration verification requires assertions; run Python without -O.")
from collections import Counter
import ctypes as c
import hashlib
import json
from pathlib import Path
import re

from call_calibration_protocol import COPY_BYTES, INPUT, OUTPUT, cases, source_byte, required_input_offsets

HERE = Path(__file__).resolve().parent
SHA = lambda path: hashlib.sha256(Path(path).read_bytes()).hexdigest()
STARTUP, TIMED, TEARDOWN = 0x03, 0x0C, 0x30
IMAGE_SIZE = 65536
INITIAL_SP = 0xF7
SENTINEL = 0xCE00


def addresses(data, flag, lo=0, hi=IMAGE_SIZE):
    return {i for i in range(lo, hi) if data[i] & flag}


def intervals(addresses_to_report):
    ranges = []
    for value in sorted(addresses_to_report):
        if not ranges or value != ranges[-1][1]:
            ranges.append([value, value + 1])
        else:
            ranges[-1][1] += 1
    return ranges


def labels(path):
    found = {}
    for line in path.read_text().splitlines():
        match = re.fullmatch(r'al\s+\$?([0-9A-Fa-f]+)\s+\.(\S+)', line)
        if match:
            found[match[2]] = int(match[1], 16)
    return found


def link_metadata(row, origin, end):
    path = HERE / row['artifact']
    if row['compiler'].startswith('zeropage'):
        lab = labels(Path(str(path) + '.labels'))
        data = json.loads(Path(str(path) + '.zpmap.json').read_text())
        working = set()
        for section in data['sections']:
            if section['start'] is not None and section['kind'] in ('static_frame', 'scratch', 'data', 'bss', 'return_slot'):
                working.update(range(section['start'], section['end']))
        return lab['benchmark'], {
            'resident_working_bytes': len({i for i in working if origin <= i < end}),
            'declared_ordinary_working_beyond_load': intervals({i for i in working if i >= 0x200 and not origin <= i < end}),
            'zero_page_policy': data.get('zero_page', 'compatibility default'),
        }
    if row['compiler'].startswith('oscar64'):
        lab = labels(path.with_suffix('.lbl'))
        sections = path.with_suffix('.map').read_text().split('objects\n', 1)[0]
        ranges = {}
        for line in sections.splitlines():
            m = re.fullmatch(r'([0-9A-Fa-f]+) - ([0-9A-Fa-f]+) : (\w+), (.+)', line)
            if m:
                begin, end_of = int(m[1], 16), int(m[2], 16)
                assert begin <= end_of
                ranges[m[4]] = [begin, end_of]
        needed = {k: ranges[k] for k in ('bss', 'stack', 'sstack', 'zeropage') if k in ranges}
        return lab['benchmark'], {
            'linker_section_intervals': needed,
            'heap_reserve_range_unallocated_by_workload': ranges.get('heap'),
            'zero_page_policy': 'native default, no -xz',
            'note': 'Linker ZEROPAGE excludes native pseudo-register addresses. Compare separately traced byte sets.',
        }
    assert row['compiler'].startswith('prog8')
    lab = labels(path.with_suffix('.vice-mon-list'))
    asm = path.with_suffix('.asm').read_text()
    declared_zp = set()
    for value, kind in re.findall(r'^\s*p8v_\w+\s*=\s*(\d+)\s*; zp (\w+)', asm, re.M):
        width = {'ubyte': 1, 'byte': 1, 'bool': 1, 'uword': 2, 'word': 2}[kind]
        declared_zp.update(range(int(value), int(value) + width))
    for name, value, suffix in re.findall(r'^(P8ZP_\w+) = (\d+)([^\n]*)', asm, re.M):
        width = 2 if 'word' in suffix or name.endswith('_PTR') else 1
        declared_zp.update(range(int(value), int(value) + width))
    return lab['p8b_main:p8s_benchmark'], {
        'declared_bss_range': [lab['prog8_bss_section_start'], lab['prog8_program_end']],
        'bss_noclear_labels': {name: at for name, at in lab.items() if name.endswith(':orig_stackpointer')},
        'zero_page_policy': 'basicsafe',
        'declared_variable_and_scratch_zp_ranges': intervals(declared_zp),
        'source_options': ['no_sysinit'] if row['compiler'] == 'prog8-nosysinit' else [],
    }


def prg_sys(prg):
    assert prg[:2] == b'\x01\x08'
    assert prg[6] == 0x9E, 'expected BASIC SYS first instruction'
    match = re.match(rb'\s*(\d+)', prg[7:])
    assert match is not None
    return int(match[1])


def make_machine(library):
    lib = c.CDLL(str(library))
    lib.calibration_create.restype = c.c_void_p
    lib.calibration_destroy.argtypes = [c.c_void_p]
    lib.calibration_run.argtypes = [c.c_void_p, c.c_uint16, c.c_uint16, c.c_uint16, c.c_uint32,
                                   c.c_bool, c.POINTER(c.c_uint8), c.POINTER(c.c_uint8), c.POINTER(c.c_uint64)]
    lib.calibration_run.restype = c.c_int
    return lib, lib.calibration_create()


_INITIAL_RAM = bytes(((i * 29) ^ (i >> 8) ^ 0x73) & 255 for i in range(IMAGE_SIZE))


def seed_memory(prg, origin, end, case):
    # Seed compiler scratch and working RAM so implicit host zeroing cannot
    # hide a missing initialization in the actual startup or source routine.
    image = bytearray(_INITIAL_RAM)
    image[origin:end] = prg[2:]
    image[0], image[1] = 0x2F, 0x37
    image[INPUT:INPUT + len(case.inputs)] = case.inputs
    image[OUTPUT:OUTPUT + len(case.outputs)] = bytes(v ^ 0xFF for v in case.outputs)
    image[0x1F8:0x1FA] = (SENTINEL - 1).to_bytes(2, 'little')
    if case.source:
        image[case.source:case.source + COPY_BYTES] = bytes(source_byte(i) for i in range(COPY_BYTES))
        image[case.target:case.target + COPY_BYTES] = bytes([0x73]) * COPY_BYTES
    return image


def merge_access(previous, trace):
    # OR all 65,536 activity bytes in native code. No carries cross byte
    # boundaries. Restore the full length, including zero tails, after the grid.
    return previous | int.from_bytes(trace, 'little')


def run_workload(lib, machine, row, *, case_source=cases, required_inputs=required_input_offsets):
    artifact = HERE / row['artifact']
    prg = artifact.read_bytes()
    assert SHA(artifact) == row['files']['workload.prg']
    origin = int.from_bytes(prg[:2], 'little')
    end = origin + len(prg) - 2
    assert end < 0x6000
    entry = prg_sys(prg)
    benchmark, meta = link_metadata(row, origin, end)
    assert origin <= entry < end and origin <= benchmark < end
    union_access = 0
    accum = Counter()
    all_samples = []
    seen_buffers = set()
    for case in case_source(row['workload']):
        image = seed_memory(prg, origin, end, case)
        caller_stack = bytes(image[0x1F8:0x200])
        edge_canaries = {INPUT - 1: image[INPUT - 1], INPUT + len(case.inputs): image[INPUT + len(case.inputs)],
                        OUTPUT - 1: image[OUTPUT - 1], OUTPUT + len(case.outputs): image[OUTPUT + len(case.outputs)]}
        if row.get('software_stack'):
            region = row['software_stack']
            for at in (region['base'] - 1, region['base'] + region['capacity']):
                edge_canaries[at] = image[at]
        if case.source:
            for base in (case.source, case.target):
                edge_canaries[base - 1] = image[base - 1]
                edge_canaries[base + COPY_BYTES] = image[base + COPY_BYTES]
                seen_buffers.update(range(base - 1, base + COPY_BYTES + 1))
        raw = (c.c_uint8 * IMAGE_SIZE).from_buffer(image)
        trace = (c.c_uint8 * IMAGE_SIZE)()
        stats = (c.c_uint64 * 12)()
        status = lib.calibration_run(machine, entry, benchmark, origin, end, row['compiler'].startswith('prog8'), raw, trace, stats)
        assert status == 0, (row['compiler'], row['workload'], case.name, status, hex(stats[9]), list(stats))
        expected_shims = {'prog8': 6, 'prog8-nosysinit': 2}.get(row['compiler'], 0)
        assert stats[6] == expected_shims, (row['compiler'], row['workload'], stats[6])
        assert image[INPUT:INPUT + len(case.inputs)] == case.inputs
        input_offsets = required_inputs(row['workload'], case)
        assert all(trace[INPUT + i] & 0x04 for i in input_offsets), (row['compiler'], row['workload'], case.name, 'result-relevant input bytes must be read inside the measured call')
        assert not any(trace[INPUT + i] & 0x2A for i in range(len(case.inputs))), 'benchmark input is read-only'
        assert image[OUTPUT:OUTPUT + len(case.outputs)] == case.outputs, (
            row['compiler'], row['workload'], case.name, image[OUTPUT:OUTPUT + len(case.outputs)].hex(), case.outputs.hex())
        assert all(trace[OUTPUT + i] & 0x08 for i in range(len(case.outputs))), 'every result byte must be written inside the measured call'
        assert bytes(image[0x1F8:0x200]) == caller_stack and stats[7] == INITIAL_SP + 2
        for at, value in edge_canaries.items():
            assert image[at] == value, (case.name, 'boundary canary', hex(at))
        if case.source:
            expected = bytes(source_byte(i) for i in range(COPY_BYTES))
            assert image[case.source:case.source + COPY_BYTES] == expected
            assert image[case.target:case.target + COPY_BYTES] == expected[:case.count] + bytes([0x73]) * (COPY_BYTES - case.count)
            assert not any(trace[case.source + i] & 0x2A for i in range(COPY_BYTES)), 'copy source is read-only'
            assert all(trace[case.target + i] & 0x08 for i in range(case.count)), 'copy prefix is written in the timed call'
            assert not any(trace[case.target + i] & 0x2A for i in range(case.count, COPY_BYTES)), 'copy suffix is untouched'
        union_access = merge_access(union_access, trace)
        fields = ('startup_instructions', 'startup_cycles', 'instructions', 'cycles', 'teardown_instructions', 'teardown_cycles', 'lifecycle_rom_stub_calls')
        sample = dict(name=case.name, **{name: int(stats[i]) for i, name in enumerate(fields)})
        sample['timed_input_read_offsets'] = [i for i in range(len(case.inputs)) if trace[INPUT + i] & 0x04]
        sample['required_input_read_offsets'] = list(input_offsets)
        accum.update({name: sample[name] for name in fields})
        accum['peak_hardware_stack_additional_bytes'] = max(accum['peak_hardware_stack_additional_bytes'], INITIAL_SP - stats[8])
        all_samples.append(sample)
    union_access = union_access.to_bytes(IMAGE_SIZE, 'little')
    ports = set(range(INPUT - 1, INPUT + 7)) | set(range(OUTPUT - 1, OUTPUT + 13))
    loaded = set(range(origin, end))
    rom_stubs = {0xFF81, 0xFF84, 0xFF8A, 0xFF99, 0xFFCC}
    mmio = set(range(0xD000, 0xE000))
    system_workspace = {0x0286, 0x028A, 0x0291, 0x0328}
    excluded = ports | loaded | seen_buffers | set(range(0x200)) | rom_stubs | mmio | system_workspace
    software = row.get('software_stack')
    software_writes = intervals(addresses(union_access, 0x08, software['base'], software['base'] + software['capacity'])) if software else []
    footprint = {
        'software_stack': software, 'software_stack_timed_write_ranges': software_writes,
        'software_stack_written_high_water': max((end - software['base'] for _, end in software_writes), default=0) if software else 0,
        'load_address': origin, 'load_end_exclusive': end, 'prg_bytes': len(prg), 'loaded_ram_bytes': len(prg) - 2,
        'timed_loaded_bytes_touched': len(addresses(union_access, TIMED) & loaded),
        'timed_loaded_bytes_written': len(addresses(union_access, 0x08) & loaded),
        'timed_zp_bytes': intervals(addresses(union_access, TIMED, 2, 256)),
        'startup_zp_bytes': intervals(addresses(union_access, STARTUP, 2, 256)),
        'teardown_zp_bytes': intervals(addresses(union_access, TEARDOWN, 2, 256)),
        'total_distinct_zp_bytes': len(addresses(union_access, 0x3F, 2, 256)),
        'cpu_port_bytes_touched': sorted(addresses(union_access, 0x3F, 0, 2)),
        'mmio_bytes_touched': intervals(addresses(union_access, 0x3F) & mmio),
        'known_c64_workspace_touched': intervals(addresses(union_access, 0x3F) & system_workspace),
        'rom_stub_entry_addresses': sorted(addresses(union_access, 0x3F) & rom_stubs),
        'ordinary_outside_loaded_timed_touched': intervals(addresses(union_access, TIMED) - excluded),
        'ordinary_outside_loaded_lifecycle_touched': intervals(addresses(union_access, 0x3F) - excluded),
        'ordinary_outside_loaded_lifecycle_writes': intervals(addresses(union_access, 0x2A) - excluded),
        'hardware_stack_addresses_touched': intervals(addresses(union_access, 0x3F, 0x100, 0x200)),
        'harness_ports': [INPUT, OUTPUT], 'harness_buffer_bytes_per_copy_case': COPY_BYTES * 2 if row['workload'] == 'page_cross_copy' else 0,
        'linker': meta,
    }
    return dict(compiler=row['compiler'], workload=row['workload'], image=row['artifact'], prg_sha256=SHA(artifact),
                sys_entry=entry, benchmark_entry=benchmark, cases=len(all_samples), metrics=dict(accum),
                footprint=footprint, cases_detail=all_samples)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('build_manifest', type=Path)
    ap.add_argument('output', type=Path)
    ap.add_argument('--library', type=Path, required=True)
    args = ap.parse_args()
    source = json.loads(args.build_manifest.read_text())
    lib, machine = make_machine(args.library)
    results = []
    try:
        for row in source:
            measured = run_workload(lib, machine, row)
            results.append(measured)
            print(measured['compiler'], measured['workload'], measured['cases'], measured['footprint']['prg_bytes'],
                  measured['metrics']['cycles'], measured['footprint']['total_distinct_zp_bytes'], flush=True)
    finally:
        lib.calibration_destroy(machine)
    args.output.write_text(json.dumps({'status': 'green', 'runner_sha256': SHA(args.library),
                                       'manifest_sha256': SHA(args.build_manifest), 'rows': results}, indent=2) + '\n')


if __name__ == '__main__':
    main()
