# round48-before-exact-accepted-round47 → round48-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/22_pointer_indexing.zp64` | 1314 | 1298 | -16 | 11755 | 11611 | -144 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_page_cross_copy.zp64` | 818 | 770 | -48 | 663528 | 579261 | -84267 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64` | 1196 | 1113 | -83 | 667702 | 587574 | -80128 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_page_cross_copy.zp64` | 857 | 809 | -48 | 649693 | 565432 | -84261 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_wide_index_rebase.zp64` | 1237 | 1157 | -80 | 656000 | 576640 | -79360 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_page_cross_copy.zp64` | 857 | 809 | -48 | 649693 | 565432 | -84261 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_wide_index_rebase.zp64` | 1237 | 1157 | -80 | 656000 | 576640 | -79360 |

Common artifacts: 291; changed: 7; PRG delta: -403 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
