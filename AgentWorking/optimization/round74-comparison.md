# round74-before-exact-accepted-round73 → round74-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/grouped_affine_reduction.zp64` | 690 | 688 | -2 | 15851 | 15841 | -10 |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 248 | 247 | -1 | 303 | 301 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_reduction.zp64` | 1108 | 1105 | -3 | 30623 | 30363 | -260 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_reduction.zp64` | 1122 | 1119 | -3 | 30263 | 30003 | -260 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_private_aos.zp64` | 1688 | 1687 | -1 | 43920 | 43824 | -96 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64` | 1141 | 1138 | -3 | 30340 | 30080 | -260 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_flush.zp64` | 1926 | 1925 | -1 | 2753 | 2751 | -2 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_range.zp64` | 2381 | 2379 | -2 | 3698 | 3694 | -4 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1609 | 1607 | -2 | 5046 | 5028 | -18 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64` | 1282 | 1281 | -1 | 2172 | 2170 | -2 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1247 | 1246 | -1 | 2222 | 2220 | -2 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 923 | 922 | -1 | 1599 | 1597 | -2 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 639 | 637 | -2 | 985 | 981 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 756 | 752 | -4 | 1082 | 1074 | -8 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1218 | 1215 | -3 | 1554 | 1548 | -6 |
| `tests/fixtures/emu/lang/pass/parity/control/switch_payload_captures.zp64` | 407 | 404 | -3 | 722 | 716 | -6 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1204 | 1203 | -1 | 1294 | 1286 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 573 | 572 | -1 | 824 | 822 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 600 | 599 | -1 | 707 | 705 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 715 | 713 | -2 | 912 | 908 | -4 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 1017 | 1003 | -14 | 1421 | 1387 | -34 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 805 | 804 | -1 | 1513 | 1511 | -2 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 677 | 676 | -1 | 1168 | 1166 | -2 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1309 | 1305 | -4 | 1856 | 1848 | -8 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1559 | 1555 | -4 | 1988 | 1984 | -4 |

Common artifacts: 301; changed: 25; PRG delta: -62 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
