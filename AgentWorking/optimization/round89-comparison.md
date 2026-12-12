# round89-before-exact-accepted-round88 → round89-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/affine_reduction.zp64` | 372 | 370 | -2 | 21980 | 21970 | -10 |
| `tests/fixtures/emu/lang/pass/optimization_reference/counted_struct_byte_copy.zp64` | 442 | 441 | -1 | 3261 | 3197 | -64 |
| `tests/fixtures/emu/lang/pass/optimization_reference/grouped_affine_reduction.zp64` | 674 | 664 | -10 | 14184 | 14144 | -40 |
| `tests/fixtures/emu/lang/pass/optimization_reference/local_register_boolean_folds.zp64` | 207 | 205 | -2 | 286 | 282 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64` | 1551 | 1546 | -5 | 6802 | 6748 | -54 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64` | 1442 | 1437 | -5 | 6673 | 6603 | -70 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_store_streaming.zp64` | 412 | 409 | -3 | 576 | 570 | -6 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64` | 1478 | 1473 | -5 | 6543 | 6473 | -70 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1404 | 1403 | -1 | 2678 | 2676 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 587 | 586 | -1 | 669 | 667 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 693 | 692 | -1 | 850 | 848 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 995 | 994 | -1 | 1363 | 1361 | -2 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 791 | 790 | -1 | 1471 | 1469 | -2 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1225 | 1215 | -10 | 1609 | 1589 | -20 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 426 | 425 | -1 | 32717 | 32701 | -16 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1555 | 1554 | -1 | 1984 | 1982 | -2 |

Common artifacts: 302; changed: 16; PRG delta: -50 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
