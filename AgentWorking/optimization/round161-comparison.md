# Round 161: induction beside private stack calls

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 188 | 166 | -22 | 11405 | 9733 | -1672 |
| `tests/fixtures/emu/lang/pass/optimization_reference/mixed_induction.zp64` | 315 | 293 | -22 | 40938 | 34198 | -6740 |

Common artifacts: 344; changed: 2; PRG delta: -44 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 164 | 186 | +22 | 9,294 | 10,653 | +1,359 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 166 | +26 | 7,989 | 9,733 | +1,744 | 10 / 4 | 3 / 4 | 6 / 256 |
| nested | 252 | 423 | +171 | 13,829 | 25,133 | +11,304 | 20 / 4 | 5 / 6 | 19 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 186 → 186 | 10653 → 10653 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 164 → 164 | 9294 → 9294 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 188 → 166 | 11405 → 9733 | 4 → 4 | 4 → 4 | 6 → 6 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 423 → 423 | 25133 → 25133 | 4 → 4 | 6 → 6 | 19 → 19 | 256 → 256 |
| nested | static | 252 → 252 | 13829 → 13829 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
