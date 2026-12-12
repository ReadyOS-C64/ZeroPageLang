# round29-before-exact-accepted-round28 → round29-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 4381 | 4374 | -7 | 578022 | 568816 | -9206 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_relations.zp64` | 1934 | 1932 | -2 | 25515 | 25485 | -30 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_page_cross_copy.zp64` | 857 | 856 | -1 | 707625 | 707613 | -12 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_aos.zp64` | 1770 | 1768 | -2 | 51898 | 51834 | -64 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_soa.zp64` | 1484 | 1482 | -2 | 11780 | 11716 | -64 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64` | 1894 | 1892 | -2 | 24683 | 24651 | -32 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_page_cross_copy.zp64` | 871 | 870 | -1 | 675903 | 675891 | -12 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_aos.zp64` | 1710 | 1708 | -2 | 45860 | 45796 | -64 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_soa.zp64` | 1419 | 1417 | -2 | 11218 | 11148 | -70 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_private_aos.zp64` | 1703 | 1701 | -2 | 44095 | 44031 | -64 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 4059 | 4052 | -7 | 561739 | 552688 | -9051 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64` | 1913 | 1911 | -2 | 25346 | 25306 | -40 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_page_cross_copy.zp64` | 884 | 883 | -1 | 679882 | 679870 | -12 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_aos.zp64` | 1710 | 1708 | -2 | 45860 | 45796 | -64 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_soa.zp64` | 1419 | 1417 | -2 | 11218 | 11148 | -70 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 4392 | 4385 | -7 | 576681 | 567945 | -8736 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1800 | 1790 | -10 | 5777 | 5676 | -101 |
| `tests/fixtures/emu/lang/pass/parity/composites/composite_structs.zp64` | 531 | 530 | -1 | 1147 | 1129 | -18 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 453 | 452 | -1 | 1142 | 1134 | -8 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_struct_extra.zp64` | 539 | 538 | -1 | 1048 | 1030 | -18 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 942 | 941 | -1 | 1710 | 1692 | -18 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1530 | 1529 | -1 | 3037 | 3019 | -18 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 751 | 750 | -1 | 1273 | 1267 | -6 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_call_byte_widening.zp64` | 326 | 325 | -1 | 942 | 934 | -8 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 882 | 880 | -2 | 37578 | 37434 | -144 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_invariants.zp64` | 1726 | 1716 | -10 | 5784 | 5674 | -110 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 467 | 466 | -1 | 43890 | 43874 | -16 |

Common artifacts: 288; changed: 27; PRG delta: -74 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
