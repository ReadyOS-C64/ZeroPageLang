# Round 147: remove stable private word comparison staging

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_types.zp64` | 2261 | 2057 | -204 | 32010 | 27346 | -4664 |

Common artifacts: 333; changed: 1; PRG delta: -204 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare_exact.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 192 | +22 | 9,412 | 10,914 | +1,502 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 195 | +27 | 10,045 | 12,237 | +2,192 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 457 | +167 | 16,046 | 27,725 | +11,679 | 20 / 4 | 5 / 6 | 20 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 192 → 192 | 10914 → 10914 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 195 → 195 | 12237 → 12237 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 457 → 457 | 27725 → 27725 | 4 → 4 | 6 → 6 | 20 → 20 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
