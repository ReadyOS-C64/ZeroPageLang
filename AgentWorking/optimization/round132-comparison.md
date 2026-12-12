# round132-post-refactor-baseline → round132-nested-stack-return-spill

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/31_stack_calls_stack_helper.zp64` | 273 | 267 | -6 | 355 | 354 | -1 |
| `examples/small/32_stack_recursive_border.zp64` | 364 | 354 | -10 | 1134 | 1129 | -5 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 560 | 548 | -12 | 39055 | 38623 | -432 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 1275 | 1257 | -18 | 2809 | 2803 | -6 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 592 | 560 | -32 | 867 | 840 | -27 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_compact_exact_fit.zp64` | 374 | 352 | -22 | 513 | 495 | -18 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_exact_fit.zp64` | 374 | 352 | -22 | 515 | 497 | -18 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_recursion.zp64` | 1222 | 1176 | -46 | 4768 | 4706 | -62 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1631 | 1583 | -48 | 2530 | 2505 | -25 |

Common artifacts: 315; changed: 9; PRG delta: -216 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 280 | +110 | 9,412 | 16,793 | +7,381 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 261 | +93 | 10,045 | 18,895 | +8,850 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 548 | +258 | 16,046 | 38,623 | +22,577 | 20 / 4 | 5 / 6 | 21 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 280 → 280 | 16793 → 16793 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 261 → 261 | 18895 → 18895 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 560 → 548 | 39055 → 38623 | 4 → 4 | 6 → 6 | 21 → 21 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
