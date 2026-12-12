# round75-before-exact-accepted-round74 → round75-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64` | 1577 | 1577 | +0 | 7676 | 7494 | -182 |
| `tests/fixtures/emu/lang/pass/optimization_reference/private_leaf_coalescing.zp64` | 265 | 265 | +0 | 5060 | 4644 | -416 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64` | 1482 | 1468 | -14 | 7685 | 7293 | -392 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64` | 1518 | 1504 | -14 | 7537 | 7145 | -392 |

Common artifacts: 301; changed: 4; PRG delta: -28 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
