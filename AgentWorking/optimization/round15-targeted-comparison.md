# Round 15 targeted impact

Only unchanged selected inputs are compared.

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 1230 | 1195 | -35 | 2497 | 2401 | -96 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2652 | 2593 | -59 | 6494 | 6347 | -147 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1763 | 1737 | -26 | 5046 | 3238 | -1808 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_shifts.zp64` | 4138 | 3816 | -322 | 21814 | 13147 | -8667 |

Common artifacts: 30; changed: 4; PRG delta: -442 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
