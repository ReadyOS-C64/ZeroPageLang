"""Full-width paired benchmarks and independent output/call oracles."""
import unittest

from run_word_context_calibration import (ROOT, WORKLOADS, cases, expected_calls,
                                          oracle, validate_pair)


class WordContextTests(unittest.TestCase):
    def test_actual_pairs_and_explicit_full_width_parameters(self):
        for workload in WORKLOADS:
            static, stack = [(ROOT / f'examples/benchmarks/calls/{workload}_{abi}.zp64').read_text()
                             for abi in ('static', 'stack')]
            validate_pair(static, stack)
            for changed in (stack.replace('state: u16', 'state: u8', 1),
                            stack.replace('callconv(.stack)', '', 1),
                            stack.replace('return ', 'return 1 + ', 1)):
                with self.assertRaises(AssertionError):
                    validate_pair(static, changed)

    def test_closed_oracles_match_complete_call_events_and_boundaries(self):
        self.assertEqual(512, oracle('word_sum', 65535, 1))
        self.assertEqual(1542, oracle('word_sum', 65535, 2))
        self.assertEqual(65019, oracle('word_expression', 65535, 1))
        self.assertEqual(63480, oracle('word_expression', 65535, 2))
        for workload in WORKLOADS:
            for case in cases(workload):
                seed = int.from_bytes(case.inputs[:2], 'little')
                events = expected_calls(workload, seed, 0, case.count)
                self.assertEqual(4 * case.count, len(events))
                self.assertEqual(int.from_bytes(case.outputs, 'little'),
                                 events[-3][2] if events else seed)
                self.assertTrue(all(len(params) == 2 and all(0 <= p <= 65535 for p in params)
                                    for _, params, _ in events))
        with self.assertRaises(ValueError):
            oracle('unknown', 0, 1)


if __name__ == '__main__':
    unittest.main()
