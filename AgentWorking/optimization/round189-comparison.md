# Round189 balanced readonly parameter snapshots

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_static.zp64` | 140 | 132 | -8 | 7989 | 7477 | -512 |
| `tests/fixtures/emu/lang/pass/optimization_reference/readonly_inline_word_parameters.zp64` | 298 | 290 | -8 | 75756 | 70572 | -5184 |

Common artifacts: 345; changed: 2; PRG delta: -16 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 158 | 179 | +21 | 8,738 | 9,718 | +980 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 132 | 151 | +19 | 7,477 | 8,389 | +912 | 8 / 4 | 3 / 4 | 4 / 256 |
| nested | 231 | 271 | +40 | 12,677 | 14,085 | +1,408 | 16 / 4 | 5 / 6 | 17 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 179 → 179 | 9718 → 9718 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 158 → 158 | 8738 → 8738 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 151 → 151 | 8389 → 8389 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| leaf | static | 140 → 132 | 7989 → 7477 | 10 → 8 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 271 → 271 | 14085 → 14085 | 4 → 4 | 6 → 6 | 17 → 17 | 256 → 256 |
| nested | static | 231 → 231 | 12677 → 12677 | 16 → 16 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
