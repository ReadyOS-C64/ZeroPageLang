# round9-after → round10-after

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/repeated_hello_buffered_balanced.zp64` | 1725 | 1705 | -20 | — | — | — |
| `examples/repeated_hello_buffered_highlevel.zp64` | 2050 | 2040 | -10 | — | — | — |
| `sampleapps/tictactoe/tictactoe.zp64` | 8095 | 8065 | -30 | — | — | — |
| `sampleapps/tictactoe/tictactoe_idiomatic.zp64` | 8263 | 8233 | -30 | — | — | — |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 5992 | 5972 | -20 | 781754 | 740020 | -41734 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 755 | 745 | -10 | 1068 | 1054 | -14 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1846 | 1786 | -60 | 3579 | 3523 | -56 |

Common artifacts: 246; changed: 7; PRG delta: -180 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_pointer_alias_barriers.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_pointer_base_reuse.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
