# round17-after → round18-after

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `sampleapps/tictactoe/tictactoe.zp64` | 7606 | 7598 | -8 | — | — | — |
| `sampleapps/tictactoe/tictactoe_idiomatic.zp64` | 7771 | 7763 | -8 | — | — | — |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 5631 | 5623 | -8 | 638759 | 621545 | -17214 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1821 | 1817 | -4 | 5824 | 5798 | -26 |

Common artifacts: 256; changed: 4; PRG delta: -28 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_index_register.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
