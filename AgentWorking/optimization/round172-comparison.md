# Round 172: unread private arena stores

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 159 | 153 | -6 | 9093 | 8581 | -512 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 315 | 285 | -30 | 17206 | 15286 | -1920 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 353 | 341 | -12 | 503 | 487 | -16 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_page_math.zp64` | 361 | 349 | -12 | 451 | 435 | -16 |

Common artifacts: 344; changed: 4; PRG delta: -60 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 164 | 183 | +19 | 9,294 | 10,253 | +959 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 153 | +13 | 7,989 | 8,581 | +592 | 10 / 4 | 3 / 4 | 4 / 256 |
| nested | 243 | 285 | +42 | 13,157 | 15,286 | +2,129 | 20 / 4 | 5 / 6 | 17 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 183 → 183 | 10253 → 10253 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 164 → 164 | 9294 → 9294 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 159 → 153 | 9093 → 8581 | 4 → 4 | 4 → 4 | 6 → 4 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 315 → 285 | 17206 → 15286 | 4 → 4 | 6 → 6 | 19 → 17 | 256 → 256 |
| nested | static | 243 → 243 | 13157 → 13157 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
