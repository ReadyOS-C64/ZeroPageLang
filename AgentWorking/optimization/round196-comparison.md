# Round195 register temporaries

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/apps/spreadsheet_numbers.zp64` | 745 | 744 | -1 | 16126 | 16102 | -24 |
| `tests/fixtures/emu/lang/pass/optimization_reference/stack_reverse_literal.zp64` | 1494 | 1493 | -1 | 3337 | 3335 | -2 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_expression_values.zp64` | 1433 | 1431 | -2 | 2032 | 2030 | -2 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64` | 778 | 776 | -2 | 977 | 975 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1346 | 1340 | -6 | 2628 | 2608 | -20 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 668 | 666 | -2 | 817 | 813 | -4 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1127 | 1124 | -3 | 1467 | 1463 | -4 |

Common artifacts: 345; changed: 7; PRG delta: -17 bytes.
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
