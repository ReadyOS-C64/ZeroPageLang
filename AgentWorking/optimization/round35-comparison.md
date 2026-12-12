# round35-before-exact-accepted-round34 → round35-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 4360 | 4332 | -28 | 559969 | 552730 | -7239 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 4038 | 4017 | -21 | 543747 | 537247 | -6500 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 4371 | 4343 | -28 | 559057 | 551662 | -7395 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64` | 384 | 377 | -7 | 925 | 875 | -50 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 854 | 848 | -6 | 1144 | 1132 | -12 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 570 | 567 | -3 | 986 | 977 | -9 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_comparison_operands.zp64` | 1487 | 1481 | -6 | 4643 | 4583 | -60 |

Common artifacts: 288; changed: 7; PRG delta: -99 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
