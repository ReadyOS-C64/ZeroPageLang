# round97-before-exact-accepted-round96 → round97-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 3970 | 3882 | -88 | 470566 | 468418 | -2148 |
| `tests/fixtures/emu/lang/pass/optimization_reference/affine_reduction.zp64` | 370 | 368 | -2 | 21970 | 21968 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/counted_struct_byte_copy.zp64` | 441 | 407 | -34 | 3197 | 3129 | -68 |
| `tests/fixtures/emu/lang/pass/optimization_reference/dead_store_scratch.zp64` | 161 | 159 | -2 | 183 | 181 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/grouped_affine_reduction.zp64` | 664 | 662 | -2 | 14144 | 14142 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 193 | 190 | -3 | 203 | 201 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/local_register_boolean_folds.zp64` | 205 | 203 | -2 | 282 | 280 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/masked_multiply_ranges.zp64` | 464 | 460 | -4 | 2024 | 2010 | -14 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_reduction.zp64` | 1105 | 1089 | -16 | 30363 | 30339 | -24 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_relations.zp64` | 1850 | 1764 | -86 | 23537 | 23335 | -202 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64` | 1546 | 1532 | -14 | 6748 | 6727 | -21 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_aos.zp64` | 1757 | 1727 | -30 | 51676 | 51638 | -38 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_soa.zp64` | 1446 | 1390 | -56 | 10917 | 10913 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 475 | 471 | -4 | 1501 | 1497 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/private_leaf_coalescing.zp64` | 248 | 244 | -4 | 4223 | 4219 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_reduction.zp64` | 1119 | 1103 | -16 | 30003 | 29985 | -18 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64` | 1810 | 1724 | -86 | 22726 | 22542 | -184 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64` | 1437 | 1423 | -14 | 6603 | 6589 | -14 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_aos.zp64` | 1697 | 1667 | -30 | 45646 | 45610 | -36 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_soa.zp64` | 1389 | 1333 | -56 | 10529 | 10473 | -56 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 464 | 460 | -4 | 1912 | 1908 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_private_aos.zp64` | 1687 | 1657 | -30 | 43824 | 43794 | -30 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3655 | 3567 | -88 | 456879 | 453554 | -3325 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_store_streaming.zp64` | 406 | 404 | -2 | 564 | 562 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64` | 1138 | 1122 | -16 | 30080 | 30056 | -24 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64` | 1829 | 1743 | -86 | 23361 | 23127 | -234 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64` | 1473 | 1459 | -14 | 6473 | 6452 | -21 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_aos.zp64` | 1697 | 1667 | -30 | 45646 | 45610 | -36 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_soa.zp64` | 1389 | 1333 | -56 | 10529 | 10473 | -56 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 530 | 526 | -4 | 1604 | 1600 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 3981 | 3893 | -88 | 469271 | 465298 | -3973 |
| `tests/fixtures/emu/lang/pass/parity/abi/fixed_heap_blocks.zp64` | 1019 | 1017 | -2 | 1810 | 1808 | -2 |
| `tests/fixtures/emu/lang/pass/parity/abi/near_heap_arena.zp64` | 697 | 695 | -2 | 1103 | 1101 | -2 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 962 | 960 | -2 | 1071 | 1069 | -2 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 596 | 592 | -4 | 1030 | 1024 | -6 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1603 | 1539 | -64 | 4971 | 4901 | -70 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1245 | 1219 | -26 | 2193 | 2167 | -26 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 414 | 412 | -2 | 702 | 700 | -2 |
| `tests/fixtures/emu/lang/pass/parity/composites/composite_structs.zp64` | 516 | 462 | -54 | 1061 | 1015 | -46 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 416 | 402 | -14 | 1029 | 1015 | -14 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_struct_extra.zp64` | 512 | 496 | -16 | 935 | 911 | -24 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 910 | 906 | -4 | 1561 | 1549 | -12 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_values.zp64` | 552 | 542 | -10 | 940 | 930 | -10 |
| `tests/fixtures/emu/lang/pass/parity/comptime/layout_builtins.zp64` | 443 | 441 | -2 | 289 | 287 | -2 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 636 | 630 | -6 | 636 | 630 | -6 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 333 | 331 | -2 | 424 | 422 | -2 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow.zp64` | 302 | 298 | -4 | 719 | 715 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64` | 319 | 317 | -2 | 814 | 812 | -2 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 478 | 470 | -8 | 897 | 889 | -8 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1091 | 1077 | -14 | 1807 | 1793 | -14 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1196 | 1188 | -8 | 1479 | 1473 | -6 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 266 | 264 | -2 | 349 | 347 | -2 |
| `tests/fixtures/emu/lang/pass/parity/modules/modules.zp64` | 369 | 365 | -4 | 602 | 598 | -4 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optionals_scalars.zp64` | 1054 | 1050 | -4 | 1409 | 1405 | -4 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 655 | 633 | -22 | 887 | 865 | -22 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointers.zp64` | 850 | 842 | -8 | 1058 | 1050 | -8 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1440 | 1364 | -76 | 2934 | 2829 | -105 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1403 | 1397 | -6 | 2676 | 2696 | 20 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1203 | 1187 | -16 | 1286 | 1270 | -16 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 560 | 556 | -4 | 786 | 782 | -4 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 586 | 578 | -8 | 667 | 659 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 692 | 684 | -8 | 848 | 840 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 994 | 984 | -10 | 1361 | 1351 | -10 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 790 | 784 | -6 | 1469 | 1465 | -4 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 676 | 670 | -6 | 1166 | 1161 | -5 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 688 | 676 | -12 | 137563 | 134744 | -2819 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 795 | 777 | -18 | 35408 | 34740 | -668 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1215 | 1209 | -6 | 1589 | 1583 | -6 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 441 | 435 | -6 | 553 | 547 | -6 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 657 | 653 | -4 | 36653 | 36649 | -4 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 425 | 417 | -8 | 32701 | 32693 | -8 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_struct_copies.zp64` | 689 | 657 | -32 | 5072 | 5037 | -35 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1554 | 1550 | -4 | 1982 | 1978 | -4 |

Common artifacts: 302; changed: 73; PRG delta: -1483 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
