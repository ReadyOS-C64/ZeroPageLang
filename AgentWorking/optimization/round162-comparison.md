# Round 162: available byte values in private software arenas

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/27_stack_main_border.zp64` | 100 | 98 | -2 | 199 | 197 | -2 |
| `examples/small/30_stack_main_calls_static_helper.zp64` | 170 | 167 | -3 | 193 | 189 | -4 |
| `examples/small/31_stack_calls_stack_helper.zp64` | 200 | 197 | -3 | 253 | 249 | -4 |
| `examples/small/32_stack_recursive_border.zp64` | 291 | 288 | -3 | 987 | 983 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 186 | 184 | -2 | 10653 | 10653 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 166 | 165 | -1 | 9733 | 9733 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 423 | 404 | -19 | 25133 | 23981 | -1152 |
| `tests/fixtures/emu/lang/pass/optimization_reference/mixed_induction.zp64` | 293 | 276 | -17 | 34198 | 34176 | -22 |
| `tests/fixtures/emu/lang/pass/optimization_reference/stack_literal_allocation.zp64` | 904 | 900 | -4 | 2107 | 2107 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/stack_literal_expressions.zp64` | 1421 | 1415 | -6 | 2676 | 2679 | 3 |
| `tests/fixtures/emu/lang/pass/optimization_reference/stack_reverse_literal.zp64` | 1498 | 1494 | -4 | 3337 | 3337 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_low_zero.zp64` | 1102 | 1089 | -13 | 2643 | 2646 | 3 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_absolute_alu.zp64` | 899 | 862 | -37 | 1297 | 1259 | -38 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_byte_direct_math.zp64` | 335 | 329 | -6 | 467 | 459 | -8 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_compact_word_exact_page_fit.zp64` | 88 | 87 | -1 | 100 | 100 | 0 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 889 | 886 | -3 | 2045 | 2041 | -4 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 376 | 359 | -17 | 549 | 531 | -18 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare.zp64` | 892 | 889 | -3 | 24434 | 24434 | 0 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare_exact.zp64` | 217 | 215 | -2 | 290 | 290 | 0 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_expression_values.zp64` | 1688 | 1666 | -22 | 2535 | 2513 | -22 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_bridges.zp64` | 672 | 670 | -2 | 5383 | 5383 | 0 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_parameters.zp64` | 409 | 392 | -17 | 818 | 792 | -26 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64` | 684 | 683 | -1 | 959 | 959 | 0 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 474 | 469 | -5 | 672 | 668 | -4 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64` | 864 | 843 | -21 | 1164 | 1140 | -24 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1417 | 1409 | -8 | 2073 | 2065 | -8 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 933 | 930 | -3 | 1235 | 1235 | 0 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64` | 162 | 157 | -5 | 253 | 251 | -2 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_literal_scratch_exact.zp64` | 195 | 181 | -14 | 250 | 234 | -16 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_page_math.zp64` | 384 | 379 | -5 | 507 | 503 | -4 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_types.zp64` | 2021 | 1984 | -37 | 25230 | 25202 | -28 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_y_result.zp64` | 1144 | 1106 | -38 | 1924 | 1859 | -65 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 219 | 218 | -1 | 264 | 264 | 0 |

Common artifacts: 344; changed: 33; PRG delta: -325 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 164 | 184 | +20 | 9,294 | 10,653 | +1,359 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 165 | +25 | 7,989 | 9,733 | +1,744 | 10 / 4 | 3 / 4 | 6 / 256 |
| nested | 252 | 404 | +152 | 13,829 | 23,981 | +10,152 | 20 / 4 | 5 / 6 | 19 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 186 → 184 | 10653 → 10653 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 164 → 164 | 9294 → 9294 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 166 → 165 | 9733 → 9733 | 4 → 4 | 4 → 4 | 6 → 6 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 423 → 404 | 25133 → 23981 | 4 → 4 | 6 → 6 | 19 → 19 | 256 → 256 |
| nested | static | 252 → 252 | 13829 → 13829 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
