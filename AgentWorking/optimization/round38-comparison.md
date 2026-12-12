# round38-before-exact-accepted-round37 → round38-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 4332 | 4304 | -28 | 552730 | 551620 | -1110 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 4017 | 3989 | -28 | 537247 | 536273 | -974 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 4343 | 4315 | -28 | 551662 | 550273 | -1389 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1275 | 1269 | -6 | 1580 | 1577 | -3 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointer_edges.zp64` | 827 | 822 | -5 | 1044 | 1044 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 613 | 607 | -6 | 846 | 845 | -1 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 627 | 621 | -6 | 712 | 710 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 788 | 777 | -11 | 958 | 956 | -2 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 872 | 854 | -18 | 37358 | 36839 | -519 |

Common artifacts: 288; changed: 9; PRG delta: -136 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
