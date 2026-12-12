# Round 149: hold private word low results in Y

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 190 | 186 | -4 | 10737 | 10653 | -84 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 192 | 188 | -4 | 11661 | 11405 | -256 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 447 | 423 | -24 | 26285 | 25133 | -1152 |
| `tests/fixtures/emu/lang/pass/parity/abi/software_stack_main.zp64` | 352 | 348 | -4 | 808 | 800 | -8 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_absolute_alu.zp64` | 939 | 899 | -40 | 1349 | 1297 | -52 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_compact_word_exact_page_fit.zp64` | 92 | 88 | -4 | 104 | 100 | -4 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 396 | 376 | -20 | 577 | 549 | -28 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare.zp64` | 900 | 892 | -8 | 26490 | 24434 | -2056 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_expression_values.zp64` | 1724 | 1688 | -36 | 2571 | 2535 | -36 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_parameters.zp64` | 425 | 409 | -16 | 834 | 818 | -16 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_frame_bodies.zp64` | 1356 | 1342 | -14 | 9737 | 9635 | -102 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64` | 744 | 720 | -24 | 1031 | 1007 | -24 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64` | 880 | 864 | -16 | 1180 | 1164 | -16 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1425 | 1417 | -8 | 2081 | 2073 | -8 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64` | 166 | 162 | -4 | 265 | 253 | -12 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_page_math.zp64` | 392 | 388 | -4 | 516 | 512 | -4 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_types.zp64` | 2057 | 2033 | -24 | 27318 | 25246 | -2072 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 223 | 219 | -4 | 268 | 264 | -4 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/compound_index_once.zp64` | 597 | 593 | -4 | 1426 | 1422 | -4 |

Common artifacts: 336; changed: 19; PRG delta: -262 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/abi/stack_word_y_result.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 186 | +16 | 9,412 | 10,653 | +1,241 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 168 | 188 | +20 | 10,045 | 11,405 | +1,360 | 10 / 4 | 3 / 4 | 6 / 256 |
| nested | 290 | 423 | +133 | 16,046 | 25,133 | +9,087 | 20 / 4 | 5 / 6 | 19 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 190 → 186 | 10737 → 10653 | 4 → 4 | 4 → 4 | 4 → 3 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 192 → 188 | 11661 → 11405 | 4 → 4 | 4 → 4 | 7 → 6 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 447 → 423 | 26285 → 25133 | 4 → 4 | 6 → 6 | 20 → 19 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
