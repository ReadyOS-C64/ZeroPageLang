# Round 157: binary word arithmetic with zero low literal

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_static.zp64` | 168 | 164 | -4 | 9412 | 9294 | -118 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_static.zp64` | 142 | 140 | -2 | 8117 | 7989 | -128 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_low_zero.zp64` | 1202 | 1190 | -12 | 3099 | 3051 | -48 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2342 | 2338 | -4 | 5241 | 5237 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 608 | 604 | -4 | 911 | 907 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 736 | 734 | -2 | 1046 | 1044 | -2 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1184 | 1182 | -2 | 1472 | 1470 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 575 | 573 | -2 | 657 | 655 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 947 | 945 | -2 | 1315 | 1313 | -2 |

Common artifacts: 340; changed: 9; PRG delta: -34 bytes.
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
| branch | static | 168 → 164 | 9412 → 9294 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 188 → 188 | 11405 → 11405 | 4 → 4 | 4 → 4 | 6 → 6 | 256 → 256 |
| leaf | static | 142 → 140 | 8117 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 423 → 423 | 25133 → 25133 | 4 → 4 | 6 → 6 | 19 → 19 | 256 → 256 |
| nested | static | 252 → 252 | 13829 → 13829 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
