# round45-before-exact-accepted-round44 → round45-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/15_array_lookup.zp64` | 990 | 909 | -81 | 11807 | 11194 | -613 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 1096 | 974 | -122 | 2281 | 1091 | -1190 |
| `tests/fixtures/emu/lang/pass/parity/pointers/many_item_pointers.zp64` | 2235 | 2133 | -102 | 3806 | 3140 | -666 |

Common artifacts: 291; changed: 3; PRG delta: -305 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
