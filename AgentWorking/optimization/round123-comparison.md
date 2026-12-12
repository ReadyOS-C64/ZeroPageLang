# round122-after-with-abi → round123

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/27_stack_main_border.zp64` | 216 | 214 | -2 | 514 | 514 | 0 |
| `examples/small/28_static_calls_stack_helper.zp64` | 177 | 175 | -2 | 206 | 206 | 0 |
| `examples/small/30_stack_main_calls_static_helper.zp64` | 225 | 221 | -4 | 252 | 252 | 0 |
| `examples/small/31_stack_calls_stack_helper.zp64` | 328 | 322 | -6 | 409 | 409 | 0 |
| `examples/small/32_stack_recursive_border.zp64` | 456 | 446 | -10 | 1408 | 1408 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 392 | 371 | -21 | 25159 | 24439 | -720 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 329 | 309 | -20 | 26383 | 24655 | -1728 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 809 | 725 | -84 | 61279 | 54367 | -6912 |
| `tests/fixtures/emu/lang/pass/parity/abi/software_stack_main.zp64` | 587 | 552 | -35 | 1814 | 1643 | -171 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_recursion.zp64` | 1588 | 1550 | -38 | 5984 | 5978 | -6 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 2040 | 1954 | -86 | 2982 | 2891 | -91 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 1061 | 1035 | -26 | 1424 | 1406 | -18 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 485 | 464 | -21 | 648 | 621 | -27 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/compound_index_once.zp64` | 694 | 681 | -13 | 1579 | 1561 | -18 |

Common artifacts: 308; changed: 14; PRG delta: -368 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 371 | +201 | 9,412 | 24,439 | +15,027 | 7 / 4 | 5 / 4 | 5 / 256 |
| leaf | 168 | 309 | +141 | 10,045 | 24,655 | +14,610 | 10 / 4 | 3 / 4 | 8 / 256 |
| nested | 290 | 725 | +435 | 16,046 | 54,367 | +38,321 | 20 / 4 | 5 / 6 | 26 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 392 → 371 | 25159 → 24439 | 4 → 4 | 5 → 4 | 5 → 5 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 |
| leaf | stack | 329 → 309 | 26383 → 24655 | 4 → 4 | 5 → 4 | 8 → 8 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 |
| nested | stack | 809 → 725 | 61279 → 54367 | 4 → 4 | 7 → 6 | 26 → 26 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
