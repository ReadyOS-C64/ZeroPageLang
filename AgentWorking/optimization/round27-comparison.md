# round27-before-exact-accepted-round26 → round27-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/03_functions.zp64` | 668 | 660 | -8 | 7100 | 7092 | -8 |
| `examples/small/05_struct_fields.zp64` | 475 | 470 | -5 | 7057 | 7053 | -4 |
| `examples/small/06_module_main.zp64` | 546 | 544 | -2 | 7087 | 7079 | -8 |
| `examples/small/08_assignment_math.zp64` | 506 | 501 | -5 | 7049 | 7045 | -4 |
| `examples/small/15_array_lookup.zp64` | 1002 | 997 | -5 | 11821 | 11817 | -4 |
| `examples/small/18_switch_dispatch.zp64` | 949 | 941 | -8 | 11502 | 11482 | -20 |
| `examples/small/20_struct_value_helpers.zp64` | 1611 | 1597 | -14 | 20850 | 20738 | -112 |
| `examples/small/21_pointer_mmio.zp64` | 1012 | 1007 | -5 | 9660 | 9656 | -4 |
| `examples/small/22_pointer_indexing.zp64` | 1418 | 1413 | -5 | 11948 | 11944 | -4 |
| `examples/small/23_as_casts.zp64` | 1181 | 1176 | -5 | 10617 | 10613 | -4 |
| `examples/small/33_reu_copy_smoke.zp64` | 971 | 951 | -20 | 9388 | 9364 | -24 |
| `examples/small/36_far_reu_arena.zp64` | 1353 | 1339 | -14 | 9882 | 9866 | -16 |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 4662 | 4439 | -223 | 586022 | 579147 | -6875 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_active_index_chain.zp64` | 985 | 974 | -11 | 12062 | 12050 | -12 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_reduction.zp64` | 1248 | 1237 | -11 | 146170 | 146193 | 23 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 539 | 526 | -13 | 1671 | 1643 | -28 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_active_index_chain.zp64` | 962 | 954 | -8 | 12099 | 12027 | -72 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_reduction.zp64` | 1222 | 1214 | -8 | 129854 | 129793 | -61 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 513 | 503 | -10 | 2163 | 2034 | -129 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 4238 | 4088 | -150 | 569257 | 562438 | -6819 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_active_index_chain.zp64` | 985 | 976 | -9 | 12084 | 11988 | -96 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64` | 1245 | 1237 | -8 | 129988 | 129925 | -63 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 592 | 581 | -11 | 1908 | 1746 | -162 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 4581 | 4430 | -151 | 583592 | 577834 | -5758 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_arena.zp64` | 1723 | 1691 | -32 | 3602 | 3562 | -40 |
| `tests/fixtures/emu/lang/pass/parity/abi/raw_reu_runtime.zp64` | 823 | 794 | -29 | 2235 | 2199 | -36 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 1066 | 1061 | -5 | 1428 | 1424 | -4 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 1186 | 1167 | -19 | 2389 | 2371 | -18 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 663 | 649 | -14 | 1100 | 1084 | -16 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1817 | 1812 | -5 | 5798 | 5782 | -16 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2380 | 2355 | -25 | 6080 | 6052 | -28 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1379 | 1320 | -59 | 2378 | 2302 | -76 |
| `tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zp64` | 298 | 270 | -28 | 385 | 353 | -32 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 463 | 428 | -35 | 754 | 718 | -36 |
| `tests/fixtures/emu/lang/pass/parity/composites/composite_structs.zp64` | 542 | 531 | -11 | 1199 | 1147 | -52 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 467 | 453 | -14 | 1178 | 1142 | -36 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_struct_extra.zp64` | 547 | 539 | -8 | 1056 | 1048 | -8 |
| `tests/fixtures/emu/lang/pass/parity/composites/enums.zp64` | 452 | 421 | -31 | 492 | 456 | -36 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_arrays.zp64` | 1152 | 1141 | -11 | 3748 | 3736 | -12 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_initializers.zp64` | 279 | 274 | -5 | 230 | 226 | -4 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 951 | 946 | -5 | 1718 | 1714 | -4 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_values.zp64` | 562 | 554 | -8 | 948 | 940 | -8 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 792 | 773 | -19 | 713 | 693 | -20 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 385 | 380 | -5 | 479 | 475 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64` | 413 | 384 | -29 | 961 | 925 | -36 |
| `tests/fixtures/emu/lang/pass/parity/control/discard_statements.zp64` | 169 | 164 | -5 | 215 | 211 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 901 | 872 | -29 | 1207 | 1172 | -35 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 613 | 582 | -31 | 1042 | 1006 | -36 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1293 | 1237 | -56 | 2001 | 1957 | -44 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1333 | 1287 | -46 | 1650 | 1590 | -60 |
| `tests/fixtures/emu/lang/pass/parity/control/switch_payload_captures.zp64` | 450 | 436 | -14 | 768 | 752 | -16 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 324 | 286 | -38 | 414 | 374 | -40 |
| `tests/fixtures/emu/lang/pass/parity/modules/modules.zp64` | 403 | 379 | -24 | 627 | 603 | -24 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optionals_scalars.zp64` | 1140 | 1118 | -22 | 1461 | 1437 | -24 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 673 | 663 | -10 | 916 | 908 | -8 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointers.zp64` | 875 | 867 | -8 | 1080 | 1072 | -8 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1559 | 1538 | -21 | 3069 | 3049 | -20 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointers.zp64` | 827 | 817 | -10 | 1107 | 1099 | -8 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_mmio.zp64` | 213 | 208 | -5 | 242 | 238 | -4 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_pointer_indexing.zp64` | 668 | 663 | -5 | 902 | 898 | -4 |
| `tests/fixtures/emu/lang/pass/parity/scalars/as_casts.zp64` | 660 | 649 | -11 | 709 | 697 | -12 |
| `tests/fixtures/emu/lang/pass/parity/scalars/basic.zp64` | 144 | 136 | -8 | 126 | 118 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1577 | 1538 | -39 | 3028 | 2984 | -44 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bool.zp64` | 226 | 210 | -16 | 205 | 189 | -16 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1270 | 1249 | -21 | 1340 | 1320 | -20 |
| `tests/fixtures/emu/lang/pass/parity/scalars/expressions.zp64` | 415 | 392 | -23 | 611 | 583 | -28 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 621 | 613 | -8 | 854 | 846 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 642 | 629 | -13 | 726 | 714 | -12 |
| `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` | 1476 | 1460 | -16 | 12575 | 12559 | -16 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 816 | 800 | -16 | 986 | 970 | -16 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 1043 | 1038 | -5 | 1441 | 1437 | -4 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_call_byte_widening.zp64` | 339 | 334 | -5 | 960 | 956 | -4 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_comparison_operands.zp64` | 1555 | 1521 | -34 | 4805 | 4735 | -70 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 839 | 787 | -52 | 152584 | 146668 | -5916 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_byte.zp64` | 677 | 634 | -43 | 1498603 | 1491411 | -7192 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1409 | 1386 | -23 | 1942 | 1914 | -28 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 482 | 477 | -5 | 587 | 583 | -4 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_function_reachability.zp64` | 205 | 191 | -14 | 292 | 276 | -16 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 728 | 714 | -14 | 41333 | 41317 | -16 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_index_register.zp64` | 1461 | 1436 | -25 | 1678 | 1650 | -28 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_invariants.zp64` | 1783 | 1764 | -19 | 5866 | 5834 | -32 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_pointer_base_reuse.zp64` | 1211 | 1194 | -17 | 2132 | 2112 | -20 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_shifts.zp64` | 3424 | 3348 | -76 | 12452 | 12052 | -400 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 497 | 489 | -8 | 46002 | 43954 | -2048 |
| `tests/fixtures/emu/smoke/c64_builtins.zp64` | 863 | 852 | -11 | 8968 | 8957 | -11 |
| `tests/fixtures/emu/smoke/functions_calls.zp64` | 384 | 363 | -21 | 6949 | 6929 | -20 |
| `tests/fixtures/emu/smoke/module_main.zp64` | 264 | 256 | -8 | 6744 | 6736 | -8 |
| `tests/fixtures/emu/smoke/nested_calls.zp64` | 718 | 677 | -41 | 7660 | 7616 | -44 |

Common artifacts: 288; changed: 88; PRG delta: -2022 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
