# round88-before-exact-accepted-round87 → round88-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/affine_reduction.zp64` | 382 | 372 | -10 | 25220 | 21980 | -3240 |
| `tests/fixtures/emu/lang/pass/optimization_reference/grouped_affine_reduction.zp64` | 680 | 674 | -6 | 15742 | 14184 | -1558 |

Common artifacts: 302; changed: 2; PRG delta: -16 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
