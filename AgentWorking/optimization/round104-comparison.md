# round104-before-exact-accepted-round103 → round104-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/dead_store_scratch.zp64` | 159 | 159 | +0 | 181 | 177 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 190 | 190 | +0 | 201 | 195 | -6 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_store_streaming.zp64` | 402 | 402 | +0 | 558 | 552 | -6 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 646 | 646 | +0 | 36639 | 36638 | -1 |

Common artifacts: 302; changed: 4; PRG delta: +0 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
