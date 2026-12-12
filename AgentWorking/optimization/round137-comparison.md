# Round 137: direct private stack main startup

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/27_stack_main_border.zp64` | 174 | 125 | -49 | 400 | 350 | -50 |
| `examples/small/30_stack_main_calls_static_helper.zp64` | 214 | 172 | -42 | 247 | 200 | -47 |
| `examples/small/31_stack_calls_stack_helper.zp64` | 260 | 218 | -42 | 349 | 302 | -47 |
| `examples/small/32_stack_recursive_border.zp64` | 345 | 303 | -42 | 1112 | 1061 | -51 |
| `tests/fixtures/emu/lang/pass/parity/abi/software_stack_main.zp64` | 503 | 457 | -46 | 1504 | 1462 | -42 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 552 | 510 | -42 | 832 | 779 | -53 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_compact_exact_fit.zp64` | 346 | 302 | -44 | 489 | 442 | -47 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_exact_fit.zp64` | 346 | 302 | -44 | 491 | 444 | -47 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_recursion.zp64` | 1146 | 1104 | -42 | 4624 | 4573 | -51 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1561 | 1519 | -42 | 2483 | 2436 | -47 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 1002 | 960 | -42 | 1369 | 1321 | -48 |

Common artifacts: 321; changed: 11; PRG delta: -477 bytes.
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
| branch | stack | 269 → 269 | 16325 → 16325 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 256 → 256 | 18701 → 18701 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 540 → 540 | 38190 → 38190 | 4 → 4 | 6 → 6 | 21 → 21 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
