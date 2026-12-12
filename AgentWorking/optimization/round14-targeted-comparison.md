# Round 14 targeted impact

Only the selected unchanged fixtures are compared here.

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/17_for_array_loop.zp64` | 987 | 984 | -3 | 12629 | 12605 | -24 |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 5767 | 5752 | -15 | 675543 | 647031 | -28512 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 666 | 663 | -3 | 1130 | 1100 | -30 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1838 | 1821 | -17 | 6158 | 5824 | -334 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2661 | 2652 | -9 | 6708 | 6494 | -214 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 806 | 802 | -4 | 1376 | 1334 | -42 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_call_byte_widening.zp64` | 383 | 380 | -3 | 1070 | 1036 | -34 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_invariants.zp64` | 1975 | 1954 | -21 | 6508 | 6142 | -366 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_ranges.zp64` | 1985 | 1950 | -35 | 48844 | 39246 | -9598 |

Common artifacts: 28; changed: 9; PRG delta: -110 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
