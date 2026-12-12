# round80-before-exact-accepted-round79 → round80-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 3972 | 3970 | -2 | 470773 | 470566 | -207 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 483 | 479 | -4 | 1568 | 1505 | -63 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 472 | 468 | -4 | 1979 | 1916 | -63 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3657 | 3655 | -2 | 457086 | 456879 | -207 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_typed_calls.zp64` | 816 | 816 | +0 | 18412 | 18241 | -171 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 538 | 534 | -4 | 1671 | 1608 | -63 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 3983 | 3981 | -2 | 469478 | 469271 | -207 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2316 | 2316 | +0 | 6002 | 5993 | -9 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1246 | 1245 | -1 | 2220 | 2193 | -27 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1094 | 1093 | -1 | 1818 | 1810 | -8 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1199 | 1198 | -1 | 1499 | 1481 | -18 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1422 | 1418 | -4 | 2737 | 2692 | -45 |
| `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` | 1447 | 1447 | +0 | 11987 | 11897 | -90 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 792 | 791 | -1 | 1480 | 1471 | -9 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_byte.zp64` | 624 | 624 | +0 | 1487576 | 1471448 | -16128 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_word.zp64` | 1299 | 1299 | +0 | 69182 | 68390 | -792 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_general_multiply.zp64` | 3664 | 3664 | +0 | 97452 | 96588 | -864 |

Common artifacts: 302; changed: 17; PRG delta: -26 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
