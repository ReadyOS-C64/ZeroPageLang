# round98-before-exact-accepted-round97 → round98-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 3882 | 3603 | -279 | 468418 | 465590 | -2828 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_relations.zp64` | 1764 | 1754 | -10 | 23335 | 23330 | -5 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64` | 1724 | 1716 | -8 | 22542 | 22523 | -19 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3567 | 3326 | -241 | 453554 | 452021 | -1533 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64` | 1743 | 1735 | -8 | 23127 | 23125 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 3893 | 3652 | -241 | 465298 | 464720 | -578 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1539 | 1501 | -38 | 4901 | 4849 | -52 |

Common artifacts: 302; changed: 7; PRG delta: -825 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
