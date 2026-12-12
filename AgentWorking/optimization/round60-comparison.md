# round60-before-exact-accepted-round59-with-literal-io → round60-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 318 | 260 | -58 | 423 | 317 | -106 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 680 | 665 | -15 | 36690 | 36663 | -27 |

Common artifacts: 294; changed: 2; PRG delta: -73 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
