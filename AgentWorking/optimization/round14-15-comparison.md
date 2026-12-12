# round14-15-before → round15-after

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/17_for_array_loop.zp64` | 987 | 984 | -3 | 12629 | 12605 | -24 |
| `examples/small/19_enum_struct_game.zp64` | 1465 | 1462 | -3 | 16790 | 16706 | -84 |
| `examples/small/20_struct_value_helpers.zp64` | 1638 | 1635 | -3 | 21277 | 21140 | -137 |
| `sampleapps/tictactoe/tictactoe.zp64` | 7842 | 7827 | -15 | — | — | — |
| `sampleapps/tictactoe/tictactoe_idiomatic.zp64` | 8007 | 7992 | -15 | — | — | — |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 5767 | 5752 | -15 | 675543 | 647031 | -28512 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 1230 | 1195 | -35 | 2497 | 2401 | -96 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 666 | 663 | -3 | 1130 | 1100 | -30 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1838 | 1821 | -17 | 6158 | 5824 | -334 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2661 | 2593 | -68 | 6708 | 6347 | -361 |
| `tests/fixtures/emu/lang/pass/parity/composites/composite_structs.zp64` | 583 | 580 | -3 | 1427 | 1343 | -84 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 491 | 491 | +0 | 1342 | 1324 | -18 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_struct_extra.zp64` | 588 | 585 | -3 | 1318 | 1246 | -72 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_arrays.zp64` | 1156 | 1152 | -4 | 3778 | 3748 | -30 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 1038 | 1035 | -3 | 2029 | 1957 | -72 |
| `tests/fixtures/emu/lang/pass/parity/pointers/many_item_pointers.zp64` | 2963 | 2907 | -56 | 4873 | 4733 | -140 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1763 | 1737 | -26 | 5046 | 3238 | -1808 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 934 | 897 | -37 | 1272 | 1089 | -183 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 806 | 802 | -4 | 1376 | 1334 | -42 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_call_byte_widening.zp64` | 383 | 380 | -3 | 1070 | 1036 | -34 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_invariants.zp64` | 1975 | 1954 | -21 | 6508 | 6142 | -366 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_ranges.zp64` | 1985 | 1950 | -35 | 48844 | 39246 | -9598 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_shifts.zp64` | 4138 | 3816 | -322 | 21814 | 13147 | -8667 |

Common artifacts: 255; changed: 23; PRG delta: -694 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
