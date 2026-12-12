# round133-stack-word-forwarding → round134-stack-short-branches

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/27_stack_main_border.zp64` | 182 | 176 | -6 | 408 | 402 | -6 |
| `examples/small/28_static_calls_stack_helper.zp64` | 145 | 142 | -3 | 169 | 168 | -1 |
| `examples/small/30_stack_main_calls_static_helper.zp64` | 221 | 218 | -3 | 252 | 251 | -1 |
| `examples/small/31_stack_calls_stack_helper.zp64` | 267 | 264 | -3 | 354 | 353 | -1 |
| `examples/small/32_stack_recursive_border.zp64` | 354 | 351 | -3 | 1129 | 1124 | -5 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 280 | 271 | -9 | 16793 | 16485 | -308 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 547 | 544 | -3 | 38431 | 38382 | -49 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 1257 | 1236 | -21 | 2803 | 2775 | -28 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_recursion.zp64` | 1176 | 1164 | -12 | 4706 | 4672 | -34 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 382 | 379 | -3 | 500 | 499 | -1 |

Common artifacts: 315; changed: 10; PRG delta: -66 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 271 | +101 | 9,412 | 16,485 | +7,073 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 261 | +93 | 10,045 | 18,895 | +8,850 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 544 | +254 | 16,046 | 38,382 | +22,336 | 20 / 4 | 5 / 6 | 21 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 280 → 271 | 16793 → 16485 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 261 → 261 | 18895 → 18895 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 547 → 544 | 38431 → 38382 | 4 → 4 | 6 → 6 | 21 → 21 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
