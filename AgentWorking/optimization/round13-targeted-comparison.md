# Round 13 targeted comparison

This is the unchanged targeted corpus, not the full suite.

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/17_for_array_loop.zp64` | 1008 | 987 | -21 | 12731 | 12629 | -102 |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 5778 | 5767 | -11 | 679044 | 675543 | -3501 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 1310 | 1230 | -80 | 2648 | 2497 | -151 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 710 | 666 | -44 | 1235 | 1130 | -105 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1912 | 1838 | -74 | 6607 | 6158 | -449 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2770 | 2661 | -109 | 7201 | 6708 | -493 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 816 | 806 | -10 | 1424 | 1376 | -48 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_comparison_operands.zp64` | 1751 | 1643 | -108 | 5538 | 4999 | -539 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 904 | 893 | -11 | 174600 | 171017 | -3583 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_byte.zp64` | 751 | 740 | -11 | 1523691 | 1520107 | -3584 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 2093 | 1750 | -343 | 2975 | 2394 | -581 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_general_multiply.zp64` | 4058 | 4036 | -22 | 101518 | 100287 | -1231 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 815 | 788 | -27 | 52677 | 41413 | -11264 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_invariants.zp64` | 2101 | 1975 | -126 | 7308 | 6508 | -800 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_pointer_alias_barriers.zp64` | 489 | 421 | -68 | 650 | 545 | -105 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_pointer_base_reuse.zp64` | 1646 | 1404 | -242 | 3014 | 2384 | -630 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 514 | 503 | -11 | 49650 | 46066 | -3584 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_value_cleanup.zp64` | 884 | 844 | -40 | 142545 | 128450 | -14095 |

Common artifacts: 26; changed: 18; PRG delta: -1358 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_call_byte_widening.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
