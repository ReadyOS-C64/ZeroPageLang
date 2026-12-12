# round22-before-exact-accepted-round21 → round22-static-scalar-call-copies

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/03_functions.zp64` | 686 | 677 | -9 | 7124 | 7112 | -12 |
| `examples/small/05_struct_fields.zp64` | 486 | 480 | -6 | 7069 | 7061 | -8 |
| `examples/small/06_module_main.zp64` | 559 | 550 | -9 | 7109 | 7096 | -13 |
| `examples/small/08_assignment_math.zp64` | 517 | 514 | -3 | 7061 | 7057 | -4 |
| `examples/small/21_pointer_mmio.zp64` | 1035 | 1023 | -12 | 9688 | 9672 | -16 |
| `examples/small/22_pointer_indexing.zp64` | 1447 | 1425 | -22 | 11979 | 11952 | -27 |
| `examples/small/33_reu_copy_smoke.zp64` | 1063 | 991 | -72 | 9508 | 9412 | -96 |
| `examples/small/36_far_reu_arena.zp64` | 1427 | 1379 | -48 | 9978 | 9914 | -64 |
| `sampleapps/tictactoe/tictactoe.zp64` | 7598 | 7604 | +6 | — | — | — |
| `sampleapps/tictactoe/tictactoe_idiomatic.zp64` | 7763 | 7772 | +9 | — | — | — |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 5623 | 4924 | -699 | 621545 | 608773 | -12772 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_active_index_chain.zp64` | 1062 | 1017 | -45 | 12482 | 12294 | -188 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_reduction.zp64` | 1295 | 1277 | -18 | 146643 | 146451 | -192 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_relations.zp64` | 2050 | 2002 | -48 | 25827 | 25639 | -188 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_page_cross_copy.zp64` | 910 | 886 | -24 | 707136 | 706944 | -192 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 715 | 649 | -66 | 2043 | 1899 | -144 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64` | 1414 | 1390 | -24 | 760492 | 760972 | 480 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_active_index_chain.zp64` | 1014 | 985 | -29 | 12459 | 12265 | -194 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_reduction.zp64` | 1254 | 1242 | -12 | 130292 | 130124 | -168 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64` | 1966 | 1934 | -32 | 25076 | 24832 | -244 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_page_cross_copy.zp64` | 906 | 890 | -16 | 675498 | 676023 | 525 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 631 | 587 | -44 | 2496 | 2413 | -83 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_wide_index_rebase.zp64` | 1383 | 1367 | -16 | 731749 | 731725 | -24 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 4885 | 4420 | -465 | 596366 | 587280 | -9086 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_typed_calls.zp64` | 932 | 831 | -101 | 27500 | 26764 | -736 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_active_index_chain.zp64` | 1035 | 1006 | -29 | 12435 | 12241 | -194 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64` | 1274 | 1262 | -12 | 130382 | 130258 | -124 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64` | 1994 | 1961 | -33 | 25758 | 25489 | -269 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_page_cross_copy.zp64` | 920 | 904 | -16 | 680281 | 680035 | -246 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 698 | 654 | -44 | 2222 | 2114 | -108 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_wide_index_rebase.zp64` | 1405 | 1389 | -16 | 733539 | 733515 | -24 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 5219 | 4754 | -465 | 613485 | 602915 | -10570 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_arena.zp64` | 1875 | 1755 | -120 | 3802 | 3642 | -160 |
| `tests/fixtures/emu/lang/pass/parity/abi/raw_reu_runtime.zp64` | 960 | 852 | -108 | 2415 | 2271 | -144 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 1195 | 1189 | -6 | 2401 | 2393 | -8 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2593 | 2476 | -117 | 6347 | 6196 | -151 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1635 | 1437 | -198 | 2754 | 2459 | -295 |
| `tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zp64` | 334 | 313 | -21 | 433 | 405 | -28 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 618 | 510 | -108 | 958 | 814 | -144 |
| `tests/fixtures/emu/lang/pass/parity/composites/enums.zp64` | 469 | 457 | -12 | 512 | 496 | -16 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 1011 | 975 | -36 | 1790 | 1742 | -48 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 845 | 809 | -36 | 781 | 733 | -48 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 402 | 396 | -6 | 499 | 491 | -8 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 673 | 649 | -24 | 1123 | 1091 | -32 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1614 | 1440 | -174 | 2378 | 2145 | -233 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1487 | 1391 | -96 | 1865 | 1721 | -144 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 422 | 356 | -66 | 542 | 454 | -88 |
| `tests/fixtures/emu/lang/pass/parity/modules/modules.zp64` | 526 | 442 | -84 | 791 | 679 | -112 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optional_pointers.zp64` | 912 | 888 | -24 | 1207 | 1177 | -30 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optionals_scalars.zp64` | 1206 | 1170 | -36 | 1549 | 1502 | -47 |
| `tests/fixtures/emu/lang/pass/parity/pointers/many_item_pointers.zp64` | 2904 | 2818 | -86 | 4723 | 4625 | -98 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 711 | 681 | -30 | 964 | 924 | -40 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointer_edges.zp64` | 890 | 878 | -12 | 1118 | 1102 | -16 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointers.zp64` | 946 | 910 | -36 | 1172 | 1124 | -48 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1680 | 1626 | -54 | 3226 | 3150 | -76 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointers.zp64` | 898 | 856 | -42 | 1199 | 1143 | -56 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_mmio.zp64` | 236 | 224 | -12 | 270 | 254 | -16 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_pointer_indexing.zp64` | 693 | 675 | -18 | 930 | 906 | -24 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1737 | 1629 | -108 | 3238 | 3094 | -144 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bool.zp64` | 244 | 232 | -12 | 229 | 213 | -16 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1429 | 1339 | -90 | 1552 | 1432 | -120 |
| `tests/fixtures/emu/lang/pass/parity/scalars/expressions.zp64` | 525 | 453 | -72 | 755 | 659 | -96 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 668 | 641 | -27 | 914 | 878 | -36 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 724 | 676 | -48 | 829 | 765 | -64 |
| `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` | 1687 | 1561 | -126 | 12848 | 12680 | -168 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 897 | 849 | -48 | 1089 | 1025 | -64 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 1173 | 1113 | -60 | 1609 | 1529 | -80 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_call_byte_widening.zp64` | 380 | 368 | -12 | 1036 | 1020 | -16 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_comparison_operands.zp64` | 1643 | 1607 | -36 | 4999 | 4947 | -52 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 893 | 857 | -36 | 171017 | 158728 | -12289 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 956 | 932 | -24 | 41762 | 39715 | -2047 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_byte.zp64` | 740 | 698 | -42 | 1520107 | 1505771 | -14336 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_word.zp64` | 1572 | 1440 | -132 | 71838 | 70430 | -1408 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1750 | 1576 | -174 | 2394 | 2162 | -232 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 509 | 506 | -3 | 607 | 603 | -4 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_general_multiply.zp64` | 4036 | 4024 | -12 | 100287 | 99143 | -1144 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_index_register.zp64` | 1500 | 1482 | -18 | 1730 | 1706 | -24 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_invariants.zp64` | 1954 | 1870 | -84 | 6142 | 6030 | -112 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_pointer_base_reuse.zp64` | 1404 | 1278 | -126 | 2384 | 2216 | -168 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_shifts.zp64` | 3811 | 3715 | -96 | 12664 | 12536 | -128 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1831 | 1819 | -12 | 2233 | 2216 | -17 |
| `tests/fixtures/emu/smoke/c64_builtins.zp64` | 892 | 874 | -18 | 9004 | 8980 | -24 |
| `tests/fixtures/emu/smoke/functions_calls.zp64` | 437 | 401 | -36 | 7017 | 6969 | -48 |
| `tests/fixtures/emu/smoke/module_main.zp64` | 295 | 272 | -23 | 6771 | 6756 | -15 |
| `tests/fixtures/emu/smoke/nested_calls.zp64` | 849 | 759 | -90 | 7832 | 7712 | -120 |

Common artifacts: 288; changed: 85; PRG delta: -5547 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
