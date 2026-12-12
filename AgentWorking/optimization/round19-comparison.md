# round19-before-policy-checkpoint → round19-after

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_active_index_chain.zp64` | 1062 | 1035 | -27 | 12482 | 12435 | -47 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64` | 1295 | 1274 | -21 | 146643 | 130382 | -16261 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64` | 2050 | 1994 | -56 | 25827 | 25758 | -69 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64` | 1777 | 1647 | -130 | 31918 | 28463 | -3455 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_page_cross_copy.zp64` | 910 | 920 | +10 | 707136 | 680281 | -26855 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_aos.zp64` | 1978 | 1860 | -118 | 168542 | 147318 | -21224 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_soa.zp64` | 1580 | 1467 | -113 | 11885 | 11248 | -637 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 715 | 698 | -17 | 2043 | 2222 | 179 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_wide_index_rebase.zp64` | 1414 | 1405 | -9 | 760492 | 733539 | -26953 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 5623 | 5219 | -404 | 621545 | 613485 | -8060 |

Common artifacts: 276; changed: 10; PRG delta: -885 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
