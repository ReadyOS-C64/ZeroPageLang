# Round194 dead hardware temporaries

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64` | 1476 | 1470 | -6 | 6428 | 6386 | -42 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64` | 1393 | 1387 | -6 | 6533 | 6491 | -42 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64` | 1401 | 1395 | -6 | 6130 | 6088 | -42 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_flush.zp64` | 1922 | 1920 | -2 | 2745 | 2738 | -7 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_range.zp64` | 2376 | 2374 | -2 | 3681 | 3674 | -7 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 670 | 668 | -2 | 824 | 817 | -7 |

Common artifacts: 345; changed: 6; PRG delta: -24 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 154 | 179 | +25 | 8,418 | 9,718 | +1,300 | 6 / 4 | 5 / 4 | 3 / 256 |
| leaf | 132 | 151 | +19 | 7,477 | 8,389 | +912 | 8 / 4 | 3 / 4 | 4 / 256 |
| nested | 223 | 263 | +40 | 12,293 | 13,701 | +1,408 | 14 / 4 | 5 / 6 | 17 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 179 → 179 | 9718 → 9718 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 154 → 154 | 8418 → 8418 | 6 → 6 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 151 → 151 | 8389 → 8389 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| leaf | static | 132 → 132 | 7477 → 7477 | 8 → 8 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 263 → 263 | 13701 → 13701 | 4 → 4 | 6 → 6 | 17 → 17 | 256 → 256 |
| nested | static | 223 → 223 | 12293 → 12293 | 14 → 14 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
