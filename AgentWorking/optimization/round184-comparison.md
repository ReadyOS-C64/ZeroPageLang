# Round 184: idempotent private pointer stores

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/abi/imported_callconv.zp64` | 59 | 57 | -2 | 57 | 54 | -3 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 181 | 179 | -2 | 9958 | 9718 | -240 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 153 | 151 | -2 | 8581 | 8389 | -192 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 284 | 272 | -12 | 15046 | 14181 | -865 |
| `tests/fixtures/emu/lang/pass/optimization_reference/mixed_induction.zp64` | 275 | 273 | -2 | 33658 | 32884 | -774 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_byte_direct_math.zp64` | 322 | 312 | -10 | 427 | 412 | -15 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 822 | 800 | -22 | 1643 | 1601 | -42 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 341 | 339 | -2 | 487 | 484 | -3 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare.zp64` | 816 | 810 | -6 | 24149 | 24131 | -18 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare_exact.zp64` | 213 | 209 | -4 | 278 | 272 | -6 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_expression_values.zp64` | 1497 | 1459 | -38 | 2115 | 2058 | -57 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_bridges.zp64` | 616 | 602 | -14 | 4452 | 4296 | -156 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64` | 624 | 618 | -6 | 840 | 831 | -9 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 346 | 320 | -26 | 444 | 405 | -39 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_compact_exact_fit.zp64` | 213 | 199 | -14 | 290 | 269 | -21 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_exact_fit.zp64` | 213 | 199 | -14 | 290 | 269 | -21 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64` | 802 | 784 | -18 | 1009 | 983 | -26 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1206 | 1106 | -100 | 1539 | 1390 | -149 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 854 | 792 | -62 | 1027 | 934 | -93 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64` | 157 | 151 | -6 | 245 | 236 | -9 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_page_math.zp64` | 349 | 335 | -14 | 435 | 414 | -21 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_types.zp64` | 1921 | 1911 | -10 | 25018 | 25005 | -13 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_y_result.zp64` | 974 | 956 | -18 | 1629 | 1602 | -27 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 191 | 185 | -6 | 217 | 208 | -9 |

Common artifacts: 344; changed: 24; PRG delta: -410 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 158 | 179 | +21 | 8,738 | 9,718 | +980 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 151 | +11 | 7,989 | 8,389 | +400 | 10 / 4 | 3 / 4 | 4 / 256 |
| nested | 231 | 272 | +41 | 12,677 | 14,181 | +1,504 | 16 / 4 | 5 / 6 | 17 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 181 → 179 | 9958 → 9718 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 158 → 158 | 8738 → 8738 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 153 → 151 | 8581 → 8389 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 284 → 272 | 15046 → 14181 | 4 → 4 | 6 → 6 | 17 → 17 | 256 → 256 |
| nested | static | 231 → 231 | 12677 → 12677 | 16 → 16 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
