# round112-before-exact-accepted-round111 → round112-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_page_cross_copy.zp64` | 766 | 765 | -1 | 486639 | 486631 | -8 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_page_cross_copy.zp64` | 807 | 806 | -1 | 475884 | 475876 | -8 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_page_cross_copy.zp64` | 807 | 806 | -1 | 475884 | 475876 | -8 |

Common artifacts: 302; changed: 3; PRG delta: -3 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
