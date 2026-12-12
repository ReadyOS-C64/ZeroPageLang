# round5-before → round5-after

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/37_far_reu_struct_view.zp64` | 1869 | 1851 | -18 | 11224 | 10569 | -655 |
| `examples/small/38_far_reu_materialize_flush.zp64` | 2162 | 2080 | -82 | 11144 | 10458 | -686 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 2227 | 2138 | -89 | 10948 | 8134 | -2814 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 3067 | 3049 | -18 | 11632 | 8889 | -2743 |
| `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` | 2188 | 1766 | -422 | 32045 | 14697 | -17348 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 1253 | 1174 | -79 | 2376 | 1667 | -709 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_byte.zp64` | 1050 | 803 | -247 | 2818725 | 1730350 | -1088375 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_word.zp64` | 1836 | 1601 | -235 | 140786 | 83974 | -56812 |

Common artifacts: 242; changed: 8; PRG delta: -1190 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
