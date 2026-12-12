# Round195 register temporaries

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/apps/spreadsheet_numbers.zp64` | 744 | 742 | -2 | 16102 | 16078 | -24 |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 3547 | 3546 | -1 | 425589 | 425337 | -252 |
| `tests/fixtures/emu/lang/pass/optimization_reference/affine_reduction.zp64` | 359 | 357 | -2 | 21958 | 21952 | -6 |
| `tests/fixtures/emu/lang/pass/optimization_reference/counted_struct_byte_copy.zp64` | 407 | 404 | -3 | 3129 | 3121 | -8 |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 168 | 165 | -3 | 169 | 165 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3285 | 3284 | -1 | 413786 | 413518 | -268 |
| `tests/fixtures/emu/lang/pass/optimization_reference/stack_reverse_literal.zp64` | 1493 | 1491 | -2 | 3335 | 3333 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 3596 | 3595 | -1 | 424845 | 424600 | -245 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 797 | 794 | -3 | 1589 | 1585 | -4 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1486 | 1484 | -2 | 4820 | 4818 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1340 | 1336 | -4 | 2608 | 2604 | -4 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 666 | 664 | -2 | 813 | 811 | -2 |

Common artifacts: 345; changed: 12; PRG delta: -26 bytes.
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
