# Round 164: eliminate proved-safe stack capacity guards

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 382 | 359 | -23 | 22725 | 21813 | -912 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare.zp64` | 889 | 864 | -25 | 24434 | 24379 | -55 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_expression_values.zp64` | 1666 | 1616 | -50 | 2513 | 2459 | -54 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_bridges.zp64` | 670 | 645 | -25 | 5383 | 4951 | -432 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64` | 683 | 658 | -25 | 959 | 932 | -27 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 469 | 394 | -75 | 668 | 587 | -81 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_compact_exact_fit.zp64` | 291 | 241 | -50 | 408 | 356 | -52 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_exact_fit.zp64` | 291 | 241 | -50 | 410 | 356 | -54 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1409 | 1363 | -46 | 2065 | 2027 | -38 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_y_result.zp64` | 1106 | 1031 | -75 | 1859 | 1777 | -82 |

Common artifacts: 344; changed: 10; PRG delta: -444 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 164 | 184 | +20 | 9,294 | 10,653 | +1,359 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 165 | +25 | 7,989 | 9,733 | +1,744 | 10 / 4 | 3 / 4 | 6 / 256 |
| nested | 252 | 359 | +107 | 13,829 | 21,813 | +7,984 | 20 / 4 | 5 / 6 | 19 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 184 → 184 | 10653 → 10653 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 164 → 164 | 9294 → 9294 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 165 → 165 | 9733 → 9733 | 4 → 4 | 4 → 4 | 6 → 6 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 382 → 359 | 22725 → 21813 | 4 → 4 | 6 → 6 | 19 → 19 | 256 → 256 |
| nested | static | 252 → 252 | 13829 → 13829 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
