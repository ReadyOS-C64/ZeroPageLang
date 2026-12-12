# Round 186: redundant register transfers

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/mixed_induction.zp64` | 273 | 270 | -3 | 32884 | 32878 | -6 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_low_zero.zp64` | 1089 | 1085 | -4 | 2646 | 2640 | -6 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_bridges.zp64` | 602 | 600 | -2 | 4296 | 4292 | -4 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_parameters.zp64` | 382 | 380 | -2 | 748 | 744 | -4 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_types.zp64` | 1911 | 1909 | -2 | 25005 | 25001 | -4 |

Common artifacts: 344; changed: 5; PRG delta: -13 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 158 | 179 | +21 | 8,738 | 9,718 | +980 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 151 | +11 | 7,989 | 8,389 | +400 | 10 / 4 | 3 / 4 | 4 / 256 |
| nested | 231 | 272 | +41 | 12,677 | 14,181 | +1,504 | 16 / 4 | 5 / 6 | 17 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 179 → 179 | 9718 → 9718 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 158 → 158 | 8738 → 8738 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 151 → 151 | 8389 → 8389 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 272 → 272 | 14181 → 14181 | 4 → 4 | 6 → 6 | 17 → 17 | 256 → 256 |
| nested | static | 231 → 231 | 12677 → 12677 | 16 → 16 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
