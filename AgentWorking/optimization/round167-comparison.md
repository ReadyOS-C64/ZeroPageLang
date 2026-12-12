# Round 164: specialize proved stack pointer byte loads

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/abi/imported_callconv.zp64` | 65 | 65 | +0 | 67 | 65 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 183 | 183 | +0 | 10413 | 10253 | -160 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 165 | 165 | +0 | 9733 | 9605 | -128 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 342 | 342 | +0 | 19317 | 19029 | -288 |
| `tests/fixtures/emu/lang/pass/optimization_reference/mixed_induction.zp64` | 276 | 276 | +0 | 34176 | 33660 | -516 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_absolute_alu.zp64` | 862 | 862 | +0 | 1259 | 1231 | -28 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_byte_direct_math.zp64` | 329 | 329 | +0 | 459 | 443 | -16 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_compact_word_exact_page_fit.zp64` | 87 | 87 | +0 | 100 | 98 | -2 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 828 | 828 | +0 | 1733 | 1683 | -50 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 359 | 359 | +0 | 531 | 519 | -12 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare.zp64` | 830 | 830 | +0 | 24220 | 24196 | -24 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare_exact.zp64` | 215 | 215 | +0 | 290 | 282 | -8 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_expression_values.zp64` | 1545 | 1545 | +0 | 2287 | 2229 | -58 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_bridges.zp64` | 628 | 628 | +0 | 4688 | 4578 | -110 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_parameters.zp64` | 390 | 390 | +0 | 776 | 768 | -8 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64` | 647 | 647 | +0 | 916 | 888 | -28 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 358 | 358 | +0 | 497 | 483 | -14 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_compact_exact_fit.zp64` | 219 | 219 | +0 | 324 | 314 | -10 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_exact_fit.zp64` | 219 | 219 | +0 | 324 | 314 | -10 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64` | 826 | 826 | +0 | 1106 | 1070 | -36 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1237 | 1237 | +0 | 1705 | 1649 | -56 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 878 | 878 | +0 | 1154 | 1118 | -36 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64` | 157 | 157 | +0 | 251 | 245 | -6 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_literal_scratch_exact.zp64` | 181 | 181 | +0 | 234 | 228 | -6 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_page_math.zp64` | 379 | 379 | +0 | 503 | 487 | -16 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_types.zp64` | 1973 | 1973 | +0 | 25176 | 25130 | -46 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_y_result.zp64` | 992 | 992 | +0 | 1709 | 1673 | -36 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 218 | 218 | +0 | 264 | 258 | -6 |

Common artifacts: 344; changed: 28; PRG delta: +0 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 164 | 183 | +19 | 9,294 | 10,253 | +959 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 165 | +25 | 7,989 | 9,605 | +1,616 | 10 / 4 | 3 / 4 | 6 / 256 |
| nested | 252 | 342 | +90 | 13,829 | 19,029 | +5,200 | 20 / 4 | 5 / 6 | 19 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 183 → 183 | 10413 → 10253 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 164 → 164 | 9294 → 9294 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 165 → 165 | 9733 → 9605 | 4 → 4 | 4 → 4 | 6 → 6 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 342 → 342 | 19317 → 19029 | 4 → 4 | 6 → 6 | 19 → 19 | 256 → 256 |
| nested | static | 252 → 252 | 13829 → 13829 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
