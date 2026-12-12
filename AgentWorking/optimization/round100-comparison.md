# round100-before-exact-accepted-round99 → round100-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 3582 | 3572 | -10 | 449210 | 433176 | -16034 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_aos.zp64` | 1727 | 1726 | -1 | 51638 | 51625 | -13 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_soa.zp64` | 1390 | 1387 | -3 | 10913 | 10791 | -122 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_aos.zp64` | 1667 | 1666 | -1 | 45610 | 45593 | -17 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_soa.zp64` | 1333 | 1330 | -3 | 10473 | 10363 | -110 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_private_aos.zp64` | 1657 | 1656 | -1 | 43794 | 43778 | -16 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3305 | 3295 | -10 | 436650 | 419567 | -17083 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_aos.zp64` | 1667 | 1666 | -1 | 45610 | 45593 | -17 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_soa.zp64` | 1333 | 1330 | -3 | 10473 | 10363 | -110 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 3631 | 3621 | -10 | 448298 | 432305 | -15993 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 960 | 958 | -2 | 1069 | 1065 | -4 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1501 | 1500 | -1 | 4849 | 4841 | -8 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 402 | 400 | -2 | 1015 | 1003 | -12 |
| `tests/fixtures/emu/lang/pass/parity/comptime/layout_builtins.zp64` | 441 | 439 | -2 | 287 | 283 | -4 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optional_pointers.zp64` | 780 | 779 | -1 | 1069 | 1067 | -2 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 633 | 632 | -1 | 865 | 863 | -2 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1364 | 1360 | -4 | 2829 | 2803 | -26 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 670 | 669 | -1 | 1161 | 1157 | -4 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_struct_copies.zp64` | 657 | 656 | -1 | 5037 | 5031 | -6 |

Common artifacts: 302; changed: 19; PRG delta: -58 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
