# round19-after → round20-after

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/25_struct_array_table.zp64` | 1648 | 1495 | -153 | 29531 | 15950 | -13581 |
| `examples/small/37_far_reu_struct_view.zp64` | 1703 | 1681 | -22 | 10284 | 9784 | -500 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_aos.zp64` | 1978 | 1802 | -176 | 168542 | 51922 | -116620 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_aos.zp64` | 1860 | 1726 | -134 | 147318 | 45880 | -101438 |

Common artifacts: 276; changed: 4; PRG delta: -485 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
