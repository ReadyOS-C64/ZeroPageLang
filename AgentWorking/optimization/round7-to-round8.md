# round7-after → round8-after

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/repeated_hello.zp64` | 644 | 616 | -28 | — | — | — |
| `examples/repeated_hello_buffered.zp64` | 592 | 574 | -18 | — | — | — |
| `examples/repeated_hello_buffered_balanced.zp64` | 1770 | 1730 | -40 | — | — | — |
| `examples/repeated_hello_buffered_highlevel.zp64` | 2137 | 2055 | -82 | — | — | — |
| `examples/small/02_flow.zp64` | 506 | 488 | -18 | 7224 | 7104 | -120 |
| `examples/small/03_functions.zp64` | 718 | 702 | -16 | 7177 | 7147 | -30 |
| `examples/small/04_types.zp64` | 1082 | 1064 | -18 | 8322 | 8232 | -90 |
| `examples/small/06_module_main.zp64` | 591 | 575 | -16 | 7161 | 7131 | -30 |
| `examples/small/07_loop_control.zp64` | 661 | 635 | -26 | 7684 | 7474 | -210 |
| `examples/small/09_console_scroll.zp64` | 657 | 639 | -18 | 181765 | 180913 | -852 |
| `examples/small/10_inline_asm.zp64` | 943 | 933 | -10 | 7589 | 7574 | -15 |
| `examples/small/14_keyboard_input.zp64` | 915 | 889 | -26 | 11384 | 11339 | -45 |
| `examples/small/15_array_lookup.zp64` | 1097 | 1035 | -62 | 12060 | 11989 | -71 |
| `examples/small/17_for_array_loop.zp64` | 1053 | 1019 | -34 | 12842 | 12778 | -64 |
| `examples/small/19_enum_struct_game.zp64` | 1548 | 1540 | -8 | 17162 | 17102 | -60 |
| `examples/small/20_struct_value_helpers.zp64` | 1712 | 1697 | -15 | 21533 | 21528 | -5 |
| `examples/small/21_pointer_mmio.zp64` | 1056 | 1038 | -18 | 9722 | 9692 | -30 |
| `examples/small/22_pointer_indexing.zp64` | 1477 | 1451 | -26 | 12049 | 12004 | -45 |
| `examples/small/23_as_casts.zp64` | 1260 | 1234 | -26 | 10742 | 10693 | -49 |
| `examples/small/24_optional_union_event.zp64` | 1347 | 1315 | -32 | 11699 | 11639 | -60 |
| `examples/small/25_struct_array_table.zp64` | 1710 | 1676 | -34 | 32254 | 32192 | -62 |
| `examples/small/26_static_abi_metadata.zp64` | 641 | 633 | -8 | 8600 | 8585 | -15 |
| `examples/small/29_module_rodata_assets.zp64` | 607 | 597 | -10 | 8541 | 8526 | -15 |
| `examples/small/30_stack_main_calls_static_helper.zp64` | 246 | 238 | -8 | 286 | 271 | -15 |
| `examples/small/34_near_heap_arena.zp64` | 1030 | 998 | -32 | 10174 | 10113 | -61 |
| `examples/small/35_fixed_heap_blocks.zp64` | 1297 | 1259 | -38 | 11362 | 11294 | -68 |
| `examples/small/36_far_reu_arena.zp64` | 1454 | 1436 | -18 | 10025 | 9994 | -31 |
| `examples/small/37_far_reu_struct_view.zp64` | 1765 | 1724 | -41 | 10481 | 10387 | -94 |
| `examples/small/38_far_reu_materialize_flush.zp64` | 2027 | 1983 | -44 | 10421 | 10354 | -67 |
| `examples/small/39_far_reu_materialize_range.zp64` | 2394 | 2358 | -36 | 12575 | 12510 | -65 |
| `examples/small/95_memory_regions_placement.zp64` | 6154 | 6154 | +0 | 10810 | 10783 | -27 |
| `sampleapps/tictactoe/tictactoe.zp64` | 8711 | 8095 | -616 | — | — | — |
| `sampleapps/tictactoe/tictactoe_idiomatic.zp64` | 8879 | 8263 | -616 | — | — | — |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 6264 | 5992 | -272 | 876970 | 781754 | -95216 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 1131 | 1123 | -8 | 1547 | 1532 | -15 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 756 | 748 | -8 | 1339 | 1324 | -15 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 2055 | 1967 | -88 | 7780 | 6784 | -996 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 3027 | 2845 | -182 | 8712 | 7614 | -1098 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1797 | 1673 | -124 | 3430 | 2848 | -582 |
| `tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zp64` | 392 | 384 | -8 | 555 | 540 | -15 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 644 | 628 | -16 | 1213 | 1123 | -90 |
| `tests/fixtures/emu/lang/pass/parity/composites/composite_structs.zp64` | 690 | 680 | -10 | 1781 | 1766 | -15 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 554 | 530 | -24 | 1625 | 1488 | -137 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_struct_extra.zp64` | 630 | 620 | -10 | 1431 | 1416 | -15 |
| `tests/fixtures/emu/lang/pass/parity/composites/enums.zp64` | 564 | 538 | -26 | 660 | 613 | -47 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_initializers.zp64` | 293 | 285 | -8 | 253 | 238 | -15 |
| `tests/fixtures/emu/lang/pass/parity/composites/structs.zp64` | 229 | 205 | -24 | 188 | 143 | -45 |
| `tests/fixtures/emu/lang/pass/parity/comptime/layout_builtins.zp64` | 538 | 500 | -38 | 491 | 423 | -68 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 861 | 829 | -32 | 1407 | 1182 | -225 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 858 | 848 | -10 | 838 | 793 | -45 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 476 | 424 | -52 | 789 | 561 | -228 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow.zp64` | 422 | 348 | -74 | 1353 | 828 | -525 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64` | 525 | 443 | -82 | 1643 | 1013 | -630 |
| `tests/fixtures/emu/lang/pass/parity/control/discard_statements.zp64` | 186 | 176 | -10 | 281 | 221 | -60 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 1099 | 987 | -112 | 1904 | 1321 | -583 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 833 | 703 | -130 | 1907 | 1174 | -733 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1792 | 1656 | -136 | 3142 | 2485 | -657 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1703 | 1569 | -134 | 2385 | 1983 | -402 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 472 | 456 | -16 | 692 | 632 | -60 |
| `tests/fixtures/emu/lang/pass/parity/modules/modules.zp64` | 560 | 544 | -16 | 1016 | 941 | -75 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1926 | 1846 | -80 | 3774 | 3579 | -195 |
| `tests/fixtures/emu/lang/pass/parity/scalars/as_casts.zp64` | 756 | 748 | -8 | 852 | 837 | -15 |
| `tests/fixtures/emu/lang/pass/parity/scalars/assignments.zp64` | 376 | 360 | -16 | 365 | 335 | -30 |
| `tests/fixtures/emu/lang/pass/parity/scalars/basic.zp64` | 182 | 156 | -26 | 202 | 142 | -60 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 2241 | 2215 | -26 | 5895 | 5846 | -49 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bool.zp64` | 284 | 250 | -34 | 314 | 237 | -77 |
| `tests/fixtures/emu/lang/pass/parity/scalars/char_literals.zp64` | 132 | 122 | -10 | 66 | 51 | -15 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1918 | 1476 | -442 | 2600 | 1772 | -828 |
| `tests/fixtures/emu/lang/pass/parity/scalars/expressions.zp64` | 578 | 546 | -32 | 1014 | 940 | -74 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 731 | 699 | -32 | 1226 | 1046 | -180 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 775 | 767 | -8 | 973 | 958 | -15 |
| `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` | 1766 | 1732 | -34 | 14697 | 14635 | -62 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 1163 | 1137 | -26 | 1660 | 1611 | -49 |
| `tests/fixtures/emu/lang/pass/parity/strings_asm/inline_asm.zp64` | 608 | 582 | -26 | 898 | 838 | -60 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 895 | 875 | -20 | 1669 | 1635 | -34 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 864 | 846 | -18 | 1572 | 1471 | -101 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 1048 | 934 | -114 | 228934 | 174628 | -54306 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 1178 | 980 | -198 | 59306 | 41794 | -17512 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_byte.zp64` | 792 | 774 | -18 | 1728549 | 1720323 | -8226 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 558 | 524 | -34 | 733 | 627 | -106 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 899 | 857 | -42 | 72479 | 52733 | -19746 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_struct_copies.zp64` | 758 | 748 | -10 | 5276 | 5231 | -45 |
| `tests/fixtures/emu/smoke/control_flow.zp64` | 318 | 295 | -23 | 7255 | 7003 | -252 |
| `tests/fixtures/emu/smoke/functions_calls.zp64` | 463 | 447 | -16 | 7092 | 7062 | -30 |
| `tests/fixtures/emu/smoke/keyboard_input.zp64` | 278 | 236 | -42 | 277 | 202 | -75 |
| `tests/fixtures/emu/smoke/module_main.zp64` | 302 | 297 | -5 | 6798 | 6786 | -12 |
| `tests/fixtures/emu/smoke/nested_calls.zp64` | 875 | 859 | -16 | 8057 | 8027 | -30 |
| `tests/fixtures/emu/smoke/struct_fields.zp64` | 299 | 292 | -7 | 6820 | 6808 | -12 |

Common artifacts: 244; changed: 88; PRG delta: -5051 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_comparison_operands.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
