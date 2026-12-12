# round135-stack-pointer-branch-widths → round136-stack-guard-carry

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/27_stack_main_border.zp64` | 176 | 174 | -2 | 402 | 400 | -2 |
| `examples/small/28_static_calls_stack_helper.zp64` | 142 | 140 | -2 | 168 | 166 | -2 |
| `examples/small/30_stack_main_calls_static_helper.zp64` | 218 | 214 | -4 | 251 | 247 | -4 |
| `examples/small/31_stack_calls_stack_helper.zp64` | 264 | 260 | -4 | 353 | 349 | -4 |
| `examples/small/32_stack_recursive_border.zp64` | 351 | 345 | -6 | 1124 | 1112 | -12 |
| `tests/fixtures/emu/lang/pass/abi/imported_callconv.zp64` | 113 | 111 | -2 | 123 | 121 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 271 | 269 | -2 | 16485 | 16325 | -160 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 258 | 256 | -2 | 18829 | 18701 | -128 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 544 | 540 | -4 | 38382 | 38190 | -192 |
| `tests/fixtures/emu/lang/pass/parity/abi/software_stack_main.zp64` | 505 | 503 | -2 | 1506 | 1504 | -2 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 1236 | 1214 | -22 | 2775 | 2749 | -26 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 673 | 661 | -12 | 1129 | 1117 | -12 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 560 | 552 | -8 | 840 | 832 | -8 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_compact_exact_fit.zp64` | 352 | 346 | -6 | 495 | 489 | -6 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_exact_fit.zp64` | 352 | 346 | -6 | 497 | 491 | -6 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_recursion.zp64` | 1164 | 1146 | -18 | 4672 | 4624 | -48 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1583 | 1561 | -22 | 2505 | 2483 | -22 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 1020 | 1002 | -18 | 1386 | 1369 | -17 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64` | 289 | 283 | -6 | 508 | 502 | -6 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 379 | 373 | -6 | 499 | 493 | -6 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/compound_index_once.zp64` | 645 | 643 | -2 | 1501 | 1499 | -2 |

Common artifacts: 315; changed: 21; PRG delta: -156 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 269 | +99 | 9,412 | 16,325 | +6,913 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 256 | +88 | 10,045 | 18,701 | +8,656 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 540 | +250 | 16,046 | 38,190 | +22,144 | 20 / 4 | 5 / 6 | 21 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 271 → 269 | 16485 → 16325 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 258 → 256 | 18829 → 18701 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 544 → 540 | 38382 → 38190 | 4 → 4 | 6 → 6 | 21 → 21 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
