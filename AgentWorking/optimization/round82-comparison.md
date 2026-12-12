# round82-before-exact-accepted-round81 → round82-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/dead_store_scratch.zp64` | 187 | 179 | -8 | 229 | 207 | -22 |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 243 | 235 | -8 | 286 | 257 | -29 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_store_streaming.zp64` | 432 | 426 | -6 | 607 | 594 | -13 |

Common artifacts: 302; changed: 3; PRG delta: -22 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
