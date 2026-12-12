# Round 164: specialize fixed stack accesses and dead Y setup

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 184 | 183 | -1 | 10653 | 10413 | -240 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 359 | 355 | -4 | 21813 | 20277 | -1536 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 886 | 878 | -8 | 2041 | 1847 | -194 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare.zp64` | 864 | 841 | -23 | 24379 | 24508 | 129 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_expression_values.zp64` | 1616 | 1614 | -2 | 2459 | 2391 | -68 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_parameters.zp64` | 392 | 390 | -2 | 792 | 776 | -16 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 394 | 393 | -1 | 587 | 549 | -38 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64` | 843 | 843 | +0 | 1140 | 1130 | -10 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1363 | 1356 | -7 | 2027 | 1886 | -141 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 930 | 930 | +0 | 1235 | 1229 | -6 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_types.zp64` | 1984 | 1984 | +0 | 25202 | 25192 | -10 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_y_result.zp64` | 1031 | 1029 | -2 | 1777 | 1765 | -12 |

Common artifacts: 344; changed: 12; PRG delta: -50 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 164 | 183 | +19 | 9,294 | 10,413 | +1,119 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 165 | +25 | 7,989 | 9,733 | +1,744 | 10 / 4 | 3 / 4 | 6 / 256 |
| nested | 252 | 355 | +103 | 13,829 | 20,277 | +6,448 | 20 / 4 | 5 / 6 | 19 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 184 → 183 | 10653 → 10413 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 164 → 164 | 9294 → 9294 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 165 → 165 | 9733 → 9733 | 4 → 4 | 4 → 4 | 6 → 6 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 359 → 355 | 21813 → 20277 | 4 → 4 | 6 → 6 | 19 → 19 | 256 → 256 |
| nested | static | 252 → 252 | 13829 → 13829 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
