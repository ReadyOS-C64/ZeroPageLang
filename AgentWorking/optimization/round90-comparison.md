# round90-before-exact-accepted-round89 → round90-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/dead_store_scratch.zp64` | 163 | 161 | -2 | 187 | 183 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 195 | 193 | -2 | 207 | 203 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_store_streaming.zp64` | 409 | 406 | -3 | 570 | 564 | -6 |

Common artifacts: 302; changed: 3; PRG delta: -7 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
