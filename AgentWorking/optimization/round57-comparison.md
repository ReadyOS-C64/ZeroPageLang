# round57-before-exact-accepted-round56-with-page-transform → round57-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/wide_index_transform.zp64` | 1003 | 1012 | +9 | 424409 | 315741 | -108668 |
| `tests/fixtures/emu/lang/pass/optimization_reference/wide_page_read_transform.zp64` | 517 | 516 | -1 | 149009 | 30124 | -118885 |

Common artifacts: 293; changed: 2; PRG delta: +8 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
