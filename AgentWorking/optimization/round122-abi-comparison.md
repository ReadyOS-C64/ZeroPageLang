# round122-saved-compiler-abi → round122-current-compiler-abi

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |

Common artifacts: 6; changed: 0; PRG delta: +0 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 392 | +222 | 9,412 | 25,159 | +15,747 | 7 / 4 | 5 / 5 | 5 / 256 |
| leaf | 168 | 329 | +161 | 10,045 | 26,383 | +16,338 | 10 / 4 | 3 / 5 | 8 / 256 |
| nested | 290 | 809 | +519 | 16,046 | 61,279 | +45,233 | 20 / 4 | 5 / 7 | 26 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 392 → 392 | 25159 → 25159 | 4 → 4 | 5 → 5 | 5 → 5 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 |
| leaf | stack | 329 → 329 | 26383 → 26383 | 4 → 4 | 5 → 5 | 8 → 8 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 |
| nested | stack | 809 → 809 | 61279 → 61279 | 4 → 4 | 7 → 7 | 26 → 26 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
