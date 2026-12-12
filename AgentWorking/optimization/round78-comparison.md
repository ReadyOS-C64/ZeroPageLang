# round78-before-exact-accepted-round77 → round78-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 3974 | 3972 | -2 | 478592 | 470773 | -7819 |
| `tests/fixtures/emu/lang/pass/optimization_reference/affine_reduction.zp64` | 387 | 383 | -4 | 25261 | 25226 | -35 |
| `tests/fixtures/emu/lang/pass/optimization_reference/counted_struct_byte_copy.zp64` | 444 | 442 | -2 | 3485 | 3261 | -224 |
| `tests/fixtures/emu/lang/pass/optimization_reference/grouped_affine_reduction.zp64` | 688 | 684 | -4 | 15841 | 15748 | -93 |
| `tests/fixtures/emu/lang/pass/optimization_reference/local_register_boolean_folds.zp64` | 213 | 207 | -6 | 314 | 286 | -28 |
| `tests/fixtures/emu/lang/pass/optimization_reference/masked_multiply_ranges.zp64` | 495 | 483 | -12 | 2288 | 2106 | -182 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64` | 1557 | 1551 | -6 | 6844 | 6802 | -42 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 485 | 483 | -2 | 1575 | 1568 | -7 |
| `tests/fixtures/emu/lang/pass/optimization_reference/private_leaf_coalescing.zp64` | 257 | 253 | -4 | 4248 | 4229 | -19 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64` | 1448 | 1442 | -6 | 6715 | 6673 | -42 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 474 | 472 | -2 | 1985 | 1979 | -6 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3659 | 3657 | -2 | 465065 | 457086 | -7979 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64` | 1484 | 1478 | -6 | 6585 | 6543 | -42 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 540 | 538 | -2 | 1678 | 1671 | -7 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 3985 | 3983 | -2 | 477416 | 469478 | -7938 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 659 | 657 | -2 | 896 | 889 | -7 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1454 | 1422 | -32 | 2849 | 2737 | -112 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 709 | 697 | -12 | 896 | 854 | -42 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1233 | 1227 | -6 | 1632 | 1611 | -21 |

Common artifacts: 301; changed: 19; PRG delta: -114 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
