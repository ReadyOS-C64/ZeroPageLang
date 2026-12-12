# round108-before-exact-accepted-round107 → round108-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64` | 879 | 879 | +0 | 288261 | 287751 | -510 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1218 | 1218 | +0 | 2165 | 2156 | -9 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 630 | 630 | +0 | 630 | 624 | -6 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1076 | 1076 | +0 | 1791 | 1779 | -12 |

Common artifacts: 302; changed: 4; PRG delta: +0 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
