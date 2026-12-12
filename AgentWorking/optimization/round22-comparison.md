# round22-before-exact-accepted-round21 → round22-static-scalar-calls-final

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/03_functions.zp64` | 686 | 668 | -18 | 7124 | 7100 | -24 |
| `examples/small/05_struct_fields.zp64` | 486 | 477 | -9 | 7069 | 7057 | -12 |
| `examples/small/06_module_main.zp64` | 559 | 548 | -11 | 7109 | 7087 | -22 |
| `examples/small/08_assignment_math.zp64` | 517 | 508 | -9 | 7061 | 7049 | -12 |
| `examples/small/21_pointer_mmio.zp64` | 1035 | 1020 | -15 | 9688 | 9668 | -20 |
| `examples/small/22_pointer_indexing.zp64` | 1447 | 1422 | -25 | 11979 | 11948 | -31 |
| `examples/small/33_reu_copy_smoke.zp64` | 1063 | 973 | -90 | 9508 | 9388 | -120 |
| `examples/small/36_far_reu_arena.zp64` | 1427 | 1367 | -60 | 9978 | 9899 | -79 |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 5623 | 4735 | -888 | 621545 | 602162 | -19383 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_active_index_chain.zp64` | 1062 | 999 | -63 | 12482 | 12206 | -276 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_reduction.zp64` | 1295 | 1268 | -27 | 146643 | 146355 | -288 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_relations.zp64` | 2050 | 1996 | -54 | 25827 | 25610 | -217 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_page_cross_copy.zp64` | 910 | 883 | -27 | 707136 | 707440 | 304 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 715 | 622 | -93 | 2043 | 1851 | -192 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64` | 1414 | 1384 | -30 | 760492 | 760452 | -40 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_active_index_chain.zp64` | 1014 | 972 | -42 | 12459 | 12198 | -261 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_reduction.zp64` | 1254 | 1236 | -18 | 130292 | 130052 | -240 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64` | 1966 | 1930 | -36 | 25076 | 24796 | -280 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_page_cross_copy.zp64` | 906 | 888 | -18 | 675498 | 676005 | 507 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 631 | 569 | -62 | 2496 | 2352 | -144 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_wide_index_rebase.zp64` | 1383 | 1363 | -20 | 731749 | 731719 | -30 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 4885 | 4293 | -592 | 596366 | 582292 | -14074 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_typed_calls.zp64` | 932 | 814 | -118 | 27500 | 26522 | -978 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_active_index_chain.zp64` | 1035 | 993 | -42 | 12435 | 12174 | -261 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64` | 1274 | 1256 | -18 | 130382 | 130168 | -214 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64` | 1994 | 1957 | -37 | 25758 | 25463 | -295 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_page_cross_copy.zp64` | 920 | 902 | -18 | 680281 | 680017 | -264 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 698 | 636 | -62 | 2222 | 2078 | -144 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_wide_index_rebase.zp64` | 1405 | 1385 | -20 | 733539 | 733509 | -30 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 5219 | 4627 | -592 | 613485 | 597649 | -15836 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_arena.zp64` | 1875 | 1725 | -150 | 3802 | 3602 | -200 |
| `tests/fixtures/emu/lang/pass/parity/abi/raw_reu_runtime.zp64` | 960 | 825 | -135 | 2415 | 2235 | -180 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 1195 | 1186 | -9 | 2401 | 2389 | -12 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2593 | 2443 | -150 | 6347 | 6146 | -201 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1635 | 1395 | -240 | 2754 | 2394 | -360 |
| `tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zp64` | 334 | 298 | -36 | 433 | 385 | -48 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 618 | 465 | -153 | 958 | 754 | -204 |
| `tests/fixtures/emu/lang/pass/parity/composites/enums.zp64` | 469 | 454 | -15 | 512 | 492 | -20 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 1011 | 969 | -42 | 1790 | 1734 | -56 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 845 | 794 | -51 | 781 | 713 | -68 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 402 | 393 | -9 | 499 | 487 | -12 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 673 | 637 | -36 | 1123 | 1074 | -49 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1614 | 1401 | -213 | 2378 | 2093 | -285 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1487 | 1370 | -117 | 1865 | 1690 | -175 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 422 | 326 | -96 | 542 | 414 | -128 |
| `tests/fixtures/emu/lang/pass/parity/modules/modules.zp64` | 526 | 403 | -123 | 791 | 627 | -164 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optional_pointers.zp64` | 912 | 876 | -36 | 1207 | 1159 | -48 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optionals_scalars.zp64` | 1206 | 1152 | -54 | 1549 | 1477 | -72 |
| `tests/fixtures/emu/lang/pass/parity/pointers/many_item_pointers.zp64` | 2904 | 2803 | -101 | 4723 | 4604 | -119 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 711 | 675 | -36 | 964 | 916 | -48 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointer_edges.zp64` | 890 | 875 | -15 | 1118 | 1098 | -20 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointers.zp64` | 946 | 901 | -45 | 1172 | 1112 | -60 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1680 | 1614 | -66 | 3226 | 3133 | -93 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointers.zp64` | 898 | 847 | -51 | 1199 | 1131 | -68 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_mmio.zp64` | 236 | 221 | -15 | 270 | 250 | -20 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_pointer_indexing.zp64` | 693 | 672 | -21 | 930 | 902 | -28 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1737 | 1599 | -138 | 3238 | 3054 | -184 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bool.zp64` | 244 | 226 | -18 | 229 | 205 | -24 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1429 | 1312 | -117 | 1552 | 1396 | -156 |
| `tests/fixtures/emu/lang/pass/parity/scalars/expressions.zp64` | 525 | 417 | -108 | 755 | 611 | -144 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 668 | 623 | -45 | 914 | 854 | -60 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 724 | 658 | -66 | 829 | 741 | -88 |
| `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` | 1687 | 1525 | -162 | 12848 | 12633 | -215 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 897 | 837 | -60 | 1089 | 1010 | -79 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 1173 | 1098 | -75 | 1609 | 1509 | -100 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_call_byte_widening.zp64` | 380 | 365 | -15 | 1036 | 1016 | -20 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_comparison_operands.zp64` | 1643 | 1595 | -48 | 4999 | 4930 | -69 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 893 | 839 | -54 | 171017 | 152584 | -18433 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 956 | 926 | -30 | 41762 | 39203 | -2559 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_byte.zp64` | 740 | 677 | -63 | 1520107 | 1498603 | -21504 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_word.zp64` | 1572 | 1407 | -165 | 71838 | 70078 | -1760 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1750 | 1525 | -225 | 2394 | 2094 | -300 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 509 | 503 | -6 | 607 | 599 | -8 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_general_multiply.zp64` | 4036 | 4021 | -15 | 100287 | 98857 | -1430 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_index_register.zp64` | 1500 | 1473 | -27 | 1730 | 1694 | -36 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_invariants.zp64` | 1954 | 1849 | -105 | 6142 | 6006 | -136 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_pointer_base_reuse.zp64` | 1404 | 1257 | -147 | 2384 | 2188 | -196 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_shifts.zp64` | 3811 | 3688 | -123 | 12664 | 12500 | -164 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1831 | 1813 | -18 | 2233 | 2209 | -24 |
| `tests/fixtures/emu/smoke/c64_builtins.zp64` | 892 | 865 | -27 | 9004 | 8968 | -36 |
| `tests/fixtures/emu/smoke/functions_calls.zp64` | 437 | 386 | -51 | 7017 | 6949 | -68 |
| `tests/fixtures/emu/smoke/module_main.zp64` | 295 | 266 | -29 | 6771 | 6744 | -27 |
| `tests/fixtures/emu/smoke/nested_calls.zp64` | 849 | 720 | -129 | 7832 | 7660 | -172 |

Common artifacts: 288; changed: 83; PRG delta: -7195 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
