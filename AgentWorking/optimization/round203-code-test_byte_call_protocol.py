"""Boundary vectors and case integrity for both calling conventions' shared oracle."""
import unittest
from byte_call_protocol import WORKLOADS, cases, oracle, required_input_offsets


class ByteCallProtocolTests(unittest.TestCase):
    def test_selector_boundaries_and_wrapping(self):
        for workload, seed, sample, count, expected in (
            ('byte_branch', 255, 63, 2, 19),
            ('byte_branch', 0, 159, 2, 46),
            ('byte_branch', 1, 255, 2, 33),
            ('byte_nested', 255, 127, 2, 100),
            ('byte_nested', 0, 255, 2, 101),
        ):
            with self.subTest(workload=workload, seed=seed, sample=sample):
                self.assertEqual(expected, oracle(workload, seed, sample, count))

    def test_zero_count_preserves_every_seed(self):
        for workload in WORKLOADS:
            for seed in range(256):
                self.assertEqual(seed, oracle(workload, seed, 255, 0))

    def test_case_ports_names_widths_and_count_coverage(self):
        for workload in WORKLOADS:
            rows = list(cases(workload))
            self.assertEqual(257, len(rows))
            self.assertEqual(len(rows), len({r.name for r in rows}))
            self.assertTrue({0, 1, 127, 255} <= {r.count for r in rows})
            for row in rows:
                self.assertEqual(3, len(row.inputs))
                self.assertEqual(2, len(row.outputs))
                self.assertEqual(0, row.outputs[1])
                self.assertEqual(row.count, row.inputs[2])
                self.assertEqual((0, 2) if not row.count else (0, 1, 2),
                                 required_input_offsets(workload, row))

    def test_unknown_workload_rejects(self):
        with self.assertRaises(ValueError):
            list(cases('unknown'))
        with self.assertRaises(ValueError):
            oracle('unknown', 0, 0, 0)


if __name__ == '__main__':
    unittest.main()
