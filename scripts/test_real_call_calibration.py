"""Guard against an inlined, mismatched or misleading calling benchmark."""
import copy
import json
from pathlib import Path
import tempfile
import unittest

from run_real_call_calibration import (PARAMS, ROOT, compare_rows, expected_calls,
                                       freeze_inputs, source_event, validate_pair)


class RealCallCalibrationTests(unittest.TestCase):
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
