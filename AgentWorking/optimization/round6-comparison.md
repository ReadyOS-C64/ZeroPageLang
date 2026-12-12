# round6-before → round6-after

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/repeated_hello.zp64` | 687 | 640 | -47 | — | — | — |
| `examples/repeated_hello_buffered_balanced.zp64` | 1814 | 1770 | -44 | — | — | — |
| `examples/repeated_hello_buffered_highlevel.zp64` | 2225 | 2137 | -88 | — | — | — |
| `examples/small/02_flow.zp64` | 528 | 506 | -22 | 7282 | 7224 | -58 |
| `examples/small/03_functions.zp64` | 729 | 718 | -11 | 7184 | 7177 | -7 |
| `examples/small/04_types.zp64` | 1104 | 1082 | -22 | 8366 | 8322 | -44 |
| `examples/small/06_module_main.zp64` | 602 | 591 | -11 | 7168 | 7161 | -7 |
| `examples/small/07_loop_control.zp64` | 694 | 661 | -33 | 7796 | 7684 | -112 |
| `examples/small/09_console_scroll.zp64` | 679 | 657 | -22 | 182703 | 181765 | -938 |
| `examples/small/10_inline_asm.zp64` | 954 | 943 | -11 | 7596 | 7589 | -7 |
| `examples/small/14_keyboard_input.zp64` | 948 | 915 | -33 | 11407 | 11384 | -23 |
| `examples/small/15_array_lookup.zp64` | 1107 | 1071 | -36 | 12081 | 12086 | 5 |
| `examples/small/17_for_array_loop.zp64` | 1114 | 1053 | -61 | 12883 | 12842 | -41 |
| `examples/small/19_enum_struct_game.zp64` | 1570 | 1548 | -22 | 17214 | 17162 | -52 |
| `examples/small/20_struct_value_helpers.zp64` | 1773 | 1712 | -61 | 21616 | 21533 | -83 |
| `examples/small/21_pointer_mmio.zp64` | 1092 | 1056 | -36 | 9746 | 9722 | -24 |
| `examples/small/22_pointer_indexing.zp64` | 1538 | 1477 | -61 | 12091 | 12049 | -42 |
| `examples/small/23_as_casts.zp64` | 1296 | 1260 | -36 | 10766 | 10742 | -24 |
| `examples/small/24_optional_union_event.zp64` | 1391 | 1347 | -44 | 11729 | 11699 | -30 |
| `examples/small/25_struct_array_table.zp64` | 1771 | 1710 | -61 | 32550 | 32254 | -296 |
| `examples/small/26_static_abi_metadata.zp64` | 652 | 641 | -11 | 8607 | 8600 | -7 |
| `examples/small/29_module_rodata_assets.zp64` | 618 | 607 | -11 | 8548 | 8541 | -7 |
| `examples/small/30_stack_main_calls_static_helper.zp64` | 257 | 246 | -11 | 293 | 286 | -7 |
| `examples/small/33_reu_copy_smoke.zp64` | 1077 | 1063 | -14 | 9518 | 9508 | -10 |
| `examples/small/34_near_heap_arena.zp64` | 1077 | 1030 | -47 | 10206 | 10174 | -32 |
| `examples/small/35_fixed_heap_blocks.zp64` | 1319 | 1297 | -22 | 11376 | 11362 | -14 |
| `examples/small/36_far_reu_arena.zp64` | 1490 | 1454 | -36 | 10048 | 10025 | -23 |
| `examples/small/37_far_reu_struct_view.zp64` | 1851 | 1765 | -86 | 10569 | 10481 | -88 |
| `examples/small/38_far_reu_materialize_flush.zp64` | 2080 | 2019 | -61 | 10458 | 10673 | 215 |
| `examples/small/39_far_reu_materialize_range.zp64` | 2455 | 2394 | -61 | 12660 | 12575 | -85 |
| `sampleapps/tictactoe/tictactoe.zp64` | 9706 | 8711 | -995 | — | — | — |
| `sampleapps/tictactoe/tictactoe_idiomatic.zp64` | 9730 | 8879 | -851 | — | — | — |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 6695 | 6264 | -431 | 948177 | 876970 | -71207 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 767 | 756 | -11 | 1346 | 1339 | -7 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 2138 | 2055 | -83 | 8134 | 7780 | -354 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 3049 | 3027 | -22 | 8889 | 8712 | -177 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1863 | 1797 | -66 | 3633 | 3430 | -203 |
| `tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zp64` | 403 | 392 | -11 | 562 | 555 | -7 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 655 | 644 | -11 | 1236 | 1213 | -23 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 576 | 554 | -22 | 1689 | 1625 | -64 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_struct_extra.zp64` | 641 | 630 | -11 | 1438 | 1431 | -7 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_initializers.zp64` | 304 | 293 | -11 | 260 | 253 | -7 |
| `tests/fixtures/emu/lang/pass/parity/composites/structs.zp64` | 240 | 229 | -11 | 195 | 188 | -7 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 897 | 861 | -36 | 1506 | 1407 | -99 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 925 | 858 | -67 | 957 | 838 | -119 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 540 | 476 | -64 | 903 | 789 | -114 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow.zp64` | 521 | 422 | -99 | 1626 | 1353 | -273 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64` | 635 | 525 | -110 | 1977 | 1643 | -334 |
| `tests/fixtures/emu/lang/pass/parity/control/discard_statements.zp64` | 197 | 186 | -11 | 311 | 281 | -30 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 1226 | 1099 | -127 | 2150 | 1904 | -246 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 1013 | 833 | -180 | 2311 | 1907 | -404 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1839 | 1792 | -47 | 3404 | 3142 | -262 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 483 | 472 | -11 | 699 | 692 | -7 |
| `tests/fixtures/emu/lang/pass/parity/modules/modules.zp64` | 571 | 560 | -11 | 1023 | 1016 | -7 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 2153 | 1926 | -227 | 3987 | 3774 | -213 |
| `tests/fixtures/emu/lang/pass/parity/scalars/basic.zp64` | 193 | 182 | -11 | 218 | 202 | -16 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 764 | 731 | -33 | 1313 | 1226 | -87 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 1174 | 1163 | -11 | 1667 | 1660 | -7 |
| `tests/fixtures/emu/lang/pass/parity/strings_asm/inline_asm.zp64` | 619 | 608 | -11 | 914 | 898 | -16 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 875 | 864 | -11 | 1599 | 1572 | -27 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 1240 | 1048 | -192 | 243352 | 228934 | -14418 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 1325 | 1178 | -147 | 62532 | 59306 | -3226 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_byte.zp64` | 803 | 792 | -11 | 1730350 | 1728549 | -1801 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 583 | 558 | -25 | 775 | 733 | -42 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 910 | 899 | -11 | 74280 | 72479 | -1801 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_struct_copies.zp64` | 769 | 758 | -11 | 5303 | 5276 | -27 |
| `tests/fixtures/emu/smoke/control_flow.zp64` | 351 | 318 | -33 | 7392 | 7255 | -137 |
| `tests/fixtures/emu/smoke/functions_calls.zp64` | 474 | 463 | -11 | 7099 | 7092 | -7 |
| `tests/fixtures/emu/smoke/keyboard_input.zp64` | 339 | 278 | -61 | 318 | 277 | -41 |
| `tests/fixtures/emu/smoke/nested_calls.zp64` | 886 | 875 | -11 | 8064 | 8057 | -7 |
| `tests/fixtures/emu/smoke/struct_fields.zp64` | 310 | 299 | -11 | 6827 | 6820 | -7 |

Common artifacts: 244; changed: 71; PRG delta: -5249 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
