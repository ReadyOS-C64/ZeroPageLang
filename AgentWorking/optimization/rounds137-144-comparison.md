# Rounds 137–144: same-source resumed optimization work

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/27_stack_main_border.zp64` | 174 | 109 | -65 | 400 | 260 | -140 |
| `examples/small/28_static_calls_stack_helper.zp64` | 140 | 91 | -49 | 166 | 111 | -55 |
| `examples/small/30_stack_main_calls_static_helper.zp64` | 214 | 172 | -42 | 247 | 200 | -47 |
| `examples/small/31_stack_calls_stack_helper.zp64` | 260 | 210 | -50 | 349 | 287 | -62 |
| `examples/small/32_stack_recursive_border.zp64` | 345 | 295 | -50 | 1112 | 1001 | -111 |
| `tests/fixtures/emu/lang/pass/abi/imported_callconv.zp64` | 111 | 66 | -45 | 121 | 70 | -51 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 269 | 199 | -70 | 16325 | 11406 | -4919 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 256 | 203 | -53 | 18701 | 14029 | -4672 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 540 | 505 | -35 | 38190 | 35693 | -2497 |
| `tests/fixtures/emu/lang/pass/parity/abi/software_stack_main.zp64` | 503 | 417 | -86 | 1504 | 1308 | -196 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 1214 | 917 | -297 | 2749 | 2226 | -523 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 661 | 436 | -225 | 1117 | 756 | -361 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 552 | 498 | -54 | 832 | 758 | -74 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_compact_exact_fit.zp64` | 346 | 302 | -44 | 489 | 442 | -47 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_exact_fit.zp64` | 346 | 302 | -44 | 491 | 444 | -47 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_recursion.zp64` | 1146 | 1072 | -74 | 4624 | 4303 | -321 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1561 | 1511 | -50 | 2483 | 2376 | -107 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 1002 | 954 | -48 | 1369 | 1308 | -61 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64` | 283 | 173 | -110 | 502 | 328 | -174 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 373 | 237 | -136 | 493 | 312 | -181 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/compound_index_once.zp64` | 643 | 604 | -39 | 1499 | 1447 | -52 |

Common artifacts: 321; changed: 21; PRG delta: -1666 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/abi/stack_byte_direct_math.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_compact_word_exact_page_fit.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_expression_call_order.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_expression_values.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_bridges.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_parameters.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_word_page_math.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 199 | +29 | 9,412 | 11,406 | +1,994 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 203 | +35 | 10,045 | 14,029 | +3,984 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 505 | +215 | 16,046 | 35,693 | +19,647 | 20 / 4 | 5 / 6 | 20 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 269 → 199 | 16325 → 11406 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 256 → 203 | 18701 → 14029 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 540 → 505 | 38190 → 35693 | 4 → 4 | 6 → 6 | 21 → 20 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
