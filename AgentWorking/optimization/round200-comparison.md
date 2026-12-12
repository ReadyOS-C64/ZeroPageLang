# Round200 late closed-CFG single-call inlining

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 3546 | 3542 | -4 | 425337 | 425975 | 638 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_reduction.zp64` | 1073 | 1069 | -4 | 28108 | 28008 | -100 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_reduction.zp64` | 1091 | 1087 | -4 | 27798 | 27704 | -94 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3284 | 3280 | -4 | 413518 | 412949 | -569 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64` | 1106 | 1102 | -4 | 27819 | 27723 | -96 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 3595 | 3591 | -4 | 424600 | 424976 | 376 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 580 | 572 | -8 | 1004 | 980 | -24 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1484 | 1472 | -12 | 4818 | 4779 | -39 |
| `tests/fixtures/emu/lang/pass/parity/composites/enums.zp64` | 386 | 382 | -4 | 414 | 402 | -12 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 568 | 552 | -16 | 851 | 803 | -48 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 314 | 306 | -8 | 402 | 378 | -24 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64` | 308 | 300 | -8 | 795 | 771 | -24 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 635 | 631 | -4 | 868 | 856 | -12 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1067 | 1059 | -8 | 1771 | 1746 | -25 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1170 | 1158 | -12 | 1454 | 1417 | -37 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1357 | 1353 | -4 | 2799 | 2787 | -12 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1336 | 1328 | -8 | 2604 | 2580 | -24 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1103 | 1099 | -4 | 1134 | 1122 | -12 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 672 | 648 | -24 | 133716 | 115284 | -18432 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 768 | 760 | -8 | 34702 | 33194 | -1508 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1475 | 1463 | -12 | 1827 | 1791 | -36 |

Common artifacts: 345; changed: 21; PRG delta: -164 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 154 | 179 | +25 | 8,418 | 9,718 | +1,300 | 6 / 4 | 5 / 4 | 3 / 256 |
| leaf | 132 | 151 | +19 | 7,477 | 8,389 | +912 | 8 / 4 | 3 / 4 | 4 / 256 |
| nested | 223 | 263 | +40 | 12,293 | 13,701 | +1,408 | 14 / 4 | 5 / 6 | 17 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 179 → 179 | 9718 → 9718 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 154 → 154 | 8418 → 8418 | 6 → 6 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 151 → 151 | 8389 → 8389 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| leaf | static | 132 → 132 | 7477 → 7477 | 8 → 8 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 263 → 263 | 13701 → 13701 | 4 → 4 | 6 → 6 | 17 → 17 | 256 → 256 |
| nested | static | 223 → 223 | 12293 → 12293 | 14 → 14 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
