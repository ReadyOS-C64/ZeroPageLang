# round46-before-exact-accepted-round45 → round46-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 4099 | 4058 | -41 | 538329 | 535769 | -2560 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_relations.zp64` | 1896 | 1860 | -36 | 24951 | 24366 | -585 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_aos.zp64` | 1761 | 1758 | -3 | 51745 | 51676 | -69 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_soa.zp64` | 1451 | 1448 | -3 | 11178 | 11109 | -69 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64` | 1856 | 1820 | -36 | 24092 | 23566 | -526 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_aos.zp64` | 1701 | 1698 | -3 | 45719 | 45647 | -72 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_soa.zp64` | 1394 | 1391 | -3 | 10825 | 10735 | -90 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3784 | 3743 | -41 | 521973 | 520357 | -1616 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64` | 1875 | 1839 | -36 | 24779 | 24201 | -578 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_aos.zp64` | 1701 | 1698 | -3 | 45719 | 45647 | -72 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_soa.zp64` | 1394 | 1391 | -3 | 10825 | 10735 | -90 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 4110 | 4069 | -41 | 536684 | 534719 | -1965 |
| `tests/fixtures/emu/lang/pass/parity/abi/fixed_heap_blocks.zp64` | 1030 | 1027 | -3 | 1813 | 1810 | -3 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 974 | 971 | -3 | 1091 | 1088 | -3 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 617 | 605 | -12 | 1062 | 1054 | -8 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1667 | 1661 | -6 | 5388 | 5376 | -12 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64` | 1338 | 1289 | -49 | 2219 | 2170 | -49 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1258 | 1254 | -4 | 2244 | 2241 | -3 |
| `tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zp64` | 259 | 258 | -1 | 352 | 352 | 0 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 419 | 418 | -1 | 714 | 714 | 0 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 427 | 424 | -3 | 1088 | 1082 | -6 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_struct_extra.zp64` | 519 | 516 | -3 | 983 | 983 | 0 |
| `tests/fixtures/emu/lang/pass/parity/composites/enums.zp64` | 404 | 398 | -6 | 449 | 446 | -3 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 697 | 646 | -51 | 1039 | 985 | -54 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 661 | 657 | -4 | 643 | 640 | -3 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64` | 322 | 320 | -2 | 814 | 814 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/discard_statements.zp64` | 154 | 148 | -6 | 204 | 197 | -7 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 765 | 762 | -3 | 1082 | 1082 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 489 | 486 | -3 | 905 | 905 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1118 | 1116 | -2 | 1850 | 1850 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/switch_payload_captures.zp64` | 426 | 411 | -15 | 740 | 728 | -12 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 275 | 274 | -1 | 373 | 373 | 0 |
| `tests/fixtures/emu/lang/pass/parity/modules/modules.zp64` | 370 | 369 | -1 | 602 | 602 | 0 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optional_pointers.zp64` | 806 | 789 | -17 | 1078 | 1072 | -6 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optionals_scalars.zp64` | 1082 | 1065 | -17 | 1416 | 1409 | -7 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1457 | 1453 | -4 | 2968 | 2965 | -3 |
| `tests/fixtures/emu/lang/pass/parity/scalars/basic.zp64` | 130 | 129 | -1 | 115 | 115 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1507 | 1504 | -3 | 2964 | 2962 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1208 | 1207 | -1 | 1295 | 1295 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 603 | 602 | -1 | 707 | 707 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 744 | 738 | -6 | 947 | 944 | -3 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 812 | 806 | -6 | 1516 | 1513 | -3 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 722 | 695 | -27 | 1241 | 1211 | -30 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 728 | 698 | -30 | 143454 | 141397 | -2057 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 822 | 801 | -21 | 36169 | 35562 | -607 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 445 | 442 | -3 | 553 | 553 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1571 | 1562 | -9 | 1996 | 1990 | -6 |

Common artifacts: 291; changed: 47; PRG delta: -574 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
