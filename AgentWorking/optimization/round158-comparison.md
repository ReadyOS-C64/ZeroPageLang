# Round 158: immediate literal arithmetic after stack expressions

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/stack_literal_expressions.zp64` | 1557 | 1437 | -120 | 3124 | 2728 | -396 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_low_zero.zp64` | 1190 | 1102 | -88 | 3051 | 2643 | -408 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64` | 720 | 684 | -36 | 1007 | 959 | -48 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_types.zp64` | 2033 | 2021 | -12 | 25246 | 25230 | -16 |

Common artifacts: 341; changed: 4; PRG delta: -256 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 164 | 186 | +22 | 9,294 | 10,653 | +1,359 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 188 | +48 | 7,989 | 11,405 | +3,416 | 10 / 4 | 3 / 4 | 6 / 256 |
| nested | 252 | 423 | +171 | 13,829 | 25,133 | +11,304 | 20 / 4 | 5 / 6 | 19 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 186 → 186 | 10653 → 10653 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 164 → 164 | 9294 → 9294 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 188 → 188 | 11405 → 11405 | 4 → 4 | 4 → 4 | 6 → 6 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 423 → 423 | 25133 → 25133 | 4 → 4 | 6 → 6 | 19 → 19 | 256 → 256 |
| nested | static | 252 → 252 | 13829 → 13829 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
