# round122-current-compiler-abi → round126-rerun

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 392 | 371 | -21 | 25159 | 24439 | -720 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 329 | 309 | -20 | 26383 | 24655 | -1728 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 809 | 658 | -151 | 61279 | 49567 | -11712 |

Common artifacts: 6; changed: 3; PRG delta: -192 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 371 | +201 | 9,412 | 24,439 | +15,027 | 7 / 4 | 5 / 4 | 5 / 256 |
| leaf | 168 | 309 | +141 | 10,045 | 24,655 | +14,610 | 10 / 4 | 3 / 4 | 8 / 256 |
| nested | 290 | 658 | +368 | 16,046 | 49,567 | +33,521 | 20 / 4 | 5 / 6 | 26 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 392 → 371 | 25159 → 24439 | 4 → 4 | 5 → 4 | 5 → 5 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 329 → 309 | 26383 → 24655 | 4 → 4 | 5 → 4 | 8 → 8 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 809 → 658 | 61279 → 49567 | 4 → 4 | 7 → 6 | 26 → 26 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
