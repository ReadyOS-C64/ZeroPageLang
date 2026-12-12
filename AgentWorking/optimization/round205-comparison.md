# Round205 commutative operands

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_static.zp64` | 132 | 129 | -3 | 7477 | 7221 | -256 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_static.zp64` | 223 | 217 | -6 | 12293 | 11909 | -384 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 931 | 928 | -3 | 1027 | 1023 | -4 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1472 | 1466 | -6 | 4779 | 4747 | -32 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1202 | 1181 | -21 | 2122 | 2014 | -108 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1059 | 1038 | -21 | 1746 | 1718 | -28 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 651 | 648 | -3 | 1121 | 1107 | -14 |

Common artifacts: 345; changed: 7; PRG delta: -63 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 154 | 179 | +25 | 8,418 | 9,718 | +1,300 | 6 / 4 | 5 / 4 | 3 / 256 |
| leaf | 129 | 151 | +22 | 7,221 | 8,389 | +1,168 | 8 / 4 | 3 / 4 | 4 / 256 |
| nested | 217 | 263 | +46 | 11,909 | 13,701 | +1,792 | 14 / 4 | 5 / 6 | 17 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 179 → 179 | 9718 → 9718 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 154 → 154 | 8418 → 8418 | 6 → 6 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 151 → 151 | 8389 → 8389 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| leaf | static | 132 → 129 | 7477 → 7221 | 8 → 8 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 263 → 263 | 13701 → 13701 | 4 → 4 | 6 → 6 | 17 → 17 | 256 → 256 |
| nested | static | 223 → 217 | 12293 → 11909 | 14 → 14 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
