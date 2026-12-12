# round43-before-exact-accepted-round42 → round43-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 4157 | 4099 | -58 | 537218 | 538329 | 1111 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_relations.zp64` | 1898 | 1896 | -2 | 24951 | 24951 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 497 | 488 | -9 | 1579 | 1579 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64` | 1858 | 1856 | -2 | 24102 | 24092 | -10 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 486 | 477 | -9 | 1989 | 1989 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_private_aos.zp64` | 1694 | 1689 | -5 | 43920 | 43920 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3842 | 3784 | -58 | 523408 | 521973 | -1435 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64` | 1877 | 1875 | -2 | 24781 | 24779 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 552 | 543 | -9 | 1682 | 1682 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 4168 | 4110 | -58 | 536347 | 536684 | 337 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_frame_metadata.zp64` | 74 | 73 | -1 | 62 | 62 | 0 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 628 | 617 | -11 | 1061 | 1062 | 1 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1695 | 1669 | -26 | 5416 | 5416 | 0 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64` | 1355 | 1338 | -17 | 2221 | 2219 | -2 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1283 | 1258 | -25 | 2244 | 2244 | 0 |
| `tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zp64` | 267 | 259 | -8 | 352 | 352 | 0 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 425 | 419 | -6 | 714 | 714 | 0 |
| `tests/fixtures/emu/lang/pass/parity/composites/composite_structs.zp64` | 519 | 517 | -2 | 1087 | 1087 | 0 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 432 | 427 | -5 | 1088 | 1088 | 0 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_struct_extra.zp64` | 524 | 519 | -5 | 983 | 983 | 0 |
| `tests/fixtures/emu/lang/pass/parity/composites/enums.zp64` | 412 | 404 | -8 | 449 | 449 | 0 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_initializers.zp64` | 271 | 270 | -1 | 225 | 225 | 0 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 933 | 926 | -7 | 1647 | 1647 | 0 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_values.zp64` | 554 | 552 | -2 | 940 | 940 | 0 |
| `tests/fixtures/emu/lang/pass/parity/comptime/layout_builtins.zp64` | 453 | 451 | -2 | 313 | 313 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 725 | 697 | -28 | 1039 | 1039 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 677 | 661 | -16 | 643 | 643 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 347 | 343 | -4 | 448 | 448 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow.zp64` | 315 | 309 | -6 | 759 | 756 | -3 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64` | 347 | 322 | -25 | 814 | 814 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/discard_statements.zp64` | 158 | 154 | -4 | 204 | 204 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 794 | 765 | -29 | 1084 | 1082 | -2 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 519 | 489 | -30 | 905 | 905 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1148 | 1118 | -30 | 1849 | 1850 | 1 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1251 | 1237 | -14 | 1567 | 1567 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/switch_payload_captures.zp64` | 428 | 426 | -2 | 740 | 740 | 0 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 283 | 275 | -8 | 373 | 373 | 0 |
| `tests/fixtures/emu/lang/pass/parity/modules/modules.zp64` | 376 | 370 | -6 | 602 | 602 | 0 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optional_pointers.zp64` | 834 | 827 | -7 | 1110 | 1110 | 0 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optionals_scalars.zp64` | 1099 | 1082 | -17 | 1416 | 1416 | 0 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointers.zp64` | 853 | 850 | -3 | 1058 | 1058 | 0 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1479 | 1457 | -22 | 2967 | 2968 | 1 |
| `tests/fixtures/emu/lang/pass/parity/scalars/basic.zp64` | 133 | 130 | -3 | 115 | 115 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1518 | 1507 | -11 | 2964 | 2964 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bool.zp64` | 210 | 208 | -2 | 189 | 189 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1216 | 1208 | -8 | 1295 | 1295 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/expressions.zp64` | 392 | 389 | -3 | 583 | 583 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 586 | 576 | -10 | 824 | 824 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 612 | 603 | -9 | 707 | 707 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 753 | 744 | -9 | 947 | 947 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 1022 | 1017 | -5 | 1421 | 1421 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 818 | 812 | -6 | 1516 | 1516 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 730 | 722 | -8 | 1241 | 1241 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 735 | 728 | -7 | 143454 | 143454 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 824 | 822 | -2 | 36169 | 36169 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1340 | 1315 | -25 | 1868 | 1868 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 451 | 445 | -6 | 553 | 553 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_function_reachability.zp64` | 191 | 188 | -3 | 276 | 276 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 454 | 451 | -3 | 42818 | 42818 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_struct_copies.zp64` | 707 | 699 | -8 | 5099 | 5099 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1597 | 1571 | -26 | 1995 | 1996 | 1 |

Common artifacts: 290; changed: 61; PRG delta: -743 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
