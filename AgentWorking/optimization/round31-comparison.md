# round31-before-exact-accepted-round30 → round31-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64` | 1310 | 1278 | -32 | 730726 | 710742 | -19984 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_wide_index_rebase.zp64` | 1298 | 1266 | -32 | 701638 | 681398 | -20240 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_wide_index_rebase.zp64` | 1311 | 1279 | -32 | 703904 | 682640 | -21264 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 378 | 374 | -4 | 473 | 469 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 862 | 854 | -8 | 1161 | 1144 | -17 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 574 | 570 | -4 | 998 | 986 | -12 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1227 | 1223 | -4 | 1936 | 1931 | -5 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1279 | 1275 | -4 | 1583 | 1580 | -3 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1235 | 1231 | -4 | 1306 | 1303 | -3 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_comparison_operands.zp64` | 1495 | 1487 | -8 | 4695 | 4643 | -52 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 787 | 783 | -4 | 146668 | 145640 | -1028 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 876 | 872 | -4 | 37226 | 37358 | 132 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 694 | 690 | -4 | 41297 | 40525 | -772 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 464 | 460 | -4 | 43858 | 43086 | -772 |

Common artifacts: 288; changed: 14; PRG delta: -148 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
