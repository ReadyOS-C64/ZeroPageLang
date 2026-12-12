# Round 180: caller-proved private CFG loads

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_static.zp64` | 161 | 158 | -3 | 8974 | 8738 | -236 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_reduction.zp64` | 1076 | 1073 | -3 | 28128 | 28108 | -20 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 455 | 446 | -9 | 1451 | 1443 | -8 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64` | 1109 | 1106 | -3 | 27851 | 27819 | -32 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 510 | 504 | -6 | 1554 | 1550 | -4 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 904 | 898 | -6 | 1547 | 1535 | -12 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64` | 311 | 308 | -3 | 803 | 795 | -8 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 649 | 643 | -6 | 902 | 882 | -20 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 453 | 447 | -6 | 865 | 837 | -28 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1070 | 1067 | -3 | 1776 | 1771 | -5 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1176 | 1170 | -6 | 1455 | 1454 | -1 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optional_pointers.zp64` | 779 | 776 | -3 | 1067 | 1059 | -8 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointers.zp64` | 818 | 812 | -6 | 1020 | 1012 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1352 | 1349 | -3 | 2632 | 2632 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 751 | 748 | -3 | 1410 | 1406 | -4 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1130 | 1127 | -3 | 1471 | 1467 | -4 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1481 | 1475 | -6 | 1835 | 1827 | -8 |

Common artifacts: 344; changed: 17; PRG delta: -78 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 158 | 183 | +25 | 8,738 | 10,253 | +1,515 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 153 | +13 | 7,989 | 8,581 | +592 | 10 / 4 | 3 / 4 | 4 / 256 |
| nested | 231 | 284 | +53 | 12,677 | 15,046 | +2,369 | 16 / 4 | 5 / 6 | 17 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 183 → 183 | 10253 → 10253 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 161 → 158 | 8974 → 8738 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 153 → 153 | 8581 → 8581 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 284 → 284 | 15046 → 15046 | 4 → 4 | 6 → 6 | 17 → 17 | 256 → 256 |
| nested | static | 231 → 231 | 12677 → 12677 | 16 → 16 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
