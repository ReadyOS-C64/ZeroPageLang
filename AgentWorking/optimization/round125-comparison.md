# round124-nested-stack-reservation → round125-nested-stack-return

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/31_stack_calls_stack_helper.zp64` | 297 | 289 | -8 | 388 | 376 | -12 |
| `examples/small/32_stack_recursive_border.zp64` | 396 | 380 | -16 | 1303 | 1243 | -60 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 700 | 692 | -8 | 53359 | 52783 | -576 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_exact_fit.zp64` | 407 | 391 | -16 | 571 | 547 | -24 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_recursion.zp64` | 1350 | 1286 | -64 | 5517 | 5248 | -269 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1729 | 1657 | -72 | 2703 | 2594 | -109 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pending_index_values.zp64` | 2059 | 2051 | -8 | 5367 | 5307 | -60 |

Common artifacts: 310; changed: 7; PRG delta: -192 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 371 | +201 | 9,412 | 24,439 | +15,027 | 7 / 4 | 5 / 4 | 5 / 256 |
| leaf | 168 | 309 | +141 | 10,045 | 24,655 | +14,610 | 10 / 4 | 3 / 4 | 8 / 256 |
| nested | 290 | 692 | +402 | 16,046 | 52,783 | +36,737 | 20 / 4 | 5 / 6 | 26 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 371 → 371 | 24439 → 24439 | 4 → 4 | 4 → 4 | 5 → 5 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 |
| leaf | stack | 309 → 309 | 24655 → 24655 | 4 → 4 | 4 → 4 | 8 → 8 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 |
| nested | stack | 700 → 692 | 53359 → 52783 | 4 → 4 | 6 → 6 | 26 → 26 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
