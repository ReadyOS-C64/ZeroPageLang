# round40-before-exact-accepted-round39 → round40-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 4304 | 4157 | -147 | 551620 | 537218 | -14402 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_active_index_chain.zp64` | 931 | 922 | -9 | 11926 | 11731 | -195 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_relations.zp64` | 1928 | 1898 | -30 | 25455 | 24951 | -504 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_page_cross_copy.zp64` | 824 | 818 | -6 | 665859 | 663528 | -2331 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_aos.zp64` | 1764 | 1761 | -3 | 51762 | 51745 | -17 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_soa.zp64` | 1478 | 1475 | -3 | 11652 | 11627 | -25 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 500 | 497 | -3 | 1581 | 1579 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64` | 1208 | 1196 | -12 | 669758 | 667702 | -2056 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_active_index_chain.zp64` | 952 | 943 | -9 | 11899 | 11707 | -192 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64` | 1888 | 1858 | -30 | 24617 | 24102 | -515 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_page_cross_copy.zp64` | 863 | 857 | -6 | 652030 | 649693 | -2337 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_aos.zp64` | 1704 | 1701 | -3 | 45755 | 45719 | -36 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_soa.zp64` | 1413 | 1410 | -3 | 11072 | 11086 | 14 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 489 | 486 | -3 | 1991 | 1989 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_private_aos.zp64` | 1697 | 1694 | -3 | 43967 | 43920 | -47 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3989 | 3842 | -147 | 536273 | 523408 | -12865 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_active_index_chain.zp64` | 952 | 943 | -9 | 11899 | 11707 | -192 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64` | 1907 | 1877 | -30 | 25317 | 24781 | -536 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_page_cross_copy.zp64` | 863 | 857 | -6 | 652030 | 649693 | -2337 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_aos.zp64` | 1704 | 1701 | -3 | 45755 | 45719 | -36 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_soa.zp64` | 1413 | 1410 | -3 | 11072 | 11086 | 14 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 555 | 552 | -3 | 1684 | 1682 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 4315 | 4168 | -147 | 550273 | 536347 | -13926 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_arena.zp64` | 1691 | 1682 | -9 | 3562 | 3558 | -4 |
| `tests/fixtures/emu/lang/pass/parity/abi/fixed_heap_blocks.zp64` | 1051 | 1030 | -21 | 1831 | 1813 | -18 |
| `tests/fixtures/emu/lang/pass/parity/abi/near_heap_arena.zp64` | 715 | 703 | -12 | 1105 | 1103 | -2 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 643 | 628 | -15 | 1072 | 1061 | -11 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1770 | 1695 | -75 | 5586 | 5416 | -170 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64` | 1394 | 1355 | -39 | 2247 | 2221 | -26 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1316 | 1283 | -33 | 2298 | 2244 | -54 |
| `tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zp64` | 270 | 267 | -3 | 353 | 352 | -1 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 428 | 425 | -3 | 718 | 714 | -4 |
| `tests/fixtures/emu/lang/pass/parity/composites/composite_structs.zp64` | 528 | 519 | -9 | 1111 | 1087 | -24 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 450 | 432 | -18 | 1126 | 1088 | -38 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_struct_extra.zp64` | 536 | 524 | -12 | 1012 | 983 | -29 |
| `tests/fixtures/emu/lang/pass/parity/composites/enums.zp64` | 421 | 412 | -9 | 456 | 449 | -7 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_initializers.zp64` | 274 | 271 | -3 | 226 | 225 | -1 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 939 | 933 | -6 | 1674 | 1647 | -27 |
| `tests/fixtures/emu/lang/pass/parity/composites/structs.zp64` | 205 | 202 | -3 | 143 | 142 | -1 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 755 | 725 | -30 | 1072 | 1039 | -33 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 773 | 677 | -96 | 693 | 643 | -50 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 374 | 347 | -27 | 469 | 448 | -21 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow.zp64` | 342 | 315 | -27 | 804 | 759 | -45 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64` | 377 | 347 | -30 | 875 | 814 | -61 |
| `tests/fixtures/emu/lang/pass/parity/control/discard_statements.zp64` | 164 | 158 | -6 | 211 | 204 | -7 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 848 | 794 | -54 | 1132 | 1084 | -48 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 567 | 519 | -48 | 977 | 905 | -72 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1223 | 1148 | -75 | 1931 | 1849 | -82 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1269 | 1251 | -18 | 1577 | 1567 | -10 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 286 | 283 | -3 | 374 | 373 | -1 |
| `tests/fixtures/emu/lang/pass/parity/modules/modules.zp64` | 379 | 376 | -3 | 603 | 602 | -1 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optional_pointers.zp64` | 840 | 834 | -6 | 1119 | 1110 | -9 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optionals_scalars.zp64` | 1114 | 1099 | -15 | 1433 | 1416 | -17 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1527 | 1479 | -48 | 3001 | 2967 | -34 |
| `tests/fixtures/emu/lang/pass/parity/scalars/basic.zp64` | 136 | 133 | -3 | 118 | 115 | -3 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1231 | 1216 | -15 | 1303 | 1295 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 607 | 586 | -21 | 845 | 824 | -21 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 621 | 612 | -9 | 710 | 707 | -3 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 777 | 753 | -24 | 956 | 947 | -9 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 824 | 818 | -6 | 1524 | 1516 | -8 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 748 | 730 | -18 | 1261 | 1241 | -20 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_call_byte_widening.zp64` | 323 | 320 | -3 | 926 | 921 | -5 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_comparison_operands.zp64` | 1481 | 1439 | -42 | 4583 | 4452 | -131 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 783 | 735 | -48 | 145640 | 143454 | -2186 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 854 | 824 | -30 | 36839 | 36169 | -670 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 457 | 451 | -6 | 559 | 553 | -6 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_index_register.zp64` | 1432 | 1429 | -3 | 1646 | 1644 | -2 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_invariants.zp64` | 1694 | 1652 | -42 | 5556 | 5448 | -108 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_pointer_base_reuse.zp64` | 1168 | 1165 | -3 | 2095 | 2092 | -3 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 460 | 454 | -6 | 43086 | 42818 | -268 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_struct_copies.zp64` | 710 | 707 | -3 | 5105 | 5099 | -6 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1687 | 1597 | -90 | 2053 | 1995 | -58 |

Common artifacts: 289; changed: 72; PRG delta: -1746 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
