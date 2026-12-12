# round129-stack-direct-conditions → round130-checked-stack-reservation

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/28_static_calls_stack_helper.zp64` | 159 | 150 | -9 | 185 | 173 | -12 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 303 | 294 | -9 | 19033 | 18073 | -960 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 284 | 275 | -9 | 20687 | 19919 | -768 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 581 | 572 | -9 | 40399 | 39823 | -576 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 1380 | 1317 | -63 | 2949 | 2865 | -84 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 801 | 747 | -54 | 1298 | 1225 | -73 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 1035 | 1026 | -9 | 1406 | 1394 | -12 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64` | 354 | 327 | -27 | 592 | 556 | -36 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 435 | 408 | -27 | 568 | 532 | -36 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/compound_index_once.zp64` | 668 | 659 | -9 | 1529 | 1517 | -12 |

Common artifacts: 314; changed: 10; PRG delta: -225 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 294 | +124 | 9,412 | 18,073 | +8,661 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 275 | +107 | 10,045 | 19,919 | +9,874 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 572 | +282 | 16,046 | 39,823 | +23,777 | 20 / 4 | 5 / 6 | 21 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 303 → 294 | 19033 → 18073 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 284 → 275 | 20687 → 19919 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 581 → 572 | 40399 → 39823 | 4 → 4 | 6 → 6 | 21 → 21 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
