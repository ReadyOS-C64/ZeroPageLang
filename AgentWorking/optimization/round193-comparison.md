# Round193 byte constants and dead producers

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/apps/spreadsheet_numbers.zp64` | 751 | 745 | -6 | 16414 | 16126 | -288 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 271 | 263 | -8 | 14085 | 13701 | -384 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_store_streaming.zp64` | 361 | 355 | -6 | 488 | 480 | -8 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 799 | 797 | -2 | 1595 | 1589 | -6 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare.zp64` | 810 | 804 | -6 | 24131 | 24119 | -12 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_expression_values.zp64` | 1459 | 1433 | -26 | 2058 | 2032 | -26 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_bridges.zp64` | 600 | 592 | -8 | 4292 | 4224 | -68 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64` | 618 | 614 | -4 | 831 | 827 | -4 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 320 | 300 | -20 | 405 | 385 | -20 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_compact_exact_fit.zp64` | 199 | 191 | -8 | 269 | 261 | -8 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_exact_fit.zp64` | 199 | 191 | -8 | 269 | 261 | -8 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64` | 784 | 778 | -6 | 983 | 977 | -6 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1106 | 1028 | -78 | 1390 | 1311 | -79 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 792 | 750 | -42 | 934 | 892 | -42 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_types.zp64` | 1909 | 1903 | -6 | 25001 | 24992 | -9 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_y_result.zp64` | 956 | 944 | -12 | 1602 | 1590 | -12 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 586 | 580 | -6 | 1012 | 1004 | -8 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64` | 1230 | 1224 | -6 | 2010 | 2001 | -9 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 317 | 314 | -3 | 406 | 402 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/discard_statements.zp64` | 137 | 134 | -3 | 185 | 181 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 639 | 635 | -4 | 878 | 868 | -10 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 447 | 444 | -3 | 837 | 821 | -16 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1349 | 1346 | -3 | 2632 | 2628 | -4 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 663 | 651 | -12 | 1130 | 1121 | -9 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 675 | 672 | -3 | 134744 | 133716 | -1028 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 640 | 637 | -3 | 36634 | 35606 | -1028 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 388 | 385 | -3 | 29522 | 28494 | -1028 |

Common artifacts: 345; changed: 27; PRG delta: -295 bytes.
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
| nested | stack | 271 → 263 | 14085 → 13701 | 4 → 4 | 6 → 6 | 17 → 17 | 256 → 256 |
| nested | static | 223 → 223 | 12293 → 12293 | 14 → 14 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
