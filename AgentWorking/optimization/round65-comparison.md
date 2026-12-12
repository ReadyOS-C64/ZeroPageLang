# round65-before-exact-accepted-round64-with-masked-multiply → round65-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/masked_multiply_ranges.zp64` | 571 | 513 | -58 | 2840 | 2372 | -468 |
| `tests/fixtures/emu/lang/pass/optimization_reference/private_leaf_coalescing.zp64` | 298 | 272 | -26 | 5191 | 5132 | -59 |

Common artifacts: 299; changed: 2; PRG delta: -84 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
