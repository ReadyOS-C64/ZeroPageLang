# Round 142: fold fitting bridges with known SP/FP base state

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/28_static_calls_stack_helper.zp64` | 132 | 93 | -39 | 151 | 119 | -32 |
| `tests/fixtures/emu/lang/pass/abi/imported_callconv.zp64` | 103 | 67 | -36 | 106 | 74 | -32 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 245 | 202 | -43 | 15086 | 12526 | -2560 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 244 | 207 | -37 | 17357 | 15309 | -2048 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 540 | 509 | -31 | 38190 | 36653 | -1537 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_byte_direct_math.zp64` | 628 | 365 | -263 | 848 | 583 | -265 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_compact_word_exact_page_fit.zp64` | 135 | 103 | -32 | 178 | 145 | -33 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 1158 | 927 | -231 | 2491 | 2266 | -225 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 644 | 458 | -186 | 1073 | 866 | -207 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_bridges.zp64` | 850 | 688 | -162 | 6460 | 5736 | -724 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64` | 1143 | 795 | -348 | 1711 | 1291 | -420 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64` | 1351 | 958 | -393 | 1914 | 1471 | -443 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64` | 283 | 185 | -98 | 484 | 388 | -96 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_page_math.zp64` | 704 | 436 | -268 | 951 | 689 | -262 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 348 | 245 | -103 | 444 | 348 | -96 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/compound_index_once.zp64` | 643 | 608 | -35 | 1499 | 1467 | -32 |

Common artifacts: 327; changed: 16; PRG delta: -2305 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 202 | +32 | 9,412 | 12,526 | +3,114 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 207 | +39 | 10,045 | 15,309 | +5,264 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 509 | +219 | 16,046 | 36,653 | +20,607 | 20 / 4 | 5 / 6 | 20 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 245 → 202 | 15086 → 12526 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 244 → 207 | 17357 → 15309 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 540 → 509 | 38190 → 36653 | 4 → 4 | 6 → 6 | 20 → 20 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
