# Round 155: byte-bound word induction

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_static.zp64` | 168 | 146 | -22 | 10045 | 8373 | -1672 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_static.zp64` | 290 | 268 | -22 | 16046 | 14789 | -1257 |
| `tests/fixtures/emu/lang/pass/parity/control/byte_bound_induction.zp64` | 426 | 366 | -60 | 48837 | 30119 | -18718 |

Common artifacts: 339; changed: 3; PRG delta: -104 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 186 | +16 | 9,412 | 10,653 | +1,241 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 146 | 188 | +42 | 8,373 | 11,405 | +3,032 | 10 / 4 | 3 / 4 | 6 / 256 |
| nested | 268 | 423 | +155 | 14,789 | 25,133 | +10,344 | 20 / 4 | 5 / 6 | 19 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 186 → 186 | 10653 → 10653 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 188 → 188 | 11405 → 11405 | 4 → 4 | 4 → 4 | 6 → 6 | 256 → 256 |
| leaf | static | 168 → 146 | 10045 → 8373 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 423 → 423 | 25133 → 25133 | 4 → 4 | 6 → 6 | 19 → 19 | 256 → 256 |
| nested | static | 290 → 268 | 16046 → 14789 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
