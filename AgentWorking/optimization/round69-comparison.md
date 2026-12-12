# round69-before-exact-accepted-round68 → round69-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 4013 | 4009 | -4 | 494286 | 486032 | -8254 |
| `tests/fixtures/emu/lang/pass/optimization_reference/counted_struct_byte_copy.zp64` | 445 | 444 | -1 | 3565 | 3485 | -80 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3698 | 3694 | -4 | 480911 | 472585 | -8326 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 4024 | 4020 | -4 | 493156 | 484905 | -8251 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 602 | 596 | -6 | 1054 | 1030 | -24 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1661 | 1609 | -52 | 5376 | 5046 | -330 |
| `tests/fixtures/emu/lang/pass/parity/composites/composite_structs.zp64` | 517 | 516 | -1 | 1087 | 1061 | -26 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 423 | 416 | -7 | 1082 | 1029 | -53 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_struct_extra.zp64` | 515 | 512 | -3 | 983 | 935 | -48 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 926 | 923 | -3 | 1647 | 1599 | -48 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1443 | 1440 | -3 | 2955 | 2934 | -21 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 686 | 677 | -9 | 1211 | 1168 | -43 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 441 | 438 | -3 | 38983 | 38957 | -26 |

Common artifacts: 301; changed: 13; PRG delta: -100 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
