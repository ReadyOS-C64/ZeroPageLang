# Round 177: bounded low-byte shifts

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64` | 1485 | 1476 | -9 | 6446 | 6428 | -18 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64` | 1402 | 1393 | -9 | 6551 | 6533 | -18 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_store_streaming.zp64` | 373 | 364 | -9 | 503 | 494 | -9 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64` | 1410 | 1401 | -9 | 6148 | 6130 | -18 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_flush.zp64` | 1925 | 1922 | -3 | 2748 | 2745 | -3 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_range.zp64` | 2379 | 2376 | -3 | 3685 | 3681 | -4 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 673 | 670 | -3 | 830 | 824 | -6 |

Common artifacts: 344; changed: 7; PRG delta: -45 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 164 | 183 | +19 | 9,294 | 10,253 | +959 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 153 | +13 | 7,989 | 8,581 | +592 | 10 / 4 | 3 / 4 | 4 / 256 |
| nested | 241 | 284 | +43 | 13,157 | 15,046 | +1,889 | 18 / 4 | 5 / 6 | 17 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 183 → 183 | 10253 → 10253 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 164 → 164 | 9294 → 9294 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 153 → 153 | 8581 → 8581 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 284 → 284 | 15046 → 15046 | 4 → 4 | 6 → 6 | 17 → 17 | 256 → 256 |
| nested | static | 241 → 241 | 13157 → 13157 | 18 → 18 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
