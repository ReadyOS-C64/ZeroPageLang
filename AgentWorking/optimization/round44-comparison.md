# round44-before-exact-accepted-round43 → round44-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/15_array_lookup.zp64` | 991 | 990 | -1 | 11811 | 11807 | -4 |
| `examples/small/22_pointer_indexing.zp64` | 1343 | 1314 | -29 | 11800 | 11755 | -45 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_soa.zp64` | 1475 | 1451 | -24 | 11627 | 11178 | -449 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_soa.zp64` | 1410 | 1394 | -16 | 11086 | 10825 | -261 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_soa.zp64` | 1410 | 1394 | -16 | 11086 | 10825 | -261 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 1167 | 1096 | -71 | 2343 | 2281 | -62 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1669 | 1667 | -2 | 5416 | 5388 | -28 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2329 | 2316 | -13 | 6021 | 6002 | -19 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optional_pointers.zp64` | 827 | 806 | -21 | 1110 | 1078 | -32 |
| `tests/fixtures/emu/lang/pass/parity/pointers/many_item_pointers.zp64` | 2563 | 2235 | -328 | 4301 | 3806 | -495 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_pointer_indexing.zp64` | 598 | 569 | -29 | 820 | 775 | -45 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_shifts.zp64` | 3230 | 3147 | -83 | 11930 | 11814 | -116 |

Common artifacts: 290; changed: 12; PRG delta: -633 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/arrays_for_switch/compound_index_once.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
