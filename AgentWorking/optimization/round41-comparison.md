# round41-before-exact-accepted-round40 → round41-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/23_as_casts.zp64` | 1141 | 1201 | +60 | 10571 | 10703 | 132 |
| `tests/fixtures/emu/lang/pass/parity/scalars/as_casts.zp64` | 637 | 657 | +20 | 683 | 727 | 44 |

Common artifacts: 289; changed: 2; PRG delta: +80 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/pointers/pending_index_values.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
