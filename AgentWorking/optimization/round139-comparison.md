# Round 139: word page constants in private stack arithmetic

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 269 | 245 | -24 | 16325 | 15086 | -1239 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 256 | 244 | -12 | 18701 | 17357 | -1344 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 510 | 498 | -12 | 779 | 758 | -21 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_page_math.zp64` | 817 | 721 | -96 | 1204 | 1034 | -170 |

Common artifacts: 323; changed: 4; PRG delta: -144 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 245 | +75 | 9,412 | 15,086 | +5,674 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 244 | +76 | 10,045 | 17,357 | +7,312 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 540 | +250 | 16,046 | 38,190 | +22,144 | 20 / 4 | 5 / 6 | 21 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 269 → 245 | 16325 → 15086 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 256 → 244 | 18701 → 17357 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 540 → 540 | 38190 → 38190 | 4 → 4 | 6 → 6 | 21 → 21 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
