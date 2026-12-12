# round30-before-exact-accepted-round29 → round30-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/19_enum_struct_game.zp64` | 1334 | 1332 | -2 | 16371 | 16381 | 10 |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 4374 | 4360 | -14 | 568816 | 559969 | -8847 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_relations.zp64` | 1932 | 1928 | -4 | 25485 | 25455 | -30 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_page_cross_copy.zp64` | 856 | 854 | -2 | 707613 | 707601 | -12 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_aos.zp64` | 1768 | 1764 | -4 | 51834 | 51762 | -72 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_soa.zp64` | 1482 | 1478 | -4 | 11716 | 11652 | -64 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 502 | 500 | -2 | 1605 | 1581 | -24 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64` | 1892 | 1888 | -4 | 24651 | 24617 | -34 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_page_cross_copy.zp64` | 870 | 868 | -2 | 675891 | 675879 | -12 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_aos.zp64` | 1708 | 1704 | -4 | 45796 | 45755 | -41 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_soa.zp64` | 1417 | 1413 | -4 | 11148 | 11072 | -76 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 491 | 489 | -2 | 2015 | 1991 | -24 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_private_aos.zp64` | 1701 | 1697 | -4 | 44031 | 43967 | -64 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 4052 | 4038 | -14 | 552688 | 543747 | -8941 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_typed_calls.zp64` | 814 | 808 | -6 | 26522 | 26412 | -110 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64` | 1911 | 1907 | -4 | 25306 | 25317 | 11 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_page_cross_copy.zp64` | 883 | 881 | -2 | 679870 | 679858 | -12 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_aos.zp64` | 1708 | 1704 | -4 | 45796 | 45755 | -41 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_soa.zp64` | 1417 | 1413 | -4 | 11148 | 11072 | -76 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 557 | 555 | -2 | 1708 | 1684 | -24 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 4385 | 4371 | -14 | 567945 | 559057 | -8888 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 1167 | 1167 | +0 | 2349 | 2343 | -6 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1790 | 1770 | -20 | 5676 | 5586 | -90 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2335 | 2329 | -6 | 6033 | 6021 | -12 |
| `tests/fixtures/emu/lang/pass/parity/composites/composite_structs.zp64` | 530 | 528 | -2 | 1129 | 1111 | -18 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 452 | 450 | -2 | 1134 | 1126 | -8 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_struct_extra.zp64` | 538 | 536 | -2 | 1030 | 1012 | -18 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 941 | 939 | -2 | 1692 | 1674 | -18 |
| `tests/fixtures/emu/lang/pass/parity/pointers/many_item_pointers.zp64` | 2767 | 2763 | -4 | 4562 | 4558 | -4 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 663 | 661 | -2 | 908 | 906 | -2 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1529 | 1527 | -2 | 3019 | 3001 | -18 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1534 | 1518 | -16 | 2980 | 2964 | -16 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 796 | 788 | -8 | 966 | 958 | -8 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 750 | 748 | -2 | 1267 | 1261 | -6 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_call_byte_widening.zp64` | 325 | 323 | -2 | 934 | 926 | -8 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 880 | 876 | -4 | 37434 | 37226 | -208 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1348 | 1340 | -8 | 1876 | 1868 | -8 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_invariants.zp64` | 1716 | 1694 | -22 | 5674 | 5556 | -118 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 466 | 464 | -2 | 43874 | 43858 | -16 |

Common artifacts: 288; changed: 39; PRG delta: -208 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
