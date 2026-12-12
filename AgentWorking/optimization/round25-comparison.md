# round25-before-exact-accepted-round24 → round25-final-word-direct-arguments

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/21_pointer_mmio.zp64` | 1020 | 1014 | -6 | 9668 | 9660 | -8 |
| `examples/small/36_far_reu_arena.zp64` | 1367 | 1355 | -12 | 9899 | 9882 | -17 |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 4716 | 4662 | -54 | 589726 | 586022 | -3704 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_active_index_chain.zp64` | 999 | 987 | -12 | 12206 | 12062 | -144 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_reduction.zp64` | 1268 | 1250 | -18 | 146355 | 146170 | -185 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_relations.zp64` | 1996 | 1984 | -12 | 25610 | 25639 | 29 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64` | 1777 | 1735 | -42 | 31918 | 31622 | -296 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_page_cross_copy.zp64` | 883 | 877 | -6 | 707440 | 707643 | 203 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 622 | 541 | -81 | 1851 | 1671 | -180 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64` | 1338 | 1320 | -18 | 730756 | 730988 | 232 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_active_index_chain.zp64` | 972 | 964 | -8 | 12198 | 12099 | -99 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_reduction.zp64` | 1236 | 1224 | -12 | 130052 | 129854 | -198 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64` | 1930 | 1922 | -8 | 24796 | 24743 | -53 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64` | 1592 | 1564 | -28 | 28529 | 28239 | -290 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_page_cross_copy.zp64` | 888 | 884 | -4 | 676005 | 675915 | -90 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 569 | 515 | -54 | 2352 | 2163 | -189 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_wide_index_rebase.zp64` | 1317 | 1305 | -12 | 701767 | 701641 | -126 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_private_aos.zp64` | 1735 | 1723 | -12 | 44645 | 44163 | -482 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 4274 | 4238 | -36 | 571544 | 569257 | -2287 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_active_index_chain.zp64` | 993 | 987 | -6 | 12174 | 12084 | -90 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64` | 1256 | 1247 | -9 | 130168 | 129988 | -180 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64` | 1957 | 1943 | -14 | 25463 | 25384 | -79 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64` | 1647 | 1601 | -46 | 28463 | 28101 | -362 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_page_cross_copy.zp64` | 902 | 898 | -4 | 680017 | 679900 | -117 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 636 | 594 | -42 | 2078 | 1908 | -170 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_wide_index_rebase.zp64` | 1339 | 1321 | -18 | 703818 | 703654 | -164 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 4608 | 4581 | -27 | 585907 | 583592 | -2315 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2435 | 2380 | -55 | 6138 | 6080 | -58 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64` | 1470 | 1416 | -54 | 2350 | 2279 | -71 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1395 | 1383 | -12 | 2394 | 2378 | -16 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 969 | 957 | -12 | 1734 | 1718 | -16 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 771 | 759 | -12 | 1092 | 1076 | -16 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 393 | 387 | -6 | 487 | 479 | -8 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 931 | 901 | -30 | 1247 | 1207 | -40 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 637 | 613 | -24 | 1074 | 1042 | -32 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1331 | 1301 | -30 | 2041 | 2001 | -40 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1359 | 1335 | -24 | 1683 | 1650 | -33 |
| `tests/fixtures/emu/lang/pass/parity/control/switch_payload_captures.zp64` | 468 | 450 | -18 | 792 | 768 | -24 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optional_pointers.zp64` | 876 | 852 | -24 | 1159 | 1127 | -32 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optionals_scalars.zp64` | 1152 | 1140 | -12 | 1477 | 1461 | -16 |
| `tests/fixtures/emu/lang/pass/parity/pointers/many_item_pointers.zp64` | 2803 | 2785 | -18 | 4604 | 4580 | -24 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointer_edges.zp64` | 875 | 845 | -30 | 1098 | 1058 | -40 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointers.zp64` | 901 | 877 | -24 | 1112 | 1080 | -32 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1583 | 1559 | -24 | 3117 | 3069 | -48 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointers.zp64` | 847 | 829 | -18 | 1131 | 1107 | -24 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_mmio.zp64` | 221 | 215 | -6 | 250 | 242 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/as_casts.zp64` | 666 | 660 | -6 | 717 | 709 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1589 | 1577 | -12 | 3044 | 3028 | -16 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1312 | 1270 | -42 | 1396 | 1340 | -56 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 648 | 642 | -6 | 734 | 726 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` | 1512 | 1476 | -36 | 12624 | 12575 | -49 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 830 | 818 | -12 | 1002 | 986 | -16 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 1098 | 1047 | -51 | 1509 | 1441 | -68 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 834 | 828 | -6 | 1535 | 1527 | -8 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 787 | 763 | -24 | 1322 | 1289 | -33 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_call_byte_widening.zp64` | 365 | 341 | -24 | 1016 | 960 | -56 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_comparison_operands.zp64` | 1585 | 1555 | -30 | 4896 | 4805 | -91 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 918 | 906 | -12 | 38810 | 37786 | -1024 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_word.zp64` | 1407 | 1354 | -53 | 70078 | 69662 | -416 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1525 | 1411 | -114 | 2094 | 1942 | -152 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_general_multiply.zp64` | 4021 | 4006 | -15 | 98857 | 98123 | -734 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 788 | 728 | -60 | 41413 | 41333 | -80 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_index_register.zp64` | 1473 | 1461 | -12 | 1694 | 1678 | -16 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_invariants.zp64` | 1849 | 1783 | -66 | 6006 | 5866 | -140 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_pointer_base_reuse.zp64` | 1257 | 1215 | -42 | 2188 | 2132 | -56 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_shifts.zp64` | 3688 | 3424 | -264 | 12500 | 12452 | -48 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 503 | 497 | -6 | 46066 | 46002 | -64 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1809 | 1719 | -90 | 2205 | 2085 | -120 |

Common artifacts: 288; changed: 68; PRG delta: -2017 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
