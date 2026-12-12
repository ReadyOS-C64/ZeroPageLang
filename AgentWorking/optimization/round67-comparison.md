# round67-before-exact-accepted-round66-with-counted-copy → round67-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 4050 | 4045 | -5 | 533380 | 502005 | -31375 |
| `tests/fixtures/emu/lang/pass/optimization_reference/counted_struct_byte_copy.zp64` | 450 | 445 | -5 | 4437 | 3565 | -872 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3735 | 3730 | -5 | 519593 | 489100 | -30493 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 4061 | 4056 | -5 | 532203 | 499947 | -32256 |

Common artifacts: 301; changed: 4; PRG delta: -20 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
