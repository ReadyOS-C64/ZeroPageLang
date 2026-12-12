# round68-before-exact-accepted-round67 → round68-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 4045 | 4013 | -32 | 502005 | 494286 | -7719 |
| `tests/fixtures/emu/lang/pass/optimization_reference/local_register_boolean_folds.zp64` | 223 | 221 | -2 | 346 | 338 | -8 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_aos.zp64` | 1758 | 1757 | -1 | 51676 | 51676 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_soa.zp64` | 1448 | 1446 | -2 | 11109 | 11061 | -48 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 486 | 485 | -1 | 1575 | 1575 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_aos.zp64` | 1698 | 1697 | -1 | 45647 | 45646 | -1 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_soa.zp64` | 1391 | 1389 | -2 | 10735 | 10673 | -62 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 475 | 474 | -1 | 1985 | 1985 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_private_aos.zp64` | 1689 | 1688 | -1 | 43920 | 43920 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3730 | 3698 | -32 | 489100 | 480911 | -8189 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_aos.zp64` | 1698 | 1697 | -1 | 45647 | 45646 | -1 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_soa.zp64` | 1391 | 1389 | -2 | 10735 | 10673 | -62 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 541 | 540 | -1 | 1678 | 1678 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 4056 | 4024 | -32 | 499947 | 493156 | -6791 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_flush.zp64` | 1929 | 1926 | -3 | 2753 | 2753 | 0 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_range.zp64` | 2384 | 2381 | -3 | 3697 | 3698 | 1 |
| `tests/fixtures/emu/lang/pass/parity/abi/fixed_heap_blocks.zp64` | 1027 | 1019 | -8 | 1810 | 1810 | 0 |
| `tests/fixtures/emu/lang/pass/parity/abi/near_heap_arena.zp64` | 703 | 697 | -6 | 1103 | 1103 | 0 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 971 | 966 | -5 | 1088 | 1086 | -2 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 605 | 602 | -3 | 1054 | 1054 | 0 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64` | 1289 | 1282 | -7 | 2170 | 2172 | 2 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1254 | 1247 | -7 | 2241 | 2222 | -19 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 424 | 423 | -1 | 1082 | 1082 | 0 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_struct_extra.zp64` | 516 | 515 | -1 | 983 | 983 | 0 |
| `tests/fixtures/emu/lang/pass/parity/composites/enums.zp64` | 398 | 396 | -2 | 446 | 446 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 646 | 639 | -7 | 985 | 985 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 657 | 636 | -21 | 640 | 636 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 343 | 341 | -2 | 448 | 448 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow.zp64` | 303 | 302 | -1 | 720 | 719 | -1 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64` | 320 | 319 | -1 | 814 | 814 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/discard_statements.zp64` | 148 | 147 | -1 | 197 | 197 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 762 | 756 | -6 | 1082 | 1082 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 486 | 478 | -8 | 905 | 897 | -8 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1116 | 1094 | -22 | 1850 | 1818 | -32 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1237 | 1218 | -19 | 1567 | 1554 | -13 |
| `tests/fixtures/emu/lang/pass/parity/control/switch_payload_captures.zp64` | 411 | 407 | -4 | 728 | 722 | -6 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optional_pointers.zp64` | 789 | 780 | -9 | 1072 | 1072 | 0 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optionals_scalars.zp64` | 1065 | 1054 | -11 | 1409 | 1409 | 0 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1453 | 1443 | -10 | 2965 | 2955 | -10 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1472 | 1470 | -2 | 2897 | 2897 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bool.zp64` | 208 | 206 | -2 | 189 | 189 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1207 | 1204 | -3 | 1295 | 1294 | -1 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 576 | 573 | -3 | 824 | 824 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 602 | 600 | -2 | 707 | 707 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 726 | 715 | -11 | 920 | 912 | -8 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 806 | 805 | -1 | 1513 | 1513 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 695 | 686 | -9 | 1211 | 1211 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 801 | 797 | -4 | 35562 | 35410 | -152 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 442 | 441 | -1 | 553 | 553 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_struct_copies.zp64` | 699 | 697 | -2 | 5099 | 5093 | -6 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1562 | 1559 | -3 | 1990 | 1988 | -2 |

Common artifacts: 301; changed: 51; PRG delta: -322 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
