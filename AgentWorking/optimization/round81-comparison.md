# round81-before-exact-accepted-round80 → round81-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/affine_reduction.zp64` | 383 | 382 | -1 | 25226 | 25220 | -6 |
| `tests/fixtures/emu/lang/pass/optimization_reference/dead_store_scratch.zp64` | 189 | 187 | -2 | 231 | 229 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/grouped_affine_reduction.zp64` | 684 | 680 | -4 | 15748 | 15742 | -6 |
| `tests/fixtures/emu/lang/pass/optimization_reference/masked_multiply_ranges.zp64` | 483 | 479 | -4 | 2106 | 2092 | -14 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 479 | 475 | -4 | 1505 | 1501 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/private_leaf_coalescing.zp64` | 253 | 251 | -2 | 4229 | 4227 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 468 | 464 | -4 | 1916 | 1912 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_store_streaming.zp64` | 438 | 432 | -6 | 613 | 607 | -6 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 534 | 530 | -4 | 1608 | 1604 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1093 | 1091 | -2 | 1810 | 1807 | -3 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1198 | 1196 | -2 | 1481 | 1479 | -2 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 657 | 655 | -2 | 889 | 887 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1418 | 1404 | -14 | 2692 | 2678 | -14 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 697 | 693 | -4 | 854 | 850 | -4 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 797 | 795 | -2 | 35410 | 35408 | -2 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1227 | 1225 | -2 | 1611 | 1609 | -2 |

Common artifacts: 302; changed: 16; PRG delta: -59 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
