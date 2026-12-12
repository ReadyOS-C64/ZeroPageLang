# round24-before-exact-accepted-round23 → round24-cfg-dead-register-assignments

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 4725 | 4716 | -9 | 594662 | 589726 | -4936 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64` | 1364 | 1338 | -26 | 745604 | 730756 | -14848 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_wide_index_rebase.zp64` | 1343 | 1317 | -26 | 716374 | 701767 | -14607 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 4283 | 4274 | -9 | 575598 | 571544 | -4054 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_wide_index_rebase.zp64` | 1365 | 1339 | -26 | 718661 | 703818 | -14843 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 4617 | 4608 | -9 | 591052 | 585907 | -5145 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2435 | 2435 | +0 | 6147 | 6138 | -9 |
| `tests/fixtures/emu/lang/pass/parity/comptime/layout_builtins.zp64` | 462 | 453 | -9 | 319 | 313 | -6 |
| `tests/fixtures/emu/lang/pass/parity/control/discard_statements.zp64` | 173 | 169 | -4 | 217 | 215 | -2 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1366 | 1331 | -35 | 2068 | 2041 | -27 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1365 | 1359 | -6 | 1687 | 1683 | -4 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1599 | 1583 | -16 | 3125 | 3117 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/as_casts.zp64` | 668 | 666 | -2 | 719 | 717 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1599 | 1589 | -10 | 3054 | 3044 | -10 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 653 | 648 | -5 | 738 | 734 | -4 |
| `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` | 1520 | 1512 | -8 | 12630 | 12624 | -6 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 835 | 830 | -5 | 1007 | 1002 | -5 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_comparison_operands.zp64` | 1595 | 1585 | -10 | 4930 | 4896 | -34 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 924 | 918 | -6 | 39066 | 38810 | -256 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 493 | 484 | -9 | 593 | 587 | -6 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1813 | 1809 | -4 | 2209 | 2205 | -4 |

Common artifacts: 288; changed: 21; PRG delta: -234 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
