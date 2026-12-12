# round3-before → round131-static-stack-register-return

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/repeated_hello.zp64` | 687 | 577 | -110 | — | — | — |
| `examples/repeated_hello_buffered.zp64` | 592 | 574 | -18 | — | — | — |
| `examples/repeated_hello_buffered_balanced.zp64` | 1836 | 1629 | -207 | — | — | — |
| `examples/repeated_hello_buffered_highlevel.zp64` | 2247 | 1906 | -341 | — | — | — |
| `examples/small/02_flow.zp64` | 528 | 488 | -40 | 7282 | 7104 | -178 |
| `examples/small/03_functions.zp64` | 729 | 660 | -69 | 7184 | 7092 | -92 |
| `examples/small/04_types.zp64` | 1104 | 1064 | -40 | 8366 | 8232 | -134 |
| `examples/small/05_struct_fields.zp64` | 486 | 470 | -16 | 7069 | 7053 | -16 |
| `examples/small/06_module_main.zp64` | 602 | 544 | -58 | 7168 | 7079 | -89 |
| `examples/small/07_loop_control.zp64` | 694 | 632 | -62 | 7796 | 7454 | -342 |
| `examples/small/08_assignment_math.zp64` | 531 | 501 | -30 | 7084 | 7045 | -39 |
| `examples/small/09_console_scroll.zp64` | 679 | 636 | -43 | 182703 | 180772 | -1931 |
| `examples/small/10_inline_asm.zp64` | 954 | 933 | -21 | 7596 | 7574 | -22 |
| `examples/small/12_mutable_strings.zp64` | 1439 | 1430 | -9 | 17089 | 17077 | -12 |
| `examples/small/13_string_controls.zp64` | 967 | 964 | -3 | 20463 | 20459 | -4 |
| `examples/small/14_keyboard_input.zp64` | 948 | 886 | -62 | 11407 | 11335 | -72 |
| `examples/small/15_array_lookup.zp64` | 1129 | 909 | -220 | 12117 | 11194 | -923 |
| `examples/small/17_for_array_loop.zp64` | 1114 | 984 | -130 | 12883 | 12605 | -278 |
| `examples/small/18_switch_dispatch.zp64` | 958 | 941 | -17 | 11539 | 11482 | -57 |
| `examples/small/19_enum_struct_game.zp64` | 1578 | 1332 | -246 | 17276 | 16381 | -895 |
| `examples/small/20_struct_value_helpers.zp64` | 1781 | 1597 | -184 | 21622 | 20738 | -884 |
| `examples/small/21_pointer_mmio.zp64` | 1092 | 1005 | -87 | 9746 | 9654 | -92 |
| `examples/small/22_pointer_indexing.zp64` | 1554 | 1298 | -256 | 12120 | 11611 | -509 |
| `examples/small/23_as_casts.zp64` | 1296 | 1141 | -155 | 10766 | 10571 | -195 |
| `examples/small/24_optional_union_event.zp64` | 1391 | 1276 | -115 | 11729 | 11604 | -125 |
| `examples/small/25_struct_array_table.zp64` | 1771 | 1495 | -276 | 32550 | 15950 | -16600 |
| `examples/small/26_static_abi_metadata.zp64` | 652 | 631 | -21 | 8607 | 8569 | -38 |
| `examples/small/27_stack_main_border.zp64` | 216 | 182 | -34 | 514 | 408 | -106 |
| `examples/small/28_static_calls_stack_helper.zp64` | 180 | 145 | -35 | 210 | 169 | -41 |
| `examples/small/29_module_rodata_assets.zp64` | 618 | 594 | -24 | 8548 | 8522 | -26 |
| `examples/small/30_stack_main_calls_static_helper.zp64` | 257 | 221 | -36 | 293 | 252 | -41 |
| `examples/small/31_stack_calls_stack_helper.zp64` | 328 | 273 | -55 | 409 | 355 | -54 |
| `examples/small/32_stack_recursive_border.zp64` | 456 | 364 | -92 | 1408 | 1134 | -274 |
| `examples/small/33_reu_copy_smoke.zp64` | 1077 | 951 | -126 | 9518 | 9364 | -154 |
| `examples/small/34_near_heap_arena.zp64` | 1077 | 961 | -116 | 10206 | 10071 | -135 |
| `examples/small/35_fixed_heap_blocks.zp64` | 1319 | 1223 | -96 | 11376 | 11250 | -126 |
| `examples/small/36_far_reu_arena.zp64` | 1490 | 1335 | -155 | 10048 | 9862 | -186 |
| `examples/small/37_far_reu_struct_view.zp64` | 1869 | 1681 | -188 | 11224 | 9784 | -1440 |
| `examples/small/38_far_reu_materialize_flush.zp64` | 2200 | 1983 | -217 | 11223 | 10354 | -869 |
| `examples/small/39_far_reu_materialize_range.zp64` | 2493 | 2314 | -179 | 12680 | 10643 | -2037 |
| `examples/small/43_module_rodata_relocs.zp64` | 622 | 631 | +9 | 10200 | 9948 | -252 |
| `examples/small/55_module_registry_plan.zp64` | 612 | 627 | +15 | 10200 | 9948 | -252 |
| `examples/small/70_module_dependency_on_demand_policy.zp64` | 1267 | 1277 | +10 | 11237 | 10968 | -269 |
| `examples/small/80_module_graph_node_sidecars.zp64` | 622 | 627 | +5 | 10390 | 10138 | -252 |
| `examples/small/83_module_multi_window_metadata.zp64` | 617 | 627 | +10 | 10313 | 10043 | -270 |
| `examples/small/88_module_typed_basic_bank_window.zp64` | 3095 | 3101 | +6 | 15718 | 15468 | -250 |
| `examples/small/92_module_kernal_bank_hardening.zp64` | 1836 | 1844 | +8 | 11590 | 11339 | -251 |
| `examples/small/95_memory_regions_placement.zp64` | 6162 | 6154 | -8 | 10825 | 10771 | -54 |
| `sampleapps/tictactoe/tictactoe.zp64` | 9866 | 7518 | -2348 | — | — | — |
| `sampleapps/tictactoe/tictactoe_idiomatic.zp64` | 9890 | 7677 | -2213 | — | — | — |
| `tests/fixtures/emu/lang/pass/abi/named_region_direct_placement.zp64` | 6158 | 6158 | +0 | 36 | 32 | -4 |
| `tests/fixtures/emu/lang/pass/abi/startup_copy_kernal_placement.zp64` | 196 | 193 | -3 | 843 | 839 | -4 |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 6767 | 3567 | -3200 | 949154 | 427117 | -522037 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_arena.zp64` | 1875 | 1682 | -193 | 3802 | 3558 | -244 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_flush.zp64` | 2017 | 1925 | -92 | 4686 | 2751 | -1935 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_range.zp64` | 2515 | 2379 | -136 | 5670 | 3688 | -1982 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_struct_view.zp64` | 1932 | 1925 | -7 | 4425 | 2858 | -1567 |
| `tests/fixtures/emu/lang/pass/parity/abi/fixed_heap_blocks.zp64` | 1100 | 1017 | -83 | 1892 | 1808 | -84 |
| `tests/fixtures/emu/lang/pass/parity/abi/near_heap_arena.zp64` | 756 | 695 | -61 | 1155 | 1101 | -54 |
| `tests/fixtures/emu/lang/pass/parity/abi/raw_reu_runtime.zp64` | 960 | 794 | -166 | 2415 | 2199 | -216 |
| `tests/fixtures/emu/lang/pass/parity/abi/software_stack_main.zp64` | 587 | 505 | -82 | 1814 | 1506 | -308 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_recursion.zp64` | 1588 | 1222 | -366 | 5984 | 4768 | -1216 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 2050 | 1631 | -419 | 2996 | 2530 | -466 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 1139 | 1020 | -119 | 1562 | 1386 | -176 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_frame_metadata.zp64` | 84 | 73 | -11 | 77 | 62 | -15 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 485 | 382 | -103 | 648 | 500 | -148 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 1474 | 955 | -519 | 3176 | 1061 | -2115 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 767 | 589 | -178 | 1346 | 1012 | -334 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 2243 | 1496 | -747 | 11052 | 4838 | -6214 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 3239 | 2342 | -897 | 11985 | 5241 | -6744 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64` | 1825 | 1276 | -549 | 3045 | 2155 | -890 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1893 | 1218 | -675 | 3683 | 2156 | -1527 |
| `tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zp64` | 403 | 254 | -149 | 562 | 340 | -222 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 655 | 412 | -243 | 1236 | 700 | -536 |
| `tests/fixtures/emu/lang/pass/parity/composites/composite_structs.zp64` | 714 | 462 | -252 | 1827 | 1015 | -812 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 576 | 400 | -176 | 1689 | 1003 | -686 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_struct_extra.zp64` | 641 | 496 | -145 | 1438 | 911 | -527 |
| `tests/fixtures/emu/lang/pass/parity/composites/enums.zp64` | 564 | 392 | -172 | 660 | 434 | -226 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_arrays.zp64` | 1244 | 1163 | -81 | 4310 | 2492 | -1818 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_initializers.zp64` | 312 | 266 | -46 | 275 | 213 | -62 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 1079 | 906 | -173 | 2145 | 1549 | -596 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_values.zp64` | 598 | 542 | -56 | 1089 | 930 | -159 |
| `tests/fixtures/emu/lang/pass/parity/composites/structs.zp64` | 240 | 202 | -38 | 195 | 142 | -53 |
| `tests/fixtures/emu/lang/pass/parity/comptime/layout_builtins.zp64` | 538 | 439 | -99 | 491 | 283 | -208 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 997 | 617 | -380 | 1681 | 922 | -759 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 925 | 630 | -295 | 957 | 624 | -333 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 540 | 331 | -209 | 903 | 422 | -481 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow.zp64` | 521 | 298 | -223 | 1626 | 715 | -911 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64` | 635 | 317 | -318 | 1977 | 812 | -1165 |
| `tests/fixtures/emu/lang/pass/parity/control/discard_statements.zp64` | 227 | 147 | -80 | 361 | 197 | -164 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 1338 | 747 | -591 | 2335 | 1062 | -1273 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 1013 | 470 | -543 | 2311 | 889 | -1422 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1847 | 1076 | -771 | 3419 | 1779 | -1640 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1733 | 1188 | -545 | 2450 | 1473 | -977 |
| `tests/fixtures/emu/lang/pass/parity/control/switch_payload_captures.zp64` | 593 | 404 | -189 | 1007 | 716 | -291 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 554 | 264 | -290 | 699 | 347 | -352 |
| `tests/fixtures/emu/lang/pass/parity/modules/modules.zp64` | 571 | 365 | -206 | 1023 | 598 | -425 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optional_pointers.zp64` | 926 | 779 | -147 | 1243 | 1067 | -176 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optionals_scalars.zp64` | 1283 | 1050 | -233 | 1653 | 1405 | -248 |
| `tests/fixtures/emu/lang/pass/parity/pointers/many_item_pointers.zp64` | 3124 | 2133 | -991 | 5291 | 3140 | -2151 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 755 | 632 | -123 | 1068 | 863 | -205 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointer_edges.zp64` | 944 | 822 | -122 | 1213 | 1044 | -169 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointers.zp64` | 978 | 839 | -139 | 1247 | 1044 | -203 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 2153 | 1360 | -793 | 3987 | 2803 | -1184 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointers.zp64` | 923 | 811 | -112 | 1267 | 1093 | -174 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_mmio.zp64` | 239 | 206 | -33 | 274 | 236 | -38 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_pointer_indexing.zp64` | 721 | 569 | -152 | 979 | 775 | -204 |
| `tests/fixtures/emu/lang/pass/parity/scalars/as_casts.zp64` | 778 | 637 | -141 | 887 | 683 | -204 |
| `tests/fixtures/emu/lang/pass/parity/scalars/assignments.zp64` | 408 | 343 | -65 | 425 | 308 | -117 |
| `tests/fixtures/emu/lang/pass/parity/scalars/basic.zp64` | 209 | 125 | -84 | 248 | 103 | -145 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 2263 | 1397 | -866 | 5930 | 2696 | -3234 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bool.zp64` | 284 | 206 | -78 | 314 | 189 | -125 |
| `tests/fixtures/emu/lang/pass/parity/scalars/char_literals.zp64` | 132 | 116 | -16 | 66 | 43 | -23 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1918 | 1187 | -731 | 2600 | 1270 | -1330 |
| `tests/fixtures/emu/lang/pass/parity/scalars/expressions.zp64` | 610 | 389 | -221 | 1074 | 583 | -491 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 794 | 556 | -238 | 1363 | 782 | -581 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 797 | 578 | -219 | 1008 | 659 | -349 |
| `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` | 2298 | 1473 | -825 | 32220 | 6658 | -25562 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 1313 | 683 | -630 | 2477 | 838 | -1639 |
| `tests/fixtures/emu/lang/pass/parity/scalars/scalars.zp64` | 367 | 343 | -24 | 288 | 256 | -32 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 1587 | 984 | -603 | 2368 | 1351 | -1017 |
| `tests/fixtures/emu/lang/pass/parity/strings_asm/inline_asm.zp64` | 627 | 579 | -48 | 929 | 834 | -95 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 933 | 784 | -149 | 1734 | 1465 | -269 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 897 | 669 | -228 | 1634 | 1157 | -477 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 583 | 435 | -148 | 775 | 547 | -228 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 1172 | 646 | -526 | 86190 | 36638 | -49552 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_struct_copies.zp64` | 777 | 656 | -121 | 5348 | 5031 | -317 |
| `tests/fixtures/emu/smoke/c64_builtins.zp64` | 902 | 852 | -50 | 9049 | 8957 | -92 |
| `tests/fixtures/emu/smoke/control_flow.zp64` | 351 | 295 | -56 | 7392 | 6979 | -413 |
| `tests/fixtures/emu/smoke/functions_calls.zp64` | 474 | 363 | -111 | 7099 | 6929 | -170 |
| `tests/fixtures/emu/smoke/keyboard_input.zp64` | 339 | 236 | -103 | 318 | 202 | -116 |
| `tests/fixtures/emu/smoke/module_main.zp64` | 302 | 256 | -46 | 6798 | 6736 | -62 |
| `tests/fixtures/emu/smoke/mutable_strings.zp64` | 907 | 901 | -6 | 12978 | 12959 | -19 |
| `tests/fixtures/emu/smoke/nested_calls.zp64` | 886 | 677 | -209 | 8064 | 7616 | -448 |
| `tests/fixtures/emu/smoke/scalars_assignments.zp64` | 545 | 537 | -8 | 7621 | 7351 | -270 |
| `tests/fixtures/emu/smoke/struct_fields.zp64` | 310 | 292 | -18 | 6827 | 6808 | -19 |

Common artifacts: 239; changed: 136; PRG delta: -32984 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64, tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_static.zp64, tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64, tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_static.zp64, tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64, tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_static.zp64, tests/fixtures/emu/lang/pass/optimization_reference/affine_reduction.zp64, tests/fixtures/emu/lang/pass/optimization_reference/counted_struct_byte_copy.zp64, tests/fixtures/emu/lang/pass/optimization_reference/dead_store_scratch.zp64, tests/fixtures/emu/lang/pass/optimization_reference/grouped_affine_reduction.zp64, tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64, tests/fixtures/emu/lang/pass/optimization_reference/local_register_boolean_folds.zp64, tests/fixtures/emu/lang/pass/optimization_reference/masked_multiply_ranges.zp64, tests/fixtures/emu/lang/pass/optimization_reference/oscar64_active_index_chain.zp64, tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_reduction.zp64, tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_relations.zp64, tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64, tests/fixtures/emu/lang/pass/optimization_reference/oscar64_page_cross_copy.zp64, tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_aos.zp64, tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_soa.zp64, tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64, tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64, tests/fixtures/emu/lang/pass/optimization_reference/private_leaf_coalescing.zp64, tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_active_index_chain.zp64, tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_reduction.zp64, tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64, tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64, tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_page_cross_copy.zp64, tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_aos.zp64, tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_soa.zp64, tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64, tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_wide_index_rebase.zp64, tests/fixtures/emu/lang/pass/optimization_reference/scalars_private_aos.zp64, tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64, tests/fixtures/emu/lang/pass/optimization_reference/scalars_typed_calls.zp64, tests/fixtures/emu/lang/pass/optimization_reference/wide_index_transform.zp64, tests/fixtures/emu/lang/pass/optimization_reference/wide_page_read_transform.zp64, tests/fixtures/emu/lang/pass/optimization_reference/word_store_streaming.zp64, tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_active_index_chain.zp64, tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64, tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64, tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64, tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_page_cross_copy.zp64, tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_aos.zp64, tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_soa.zp64, tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64, tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_wide_index_rebase.zp64, tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_nested_compact_exact_fit.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_nested_exact_fit.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64, tests/fixtures/emu/lang/pass/parity/arrays_for_switch/compound_index_once.zp64, tests/fixtures/emu/lang/pass/parity/pointers/pending_index_values.zp64, tests/fixtures/emu/lang/pass/parity/pointers/pointer_field_widths.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_call_byte_widening.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_comparison_operands.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_byte.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_word.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_function_reachability.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_general_multiply.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_index_register.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_invariants.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_ranges.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_pointer_alias_barriers.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_pointer_base_reuse.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_shifts.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_value_cleanup.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 280 | +110 | 9,412 | 16,793 | +7,381 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 261 | +93 | 10,045 | 18,895 | +8,850 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 560 | +270 | 16,046 | 39,055 | +23,009 | 20 / 4 | 5 / 6 | 21 / 256 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
