# Round 148: specialize proven frame arithmetic operands

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/28_static_calls_stack_helper.zp64` | 88 | 87 | -1 | 101 | 98 | -3 |
| `examples/small/31_stack_calls_stack_helper.zp64` | 201 | 200 | -1 | 256 | 253 | -3 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 192 | 190 | -2 | 10914 | 10737 | -177 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 195 | 192 | -3 | 12237 | 11661 | -576 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 457 | 447 | -10 | 27725 | 26285 | -1440 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_byte_direct_math.zp64` | 339 | 335 | -4 | 479 | 467 | -12 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_compact_word_exact_page_fit.zp64` | 94 | 92 | -2 | 110 | 104 | -6 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 404 | 396 | -8 | 613 | 577 | -36 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_expression_values.zp64` | 1736 | 1724 | -12 | 2698 | 2571 | -127 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_parameters.zp64` | 433 | 425 | -8 | 865 | 834 | -31 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_frame_bodies.zp64` | 1359 | 1356 | -3 | 9772 | 9737 | -35 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64` | 745 | 744 | -1 | 1091 | 1031 | -60 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 475 | 474 | -1 | 675 | 672 | -3 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64` | 885 | 880 | -5 | 1197 | 1180 | -17 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1429 | 1425 | -4 | 2093 | 2081 | -12 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64` | 168 | 166 | -2 | 283 | 265 | -18 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_page_math.zp64` | 400 | 392 | -8 | 542 | 516 | -26 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_types.zp64` | 2057 | 2057 | +0 | 27346 | 27318 | -28 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 226 | 223 | -3 | 277 | 268 | -9 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/compound_index_once.zp64` | 599 | 597 | -2 | 1432 | 1426 | -6 |

Common artifacts: 335; changed: 20; PRG delta: -80 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/abi/stack_absolute_alu.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 190 | +20 | 9,412 | 10,737 | +1,325 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 192 | +24 | 10,045 | 11,661 | +1,616 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 447 | +157 | 16,046 | 26,285 | +10,239 | 20 / 4 | 5 / 6 | 20 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 192 → 190 | 10914 → 10737 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 195 → 192 | 12237 → 11661 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 457 → 447 | 27725 → 26285 | 4 → 4 | 6 → 6 | 20 → 20 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
