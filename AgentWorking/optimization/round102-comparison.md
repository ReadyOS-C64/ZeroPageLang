# round102-before-exact-accepted-round101 → round102-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 3572 | 3570 | -2 | 433176 | 432897 | -279 |
| `tests/fixtures/emu/lang/pass/optimization_reference/affine_reduction.zp64` | 368 | 366 | -2 | 21968 | 21964 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/grouped_affine_reduction.zp64` | 662 | 659 | -3 | 14142 | 14139 | -3 |
| `tests/fixtures/emu/lang/pass/optimization_reference/masked_multiply_ranges.zp64` | 460 | 458 | -2 | 2010 | 2006 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_reduction.zp64` | 1089 | 1085 | -4 | 30339 | 30289 | -50 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_relations.zp64` | 1754 | 1747 | -7 | 23330 | 23288 | -42 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64` | 1532 | 1521 | -11 | 6727 | 6710 | -17 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 471 | 468 | -3 | 1497 | 1483 | -14 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_reduction.zp64` | 1103 | 1099 | -4 | 29985 | 29935 | -50 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64` | 1716 | 1707 | -9 | 22523 | 22520 | -3 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64` | 1423 | 1412 | -11 | 6589 | 6569 | -20 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 460 | 457 | -3 | 1908 | 1894 | -14 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3295 | 3293 | -2 | 419567 | 419549 | -18 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64` | 1122 | 1118 | -4 | 30056 | 30014 | -42 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64` | 1735 | 1726 | -9 | 23125 | 23126 | 1 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64` | 1459 | 1448 | -11 | 6452 | 6432 | -20 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 526 | 523 | -3 | 1600 | 1586 | -14 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 3621 | 3619 | -2 | 432305 | 432287 | -18 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 958 | 955 | -3 | 1065 | 1061 | -4 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 592 | 589 | -3 | 1024 | 1012 | -12 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1500 | 1496 | -4 | 4841 | 4838 | -3 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64` | 1277 | 1276 | -1 | 2156 | 2155 | -1 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1219 | 1218 | -1 | 2167 | 2165 | -2 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 748 | 747 | -1 | 1064 | 1062 | -2 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1077 | 1076 | -1 | 1793 | 1791 | -2 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointers.zp64` | 842 | 839 | -3 | 1050 | 1044 | -6 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 684 | 683 | -1 | 840 | 838 | -2 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 777 | 770 | -7 | 34740 | 34750 | 10 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1209 | 1208 | -1 | 1583 | 1581 | -2 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 653 | 646 | -7 | 36649 | 36639 | -10 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 417 | 409 | -8 | 32693 | 32667 | -26 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1550 | 1549 | -1 | 1978 | 1976 | -2 |

Common artifacts: 302; changed: 32; PRG delta: -134 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
