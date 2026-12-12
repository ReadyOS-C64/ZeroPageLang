# round105-before-exact-accepted-round104 → round105-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/dead_store_scratch.zp64` | 159 | 155 | -4 | 177 | 173 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 190 | 188 | -2 | 195 | 193 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_store_streaming.zp64` | 402 | 400 | -2 | 552 | 550 | -2 |

Common artifacts: 302; changed: 3; PRG delta: -8 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
