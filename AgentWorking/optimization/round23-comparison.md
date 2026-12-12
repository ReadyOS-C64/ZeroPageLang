# round23-before-exact-accepted-round22 → round23-boolean-materialization

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 4735 | 4725 | -10 | 602162 | 594662 | -7500 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64` | 1384 | 1364 | -20 | 760452 | 745604 | -14848 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_wide_index_rebase.zp64` | 1363 | 1343 | -20 | 731719 | 716374 | -15345 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 4293 | 4283 | -10 | 582292 | 575598 | -6694 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_wide_index_rebase.zp64` | 1385 | 1365 | -20 | 733509 | 718661 | -14848 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 4627 | 4617 | -10 | 597649 | 591052 | -6597 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2443 | 2435 | -8 | 6146 | 6147 | 1 |
| `tests/fixtures/emu/lang/pass/parity/comptime/layout_builtins.zp64` | 472 | 462 | -10 | 325 | 319 | -6 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1401 | 1366 | -35 | 2093 | 2068 | -25 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1370 | 1365 | -5 | 1690 | 1687 | -3 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1614 | 1599 | -15 | 3133 | 3125 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 658 | 653 | -5 | 741 | 738 | -3 |
| `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` | 1525 | 1520 | -5 | 12633 | 12630 | -3 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 837 | 835 | -2 | 1010 | 1007 | -3 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 926 | 924 | -2 | 39203 | 39066 | -137 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 503 | 493 | -10 | 599 | 593 | -6 |

Common artifacts: 288; changed: 16; PRG delta: -187 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
