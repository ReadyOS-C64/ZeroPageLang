# round9-before → round9-after

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/repeated_hello_buffered_balanced.zp64` | 1730 | 1725 | -5 | — | — | — |
| `examples/repeated_hello_buffered_highlevel.zp64` | 2055 | 2050 | -5 | — | — | — |
| `examples/small/15_array_lookup.zp64` | 1035 | 1030 | -5 | 11989 | 11893 | -96 |
| `examples/small/25_struct_array_table.zp64` | 1676 | 1671 | -5 | 32192 | 29600 | -2592 |
| `examples/small/37_far_reu_struct_view.zp64` | 1724 | 1719 | -5 | 10387 | 10290 | -97 |
| `examples/small/39_far_reu_materialize_range.zp64` | 2358 | 2353 | -5 | 12510 | 12222 | -288 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_flush.zp64` | 1985 | 1980 | -5 | 4636 | 4347 | -289 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_range.zp64` | 2493 | 2448 | -45 | 5580 | 5283 | -297 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_struct_view.zp64` | 1932 | 1927 | -5 | 4425 | 4137 | -288 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 1414 | 1409 | -5 | 3076 | 2884 | -192 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2845 | 2840 | -5 | 7614 | 7326 | -288 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_arrays.zp64` | 1192 | 1187 | -5 | 4225 | 3841 | -384 |
| `tests/fixtures/emu/lang/pass/parity/pointers/many_item_pointers.zp64` | 3064 | 3059 | -5 | 5191 | 5095 | -96 |
| `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` | 1732 | 1727 | -5 | 14635 | 12907 | -1728 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_byte.zp64` | 774 | 769 | -5 | 1720323 | 1523715 | -196608 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_word.zp64` | 1615 | 1610 | -5 | 81374 | 72158 | -9216 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_general_multiply.zp64` | 4567 | 4562 | -5 | 111398 | 102182 | -9216 |

Common artifacts: 246; changed: 17; PRG delta: -125 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
