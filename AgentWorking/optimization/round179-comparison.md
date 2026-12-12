# Round 179: unread private inlined parameters

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_static.zp64` | 241 | 233 | -8 | 13157 | 12773 | -384 |
| `tests/fixtures/emu/lang/pass/optimization_reference/local_register_boolean_folds.zp64` | 193 | 177 | -16 | 266 | 250 | -16 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_initializers.zp64` | 239 | 235 | -4 | 163 | 159 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 585 | 581 | -4 | 873 | 869 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 653 | 649 | -4 | 906 | 902 | -4 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 248 | 240 | -8 | 323 | 315 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 537 | 529 | -8 | 583 | 575 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 865 | 849 | -16 | 1185 | 1169 | -16 |

Common artifacts: 344; changed: 8; PRG delta: -68 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 164 | 183 | +19 | 9,294 | 10,253 | +959 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 153 | +13 | 7,989 | 8,581 | +592 | 10 / 4 | 3 / 4 | 4 / 256 |
| nested | 233 | 284 | +51 | 12,773 | 15,046 | +2,273 | 16 / 4 | 5 / 6 | 17 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 183 → 183 | 10253 → 10253 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 164 → 164 | 9294 → 9294 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 153 → 153 | 8581 → 8581 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 284 → 284 | 15046 → 15046 | 4 → 4 | 6 → 6 | 17 → 17 | 256 → 256 |
| nested | static | 241 → 233 | 13157 → 12773 | 18 → 16 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
