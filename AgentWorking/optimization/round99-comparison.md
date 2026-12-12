# round99-before-exact-accepted-round98 → round99-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 3603 | 3582 | -21 | 465590 | 449210 | -16380 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3326 | 3305 | -21 | 452021 | 436650 | -15371 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 3652 | 3631 | -21 | 464720 | 448298 | -16422 |

Common artifacts: 302; changed: 3; PRG delta: -63 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
