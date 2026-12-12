# round84-before-exact-accepted-round83 → round84-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/dead_store_scratch.zp64` | 179 | 163 | -16 | 207 | 187 | -20 |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 235 | 195 | -40 | 257 | 207 | -50 |
| `tests/fixtures/emu/lang/pass/optimization_reference/masked_multiply_ranges.zp64` | 479 | 464 | -15 | 2092 | 2024 | -68 |
| `tests/fixtures/emu/lang/pass/optimization_reference/private_leaf_coalescing.zp64` | 251 | 248 | -3 | 4227 | 4223 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_store_streaming.zp64` | 420 | 412 | -8 | 586 | 576 | -10 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 665 | 657 | -8 | 36663 | 36653 | -10 |

Common artifacts: 302; changed: 6; PRG delta: -90 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
