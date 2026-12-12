# Round 143: direct stores to proven parameter addresses

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/28_static_calls_stack_helper.zp64` | 93 | 91 | -2 | 119 | 111 | -8 |
| `tests/fixtures/emu/lang/pass/abi/imported_callconv.zp64` | 67 | 66 | -1 | 74 | 70 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 202 | 199 | -3 | 12526 | 11406 | -1120 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 207 | 203 | -4 | 15309 | 14029 | -1280 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 509 | 505 | -4 | 36653 | 35693 | -960 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_byte_direct_math.zp64` | 365 | 352 | -13 | 583 | 531 | -52 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_compact_word_exact_page_fit.zp64` | 103 | 99 | -4 | 145 | 125 | -20 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 927 | 917 | -10 | 2266 | 2226 | -40 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 458 | 436 | -22 | 866 | 756 | -110 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_bridges.zp64` | 688 | 678 | -10 | 5736 | 5536 | -200 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_parameters.zp64` | 466 | 454 | -12 | 1063 | 951 | -112 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64` | 795 | 783 | -12 | 1291 | 1237 | -54 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64` | 958 | 935 | -23 | 1471 | 1365 | -106 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64` | 185 | 173 | -12 | 388 | 328 | -60 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_page_math.zp64` | 436 | 420 | -16 | 689 | 609 | -80 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 245 | 237 | -8 | 348 | 312 | -36 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/compound_index_once.zp64` | 608 | 604 | -4 | 1467 | 1447 | -20 |

Common artifacts: 328; changed: 17; PRG delta: -160 bytes.
New artifacts (excluded from delta): none.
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
| branch | stack | 202 → 199 | 12526 → 11406 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 207 → 203 | 15309 → 14029 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 509 → 505 | 36653 → 35693 | 4 → 4 | 6 → 6 | 20 → 20 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
