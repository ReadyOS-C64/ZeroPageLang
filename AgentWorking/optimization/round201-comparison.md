# Round201 bounded cleanup after late inlining

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_reduction.zp64` | 1069 | 1066 | -3 | 28008 | 27968 | -40 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64` | 1102 | 1099 | -3 | 27723 | 27691 | -32 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 552 | 551 | -1 | 803 | 801 | -2 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 306 | 305 | -1 | 378 | 376 | -2 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1158 | 1155 | -3 | 1417 | 1411 | -6 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1328 | 1327 | -1 | 2580 | 2578 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1099 | 1095 | -4 | 1122 | 1116 | -6 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 760 | 758 | -2 | 33194 | 32910 | -284 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1463 | 1462 | -1 | 1791 | 1791 | 0 |

Common artifacts: 345; changed: 9; PRG delta: -19 bytes.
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
