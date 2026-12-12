# round127-stack-argument-scratch → round128-stack-direct-word

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 371 | 335 | -36 | 24439 | 22039 | -2400 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 309 | 284 | -25 | 24655 | 20687 | -3968 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 658 | 581 | -77 | 49567 | 40399 | -9168 |
| `tests/fixtures/emu/lang/pass/parity/abi/software_stack_main.zp64` | 552 | 540 | -12 | 1643 | 1613 | -30 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 620 | 608 | -12 | 919 | 889 | -30 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1657 | 1631 | -26 | 2594 | 2530 | -64 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64` | 367 | 354 | -13 | 688 | 592 | -96 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 464 | 451 | -13 | 621 | 589 | -32 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/compound_index_once.zp64` | 681 | 668 | -13 | 1561 | 1529 | -32 |

Common artifacts: 312; changed: 9; PRG delta: -227 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 335 | +165 | 9,412 | 22,039 | +12,627 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 284 | +116 | 10,045 | 20,687 | +10,642 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 581 | +291 | 16,046 | 40,399 | +24,353 | 20 / 4 | 5 / 6 | 21 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 371 → 335 | 24439 → 22039 | 4 → 4 | 4 → 4 | 5 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 309 → 284 | 24655 → 20687 | 4 → 4 | 4 → 4 | 8 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 658 → 581 | 49567 → 40399 | 4 → 4 | 6 → 6 | 22 → 21 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
