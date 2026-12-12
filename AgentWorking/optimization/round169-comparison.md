# Round 169: forward agreed private arena load values

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/abi/imported_callconv.zp64` | 65 | 64 | -1 | 65 | 63 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 320 | 315 | -5 | 17686 | 17206 | -480 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_absolute_alu.zp64` | 862 | 844 | -18 | 1231 | 1193 | -38 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_byte_direct_math.zp64` | 329 | 322 | -7 | 443 | 427 | -16 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_compact_word_exact_page_fit.zp64` | 87 | 85 | -2 | 98 | 94 | -4 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 828 | 822 | -6 | 1683 | 1643 | -40 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 359 | 353 | -6 | 519 | 503 | -16 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare.zp64` | 830 | 816 | -14 | 24196 | 24149 | -47 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare_exact.zp64` | 215 | 213 | -2 | 282 | 278 | -4 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_expression_values.zp64` | 1539 | 1501 | -38 | 2221 | 2123 | -98 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_bridges.zp64` | 628 | 626 | -2 | 4578 | 4472 | -106 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_parameters.zp64` | 390 | 385 | -5 | 768 | 758 | -10 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64` | 641 | 624 | -17 | 880 | 840 | -40 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 358 | 346 | -12 | 483 | 444 | -39 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_compact_exact_fit.zp64` | 219 | 213 | -6 | 314 | 290 | -24 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_exact_fit.zp64` | 219 | 213 | -6 | 314 | 290 | -24 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64` | 826 | 806 | -20 | 1070 | 1017 | -53 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1237 | 1206 | -31 | 1649 | 1539 | -110 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 878 | 869 | -9 | 1118 | 1057 | -61 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_literal_scratch_exact.zp64` | 181 | 177 | -4 | 228 | 220 | -8 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_page_math.zp64` | 379 | 361 | -18 | 487 | 451 | -36 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_types.zp64` | 1973 | 1939 | -34 | 25130 | 25054 | -76 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_y_result.zp64` | 992 | 974 | -18 | 1673 | 1629 | -44 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 218 | 212 | -6 | 258 | 243 | -15 |

Common artifacts: 344; changed: 24; PRG delta: -287 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 164 | 183 | +19 | 9,294 | 10,253 | +959 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 159 | +19 | 7,989 | 9,093 | +1,104 | 10 / 4 | 3 / 4 | 6 / 256 |
| nested | 252 | 315 | +63 | 13,829 | 17,206 | +3,377 | 20 / 4 | 5 / 6 | 19 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 183 → 183 | 10253 → 10253 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 164 → 164 | 9294 → 9294 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 159 → 159 | 9093 → 9093 | 4 → 4 | 4 → 4 | 6 → 6 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 320 → 315 | 17686 → 17206 | 4 → 4 | 6 → 6 | 19 → 19 | 256 → 256 |
| nested | static | 252 → 252 | 13829 → 13829 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
