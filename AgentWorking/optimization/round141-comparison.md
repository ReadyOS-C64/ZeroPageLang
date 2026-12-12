# Round 141: size private stack math scratch by selected operations

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_byte_direct_math.zp64` | 628 | 628 | +0 | 888 | 848 | -40 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 1158 | 1158 | +0 | 2525 | 2491 | -34 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 644 | 644 | +0 | 1081 | 1073 | -8 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64` | 1351 | 1351 | +0 | 1930 | 1914 | -16 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64` | 283 | 283 | +0 | 502 | 484 | -18 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_page_math.zp64` | 704 | 704 | +0 | 999 | 951 | -48 |

Common artifacts: 325; changed: 6; PRG delta: +0 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/abi/stack_compact_word_exact_page_fit.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 245 | +75 | 9,412 | 15,086 | +5,674 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 244 | +76 | 10,045 | 17,357 | +7,312 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 540 | +250 | 16,046 | 38,190 | +22,144 | 20 / 4 | 5 / 6 | 20 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 245 → 245 | 15086 → 15086 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 244 → 244 | 17357 → 17357 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 540 → 540 | 38190 → 38190 | 4 → 4 | 6 → 6 | 21 → 20 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
