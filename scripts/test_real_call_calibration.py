"""Guard against an inlined, mismatched or misleading calling benchmark."""
import copy
import json
from pathlib import Path
import tempfile
import unittest

from call_calibration_measure import IMAGE_SIZE, seed_memory, merge_access
from call_calibration_protocol import Case, INPUT, OUTPUT
from run_real_call_calibration import (PARAMS, ROOT, compare_rows, expected_calls,
                                       freeze_inputs, source_event, validate_pair)


class RealCallCalibrationTests(unittest.TestCase):
    def test_memory_seed_is_fresh_and_full_width_for_every_case(self):
        case = Case('seed', b'\x02', b'\xff')
        args = (b'\x01\x08\x60', 0x801, 0x802, case)
        first = seed_memory(*args)
        first[:] = bytes(IMAGE_SIZE)
        second = seed_memory(*args)
        self.assertEqual(IMAGE_SIZE, len(second))
        for addr in (2, 255, 256, 0xc800, 0xffff):
            self.assertEqual(((addr * 29) ^ (addr >> 8) ^ 0x73) & 255, second[addr])
        self.assertEqual((0x60, 2, 0), (second[0x801], second[INPUT], second[OUTPUT]))

    def test_access_union_preserves_all_bits_and_zero_tail(self):
        left = bytes(range(256)) * 256
        right = bytes((n * 173) & 255 for n in range(IMAGE_SIZE))
        actual = merge_access(merge_access(0, left), right)
        self.assertEqual(bytes(a | b for a, b in zip(left, right, strict=True)),
                         actual.to_bytes(IMAGE_SIZE, 'little'))
        sparse = merge_access(0, b'\x3f' + bytes(IMAGE_SIZE - 1))
        self.assertEqual(b'\x3f' + bytes(IMAGE_SIZE - 1), sparse.to_bytes(IMAGE_SIZE, 'little'))

    def test_retained_calls_match_ordered_full_source_parameters_with_explicit_elision_policy(self):
        events = expected_calls('leaf', 32767, 0, 17)
        final = events[-1]
        self.assertEqual(16, source_event(events, 0, final[0], final[1], False))
        with self.assertRaises(AssertionError):
            source_event(events, 0, final[0], final[1], True)
        with self.assertRaises(AssertionError):
            source_event(events, 17, final[0], final[1], False)
        with self.assertRaises(AssertionError):
            source_event(events, 0, final[0], (final[1][0] & 255, final[1][1]), False)
        with self.assertRaises(AssertionError):
            source_event(events, 1, events[0][0], events[0][1], False)

    def test_history_rejects_changed_input_without_overwriting(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder)
            original = dict(compiler='first', source='original')
            freeze_inputs(path, original)
            freeze_inputs(path, original)
            with self.assertRaises(AssertionError):
                freeze_inputs(path, dict(compiler='second', source='original'))
            self.assertEqual(original, json.loads((path / 'inputs.json').read_text()))

    def test_actual_source_pairs_and_explicit_abi(self):
        for workload in PARAMS:
            files = [ROOT / f'examples/benchmarks/calls/real_calls/{workload}_{v}.zp64'
                     for v in ('static', 'stack')]
            static, stack = [p.read_text() for p in files]
            validate_pair(workload, static, stack)
            helper = next(iter(PARAMS[workload]))
            with self.assertRaises(AssertionError):
                validate_pair(workload, static.replace('callconv(.static)', '', 1), stack)
            with self.assertRaises(AssertionError):
                validate_pair(workload, static, stack.replace('return ', 'return 1 + ', 1))
            self.assertIn('fn ' + helper, static)

    def test_parameter_and_result_boundaries(self):
        self.assertEqual([], expected_calls('nested', 65535, 255, 0))
        self.assertEqual([('workload_step', (65535, 3), 0x8102)],
                         expected_calls('leaf', 65535, 0, 1))
        self.assertEqual([('workload_charge', (65535, 63), 2),
                          ('workload_charge', (2, 72), 258)],
                         expected_calls('branch', 65535, 63, 2))
        self.assertEqual([('workload_update', (65535, 0), 771),
                          ('workload_mix', (65535, 0), 772)],
                         expected_calls('nested', 65535, 0, 1))

    def test_comparison_keeps_a_regression_even_with_aggregate_gain(self):
        row = dict(compiler='zeropage-real-call-static', workload='leaf', source_sha256='source',
                   measurement=dict(cases=2, cases_detail=[dict(name='a', cycles=50), dict(name='b', cycles=50)],
                                    metrics=dict(cycles=100, peak_hardware_stack_additional_bytes=4),
                                    footprint=dict(prg_bytes=100, linker=dict(resident_working_bytes=8))))
        candidate = copy.deepcopy(row)
        candidate['measurement']['cases_detail'][0]['cycles'] = 51
        candidate['measurement']['cases_detail'][1]['cycles'] = 40
        candidate['measurement']['metrics']['cycles'] = 91
        result = compare_rows([row], [candidate])[0]
        self.assertEqual({'a': 1}, result['regressions'])
        self.assertEqual({'a': 1, 'b': -10}, result['case_cycle_deltas'])
        for mutation in ('source', 'case', 'duplicate'):
            changed = copy.deepcopy(candidate)
            if mutation == 'source':
                changed['source_sha256'] = 'different'
            elif mutation == 'case':
                changed['measurement']['cases_detail'][0]['name'] = 'different'
            else:
                changed['measurement']['cases_detail'][0]['name'] = 'b'
            with self.assertRaises(AssertionError):
                compare_rows([row], [changed])
        changed = copy.deepcopy(candidate)
        changed['measurement']['metrics']['cycles'] += 1
        with self.assertRaises(AssertionError):
            compare_rows([row], [changed])


if __name__ == '__main__':
    unittest.main()
