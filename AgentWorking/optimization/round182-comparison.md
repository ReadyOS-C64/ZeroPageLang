# Round 180: caller-proved private register transfers

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 935 | 931 | -4 | 1031 | 1027 | -4 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 397 | 395 | -2 | 975 | 971 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/switch_payload_captures.zp64` | 377 | 372 | -5 | 655 | 655 | 0 |

Common artifacts: 344; changed: 3; PRG delta: -11 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 158 | 183 | +25 | 8,738 | 10,253 | +1,515 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 153 | +13 | 7,989 | 8,581 | +592 | 10 / 4 | 3 / 4 | 4 / 256 |
| nested | 231 | 284 | +53 | 12,677 | 15,046 | +2,369 | 16 / 4 | 5 / 6 | 17 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 183 → 183 | 10253 → 10253 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 158 → 158 | 8738 → 8738 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 153 → 153 | 8581 → 8581 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 284 → 284 | 15046 → 15046 | 4 → 4 | 6 → 6 | 17 → 17 | 256 → 256 |
| nested | static | 231 → 231 | 12677 → 12677 | 16 → 16 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
