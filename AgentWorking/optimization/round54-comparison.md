# round54-before-exact-accepted-round53 → round54-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64` | 1018 | 945 | -73 | 516154 | 345860 | -170294 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_wide_index_rebase.zp64` | 1068 | 966 | -102 | 508549 | 338727 | -169822 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_wide_index_rebase.zp64` | 1068 | 966 | -102 | 508549 | 338727 | -169822 |

Common artifacts: 291; changed: 3; PRG delta: -277 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
